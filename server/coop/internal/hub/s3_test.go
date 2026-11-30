package hub

import (
	"testing"
	"time"

	"coop/internal/pb"
	"coop/internal/rules"
	"coop/internal/shared"
)

// spotWithGame is the first spot of city 0 with a minigame.
func spotWithGame(t *testing.T) (uint32, int) {
	for i, s := range shared.Cities[0].Spots {
		if s.Minigame >= 0 {
			return uint32(i), s.Minigame
		}
	}
	t.Fatal("no minigame spot")
	return 0, 0
}

func (c *client) result(spot, stars uint32, score int32, ms uint32) {
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Result{Result: &pb.Result{Spot: spot, Stars: stars, Score: score, Ms: ms, Seed: 77}}})
}

func boardOf(ms []*pb.ServerMsg) *pb.Board {
	for _, m := range ms {
		if b := m.GetBoard(); b != nil {
			return b
		}
	}
	return nil
}

func notesOf(ms []*pb.ServerMsg) *pb.Notes {
	for _, m := range ms {
		if n := m.GetNotes(); n != nil {
			return n
		}
	}
	return nil
}

func thanksOf(ms []*pb.ServerMsg) []*pb.Thank {
	var out []*pb.Thank
	for _, m := range ms {
		out = append(out, m.GetThanks().GetList()...)
	}
	return out
}

func tracesOf(ms []*pb.ServerMsg) *pb.Traces {
	for _, m := range ms {
		if t := m.GetTraces(); t != nil {
			return t
		}
	}
	return nil
}

func TestProtocol2StillWelcome(t *testing.T) {
	e := newEnv(t)
	c := e.connect("1.1.1.1", 1)
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Hello{Hello: &pb.Hello{Protocol: shared.ProtocolMin, Id: c.id, Key: make([]byte, 32), Name: &pb.Name{Num: 1}}}})
	if got := c.sink.take(); len(got) != 1 || got[0].GetWelcome() == nil {
		t.Fatalf("protocol %d: %v", shared.ProtocolMin, got)
	}
}

func TestResultBoundsAndBoard(t *testing.T) {
	e := newEnv(t)
	a := e.online("1.1.1.1", 1)
	spot, mg := spotWithGame(t)
	a.result(spot, 3, 187, 60000)
	b := boardOf(a.sink.take())
	if b == nil || len(b.Records) != 1 || b.Records[0].Spot != spot || b.Records[0].Day.Score != 187 || b.Records[0].All.Name.Num != 3 ||
		len(b.Challenges) != 1 || b.Challenges[0].Seed != 77 {
		t.Fatalf("board: %v", b)
	}
	e.clk.Add(shared.ResultMinS * time.Second / 2)
	a.result(spot, 3, 200, 60000)
	if boardOf(a.sink.take()) != nil || e.h.Stats.Drops[DropSoon].Load() != 1 {
		t.Errorf("a second result within result_min_s is dropped")
	}
	e.clk.Add(shared.ResultMinS * time.Second)
	tooLong := uint32(shared.MinigameTargetMin[mg]*shared.RecordMsFactor*60000 + 1)
	for _, bad := range []func(){
		func() { a.result(spot, 4, 1, 1) },
		func() { a.result(spot, 3, shared.RecordScoreMax+1, 1) },
		func() { a.result(spot, 3, 1, 0) },
		func() { a.result(spot, 3, 1, tooLong) },
		func() { a.result(uint32(len(shared.Cities[0].Spots)), 3, 1, 1) },
	} {
		bad()
	}
	if boardOf(a.sink.take()) != nil {
		t.Errorf("out of bounds results answered")
	}
	if e.h.Stats.Drops[DropRange].Load() != 5 {
		t.Errorf("range drops: %d", e.h.Stats.Drops[DropRange].Load())
	}
	// a second player sees the record and the challenge with its name
	c := e.online("1.1.1.2", 2)
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_BoardGet{BoardGet: &pb.BoardGet{}}})
	b = boardOf(c.sink.take())
	if b == nil || len(b.Challenges) != 1 || string(b.Challenges[0].Best.Id) != string(a.id) {
		t.Fatalf("board of another player: %v", b)
	}
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_BoardGet{BoardGet: &pb.BoardGet{}}})
	if boardOf(c.sink.take()) != nil {
		t.Errorf("BoardGet within query_min_s answered")
	}
}

func (c *client) note(k pb.NoteKind, th *pb.Thing, xm, ym float64) {
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_NotePut{NotePut: &pb.NotePut{Kind: k, Thing: th, XDm: int32(xm * 10), YDm: int32(ym * 10)}}})
}

func TestNotesAndThanks(t *testing.T) {
	e := newEnv(t)
	a := e.online("1.1.1.1", 1)
	a.note(pb.NoteKind_NOTE_VIEW, nil, 0, 0)
	if notesOf(a.sink.take()) != nil {
		t.Fatalf("a sign before the first pose")
	}
	a.pose(100, 100)
	a.note(pb.NoteKind_NOTE_VIEW, nil, 100+shared.NotePlaceM+1, 100)
	a.note(pb.NoteKind_NOTE_GAME, nil, 100, 100)
	a.note(pb.NoteKind_NOTE_LANDMARK, &pb.Thing{Kind: pb.ThingKind_THING_SPOT}, 100, 100)
	if notesOf(a.sink.take()) != nil {
		t.Fatalf("a far sign or a sign without its thing")
	}
	a.note(pb.NoteKind_NOTE_TRAM, nil, 110, 100)
	ns := notesOf(a.sink.take())
	if ns == nil || len(ns.List) != 1 || ns.List[0].Kind != pb.NoteKind_NOTE_TRAM || ns.List[0].XDm != 1100 {
		t.Fatalf("own sign: %v", ns)
	}
	note := ns.List[0].Note
	a.note(pb.NoteKind_NOTE_VIEW, nil, 100, 100)
	if notesOf(a.sink.take()) != nil {
		t.Errorf("a second sign within note_min_s")
	}

	b := e.online("1.1.1.2", 2)
	thank := func(c *client) {
		c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_NoteThank{NoteThank: &pb.NoteThank{Note: note}}})
	}
	b.pose(110+3*shared.NoteThankM, 100)
	thank(b)
	if len(thanksOf(b.sink.take())) != 0 {
		t.Errorf("thanked from far away")
	}
	e.clk.Add(3 * time.Second) // a move after 2 s is not a speed drop
	b.pose(110+shared.NoteThankM, 100)
	thank(b)
	got := thanksOf(b.sink.take())
	if len(got) != 1 || !got[0].Given || string(got[0].Id) != string(a.id) || got[0].Kind != pb.NoteKind_NOTE_TRAM {
		t.Fatalf("thanker: %v", got)
	}
	if got := thanksOf(a.sink.take()); len(got) != 1 || got[0].Given || string(got[0].Id) != string(b.id) {
		t.Fatalf("author online: %v", got)
	}
	thank(b)
	thank(a)
	if len(thanksOf(b.sink.take()))+len(thanksOf(a.sink.take())) != 0 {
		t.Errorf("thanked twice or own sign")
	}
	// the author away: the thank waits for the next Join
	a.s.Close(e.clk.Now())
	c := e.online("1.1.1.3", 3)
	c.pose(110, 101)
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_NotesGet{NotesGet: &pb.NotesGet{}}})
	ns = notesOf(c.sink.take())
	if ns == nil || len(ns.List) != 1 || ns.List[0].Thanks != 1 || ns.List[0].Thanked || ns.List[0].Name.Num != 3 {
		t.Fatalf("notes of a third player: %v", ns)
	}
	thank(c)
	c.sink.take()
	a2 := e.connect("1.1.1.1", 1)
	a2.hello()
	a2.join(0, nil)
	if got := thanksOf(a2.sink.take()); len(got) != 1 || string(got[0].Id) != string(c.id) {
		t.Fatalf("thanks after join: %v", got)
	}
	// a blocked author's signs are left out
	e.clk.Add(3 * time.Second)
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Block{Block: &pb.Block{Id: a.id, On: true}}})
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_NotesGet{NotesGet: &pb.NotesGet{}}})
	if ns := notesOf(c.sink.take()); ns == nil || len(ns.List) != 0 {
		t.Errorf("blocked author's sign: %v", ns)
	}
	// take down
	a2.msg(&pb.ClientMsg{Body: &pb.ClientMsg_NoteDel{NoteDel: &pb.NoteDel{Note: note}}})
	if ns := notesOf(a2.sink.take()); ns == nil || len(ns.List) != 0 {
		t.Errorf("after take down: %v", ns)
	}
}

// drive sends a straight trace east at 10 m/s from (x, y) metres: parts of 30 samples, 2 per second;
// cont = the first part continues the previous one.
func (c *client) drive(x, y float64, parts int, cont bool) {
	var gap uint32
	if cont {
		gap = 5
	}
	for p := 0; p < parts; p++ {
		ss := make([]rules.TraceSample, 30)
		for i := range ss {
			ss[i] = rules.TraceSample{T: int64(i * 5), X: int32((x + float64(p*30+i)*5) * 10), Y: int32(y * 10), Heading: 256}
		}
		X, Y, h, l, d := rules.EncodeTrace(ss)
		c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_TracePart{TracePart: &pb.TracePart{GapDs: gap, XDm: X, YDm: Y, Heading: h, Layer: l, D: d}}})
		c.e.clk.Add(15 * time.Second)
		gap = 5
	}
}

func TestTracesStoredShownAndCleared(t *testing.T) {
	e := newEnv(t)
	a := e.online("1.1.1.1", 1)
	a.pose(0, 0)
	a.drive(0, 0, 1, false) // 14.5 s: not stored yet
	b := e.online("1.1.1.2", 2)
	b.pose(0, 0)
	get := func(c *client) *pb.Traces {
		e.clk.Add(3 * time.Second)
		c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_TracesGet{TracesGet: &pb.TracesGet{}}})
		return tracesOf(c.sink.take())
	}
	a.drive(150, 0, 2, true) // continues: 44.5 s
	if tr := get(b); tr == nil || len(tr.List) != 0 {
		t.Fatalf("the author drives live in the same city: %v", tr)
	}
	a.s.Close(e.clk.Now())
	tr := get(b)
	if tr == nil || len(tr.List) != 1 || tr.List[0].Name.Num != 3 || string(tr.List[0].Id) != string(a.id) {
		t.Fatalf("traces: %v", tr)
	}
	ss, ok := rules.DecodeTrace(tr.List[0].XDm, tr.List[0].YDm, tr.List[0].Heading, tr.List[0].Layer, tr.List[0].D)
	if !ok || len(ss) != 90 || ss[len(ss)-1].T != 445 || ss[0].X != 0 || ss[len(ss)-1].X != 4450 {
		t.Fatalf("samples: %d %v", len(ss), ss[len(ss)-1])
	}
	// a jump in a part is dropped
	c := e.online("1.1.1.3", 3)
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_TracePart{TracePart: &pb.TracePart{XDm: 0, YDm: 0, D: []int32{1, 1000, 0, 0, 0}}}})
	if e.h.Stats.Drops[DropSpeed].Load() != 1 {
		t.Errorf("speed drops: %d", e.h.Stats.Drops[DropSpeed].Load())
	}
	// 72 h later the trace is gone without a purge (queries filter) and with one
	e.clk.Add(time.Duration(shared.KeepTraceH)*time.Hour + time.Minute)
	if tr := get(b); tr == nil || len(tr.List) != 0 {
		t.Errorf("trace after 72 h: %v", tr)
	}
	if _, err := e.h.store.Purge(e.clk.Now()); err != nil {
		t.Fatal(err)
	}
	if n, _ := e.h.store.Count("traces"); n != 0 {
		t.Errorf("traces after purge: %d", n)
	}
	// the switch off: TraceClear deletes the own traces
	b.drive(0, 50, 3, false)
	if n, _ := e.h.store.Count("traces"); n != 1 {
		t.Fatalf("b's trace: %d", n)
	}
	b.msg(&pb.ClientMsg{Body: &pb.ClientMsg_TraceClear{TraceClear: &pb.TraceClear{}}})
	if n, _ := e.h.store.Count("traces"); n != 0 {
		t.Errorf("after TraceClear: %d", n)
	}
}

// Acceptance of S3 with injected clocks: a bot leaves a record, a sign and a trace; a player
// alone in the city sees all three; after the deadlines they are gone (specs/coop.md v5 "Lhůty").
func TestAloneSeesBotDataThenItExpires(t *testing.T) {
	e := newEnv(t)
	bot := e.online("1.1.1.1", 1)
	spot, _ := spotWithGame(t)
	bot.pose(20, 20)
	bot.result(spot, 2, 120, 90000)
	bot.note(pb.NoteKind_NOTE_MEET, nil, 20, 20)
	bot.drive(0, 20, 3, false)
	bot.s.Close(e.clk.Now())
	me := e.online("1.1.1.2", 2)
	me.pose(0, 0)
	ask := func() (*pb.Board, *pb.Notes, *pb.Traces) {
		e.clk.Add(3 * time.Second)
		for _, m := range []*pb.ClientMsg{
			{Body: &pb.ClientMsg_BoardGet{BoardGet: &pb.BoardGet{}}},
			{Body: &pb.ClientMsg_NotesGet{NotesGet: &pb.NotesGet{}}},
			{Body: &pb.ClientMsg_TracesGet{TracesGet: &pb.TracesGet{}}},
		} {
			me.msg(m)
		}
		got := me.sink.take()
		return boardOf(got), notesOf(got), tracesOf(got)
	}
	b, n, tr := ask()
	if len(b.Challenges) != 1 || len(n.List) != 1 || len(tr.List) != 1 {
		t.Fatalf("alone: %d challenges, %d signs, %d traces", len(b.Challenges), len(n.List), len(tr.List))
	}
	e.clk.Add(time.Duration(shared.KeepTraceH) * time.Hour)
	b, n, tr = ask()
	if len(b.Challenges) != 1 || len(n.List) != 1 || len(tr.List) != 0 {
		t.Errorf("after 72 h: %d challenges, %d signs, %d traces", len(b.Challenges), len(n.List), len(tr.List))
	}
	e.clk.Add(time.Duration(shared.KeepNoteDays)*24*time.Hour - time.Duration(shared.KeepTraceH)*time.Hour + time.Minute)
	b, n, _ = ask()
	if len(b.Challenges) != 0 || len(n.List) != 0 || len(b.Records) != 1 || b.Records[0].Day != nil {
		t.Errorf("after a week: %d challenges, %d signs, records %v", len(b.Challenges), len(n.List), b.Records)
	}
	if _, err := e.h.store.Purge(e.clk.Now()); err != nil {
		t.Fatal(err)
	}
	for _, tb := range []string{"challenges", "notes", "traces"} {
		if k, _ := e.h.store.Count(tb); k != 0 {
			t.Errorf("%s after purge: %d", tb, k)
		}
	}
}
