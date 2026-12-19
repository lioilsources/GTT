package hub

// Races (specs/coop.md v8 "Závody", Prompts/10 chapter 10, protocol 6): one race per room
// (instance of a city), memory only. The server runs the P0 module race (specs/race.md,
// internal/race) without the track: phases, entries, the field filled by computer drivers, grid
// order, checkpoint bounds, derby damage and hits, and the order of the people. It never simulates
// driving (C7): the computer drivers are a function of time every client computes itself. Only the
// track records go to SQLite.

import (
	"encoding/binary"
	"encoding/hex"
	"io"
	"math"
	"time"

	"coop/internal/pb"
	"coop/internal/race"
	"coop/internal/shared"
	"coop/internal/store"
)

// roomRace is the race of one room.
type roomRace struct {
	id        uint32
	r         *race.Race
	track, fp uint32
	from      uint32               // slot of who announced it
	people    map[string][]byte    // P0 id (hex) → 16-byte id
	names     map[string]*pb.Name  // P0 id → name when it entered
	gone      map[string]time.Time // racer out of the room since (back within race.away_s)
	left      map[string]bool      // phase done: racer closed the results (RaceLeave) or left
	phase     string               // phase at the last tick (transitions)
	dirty     bool                 // progress changed since the last RaceState
	stateAt   time.Time
	lastRows  []*pb.RaceRow
}

func pid(id []byte) string { return hex.EncodeToString(id) }

func nowMs(t time.Time) int64 { return t.UnixMilli() }

// raceConfig is the P0 config of specs/race.md "Config" from the tuning, without a track.
func raceConfig(ncp, lenDm uint32) race.Config {
	maxSpeed, gridRow := shared.MaxSpeedMps, shared.RaceGridRowM
	return race.Config{
		Field: shared.RaceField, OfferS: shared.RaceOfferS, GatherS: shared.RaceGatherS, LightsS: shared.RaceLightsS,
		FinishWindowS: shared.RaceFinishWindowS, FinishWindowPm: shared.RaceFinishWindowPm, TimeCapS: shared.RaceTimeCapS, ClockTolMs: shared.RaceClockTolMs,
		MaxDms: int64(math.Round(maxSpeed * 10)), GraceS: shared.RaceDerbyGraceS,
		GridRowDm: int64(math.Round(gridRow * 10)),
		Derby: race.DerbyConfig{Hp: shared.RaceDerbyHp, DvMin: shared.RaceDerbyDvMin, DmgPerDms: shared.RaceDerbyDmgPerDms,
			SidePm: shared.RaceDerbySidePm, WallPm: shared.RaceDerbyWallPm, DmgRateS: shared.RaceDerbyDmgRateS,
			AiHitsMax: shared.RaceDerbyAiHitsMax, AiHitMsPerDms: shared.RaceDerbyAiHitMsPerDms, AiHitMaxMs: shared.RaceDerbyAiHitMaxMs},
		Ncp: int64(ncp), LenDm: int64(lenDm),
	}
}

var phases = map[string]pb.RacePhase{"none": pb.RacePhase_RACE_NONE, "open": pb.RacePhase_RACE_OPEN, "gather": pb.RacePhase_RACE_GATHER,
	"lights": pb.RacePhase_RACE_LIGHTS, "run": pb.RacePhase_RACE_RUN, "done": pb.RacePhase_RACE_DONE}

var outs = map[string]pb.RaceOut{"": pb.RaceOut_RACE_OUT_NONE, "gaveup": pb.RaceOut_RACE_OUT_GAVEUP, "away": pb.RaceOut_RACE_OUT_AWAY,
	"dnf": pb.RaceOut_RACE_OUT_DNF, "wrecked": pb.RaceOut_RACE_OUT_WRECKED}

// humans are the P0 entries of people in entry order (the racer index).
func (rr *roomRace) humans() []*race.Entry {
	var out []*race.Entry
	for i := range rr.r.S.Entries {
		if e := &rr.r.S.Entries[i]; e.Ai < 0 {
			out = append(out, e)
		}
	}
	return out
}

func (rr *roomRace) index(p string) int {
	for i, e := range rr.humans() {
		if e.ID == p {
			return i
		}
	}
	return -1
}

func (rr *roomRace) isRacer(id []byte) bool { return rr.index(pid(id)) >= 0 }

// on: phases where a race holds the room (open … done).
func (rr *roomRace) on() bool { return rr.r.S.Phase != "none" }

// racer is the session of a person of the room race (racer of the race, protocol 6, in the room).
func (h *Hub) racers(r *room) []*Session {
	rr := r.race
	var out []*Session
	for _, e := range rr.humans() {
		if o := h.online[string(rr.people[e.ID])]; o != nil && o.room == r && o.protocol >= 6 {
			out = append(out, o)
		}
	}
	return out
}

func (h *Hub) toRacers(r *room, m *pb.ServerMsg) {
	for _, o := range h.racers(r) {
		o.send(m)
	}
}

func (r *room) openMsg() *pb.ServerMsg {
	rr := r.race
	s := &rr.r.S
	return &pb.ServerMsg{Body: &pb.ServerMsg_RaceOpen{RaceOpen: &pb.RaceOpen{
		Race: rr.id, Track: rr.track, StartMs: uint64(s.T0), From: rr.from, Laps: uint32(s.Laps), Collisions: s.Collisions,
		Fp: rr.fp, Phase: phases[s.Phase], People: uint32(len(rr.humans())),
	}}}
}

func (h *Hub) fieldMsg(r *room) *pb.ServerMsg {
	rr := r.race
	s := &rr.r.S
	f := &pb.RaceField{Race: rr.id, Level: uint32(s.Level), Seed: uint32(s.Seed), StartMs: uint64(s.T0), Laps: uint32(s.Laps)}
	for _, e := range rr.humans() {
		rc := &pb.RaceRacer{Id: rr.people[e.ID], Tier: uint32(e.Tier), Grid: int32(e.Grid), Name: rr.names[e.ID]}
		if o := h.online[string(rr.people[e.ID])]; o != nil && o.room == r {
			rc.Slot, rc.Name = o.slot, o.name
		}
		f.Racers = append(f.Racers, rc)
	}
	for _, e := range s.Entries {
		if e.Ai >= 0 {
			f.Ai++
		}
	}
	return &pb.ServerMsg{Body: &pb.ServerMsg_RaceField{RaceField: f}}
}

func (rr *roomRace) rows() []*pb.RaceRow {
	var out []*pb.RaceRow
	for i, e := range rr.humans() {
		out = append(out, &pb.RaceRow{I: uint32(i), Lap: uint32(e.Lap), Cp: uint32(e.Cp), CpMs: uint32(max(0, e.CpMs)), Ms: int32(e.Ms),
			Best: int32(e.Best), Out: outs[e.Out], Hp: uint32(e.Hp), Td: uint32(e.Td), WCps: uint32(max(0, e.WCps)), WMs: int32(e.WMs)})
	}
	return out
}

func (h *Hub) sendState(r *room, now time.Time) {
	rr := r.race
	rr.dirty, rr.stateAt = false, now
	h.toRacers(r, &pb.ServerMsg{Body: &pb.ServerMsg_RaceState{RaceState: &pb.RaceState{Race: rr.id, Rows: rr.rows()}}})
}

func (s *Session) raceOK() bool {
	if s.room == nil || s.protocol < 6 {
		s.h.drop(DropOrder)
		return false
	}
	return true
}

// ownRace is the room race when id names it and the sender is a racer.
func (s *Session) ownRace(id uint32) *roomRace {
	if !s.raceOK() {
		return nil
	}
	rr := s.room.race
	if rr == nil || rr.id != id || !rr.isRacer(s.id) {
		s.h.drop(DropMatch)
		return nil
	}
	return rr
}

func (s *Session) raceRefuse(id uint32, why pb.RaceRefuseReason) {
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_RaceRefuse{RaceRefuse: &pb.RaceRefuse{Race: id, Reason: why}}})
}

// raceNew: RaceNew → a new race of the room (RaceOpen to everyone), or RACE_REFUSE_BUSY + RaceOpen.
func (s *Session) raceNew(m *pb.RaceNew, now time.Time) {
	h := s.h
	if !s.raceOK() {
		return
	}
	c := shared.Cities[s.room.city]
	if int(m.Track) >= len(c.Races) || m.Laps < 1 || m.Laps > shared.RaceLapsMax || m.Tier > 4 || m.Ncp < 1 {
		h.drop(DropRange)
		return
	}
	band, ok := shared.RaceLenM[c.RaceKinds[m.Track]]
	if !ok || float64(m.LenDm) < band[0]*10 || float64(m.LenDm) > band[1]*10 || int64(m.Ncp) > int64(m.LenDm)/10 {
		h.drop(DropRange)
		return
	}
	r := s.room
	if rr := r.race; rr != nil {
		h.raceTickRoom(r, now)
	}
	if rr := r.race; rr != nil {
		// a finished race (results sent) gives way to a rematch or a new race
		if rr.r.S.Phase != "done" {
			s.raceRefuse(rr.id, pb.RaceRefuseReason_RACE_REFUSE_BUSY)
			s.send(r.openMsg())
			return
		}
		h.raceFree(r)
	}
	var sb [4]byte
	if _, err := io.ReadFull(h.rand, sb[:]); err != nil {
		h.log.Error("race seed", "err", err)
		return
	}
	rc, err := race.New(raceConfig(m.Ncp, m.LenDm))
	if err != nil {
		h.drop(DropRange)
		return
	}
	alone := true
	for _, o := range r.members {
		if o != s && o.protocol >= 6 && !s.blocks(o) {
			alone = false
		}
	}
	p := pid(s.id)
	_ = rc.Apply(map[string]any{"op": "announce", "id": p, "track": int64(m.Track), "laps": int64(m.Laps), "collisions": m.Collisions,
		"fp": int64(m.Fp), "tier": int64(m.Tier), "seed": int64(binary.LittleEndian.Uint32(sb[:])), "now": nowMs(now), "alone": alone})
	h.raceSeq++
	if h.raceSeq == 0 {
		h.raceSeq = 1
	}
	r.race = &roomRace{id: h.raceSeq, r: rc, track: m.Track, fp: m.Fp, from: s.slot,
		people: map[string][]byte{p: s.id}, names: map[string]*pb.Name{p: s.name}, gone: map[string]time.Time{}, left: map[string]bool{},
		phase: rc.S.Phase}
	open := r.openMsg()
	for _, o := range r.members {
		if o.protocol >= 6 {
			o.send(open)
		}
	}
	s.send(h.fieldMsg(r))
}

// raceJoin: RaceJoin → the field to every racer, or RaceRefuse.
func (s *Session) raceJoin(m *pb.RaceJoin, now time.Time) {
	h := s.h
	if !s.raceOK() {
		return
	}
	r := s.room
	if r.race != nil {
		h.raceTickRoom(r, now)
	}
	rr := r.race
	if rr == nil || rr.id != m.Race {
		s.raceRefuse(m.Race, pb.RaceRefuseReason_RACE_REFUSE_CLOSED)
		return
	}
	if !rr.isRacer(s.id) {
		// a block must not show: meeting a blocked player looks like a full race (plan 07)
		for _, e := range rr.humans() {
			if s.blocked[string(rr.people[e.ID])] || h.blockedBy(rr.people[e.ID], s.id) {
				s.raceRefuse(m.Race, pb.RaceRefuseReason_RACE_REFUSE_FULL)
				return
			}
		}
	}
	if m.Tier > 4 {
		h.drop(DropRange)
		return
	}
	p := pid(s.id)
	_ = rr.r.Apply(map[string]any{"op": "join", "id": p, "fp": int64(m.Fp), "tier": int64(m.Tier), "now": nowMs(now)})
	switch rr.r.S.Last {
	case "closed":
		s.raceRefuse(m.Race, pb.RaceRefuseReason_RACE_REFUSE_CLOSED)
		return
	case "full":
		s.raceRefuse(m.Race, pb.RaceRefuseReason_RACE_REFUSE_FULL)
		return
	case "pack":
		s.raceRefuse(m.Race, pb.RaceRefuseReason_RACE_REFUSE_PACK)
		return
	}
	rr.people[p], rr.names[p] = s.id, s.name
	h.toRacers(r, h.fieldMsg(r))
	h.openToOthers(r)
}

// openToOthers sends RaceOpen to everyone of protocol 6 in the room who is not in the field (the
// offer card shows the phase and the people entered).
func (h *Hub) openToOthers(r *room) {
	open := r.openMsg()
	for _, o := range r.members {
		if o.protocol >= 6 && !r.race.isRacer(o.id) {
			o.send(open)
		}
	}
}

// blockedBy: the online player id blocks other.
func (h *Hub) blockedBy(id, other []byte) bool {
	o := h.online[string(id)]
	return o != nil && o.blocked[string(other)]
}

func (s *Session) raceReady(m *pb.RaceReady, now time.Time) {
	h := s.h
	rr := s.ownRace(m.Race)
	if rr == nil {
		return
	}
	i := rr.index(pid(s.id))
	before := rr.humans()[i].Grid
	_ = rr.r.Apply(map[string]any{"op": "ready", "id": pid(s.id), "now": nowMs(now)})
	h.raceAfter(s.room, now)
	if s.room.race == rr && rr.r.S.Last == "ok" && rr.index(pid(s.id)) >= 0 && rr.humans()[rr.index(pid(s.id))].Grid != before {
		h.toRacers(s.room, h.fieldMsg(s.room))
	}
}

func (s *Session) raceCp(m *pb.RaceCp, now time.Time) {
	h := s.h
	rr := s.ownRace(m.Race)
	if rr == nil {
		return
	}
	_ = rr.r.Apply(map[string]any{"op": "cp", "id": pid(s.id), "lap": int64(m.Lap), "cp": int64(m.Cp), "ms": int64(m.Ms), "now": nowMs(now)})
	if rr.r.S.Last == "ok" || rr.r.S.Last == "bounds" {
		rr.dirty = true
	}
	if rr.r.S.Last != "ok" {
		h.drop(DropMatch)
	}
	h.raceAfter(s.room, now)
}

func (s *Session) raceLeave(m *pb.RaceLeave, now time.Time) {
	h := s.h
	rr := s.ownRace(m.Race)
	if rr == nil {
		return
	}
	h.raceGone(s.room, pid(s.id), "gaveup", now)
}

func (s *Session) raceDmg(m *pb.RaceDmg, now time.Time) {
	h := s.h
	rr := s.ownRace(m.Race)
	if rr == nil {
		return
	}
	_ = rr.r.Apply(map[string]any{"op": "hp", "id": pid(s.id), "hp": int64(m.Hp), "now": nowMs(now)})
	if rr.r.S.Last != "ok" {
		h.drop(DropMatch)
		return
	}
	rr.dirty = true
	h.raceAfter(s.room, now)
}

func (s *Session) raceHit(m *pb.RaceHit, now time.Time) {
	h := s.h
	rr := s.ownRace(m.Race)
	if rr == nil {
		return
	}
	// by from the client: 1 = it drove into the driver (attacker, a takedown counts), 0 = it was hit.
	by, idx := "", uint32(0)
	if m.By != 0 {
		by = pid(s.id)
		idx = uint32(rr.index(by) + 1)
	}
	_ = rr.r.Apply(map[string]any{"op": "hit", "k": int64(m.K), "ms": int64(m.Ms), "dv": int64(m.Dv), "by": by, "now": nowMs(now)})
	if rr.r.S.Last != "ok" {
		// Late or over the cap (bounds): ignored, every mirror follows the server's list.
		return
	}
	h.toRacers(s.room, &pb.ServerMsg{Body: &pb.ServerMsg_RaceHit{RaceHit: &pb.RaceHit{Race: rr.id, K: m.K, Ms: m.Ms, Dv: m.Dv, By: idx}}})
	h.raceAfter(s.room, now)
}

// raceGone: a racer gave up (gaveup) or stayed away longer than race.away_s (away). In phase done
// it only marks that the racer closed the results.
func (h *Hub) raceGone(r *room, p string, why string, now time.Time) {
	rr := r.race
	if rr == nil {
		return
	}
	delete(rr.gone, p)
	if rr.r.S.Phase == "done" {
		rr.left[p] = true
		h.raceAfter(r, now)
		return
	}
	before := rr.r.S.Phase
	_ = rr.r.Apply(map[string]any{"op": "leave", "id": p, "why": why, "now": nowMs(now)})
	if before == "open" || before == "gather" {
		delete(rr.people, p)
		delete(rr.names, p)
		if r.race != nil && rr.on() {
			h.toRacers(r, h.fieldMsg(r))
			h.openToOthers(r)
		}
	} else {
		rr.dirty = true
	}
	h.raceAfter(r, now)
}

// raceEnter: the session came into room r (Join): the race of the room, and for a racer back in
// time its field and progress.
func (s *Session) raceEnter(now time.Time) {
	h := s.h
	r := s.room
	if r == nil || r.race == nil || s.protocol < 6 {
		return
	}
	h.raceTickRoom(r, now)
	rr := r.race
	if rr == nil {
		return
	}
	s.send(r.openMsg())
	p := pid(s.id)
	if !rr.isRacer(s.id) {
		return
	}
	delete(rr.gone, p)
	delete(rr.left, p)
	h.toRacers(r, h.fieldMsg(r)) // the slot changed
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_RaceState{RaceState: &pb.RaceState{Race: rr.id, Rows: rr.rows()}}})
	for _, ht := range rr.r.S.Hits {
		s.send(&pb.ServerMsg{Body: &pb.ServerMsg_RaceHit{RaceHit: &pb.RaceHit{Race: rr.id, K: uint32(ht.K), Ms: uint32(ht.Ms), Dv: uint32(ht.Dv),
			By: uint32(rr.index(ht.By) + 1)}}})
	}
}

// raceExit: the session leaves room r (another city, a new Join, the socket closed).
func (s *Session) raceExit(r *room, now time.Time) {
	rr := r.race
	if rr == nil || !rr.isRacer(s.id) {
		return
	}
	p := pid(s.id)
	if rr.r.S.Phase == "done" {
		rr.left[p] = true
		return
	}
	rr.gone[p] = now
}

// raceRoom: the room of the city where this player races (a reconnect goes back there).
func (s *Session) raceRoom(city uint32) *room {
	for _, r := range s.h.rooms[city] {
		if r.race != nil && r.race.on() && r.race.isRacer(s.id) {
			return r
		}
	}
	return nil
}

// raceTickRoom advances the room race to now: away racers, phase transitions and their messages.
func (h *Hub) raceTickRoom(r *room, now time.Time) {
	rr := r.race
	if rr == nil {
		return
	}
	for p, t := range rr.gone {
		if now.Sub(t) >= shared.RaceAwayS*time.Second {
			h.raceGone(r, p, "away", now)
			if r.race != rr {
				return
			}
		}
	}
	rr.r.Tick(nowMs(now))
	h.raceAfter(r, now)
}

// raceAfter sends what a phase change needs and frees the room when the race is over.
func (h *Hub) raceAfter(r *room, now time.Time) {
	rr := r.race
	if rr == nil {
		return
	}
	s := &rr.r.S
	if s.Phase != rr.phase {
		from := rr.phase
		rr.phase = s.Phase
		switch s.Phase {
		case "gather", "lights":
			h.toRacers(r, h.fieldMsg(r))
		case "done":
			h.raceEnd(r, now)
		}
		if s.Phase != "none" && from != "none" {
			h.openToOthers(r) // the phase for the offer card and raceBusy
		}
	}
	if s.Phase == "none" {
		h.raceFree(r)
		return
	}
	if s.Phase == "done" {
		for _, e := range rr.humans() {
			if o := h.online[string(rr.people[e.ID])]; o != nil && o.room == r && !rr.left[e.ID] {
				return
			}
		}
		_ = rr.r.Apply(map[string]any{"op": "close"})
		h.raceFree(r)
	}
}

// raceFree ends the room race: RaceOpen with phase RACE_NONE to everyone of protocol 6 in the room
// (offer cards and pills go away), the room can have a new race.
func (h *Hub) raceFree(r *room) {
	rr := r.race
	r.race = nil
	gone := &pb.ServerMsg{Body: &pb.ServerMsg_RaceOpen{RaceOpen: &pb.RaceOpen{Race: rr.id, Phase: pb.RacePhase_RACE_NONE}}}
	for _, o := range r.members {
		if o.protocol >= 6 {
			o.send(gone)
		}
	}
}

// raceEnd: phase done. The last progress, the track records and RaceEnd with the order of people.
func (h *Hub) raceEnd(r *room, now time.Time) {
	rr := r.race
	h.sendState(r, now)
	end := &pb.RaceEnd{Race: rr.id, EndMs: uint64(nowMs(now))}
	idx := map[string]int{}
	for i, e := range rr.humans() {
		idx[e.ID] = i
	}
	for _, w := range rr.r.Standings(nowMs(now), nil) {
		if w.Ai >= 0 {
			continue
		}
		end.Order = append(end.Order, uint32(idx[w.ID]))
		if w.Ms >= 0 && w.Out == "" {
			if _, err := h.store.AddRaceTime(r.city, rr.track, rr.fp, rr.people[w.ID], uint32(w.Ms), uint32(max(0, w.Best)), now); err != nil {
				h.log.Error("race time", "err", err)
			}
		}
	}
	recs, err := h.store.RaceRecords(r.city, int64(rr.track), now)
	if err != nil {
		h.log.Error("race records", "err", err)
	}
	if len(recs) == 1 {
		end.Record = pbRaceRecord(recs[0])
	}
	h.toRacers(r, &pb.ServerMsg{Body: &pb.ServerMsg_RaceEnd{RaceEnd: end}})
}

func pbRaceBest(b *store.RaceBest) *pb.RaceBest {
	if b == nil {
		return nil
	}
	return &pb.RaceBest{Id: b.ID, Name: &pb.Name{Adj: b.Name.Adj, Noun: b.Name.Noun, Num: b.Name.Num}, Ms: b.Ms, LapMs: b.LapMs}
}

func pbRaceRecord(r store.RaceRecord) *pb.RaceRecord {
	return &pb.RaceRecord{Track: r.Track, Day: pbRaceBest(r.Day), All: pbRaceBest(r.All)}
}

// raceTick: every room race, each hub tick; RaceState at most race.state_hz times a second.
func (h *Hub) raceTick(now time.Time) {
	every := time.Second / time.Duration(max(1, shared.RaceStateHz))
	for _, list := range h.rooms {
		for _, r := range list {
			if r.race == nil {
				continue
			}
			h.raceTickRoom(r, now)
			if rr := r.race; rr != nil && rr.dirty && now.Sub(rr.stateAt) >= every {
				h.sendState(r, now)
			}
		}
	}
}

// racing: both race in the room race from the gather on (poses at the full rate, any distance).
func racing(s, o *Session) bool {
	r := s.room
	if r == nil || r.race == nil || o.room != r {
		return false
	}
	switch r.race.r.S.Phase {
	case "gather", "lights", "run", "done":
		return r.race.isRacer(s.id) && r.race.isRacer(o.id)
	}
	return false
}

// Races counts rooms with a race (for /metrics and tests).
func (h *Hub) Races() int {
	h.mu.Lock()
	defer h.mu.Unlock()
	n := 0
	for _, l := range h.rooms {
		for _, r := range l {
			if r.race != nil {
				n++
			}
		}
	}
	return n
}
