package hub

import (
	"slices"
	"testing"
	"time"

	"coop/internal/pb"
	"coop/internal/shared"
)

// spotOf is the first spot of city 0 whose minigame satisfies ok.
func spotOf(t *testing.T, ok func(game string) bool) uint32 {
	for i, s := range shared.Cities[0].Spots {
		if s.Minigame >= 0 && ok(shared.Minigames[s.Minigame]) {
			return uint32(i)
		}
	}
	t.Fatal("no such spot in city 0")
	return 0
}

func tableSpot(t *testing.T) uint32 {
	return spotOf(t, func(g string) bool { return g == "dama" || slices.Contains(shared.TableGames, g) })
}

func (c *client) send(m any) {
	switch x := m.(type) {
	case *pb.MatchNew:
		c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_MatchNew{MatchNew: x}})
	case *pb.MatchReady:
		c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_MatchReady{MatchReady: x}})
	case *pb.MatchProgress:
		c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_MatchProgress{MatchProgress: x}})
	case *pb.MatchDone:
		c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_MatchDone{MatchDone: x}})
	case *pb.MatchLeave:
		c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_MatchLeave{MatchLeave: x}})
	case *pb.Move:
		c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Move{Move: x}})
	case *pb.MoveAck:
		c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_MoveAck{MoveAck: x}})
	default:
		c.e.t.Fatalf("send %T", m)
	}
}

func matchOf(ms []*pb.ServerMsg) *pb.Match {
	for _, m := range ms {
		if x := m.GetMatch(); x != nil {
			return x
		}
	}
	return nil
}

func peerOf(ms []*pb.ServerMsg) []*pb.MatchPeer {
	var out []*pb.MatchPeer
	for _, m := range ms {
		if x := m.GetMatchPeer(); x != nil {
			out = append(out, x)
		}
	}
	return out
}

func endOf(ms []*pb.ServerMsg) *pb.MatchEnd {
	for _, m := range ms {
		if x := m.GetMatchEnd(); x != nil {
			return x
		}
	}
	return nil
}

func goOf(ms []*pb.ServerMsg) *pb.MatchGo {
	for _, m := range ms {
		if x := m.GetMatchGo(); x != nil {
			return x
		}
	}
	return nil
}

func moveInOf(ms []*pb.ServerMsg) *pb.MoveIn {
	for _, m := range ms {
		if x := m.GetMoveIn(); x != nil {
			return x
		}
	}
	return nil
}

// pair: two players in one room; a (slot 1) opens a match with b (slot 2).
func (e *env) pair(mode pb.MatchMode, spot uint32) (a, b *client, ma, mb *pb.Match) {
	a = e.online("10.0.0.1", 1)
	b = e.online("10.0.0.2", 2)
	a.sink.take()
	a.send(&pb.MatchNew{To: b.s.slot, Mode: mode, Spot: spot, Level: 3})
	ma, mb = matchOf(a.sink.take()), matchOf(b.sink.take())
	if ma == nil || mb == nil {
		e.t.Fatalf("no Match: %v %v", ma, mb)
	}
	return
}

// Same task: one seed and level for both, "waiting for you", a common start in server time,
// progress and results relayed, both results end the match.
func TestSameTaskMatch(t *testing.T) {
	e := newEnv(t)
	spot := spotOf(t, func(g string) bool { return g != "taxi" })
	a, b, ma, mb := e.pair(pb.MatchMode_MATCH_VERSUS, spot)
	if ma.Seed != mb.Seed || ma.Level != 3 || mb.Level != 3 || ma.Seat != 1 || mb.Seat != 2 || ma.Spot != spot || ma.Game != mb.Game {
		t.Fatalf("same task: %v / %v", ma, mb)
	}
	if string(ma.Peer) != string(b.id) || string(mb.Peer) != string(a.id) || ma.StartMs != 0 {
		t.Fatalf("peers: %v / %v", ma, mb)
	}
	a.send(&pb.MatchReady{Match: ma.Match})
	if p := peerOf(b.sink.take()); len(p) != 1 || p[0].State != pb.PeerState_PEER_READY {
		t.Fatalf("b should see a waiting: %v", p)
	}
	if goOf(a.sink.take()) != nil {
		t.Fatal("no start with one ready")
	}
	b.send(&pb.MatchReady{Match: mb.Match})
	ga, gb := goOf(a.sink.take()), goOf(b.sink.take())
	want := uint64(e.clk.Now().Add(shared.MatchLeadMs * time.Millisecond).UnixMilli())
	if ga == nil || gb == nil || ga.StartMs != want || gb.StartMs != want {
		t.Fatalf("start: %v %v want %d", ga, gb, want)
	}
	a.send(&pb.MatchProgress{Match: ma.Match, Step: 12, Score: 40})
	if p := peerOf(b.sink.take()); len(p) != 1 || p[0].State != pb.PeerState_PEER_PROGRESS || p[0].Step != 12 || p[0].Score != 40 {
		t.Fatalf("progress: %v", p)
	}
	a.send(&pb.MatchDone{Match: ma.Match, Stars: 2, Score: 150, Ms: 60000})
	if p := peerOf(b.sink.take()); len(p) != 1 || p[0].State != pb.PeerState_PEER_DONE || p[0].Stars != 2 || p[0].Score != 150 {
		t.Fatalf("done: %v", p)
	}
	a.send(&pb.MatchDone{Match: ma.Match, Stars: 3}) // only once
	if len(b.sink.take()) != 0 {
		t.Fatal("a second result went through")
	}
	b.send(&pb.MatchDone{Match: mb.Match, Stars: 3, Score: 90, Ms: 70000})
	ea, eb := endOf(a.sink.take()), endOf(b.sink.take())
	if ea == nil || eb == nil || ea.Reason != pb.EndReason_END_DONE {
		t.Fatalf("end: %v %v", ea, eb)
	}
	if e.h.Matches() != 0 {
		t.Fatal("match kept after the end")
	}
}

// What does not fit is dropped: a table for a game that is not a table game, a peer on an older
// protocol, a match message from someone outside it.
func TestMatchBounds(t *testing.T) {
	e := newEnv(t)
	a := e.online("10.0.0.1", 1)
	b := e.online("10.0.0.2", 2)
	a.sink.take()
	notTable := spotOf(t, func(g string) bool { return !slices.Contains(shared.TableGames, g) })
	a.send(&pb.MatchNew{To: b.s.slot, Mode: pb.MatchMode_MATCH_TABLE, Spot: notTable, Level: 3})
	a.send(&pb.MatchNew{To: b.s.slot, Spot: notTable, Level: 0})
	a.send(&pb.MatchNew{To: a.s.slot, Spot: notTable, Level: 2})
	if matchOf(a.sink.take()) != nil || matchOf(b.sink.take()) != nil {
		t.Fatal("a bad MatchNew opened a match")
	}
	old := e.connect("10.0.0.3", 3)
	old.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Hello{Hello: &pb.Hello{Protocol: 3, Id: old.id, Key: make([]byte, 32), Name: &pb.Name{Num: 1}}}})
	old.join(0, nil)
	old.sink.take()
	a.sink.take()
	a.send(&pb.MatchNew{To: old.s.slot, Spot: notTable, Level: 2})
	if matchOf(a.sink.take()) != nil {
		t.Fatal("a protocol 3 player got a match")
	}
	a.send(&pb.MatchNew{To: b.s.slot, Spot: notTable, Level: 2})
	ma := matchOf(a.sink.take())
	b.sink.take()
	c := e.online("10.0.0.4", 4)
	a.sink.take()
	b.sink.take()
	c.send(&pb.MatchReady{Match: ma.Match})
	c.send(&pb.Move{Match: ma.Match, Ply: 1, A: []int32{1}})
	if len(a.sink.take())+len(b.sink.take()) != 0 || e.h.Stats.Drops[DropMatch].Load() < 2 {
		t.Fatal("a stranger reached the match")
	}
	// A new match of either one replaces the old one.
	b.send(&pb.MatchNew{To: a.s.slot, Spot: notTable, Level: 1})
	if en := endOf(a.sink.take()); en == nil || en.Reason != pb.EndReason_END_REPLACED {
		t.Fatalf("replaced: %v", en)
	}
}

// startTable: both ready with the same initial fingerprint; host to move.
func startTable(t *testing.T, e *env) (a, b *client, id uint32) {
	a, b, ma, _ := e.pair(pb.MatchMode_MATCH_TABLE, tableSpot(t))
	a.send(&pb.MatchReady{Match: ma.Match, Fp: 77})
	b.send(&pb.MatchReady{Match: ma.Match, Fp: 77})
	if goOf(a.sink.take()) == nil || goOf(b.sink.take()) == nil {
		t.Fatal("table did not start")
	}
	return a, b, ma.Match
}

// One table: moves only from the seat to move and in order, the other acks with its fingerprint;
// equal fingerprints go on, a different one voids the game for both.
func TestTableMovesAndMismatch(t *testing.T) {
	e := newEnv(t)
	a, b, id := startTable(t, e)
	b.send(&pb.Move{Match: id, Ply: 1, A: []int32{9}, Fp: 1, Next: 1}) // not b's turn
	a.send(&pb.Move{Match: id, Ply: 2, A: []int32{9}, Fp: 1, Next: 2}) // wrong ply
	if len(a.sink.take())+len(b.sink.take()) != 0 {
		t.Fatal("an out-of-turn move went through")
	}
	a.send(&pb.Move{Match: id, Ply: 1, A: []int32{21, 17}, Fp: 1001, Next: 2})
	mi := moveInOf(b.sink.take())
	if mi == nil || mi.Ply != 1 || !slices.Equal(mi.A, []int32{21, 17}) {
		t.Fatalf("MoveIn: %v", mi)
	}
	a.send(&pb.Move{Match: id, Ply: 2, A: []int32{1, 2}, Fp: 1, Next: 1}) // waits for the ack
	if moveInOf(b.sink.take()) != nil {
		t.Fatal("a move before the ack went through")
	}
	a.send(&pb.Move{Match: id, Ply: 1, A: []int32{21, 17}, Fp: 1001, Next: 2}) // resent: forwarded again
	if mi := moveInOf(b.sink.take()); mi == nil || mi.Ply != 1 {
		t.Fatalf("resent move: %v", mi)
	}
	b.send(&pb.MoveAck{Match: id, Ply: 1, Fp: 1001, Next: 2})
	if p := peerOf(a.sink.take()); len(p) != 1 || p[0].State != pb.PeerState_PEER_PROGRESS || p[0].Step != 1 {
		t.Fatalf("the mover should learn the ack: %v", p)
	}
	b.send(&pb.Move{Match: id, Ply: 2, A: []int32{9, 13}, Fp: 1002, Next: 1})
	if mi := moveInOf(a.sink.take()); mi == nil || mi.Ply != 2 {
		t.Fatalf("b's move: %v", mi)
	}
	a.send(&pb.MoveAck{Match: id, Ply: 2, Fp: 9999, Next: 1})
	ea, eb := endOf(a.sink.take()), endOf(b.sink.take())
	if ea == nil || eb == nil || ea.Reason != pb.EndReason_END_MISMATCH || ea.Loser != 0 {
		t.Fatalf("mismatch: %v %v", ea, eb)
	}
}

// The initial states must match too (same config and seed).
func TestTableInitialMismatch(t *testing.T) {
	e := newEnv(t)
	a, b, ma, _ := e.pair(pb.MatchMode_MATCH_TABLE, tableSpot(t))
	a.send(&pb.MatchReady{Match: ma.Match, Fp: 1})
	b.send(&pb.MatchReady{Match: ma.Match, Fp: 2})
	if en := endOf(b.sink.take()); en == nil || en.Reason != pb.EndReason_END_MISMATCH {
		t.Fatalf("initial mismatch: %v", en)
	}
	a.sink.take()
}

// The game ends by its rules when the move says next 0 and the ack agrees.
func TestTableGameOver(t *testing.T) {
	e := newEnv(t)
	a, b, id := startTable(t, e)
	a.send(&pb.Move{Match: id, Ply: 1, A: []int32{4}, Fp: 5, Next: 0})
	b.sink.take()
	b.send(&pb.MoveAck{Match: id, Ply: 1, Fp: 5, Next: 0})
	if en := endOf(a.sink.take()); en == nil || en.Reason != pb.EndReason_END_DONE {
		t.Fatalf("game over: %v", en)
	}
}

// Disconnect and return: the other sees "away", the table waits; the one back gets the match with
// every move (and the move made meanwhile as MoveIn), the other gets "back", the game goes on.
// Away longer than table_away_s is a forfeit.
func TestTableAwayBackAndForfeit(t *testing.T) {
	e := newEnv(t)
	a, b, id := startTable(t, e)
	a.send(&pb.Move{Match: id, Ply: 1, A: []int32{21, 17}, Fp: 11, Next: 2})
	b.sink.take()
	b.send(&pb.MoveAck{Match: id, Ply: 1, Fp: 11, Next: 2})
	b.send(&pb.Move{Match: id, Ply: 2, A: []int32{9, 13}, Fp: 12, Next: 1})
	a.sink.take()
	a.send(&pb.MoveAck{Match: id, Ply: 2, Fp: 12, Next: 1})
	b.s.Close(e.clk.Now())
	if p := peerOf(a.sink.take()); len(p) != 1 || p[0].State != pb.PeerState_PEER_AWAY {
		t.Fatalf("away: %v", p)
	}
	// a moves while b is away; the move clock does not run out meanwhile
	a.send(&pb.Move{Match: id, Ply: 3, A: []int32{22, 18}, Fp: 13, Next: 2})
	for i := 0; i < int(shared.TableMoveS); i++ {
		e.clk.Add(time.Second / 2)
		e.h.Tick(e.clk.Now())
	}
	if endOf(a.sink.take()) != nil {
		t.Fatal("ended before table_away_s")
	}
	b2 := e.connect("10.0.0.2", 2)
	b2.hello()
	b2.join(0, nil)
	got := b2.sink.take()
	m := matchOf(got)
	if m == nil || m.Seat != 2 || m.StartMs == 0 || !slices.Equal(m.Moves, []int32{2, 21, 17, 2, 9, 13}) {
		t.Fatalf("back: %v", m)
	}
	if mi := moveInOf(got); mi == nil || mi.Ply != 3 || !slices.Equal(mi.A, []int32{22, 18}) {
		t.Fatalf("the move made meanwhile: %v", mi)
	}
	if p := peerOf(a.sink.take()); len(p) != 1 || p[0].State != pb.PeerState_PEER_BACK {
		t.Fatalf("a should see b back: %v", p)
	}
	b2.send(&pb.MoveAck{Match: id, Ply: 3, Fp: 13, Next: 2})
	b2.send(&pb.Move{Match: id, Ply: 4, A: []int32{13, 22}, Fp: 14, Next: 1})
	if moveInOf(a.sink.take()) == nil {
		t.Fatal("the game did not go on after the return")
	}
	// gone again, for longer than table_away_s: forfeit, b loses
	b2.s.Close(e.clk.Now())
	a.sink.take()
	e.clk.Add((shared.TableAwayS + 1) * time.Second)
	e.h.Tick(e.clk.Now())
	if en := endOf(a.sink.take()); en == nil || en.Reason != pb.EndReason_END_FORFEIT || en.Loser != 2 {
		t.Fatalf("forfeit: %v", en)
	}
}

// The move clock: the seat to move loses after table_move_s; a match not started in
// match_ready_s expires.
func TestTableMoveTimeoutAndExpiry(t *testing.T) {
	e := newEnv(t)
	a, b, id := startTable(t, e)
	a.send(&pb.Move{Match: id, Ply: 1, A: []int32{21, 17}, Fp: 11, Next: 2})
	b.sink.take()
	b.send(&pb.MoveAck{Match: id, Ply: 1, Fp: 11, Next: 2})
	e.clk.Add(shared.TableMoveS * time.Second)
	e.h.Tick(e.clk.Now())
	if endOf(a.sink.take()) != nil {
		t.Fatal("timeout too early")
	}
	e.clk.Add(time.Second)
	e.h.Tick(e.clk.Now())
	if en := endOf(a.sink.take()); en == nil || en.Reason != pb.EndReason_END_TIMEOUT || en.Loser != 2 {
		t.Fatalf("timeout: %v", en)
	}
	b.sink.take()

	c, d, mc, _ := e.pair(pb.MatchMode_MATCH_TEAM, spotOf(t, func(string) bool { return true }))
	c.send(&pb.MatchReady{Match: mc.Match})
	e.clk.Add((shared.MatchReadyS + 1) * time.Second)
	e.h.Tick(e.clk.Now())
	if en := endOf(d.sink.take()); en == nil || en.Reason != pb.EndReason_END_EXPIRED {
		t.Fatalf("expiry: %v", en)
	}
}

// Leaving: before the start it cancels, at a table the leaver loses, a same-task game counts as
// given up; a block ends the match.
func TestMatchLeaveAndBlock(t *testing.T) {
	e := newEnv(t)
	a, b, id := startTable(t, e)
	b.send(&pb.MatchLeave{Match: id})
	if en := endOf(a.sink.take()); en == nil || en.Reason != pb.EndReason_END_LEFT || en.Loser != 2 {
		t.Fatalf("left: %v", en)
	}
	b.sink.take()
	b.send(&pb.MatchNew{To: a.s.slot, Spot: spotOf(t, func(string) bool { return true }), Level: 2})
	m := matchOf(a.sink.take())
	b.sink.take()
	a.send(&pb.MatchReady{Match: m.Match})
	b.send(&pb.MatchReady{Match: m.Match})
	a.sink.take()
	b.sink.take()
	a.send(&pb.MatchLeave{Match: m.Match})
	if p := peerOf(b.sink.take()); len(p) != 1 || p[0].State != pb.PeerState_PEER_DONE || !p[0].Aborted {
		t.Fatalf("give up: %v", p)
	}
	a.block(b.id)
	if en := endOf(b.sink.take()); en == nil || en.Reason != pb.EndReason_END_LEFT {
		t.Fatalf("block: %v", en)
	}
}

func (c *client) block(id []byte) {
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Block{Block: &pb.Block{Id: id, On: true}}})
}

// The one back joins the instance of the match opponent (they stay together), not the fullest.
func TestMatchKeepsTheRoom(t *testing.T) {
	e := newEnv(t)
	a, b, _ := startTable(t, e)
	for i := byte(0); i < 3; i++ {
		e.online("10.1.0."+string(rune('1'+i)), 10+i)
	}
	// a alone in a second instance of the city; the first one is fuller
	e.h.mu.Lock()
	r1 := &room{city: 0, instance: 9, members: map[uint32]*Session{}}
	e.h.rooms[0] = append(e.h.rooms[0], r1)
	delete(a.s.room.members, a.s.slot)
	a.s.room, a.s.slot = r1, 1
	r1.members[1] = a.s
	e.h.mu.Unlock()
	b.s.Close(e.clk.Now())
	b2 := e.connect("10.0.0.2", 2)
	b2.hello()
	b2.join(0, nil)
	if b2.s.room != r1 {
		t.Fatal("the one back is not with the opponent")
	}
}

// Signal.mode: only on INVITE_GAME, a table only at a spot of a table game.
func TestInviteMode(t *testing.T) {
	e := newEnv(t)
	a := e.online("10.0.0.1", 1)
	b := e.online("10.0.0.2", 2)
	a.sink.take()
	sig := func(k pb.SignalKind, th *pb.Thing, mode pb.MatchMode) bool {
		e.clk.Add(time.Duration(shared.SignalMinMs) * time.Millisecond)
		a.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Signal{Signal: &pb.Signal{Kind: k, To: b.s.slot, Thing: th, Mode: mode}}})
		for _, m := range b.sink.take() {
			if m.GetSignal() != nil {
				return true
			}
		}
		return false
	}
	table := &pb.Thing{Kind: pb.ThingKind_THING_SPOT, Index: tableSpot(t)}
	other := &pb.Thing{Kind: pb.ThingKind_THING_SPOT, Index: spotOf(t, func(g string) bool { return !slices.Contains(shared.TableGames, g) })}
	if !sig(pb.SignalKind_SIGNAL_INVITE_GAME, table, pb.MatchMode_MATCH_TABLE) || !sig(pb.SignalKind_SIGNAL_INVITE_GAME, other, pb.MatchMode_MATCH_TEAM) {
		t.Fatal("a valid invitation was dropped")
	}
	if sig(pb.SignalKind_SIGNAL_INVITE_GAME, other, pb.MatchMode_MATCH_TABLE) || sig(pb.SignalKind_SIGNAL_HELLO, nil, pb.MatchMode_MATCH_TEAM) ||
		sig(pb.SignalKind_SIGNAL_INVITE_GAME, other, pb.MatchMode(9)) {
		t.Fatal("a bad mode went through")
	}
}
