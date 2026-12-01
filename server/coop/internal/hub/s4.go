package hub

// S4 (specs/coop.md v6 "Společné minihry"): matches of two players. Same task: the server draws
// the seed, waits for both at the spot, gives a common start in server time and relays progress
// and results. One table: it relays the moves, compares the fingerprints of both after every move,
// keeps the move clock and waits for a lost player before a forfeit. No rules here (C7): the
// clients play and judge; the server only orders, compares and times. Matches live in memory.

import (
	"encoding/binary"
	"io"
	"slices"
	"sort"
	"time"

	"coop/internal/pb"
	"coop/internal/shared"
)

// s4hub is the match part of the hub, below h.mu.
type s4hub struct {
	next    uint32
	matches map[uint32]*match
	of      map[string]*match // player id → the one match the player is in
}

// match is two players and their game. Seats are 1 (host, who invited) and 2 (guest).
type match struct {
	id      uint32
	mode    pb.MatchMode
	city    uint32
	spot    uint32
	game    uint32
	seed    uint32
	level   uint32
	ids     [2]string
	names   [2]*pb.Name
	ready   [2]bool
	readyFp [2]uint32
	created time.Time
	start   time.Time // zero: not started
	done    [2]*pb.MatchDone
	away    [2]time.Time // zero: present
	// one table
	moves    [][]int32
	turn     uint32 // seat to move, 0 = over
	pending  *pending
	deadline time.Time
}

// pending is a move waiting for the other seat's MoveAck.
type pending struct {
	by       uint32
	fp, next uint32
}

func (m *match) started() bool { return !m.start.IsZero() }

func (m *match) seatOf(id string) uint32 {
	switch id {
	case m.ids[0]:
		return 1
	case m.ids[1]:
		return 2
	}
	return 0
}

func other(seat uint32) uint32 { return 3 - seat }

// session is the joined session of a seat, or nil.
func (h *Hub) seat(m *match, seat uint32) *Session {
	if o := h.online[m.ids[seat-1]]; o != nil && o.room != nil {
		return o
	}
	return nil
}

func (h *Hub) toSeat(m *match, seat uint32, msg *pb.ServerMsg) {
	if o := h.seat(m, seat); o != nil {
		o.send(msg)
	}
}

func (h *Hub) peerMsg(m *match, seat uint32, p *pb.MatchPeer) {
	p.Match = m.id
	h.toSeat(m, seat, &pb.ServerMsg{Body: &pb.ServerMsg_MatchPeer{MatchPeer: p}})
}

// own finds the match a message names; nil (dropped) when the sender is not in it.
func (s *Session) own(id uint32) (*match, uint32) {
	m := s.h.s4.of[string(s.id)]
	if m == nil || m.id != id {
		s.h.drop(DropMatch)
		return nil, 0
	}
	return m, m.seatOf(string(s.id))
}

func isTable(game uint32) bool {
	return int(game) < len(shared.Minigames) && slices.Contains(shared.TableGames, shared.Minigames[game])
}

// matchNew: MatchNew after ACCEPT. Both in one room, not blocked, both protocol 4; the spot has a
// minigame; a table only for coop.table_games. Earlier matches of either player end (REPLACED).
func (s *Session) matchNew(n *pb.MatchNew, now time.Time) {
	h := s.h
	if s.room == nil {
		h.drop(DropOrder)
		return
	}
	o := s.room.members[n.To]
	if o == nil || o == s || s.blocks(o) || o.protocol < 4 || s.protocol < 4 {
		h.drop(DropMatch)
		return
	}
	c := shared.Cities[s.room.city]
	if int(n.Spot) >= len(c.Spots) || c.Spots[n.Spot].Minigame < 0 || n.Level < 1 || n.Level > 5 {
		h.drop(DropRange)
		return
	}
	game := uint32(c.Spots[n.Spot].Minigame)
	if _, ok := pb.MatchMode_name[int32(n.Mode)]; !ok || (n.Mode == pb.MatchMode_MATCH_TABLE && !isTable(game)) {
		h.drop(DropRange)
		return
	}
	var sb [4]byte
	if _, err := io.ReadFull(h.rand, sb[:]); err != nil {
		h.log.Error("match seed", "err", err)
		return
	}
	for _, p := range []*Session{s, o} {
		if old := h.s4.of[string(p.id)]; old != nil {
			h.endMatch(old, pb.EndReason_END_REPLACED, 0)
		}
	}
	h.s4.next++
	m := &match{
		id: h.s4.next, mode: n.Mode, city: s.room.city, spot: n.Spot, game: game, seed: binary.BigEndian.Uint32(sb[:]),
		level: n.Level, ids: [2]string{string(s.id), string(o.id)}, names: [2]*pb.Name{s.name, o.name}, created: now,
	}
	h.s4.matches[m.id] = m
	h.s4.of[m.ids[0]], h.s4.of[m.ids[1]] = m, m
	s.send(h.matchMsg(m, 1))
	o.send(h.matchMsg(m, 2))
}

// matchMsg is the whole match as one seat sees it (also after a reconnect). Moves are flattened
// as length, numbers; a move of the other seat still waiting for this seat's MoveAck is left out
// (it follows as MoveIn).
func (h *Hub) matchMsg(m *match, seat uint32) *pb.ServerMsg {
	o := other(seat)
	mm := &pb.Match{
		Match: m.id, Mode: m.mode, Spot: m.spot, Game: m.game, Seed: m.seed, Level: m.level, Seat: seat,
		Peer: []byte(m.ids[o-1]), PeerName: m.names[o-1], PeerReady: m.ready[o-1],
	}
	if m.started() {
		mm.StartMs = ms(m.start)
	}
	n := len(m.moves)
	if m.pending != nil && m.pending.by == o {
		n--
	}
	for _, a := range m.moves[:n] {
		mm.Moves = append(mm.Moves, int32(len(a)))
		mm.Moves = append(mm.Moves, a...)
	}
	return &pb.ServerMsg{Body: &pb.ServerMsg_Match{Match: mm}}
}

// matchReady: the sender is at the spot. Both ready → start = now + match_lead_ms for both.
// A table compares the fingerprints of the initial states first (same config and seed).
func (s *Session) matchReady(r *pb.MatchReady, now time.Time) {
	h := s.h
	m, seat := s.own(r.Match)
	if m == nil {
		return
	}
	if m.started() {
		s.send(&pb.ServerMsg{Body: &pb.ServerMsg_MatchGo{MatchGo: &pb.MatchGo{Match: m.id, StartMs: ms(m.start)}}})
		return
	}
	first := !m.ready[seat-1]
	m.ready[seat-1], m.readyFp[seat-1] = true, r.Fp
	if first {
		h.peerMsg(m, other(seat), &pb.MatchPeer{State: pb.PeerState_PEER_READY})
	}
	if !m.ready[0] || !m.ready[1] {
		return
	}
	if m.mode == pb.MatchMode_MATCH_TABLE && m.readyFp[0] != m.readyFp[1] {
		h.endMatch(m, pb.EndReason_END_MISMATCH, 0)
		return
	}
	m.start = now.Add(shared.MatchLeadMs * time.Millisecond)
	if m.mode == pb.MatchMode_MATCH_TABLE {
		m.turn = 1 // every table game starts with the rules side player (host)
		m.deadline = m.start.Add(shared.TableMoveS * time.Second)
	}
	for seat := uint32(1); seat <= 2; seat++ {
		h.toSeat(m, seat, &pb.ServerMsg{Body: &pb.ServerMsg_MatchGo{MatchGo: &pb.MatchGo{Match: m.id, StartMs: ms(m.start)}}})
	}
}

// matchProgress: relayed to the other one (same task, started).
func (s *Session) matchProgress(p *pb.MatchProgress) {
	m, seat := s.own(p.Match)
	if m == nil {
		return
	}
	if !m.started() || m.mode == pb.MatchMode_MATCH_TABLE || m.done[seat-1] != nil {
		s.h.drop(DropMatch)
		return
	}
	s.h.peerMsg(m, other(seat), &pb.MatchPeer{State: pb.PeerState_PEER_PROGRESS, Step: p.Step, Score: p.Score})
}

// matchDone: the own result of a same-task match; both in → END_DONE.
func (s *Session) matchDone(d *pb.MatchDone, now time.Time) {
	m, seat := s.own(d.Match)
	if m == nil {
		return
	}
	if !m.started() || m.mode == pb.MatchMode_MATCH_TABLE || m.done[seat-1] != nil || d.Stars > 3 {
		s.h.drop(DropMatch)
		return
	}
	s.h.finishSeat(m, seat, d)
}

func (h *Hub) finishSeat(m *match, seat uint32, d *pb.MatchDone) {
	m.done[seat-1] = d
	h.peerMsg(m, other(seat), &pb.MatchPeer{State: pb.PeerState_PEER_DONE, Stars: d.Stars, Score: d.Score, Ms: d.Ms, Aborted: d.Aborted})
	if m.done[0] != nil && m.done[1] != nil {
		h.endMatch(m, pb.EndReason_END_DONE, 0)
	}
}

// matchLeave: before the start it cancels; at a table the leaver loses; a same-task game counts
// as given up (aborted).
func (s *Session) matchLeave(l *pb.MatchLeave, now time.Time) {
	h := s.h
	m, seat := s.own(l.Match)
	if m == nil {
		return
	}
	switch {
	case !m.started():
		h.endMatch(m, pb.EndReason_END_LEFT, 0)
	case m.mode == pb.MatchMode_MATCH_TABLE:
		h.endMatch(m, pb.EndReason_END_LEFT, seat)
	case m.done[seat-1] == nil:
		h.finishSeat(m, seat, &pb.MatchDone{Match: m.id, Aborted: true})
	}
}

// move: a table move from the seat to move (ply in order, no move waiting for its ack).
func (s *Session) move(mv *pb.Move, now time.Time) {
	h := s.h
	m, seat := s.own(mv.Match)
	if m == nil {
		return
	}
	// The same move again while it waits for the ack (the client resends after table_resend_s: a frame
	// or the ack got lost): forward it again, the other seat acknowledges again.
	if p := m.pending; p != nil && p.by == seat && int(mv.Ply) == len(m.moves) && slices.Equal(mv.A, m.moves[len(m.moves)-1]) {
		h.toSeat(m, other(seat), &pb.ServerMsg{Body: &pb.ServerMsg_MoveIn{MoveIn: &pb.MoveIn{Match: m.id, Ply: mv.Ply, A: mv.A}}})
		return
	}
	if m.mode != pb.MatchMode_MATCH_TABLE || !m.started() || m.turn != seat || m.pending != nil ||
		int(mv.Ply) != len(m.moves)+1 || len(mv.A) == 0 || len(mv.A) > shared.TableMoveMax || mv.Next > 2 {
		h.drop(DropMatch)
		return
	}
	m.moves = append(m.moves, slices.Clone(mv.A))
	m.pending = &pending{by: seat, fp: mv.Fp, next: mv.Next}
	m.deadline = now.Add(shared.TableMoveS * time.Second)
	h.toSeat(m, other(seat), &pb.ServerMsg{Body: &pb.ServerMsg_MoveIn{MoveIn: &pb.MoveIn{Match: m.id, Ply: mv.Ply, A: mv.A}}})
}

// moveAck: the other seat applied the move. A different fingerprint or next seat voids the game.
func (s *Session) moveAck(a *pb.MoveAck, now time.Time) {
	h := s.h
	m, seat := s.own(a.Match)
	if m == nil {
		return
	}
	p := m.pending
	if p == nil || p.by == seat || int(a.Ply) != len(m.moves) {
		h.drop(DropMatch)
		return
	}
	if a.Fp != p.fp || a.Next != p.next {
		h.endMatch(m, pb.EndReason_END_MISMATCH, 0)
		return
	}
	m.pending, m.turn = nil, p.next
	// the mover learns that its move holds (it stops resending): PEER_PROGRESS with step = ply
	h.peerMsg(m, p.by, &pb.MatchPeer{State: pb.PeerState_PEER_PROGRESS, Step: a.Ply})
	if m.turn == 0 {
		h.endMatch(m, pb.EndReason_END_DONE, 0)
		return
	}
	m.deadline = now.Add(shared.TableMoveS * time.Second)
}

// endMatch tells both and forgets the match.
func (h *Hub) endMatch(m *match, r pb.EndReason, loser uint32) {
	for seat := uint32(1); seat <= 2; seat++ {
		h.toSeat(m, seat, &pb.ServerMsg{Body: &pb.ServerMsg_MatchEnd{MatchEnd: &pb.MatchEnd{Match: m.id, Reason: r, Loser: loser}}})
	}
	delete(h.s4.matches, m.id)
	for _, id := range m.ids {
		if h.s4.of[id] == m {
			delete(h.s4.of, id)
		}
	}
}

// matchAway: the connection of a player in a match is gone (not replaced by a new one).
func (s *Session) matchAway(now time.Time) {
	h := s.h
	m := h.s4.of[string(s.id)]
	if m == nil {
		return
	}
	seat := m.seatOf(string(s.id))
	if m.away[seat-1].IsZero() {
		m.away[seat-1] = now
		h.peerMsg(m, other(seat), &pb.MatchPeer{State: pb.PeerState_PEER_AWAY})
	}
}

// matchRoom is the instance of the match opponent in this city, so the two stay together.
func (s *Session) matchRoom(city uint32) *room {
	h := s.h
	m := h.s4.of[string(s.id)]
	if m == nil {
		return nil
	}
	if o := h.seat(m, other(m.seatOf(string(s.id)))); o != nil && o.room.city == city {
		return o.room
	}
	return nil
}

// matchBack runs after every Room: the match again (state, moves, the other's result) and, after
// an absence, PEER_BACK to the other and a fresh move clock.
func (s *Session) matchBack(now time.Time) {
	h := s.h
	m := h.s4.of[string(s.id)]
	if m == nil {
		return
	}
	seat := m.seatOf(string(s.id))
	o := other(seat)
	s.send(h.matchMsg(m, seat))
	if p := m.pending; p != nil && p.by == o {
		a := m.moves[len(m.moves)-1]
		s.send(&pb.ServerMsg{Body: &pb.ServerMsg_MoveIn{MoveIn: &pb.MoveIn{Match: m.id, Ply: uint32(len(m.moves)), A: a}}})
	}
	if d := m.done[o-1]; d != nil {
		s.send(&pb.ServerMsg{Body: &pb.ServerMsg_MatchPeer{MatchPeer: &pb.MatchPeer{Match: m.id, State: pb.PeerState_PEER_DONE,
			Stars: d.Stars, Score: d.Score, Ms: d.Ms, Aborted: d.Aborted}}})
	}
	if !m.away[o-1].IsZero() {
		s.send(&pb.ServerMsg{Body: &pb.ServerMsg_MatchPeer{MatchPeer: &pb.MatchPeer{Match: m.id, State: pb.PeerState_PEER_AWAY}}})
	}
	if !m.away[seat-1].IsZero() {
		m.away[seat-1] = time.Time{}
		h.peerMsg(m, o, &pb.MatchPeer{State: pb.PeerState_PEER_BACK})
		if m.started() && m.mode == pb.MatchMode_MATCH_TABLE && m.away[o-1].IsZero() {
			m.deadline = now.Add(shared.TableMoveS * time.Second)
		}
	}
}

// matchTick ends matches past their time: not started within match_ready_s, a same task past
// match_play_s, a table seat away past table_away_s (forfeit), the move clock (the one to move
// loses; a move never acknowledged by a present player voids the game).
func (h *Hub) matchTick(now time.Time) {
	if len(h.s4.matches) == 0 {
		return
	}
	ids := make([]uint32, 0, len(h.s4.matches))
	for id := range h.s4.matches {
		ids = append(ids, id)
	}
	sort.Slice(ids, func(i, j int) bool { return ids[i] < ids[j] })
	for _, id := range ids {
		m := h.s4.matches[id]
		switch {
		case !m.started():
			if now.Sub(m.created) > shared.MatchReadyS*time.Second {
				h.endMatch(m, pb.EndReason_END_EXPIRED, 0)
			}
		case m.mode != pb.MatchMode_MATCH_TABLE:
			if now.Sub(m.start) > shared.MatchPlayS*time.Second {
				h.endMatch(m, pb.EndReason_END_EXPIRED, 0)
			}
		default:
			loser := uint32(0)
			for seat := uint32(1); seat <= 2; seat++ {
				if a := m.away[seat-1]; !a.IsZero() && now.Sub(a) > shared.TableAwayS*time.Second &&
					(loser == 0 || a.Before(m.away[loser-1])) {
					loser = seat
				}
			}
			switch {
			case loser != 0:
				h.endMatch(m, pb.EndReason_END_FORFEIT, loser)
			case !m.away[0].IsZero() || !m.away[1].IsZero():
				// someone is away: only the away clock runs
			case now.After(m.deadline) && m.pending != nil:
				h.endMatch(m, pb.EndReason_END_MISMATCH, 0)
			case now.After(m.deadline):
				h.endMatch(m, pb.EndReason_END_TIMEOUT, m.turn)
			}
		}
	}
}

// Matches counts the running matches (for /metrics).
func (h *Hub) Matches() int {
	h.mu.Lock()
	defer h.mu.Unlock()
	return len(h.s4.matches)
}
