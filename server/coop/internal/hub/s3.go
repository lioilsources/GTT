package hub

// S3 (specs/coop.md v5 "Město žije i o samotě"): results with records and challenges, signs with
// thanks, traces. No referee: the server checks bounds and intervals, keeps the rows and their
// deadlines (internal/store); rewards stay in the clients (specs/economy.md v3).

import (
	"errors"
	"math"
	"sort"
	"time"

	"google.golang.org/protobuf/proto"

	"coop/internal/pb"
	"coop/internal/rules"
	"coop/internal/shared"
	"coop/internal/store"
)

// s3state is the per-session part of S3, below h.mu.
type s3state struct {
	resultAt, noteAt, boardAt, notesAt, tracesAt time.Time
	// trace: the samples of the current drive in this city, at most trace_s long.
	trace []rules.TraceSample
}

// soon: a query sooner than query_min_s after the last one of its kind is dropped.
func (s *Session) soon(at *time.Time, now time.Time) bool {
	if !at.IsZero() && now.Sub(*at) < time.Duration(shared.QueryMinS*float64(time.Second)) {
		s.h.drop(DropSoon)
		return true
	}
	*at = now
	return false
}

func pbName(n store.Name) *pb.Name { return &pb.Name{Adj: n.Adj, Noun: n.Noun, Num: n.Num} }

func pbBest(b *store.Best) *pb.Best {
	if b == nil {
		return nil
	}
	return &pb.Best{Id: b.ID, Name: pbName(b.Name), Stars: b.Stars, Score: b.Score.Score, Ms: b.Ms}
}

// result: Result (v5). Bounds: the spot has a minigame, 0..3 stars, |score| ≤ record_score_max,
// 1 ≤ ms ≤ target_min · record_ms_factor minutes, one per result_min_s.
func (s *Session) result(r *pb.Result, now time.Time) {
	h := s.h
	if s.room == nil {
		h.drop(DropOrder)
		return
	}
	c := shared.Cities[s.room.city]
	if int(r.Spot) >= len(c.Spots) || c.Spots[r.Spot].Minigame < 0 || r.Stars > 3 || math.Abs(float64(r.Score)) > shared.RecordScoreMax || r.Ms < 1 ||
		int64(r.Ms) > int64(shared.MinigameTargetMin[c.Spots[r.Spot].Minigame])*shared.RecordMsFactor*60000 {
		h.drop(DropRange)
		return
	}
	if !s.s3.resultAt.IsZero() && now.Sub(s.s3.resultAt) < shared.ResultMinS*time.Second {
		h.drop(DropSoon)
		return
	}
	s.s3.resultAt = now
	if _, err := h.store.AddResult(s.room.city, r.Spot, s.id, store.Score{Stars: r.Stars, Score: r.Score, Ms: r.Ms}, r.Seed, now); err != nil {
		h.log.Error("result", "err", err)
		return
	}
	s.s3.boardAt = now
	s.sendBoard(now)
}

func (s *Session) sendBoard(now time.Time) {
	h := s.h
	if s.room == nil {
		h.drop(DropOrder)
		return
	}
	recs, chs, err := h.store.Board(s.room.city, shared.ChallengesPerSpot, now)
	if err != nil {
		h.log.Error("board", "err", err)
		return
	}
	b := &pb.Board{City: s.room.city}
	for _, r := range recs {
		b.Records = append(b.Records, &pb.SpotRecord{Spot: r.Spot, Day: pbBest(r.Day), All: pbBest(r.All)})
	}
	for _, c := range chs {
		b.Challenges = append(b.Challenges, &pb.Challenge{Spot: c.Spot, Best: pbBest(&c.Best), Seed: c.Seed, AgeS: c.AgeS})
	}
	if s.protocol >= 6 {
		races, err := h.store.RaceRecords(s.room.city, -1, now)
		if err != nil {
			h.log.Error("race records", "err", err)
		}
		for _, r := range races {
			b.Races = append(b.Races, pbRaceRecord(r))
		}
	}
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_Board{Board: b}})
}

// noteThingOK checks the thing a sign kind needs (like the invitations of signals).
func noteThingOK(k pb.NoteKind, t *pb.Thing, city int) bool {
	c := shared.Cities[city]
	kind, idx := pb.ThingKind_THING_NONE, -1
	if t != nil {
		kind, idx = t.Kind, int(t.Index)
	}
	switch k {
	case pb.NoteKind_NOTE_GAME:
		return kind == pb.ThingKind_THING_SPOT && idx < len(c.Spots) && c.Spots[idx].Minigame >= 0
	case pb.NoteKind_NOTE_PHOTO:
		return kind == pb.ThingKind_THING_SPOT && idx < len(c.Spots) && c.Spots[idx].Kind == "photo"
	case pb.NoteKind_NOTE_LANDMARK:
		return kind == pb.ThingKind_THING_LANDMARK && idx < len(c.Landmarks)
	}
	_, known := pb.NoteKind_name[int32(k)]
	return known && k != pb.NoteKind_NOTE_NONE && kind == pb.ThingKind_THING_NONE
}

func (s *Session) inBounds(x, y int32) bool {
	c := shared.Cities[s.room.city]
	m := int64(shared.BoundsMarginM * 10)
	return int64(x) >= int64(c.MinXDm)-m && int64(x) <= int64(c.MaxXDm)+m && int64(y) >= int64(c.MinYDm)-m && int64(y) <= int64(c.MaxYDm)+m
}

// poseDist is the distance in metres from the own last pose to (x, y) in decimetres.
func (s *Session) poseDist(x, y int32) float64 {
	return math.Hypot(float64(x)-float64(s.pose.XDm), float64(y)-float64(s.pose.YDm)) / 10
}

// notePut: NotePut (v5): at most note_place_m from the own last pose, one per note_min_s; with
// notes_max signs already the oldest goes.
func (s *Session) notePut(n *pb.NotePut, now time.Time) {
	h := s.h
	if s.room == nil || s.pose == nil {
		h.drop(DropOrder)
		return
	}
	if !noteThingOK(n.Kind, n.Thing, int(s.room.city)) || !s.inBounds(n.XDm, n.YDm) || s.poseDist(n.XDm, n.YDm) > shared.NotePlaceM {
		h.drop(DropRange)
		return
	}
	if !s.s3.noteAt.IsZero() && now.Sub(s.s3.noteAt) < shared.NoteMinS*time.Second {
		h.drop(DropSoon)
		return
	}
	s.s3.noteAt = now
	row := store.Note{City: s.room.city, ID: s.id, Kind: uint32(n.Kind), XDm: n.XDm, YDm: n.YDm}
	if n.Thing != nil {
		row.ThingKind, row.Thing = uint32(n.Thing.Kind), n.Thing.Index
	}
	if _, _, err := h.store.PutNote(row, now); err != nil {
		h.log.Error("note", "err", err)
		return
	}
	s.s3.notesAt = now
	s.sendNotes(now)
}

func (s *Session) noteDel(n *pb.NoteDel, now time.Time) {
	h := s.h
	if s.room == nil {
		h.drop(DropOrder)
		return
	}
	ok, err := h.store.DelNote(n.Note, s.id)
	if err != nil {
		h.log.Error("note del", "err", err)
		return
	}
	if !ok {
		h.drop(DropRange)
		return
	}
	s.s3.notesAt = now
	s.sendNotes(now)
}

func pbNote(n store.Note) *pb.Note {
	m := &pb.Note{Note: n.Note, Id: n.ID, Name: pbName(n.Name), Kind: pb.NoteKind(n.Kind), XDm: n.XDm, YDm: n.YDm, AgeS: n.AgeS, Thanks: n.Thanks, Thanked: n.Thanked}
	if n.ThingKind != 0 {
		m.Thing = &pb.Thing{Kind: pb.ThingKind(n.ThingKind), Index: n.Thing}
	}
	return m
}

// sendNotes: the signs of the room's city within notes_range_m of the own pose (all own signs of
// the city too); signs of blocked players are left out.
func (s *Session) sendNotes(now time.Time) {
	h := s.h
	if s.room == nil {
		h.drop(DropOrder)
		return
	}
	var x, y int32
	if s.pose != nil {
		x, y = s.pose.XDm, s.pose.YDm
	}
	ns, err := h.store.NotesNear(s.room.city, s.id, x, y, s.pose != nil, shared.NotesRangeM, shared.NotesSendMax+len(s.blocked), now)
	if err != nil {
		h.log.Error("notes", "err", err)
		return
	}
	out := &pb.Notes{}
	others := 0
	for _, n := range ns {
		if s.blocked[string(n.ID)] {
			continue
		}
		if string(n.ID) != string(s.id) {
			if others >= shared.NotesSendMax {
				continue
			}
			others++
		}
		out.List = append(out.List, pbNote(n))
	}
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_Notes{Notes: out}})
}

// noteThank: NoteThank (v5). The thanker must be near the sign (twice note_thank_m of the own last
// pose), not its author, once per sign. The thanker gets Thanks{given}, the author Thanks now when
// online, else after the next Join.
func (s *Session) noteThank(t *pb.NoteThank, now time.Time) {
	h := s.h
	if s.room == nil || s.pose == nil {
		h.drop(DropOrder)
		return
	}
	n, ok, err := h.store.NoteByID(t.Note, now)
	if err != nil {
		h.log.Error("thank", "err", err)
		return
	}
	if !ok || n.City != s.room.city || s.blocked[string(n.ID)] || s.poseDist(n.XDm, n.YDm) > 2*shared.NoteThankM {
		h.drop(DropRange)
		return
	}
	author := h.online[string(n.ID)]
	if author != nil && author.blocks(s) {
		h.drop(DropRange)
		return
	}
	switch err := h.store.Thank(n, s.id, author != nil && author.room != nil, now); {
	case errors.Is(err, store.ErrThanked):
		h.drop(DropRange)
		return
	case err != nil:
		h.log.Error("thank", "err", err)
		return
	}
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_Thanks{Thanks: &pb.Thanks{List: []*pb.Thank{
		{Note: n.Note, Id: n.ID, Name: pbName(n.Name), Kind: pb.NoteKind(n.Kind), Given: true},
	}}}})
	if author != nil && author.room != nil {
		author.send(&pb.ServerMsg{Body: &pb.ServerMsg_Thanks{Thanks: &pb.Thanks{List: []*pb.Thank{
			{Note: n.Note, Id: s.id, Name: s.name, Kind: pb.NoteKind(n.Kind)},
		}}}})
	}
}

// deliverThanks sends the thanks that came while the player was away (after Join).
func (s *Session) deliverThanks() {
	h := s.h
	ts, err := h.store.TakeThanks(s.id)
	if err != nil {
		h.log.Error("thanks", "err", err)
		return
	}
	if len(ts) == 0 {
		return
	}
	out := &pb.Thanks{}
	for _, t := range ts {
		out.List = append(out.List, &pb.Thank{Note: t.Note, Id: t.ID, Name: pbName(t.Name), Kind: pb.NoteKind(t.Kind)})
	}
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_Thanks{Thanks: out}})
}

// tracePart: TracePart (v5). Every sample inside the city box, steps no faster than max_speed_mps,
// 1..trace_gap_s·10 tenths apart; a gap over trace_gap_s or a jump starts a new trace. The trace
// keeps the last trace_s and is stored once it is trace_min_s long (one row per player and city).
func (s *Session) tracePart(p *pb.TracePart, now time.Time) {
	h := s.h
	if s.room == nil {
		h.drop(DropOrder)
		return
	}
	n := 1 + len(p.D)/rules.TraceStride
	if p.Heading > 1023 || n > shared.TracePartMax || p.Layer < -8 || p.Layer > 8 {
		h.drop(DropRange)
		return
	}
	samples, ok := rules.DecodeTrace(p.XDm, p.YDm, p.Heading, p.Layer, p.D)
	if !ok {
		h.drop(DropRange)
		return
	}
	gapMax := int64(shared.TraceGapS * 10)
	for i, q := range samples {
		if !s.inBounds(q.X, q.Y) || q.Layer < -8 || q.Layer > 8 {
			h.drop(DropBounds)
			return
		}
		if i == 0 {
			continue
		}
		prev := samples[i-1]
		dt := q.T - prev.T
		dh := p.D[(i-1)*rules.TraceStride+3]
		if dt < 1 || dt > gapMax || dh < -512 || dh > 511 {
			h.drop(DropRange)
			return
		}
		if stepTooFast(prev, q, dt) {
			h.drop(DropSpeed)
			return
		}
	}
	cur := s.s3.trace
	if len(cur) > 0 && p.GapDs >= 1 && int64(p.GapDs) <= gapMax && !stepTooFast(cur[len(cur)-1], samples[0], int64(p.GapDs)) {
		base := cur[len(cur)-1].T + int64(p.GapDs)
		for _, q := range samples {
			q.T += base
			cur = append(cur, q)
		}
	} else {
		cur = append(cur[:0:0], samples...)
	}
	// keep the last trace_s
	keep := int64(shared.TraceS * 10)
	end := cur[len(cur)-1].T
	i := 0
	for i < len(cur)-1 && end-cur[i].T > keep {
		i++
	}
	if i > 0 {
		cur = append(cur[:0:0], cur[i:]...)
		t0 := cur[0].T
		for k := range cur {
			cur[k].T -= t0
		}
	}
	s.s3.trace = cur
	if cur[len(cur)-1].T < int64(shared.TraceMinS*10) {
		return
	}
	x, y, hd, layer, d := rules.EncodeTrace(cur)
	b, err := proto.Marshal(&pb.Trace{Look: s.look, XDm: x, YDm: y, Heading: hd, Layer: layer, D: d})
	if err != nil {
		return
	}
	if err := h.store.PutTrace(s.room.city, s.id, b, now); err != nil {
		h.log.Error("trace", "err", err)
	}
}

func stepTooFast(a, b rules.TraceSample, dt int64) bool {
	d := math.Hypot(float64(b.X)-float64(a.X), float64(b.Y)-float64(a.Y)) / 10
	return d > shared.MaxSpeedMps*float64(dt)/10+5
}

func (s *Session) traceClear() {
	s.s3.trace = nil
	if err := s.h.store.ClearTraces(s.id); err != nil {
		s.h.log.Error("trace clear", "err", err)
	}
}

// sendTraces: traces_max traces of other people in the city that came within traces_range_m of the
// own pose (nearest first), not of someone online in the same city (they drive live) and not of a
// blocked player.
func (s *Session) sendTraces(now time.Time) {
	h := s.h
	if s.room == nil {
		h.drop(DropOrder)
		return
	}
	rows, err := h.store.Traces(s.room.city, 200, now)
	if err != nil {
		h.log.Error("traces", "err", err)
		return
	}
	type cand struct {
		t *pb.Trace
		d float64
	}
	var cs []cand
	for _, r := range rows {
		if string(r.ID) == string(s.id) || s.blocked[string(r.ID)] {
			continue
		}
		if o := h.online[string(r.ID)]; o != nil && o.room != nil && o.room.city == s.room.city {
			continue
		}
		var t pb.Trace
		if proto.Unmarshal(r.Poses, &t) != nil {
			continue
		}
		ss, ok := rules.DecodeTrace(t.XDm, t.YDm, t.Heading, t.Layer, t.D)
		if !ok {
			continue
		}
		best := math.Inf(1)
		if s.pose == nil {
			best = 0
		}
		for _, q := range ss {
			if s.pose != nil {
				best = math.Min(best, s.poseDist(q.X, q.Y))
			}
		}
		if best > shared.TracesRangeM {
			continue
		}
		t.Id, t.Name, t.AgeS = r.ID, pbName(r.Name), r.AgeS
		cs = append(cs, cand{&t, best})
	}
	sort.SliceStable(cs, func(i, j int) bool { return cs[i].d < cs[j].d })
	out := &pb.Traces{}
	for i, c := range cs {
		if i >= shared.TracesMax {
			break
		}
		out.List = append(out.List, c.t)
	}
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_Traces{Traces: out}})
}
