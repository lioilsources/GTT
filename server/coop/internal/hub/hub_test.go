package hub

import (
	"bytes"
	"io"
	"log/slog"
	"path/filepath"
	"testing"
	"time"

	"google.golang.org/protobuf/proto"

	"coop/internal/clock"
	"coop/internal/pb"
	"coop/internal/shared"
	"coop/internal/store"
)

// fakeSink keeps every frame; no network.
type fakeSink struct {
	got    []*pb.ServerMsg
	closed bool
	full   bool
}

func (f *fakeSink) Send(b []byte) bool {
	if f.full {
		return false
	}
	var m pb.ServerMsg
	if err := proto.Unmarshal(b, &m); err != nil {
		panic(err)
	}
	f.got = append(f.got, &m)
	return true
}

func (f *fakeSink) Close() { f.closed = true }

func (f *fakeSink) take() []*pb.ServerMsg {
	g := f.got
	f.got = nil
	return g
}

type zeroRand struct{ n byte }

func (z *zeroRand) Read(p []byte) (int, error) {
	for i := range p {
		z.n++
		p[i] = z.n
	}
	return len(p), nil
}

type env struct {
	t   *testing.T
	h   *Hub
	clk *clock.Fake
}

func newEnv(t *testing.T) *env {
	st, err := store.Open(filepath.Join(t.TempDir(), "coop.db"))
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { st.Close() })
	return &env{t: t, h: New(st, &zeroRand{}, slog.New(slog.NewTextHandler(io.Discard, nil))), clk: clock.NewFake(time.Date(2026, 11, 29, 20, 0, 0, 0, time.UTC))}
}

type client struct {
	e    *env
	s    *Session
	sink *fakeSink
	id   []byte
	seq  uint32
}

func (e *env) connect(ip string, n byte) *client {
	sink := &fakeSink{}
	s, err := e.h.Open(ip, sink, e.clk.Now())
	if err != nil {
		e.t.Fatal(err)
	}
	return &client{e: e, s: s, sink: sink, id: bytes.Repeat([]byte{n}, 16)}
}

func (c *client) msg(m *pb.ClientMsg) {
	b, err := proto.Marshal(m)
	if err != nil {
		c.e.t.Fatal(err)
	}
	c.s.Handle(b, c.e.clk.Now())
}

func (c *client) hello() {
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Hello{Hello: &pb.Hello{Protocol: shared.Protocol, Id: c.id, Key: bytes.Repeat(c.id[:1], 32), Name: &pb.Name{Adj: 1, Noun: 2, Num: 3}}}})
}

func (c *client) join(city uint32, party []byte) {
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Join{Join: &pb.Join{City: city, Party: party}}})
}

func (c *client) pose(xm, ym float64) {
	c.seq++
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Pose{Pose: &pb.Pose{Seq: c.seq, XDm: int32(xm * 10), YDm: int32(ym * 10)}}})
}

func (c *client) signal(k pb.SignalKind, to uint32, th *pb.Thing) {
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Signal{Signal: &pb.Signal{Kind: k, To: to, Thing: th}}})
}

// online: hello + join city 0 and drain the answers.
func (e *env) online(ip string, n byte) *client {
	c := e.connect(ip, n)
	c.hello()
	c.join(0, nil)
	c.sink.take()
	return c
}

func (e *env) tick() {
	e.clk.Add(time.Second / shared.SendHz)
	e.h.Tick(e.clk.Now())
}

func posesOf(ms []*pb.ServerMsg) map[uint32]*pb.Pose {
	out := map[uint32]*pb.Pose{}
	for _, m := range ms {
		for _, p := range m.GetPoses().GetPoses() {
			out[p.Slot] = p.Pose
		}
	}
	return out
}

func refused(ms []*pb.ServerMsg) pb.RefuseReason {
	for _, m := range ms {
		if r := m.GetRefused(); r != nil {
			return r.Reason
		}
	}
	return pb.RefuseReason_REFUSE_NONE
}

func TestHelloWelcomeAndUpdate(t *testing.T) {
	e := newEnv(t)
	a := e.connect("1.1.1.1", 1)
	a.hello()
	got := a.sink.take()
	if len(got) != 1 || got[0].GetWelcome() == nil || got[0].GetWelcome().Name.Num != 3 {
		t.Fatalf("welcome: %v", got)
	}
	if got[0].GetWelcome().ServerMs != uint64(e.clk.Now().UnixMilli()) {
		t.Errorf("server time is the injected clock")
	}
	old := e.connect("1.1.1.2", 2)
	old.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Hello{Hello: &pb.Hello{Protocol: shared.Protocol - 1, Id: old.id, Key: make([]byte, 32), Name: &pb.Name{Num: 1}}}})
	if r := refused(old.sink.take()); r != pb.RefuseReason_REFUSE_UPDATE || !old.sink.closed {
		t.Errorf("older protocol: %v closed=%v", r, old.sink.closed)
	}
	bad := e.connect("1.1.1.3", 3)
	bad.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Hello{Hello: &pb.Hello{Protocol: shared.Protocol, Id: bad.id, Key: make([]byte, 32), Name: &pb.Name{Adj: shared.NameAdjectives, Num: 1}}}})
	if r := refused(bad.sink.take()); r != pb.RefuseReason_REFUSE_BAD_HELLO {
		t.Errorf("adjective out of range: %v", r)
	}
	pose := e.connect("1.1.1.4", 4)
	pose.pose(0, 0)
	if r := refused(pose.sink.take()); r != pb.RefuseReason_REFUSE_BAD_HELLO {
		t.Errorf("pose before hello: %v", r)
	}
}

func TestOtherKeyRefused(t *testing.T) {
	e := newEnv(t)
	a := e.online("1.1.1.1", 1)
	a.s.Close(e.clk.Now())
	b := e.connect("1.1.1.1", 1)
	b.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Hello{Hello: &pb.Hello{Protocol: shared.Protocol, Id: b.id, Key: bytes.Repeat([]byte{9}, 32), Name: &pb.Name{Num: 1}}}})
	if r := refused(b.sink.take()); r != pb.RefuseReason_REFUSE_BAD_KEY {
		t.Fatalf("got %v", r)
	}
}

func TestJoinSeesPeersAndPoses(t *testing.T) {
	e := newEnv(t)
	a := e.online("1.1.1.1", 1)
	b := e.connect("1.1.1.2", 2)
	b.hello()
	b.join(0, nil)
	var room *pb.Room
	for _, m := range b.sink.take() {
		if m.GetRoom() != nil {
			room = m.GetRoom()
		}
	}
	if room == nil || len(room.Peers) != 1 || room.Peers[0].Slot != 1 || room.Slot != 2 || room.Peers[0].Color == 1 {
		t.Fatalf("room: %v", room)
	}
	if pj := a.sink.take(); len(pj) != 1 || pj[0].GetPeerJoin().GetSlot() != 2 || pj[0].GetPeerJoin().Color != 1 {
		t.Fatalf("a sees b join with the next colour: %v", pj)
	}
	a.pose(10, 10)
	b.pose(100, 10)
	e.tick()
	if p := posesOf(b.sink.take()); p[1] == nil || p[1].XDm != 100 || p[1].Seq != 0 {
		t.Fatalf("b gets a's pose without seq: %v", p)
	}
	if p := posesOf(a.sink.take()); p[2] == nil {
		t.Fatalf("a gets b's pose")
	}
	e.tick()
	if p := posesOf(b.sink.take()); len(p) != 0 {
		t.Errorf("unchanged pose is not sent again: %v", p)
	}
	// far away: out of the area of interest (after a pause, so it is not a speed jump)
	e.clk.Add(3 * time.Second)
	b.pose(100+shared.AoiM+50, 10)
	e.tick()
	a.pose(11, 10)
	e.tick()
	if p := posesOf(b.sink.take()); len(p) != 0 {
		t.Errorf("pose beyond aoi_m sent: %v", p)
	}
	b.s.Close(e.clk.Now())
	if l := a.sink.take(); len(l) == 0 || l[len(l)-1].GetPeerLeave().GetSlot() != 2 {
		t.Errorf("leave: %v", l)
	}
}

// The nearest aoi_full peers get every tick, the rest of the area only far_hz.
func TestAoiFullNearestFirst(t *testing.T) {
	e := newEnv(t)
	me := e.online("2.0.0.0", 100)
	me.pose(0, 0)
	var peers []*client
	for i := 0; i < shared.AoiFull+4; i++ {
		c := e.online("2.0.0."+string(rune('a'+i)), byte(i+1))
		peers = append(peers, c)
	}
	full := map[uint32]int{}
	for k := 0; k < shared.SendHz; k++ {
		for i, c := range peers {
			c.pose(float64(10*(i+1))+float64(k)*0.5, 0)
		}
		e.tick()
		for slot := range posesOf(me.sink.take()) {
			full[slot]++
		}
	}
	for i, c := range peers {
		want := shared.SendHz
		if i >= shared.AoiFull {
			want = shared.FarHz
		}
		if full[c.s.slot] != want {
			t.Errorf("peer %d at %d m: %d poses in a second, want %d", i, 10*(i+1), full[c.s.slot], want)
		}
	}
}

func TestPoseLimits(t *testing.T) {
	e := newEnv(t)
	a := e.online("1.1.1.1", 1)
	b := e.online("1.1.1.2", 2)
	b.pose(0, 0)
	a.pose(0, 0)
	e.tick()
	b.sink.take()
	c := shared.Cities[0]
	// outside the city box + margin
	a.seq++
	a.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Pose{Pose: &pb.Pose{Seq: a.seq, XDm: c.MaxXDm + int32(shared.BoundsMarginM*10) + 10}}})
	// 200 m in one tick = 1600 m/s
	e.clk.Add(time.Second / shared.SendHz)
	a.pose(200, 0)
	// an older seq
	a.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Pose{Pose: &pb.Pose{Seq: 1, XDm: 5}}})
	e.tick()
	if p := posesOf(b.sink.take()); len(p) != 0 {
		t.Fatalf("dropped poses were sent: %v", p)
	}
	for _, d := range []int{DropBounds, DropSpeed, DropSeq} {
		if e.h.Stats.Drops[d].Load() != 1 {
			t.Errorf("drop %s = %d", DropName(d), e.h.Stats.Drops[d].Load())
		}
	}
	// after a pause longer than 2 s a jump is fine (respawn, travel)
	e.clk.Add(3 * time.Second)
	a.pose(300, 0)
	e.tick()
	if p := posesOf(b.sink.take()); p[a.s.slot] == nil {
		t.Errorf("jump after a pause dropped")
	}
}

func TestSignals(t *testing.T) {
	e := newEnv(t)
	a := e.online("1.1.1.1", 1)
	b := e.online("1.1.1.2", 2)
	far := e.online("1.1.1.3", 3)
	a.pose(0, 0)
	b.pose(20, 0)
	far.pose(0, shared.AoiM+100)
	for _, c := range []*client{a, b, far} {
		c.sink.take()
	}
	a.signal(pb.SignalKind_SIGNAL_HELLO, 0, nil)
	if got := b.sink.take(); len(got) != 1 || got[0].GetSignal().GetFrom() != a.s.slot {
		t.Fatalf("b hears hello: %v", got)
	}
	if got := far.sink.take(); len(got) != 0 {
		t.Errorf("far peer heard a signal to everyone around: %v", got)
	}
	a.signal(pb.SignalKind_SIGNAL_THANKS, 0, nil) // too soon
	e.clk.Add(shared.SignalMinMs * time.Millisecond)
	spot := -1
	for i, s := range shared.Cities[0].Spots {
		if s.Minigame >= 0 {
			spot = i
			break
		}
	}
	a.signal(pb.SignalKind_SIGNAL_INVITE_GAME, far.s.slot, &pb.Thing{Kind: pb.ThingKind_THING_SPOT, Index: uint32(spot)})
	if got := far.sink.take(); len(got) != 1 || got[0].GetSignal().GetSignal().GetThing().GetIndex() != uint32(spot) {
		t.Fatalf("direct invitation: %v", got)
	}
	if got := b.sink.take(); len(got) != 0 {
		t.Errorf("signal to one slot reached another: %v", got)
	}
	e.clk.Add(shared.SignalMinMs * time.Millisecond)
	a.signal(pb.SignalKind_SIGNAL_INVITE_GAME, 0, &pb.Thing{Kind: pb.ThingKind_THING_LANDMARK, Index: 0})
	a.signal(pb.SignalKind(99), 0, nil)
	if got := b.sink.take(); len(got) != 0 {
		t.Errorf("invitation with the wrong thing went out: %v", got)
	}
	if e.h.Stats.Drops[DropSignal].Load() != 1 || e.h.Stats.Drops[DropRange].Load() != 2 {
		t.Errorf("drops signal=%d range=%d", e.h.Stats.Drops[DropSignal].Load(), e.h.Stats.Drops[DropRange].Load())
	}
}

func TestBlockHidesBothWays(t *testing.T) {
	e := newEnv(t)
	a := e.online("1.1.1.1", 1)
	b := e.online("1.1.1.2", 2)
	a.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Block{Block: &pb.Block{Id: b.id, On: true}}})
	a.pose(0, 0)
	b.pose(5, 0)
	e.tick()
	b.signal(pb.SignalKind_SIGNAL_HELLO, 0, nil)
	if p := posesOf(a.sink.take()); len(p) != 0 {
		t.Errorf("a sees blocked b")
	}
	if p := posesOf(b.sink.take()); len(p) != 0 {
		t.Errorf("b sees a who blocked b")
	}
}

func TestPartyKeepsInstance(t *testing.T) {
	e := newEnv(t)
	owner := e.online("3.0.0.1", 1)
	owner.msg(&pb.ClientMsg{Body: &pb.ClientMsg_PartyNew{PartyNew: &pb.PartyNew{}}})
	code := owner.sink.take()[0].GetPartyCode().GetCode()
	if len(code) != shared.PartyCodeBytes {
		t.Fatalf("code %x", code)
	}
	// fill a second instance so that "the fullest instance" is not the owner's one
	var fill []*client
	for i := 0; i < shared.RoomMax-1; i++ {
		fill = append(fill, e.online("4.0.0."+string(rune('a'+i%26))+string(rune('a'+i/26)), byte(10+i)))
	}
	extra := e.online("5.0.0.1", 200)
	if extra.s.room == owner.s.room {
		t.Fatalf("room_max not respected: %d in one instance", len(owner.s.room.members))
	}
	for _, c := range fill[:3] {
		c.s.Close(e.clk.Now())
	}
	friend := e.connect("6.0.0.1", 201)
	friend.hello()
	friend.join(0, code)
	if friend.s.room != owner.s.room {
		t.Fatalf("party member in instance %d, owner in %d", friend.s.room.instance, owner.s.room.instance)
	}
	var room *pb.Room
	for _, m := range friend.sink.take() {
		if m.GetRoom() != nil {
			room = m.GetRoom()
		}
	}
	gold := false
	for _, p := range room.Peers {
		if p.Slot == owner.s.slot && p.Party {
			gold = true
		}
	}
	if !gold {
		t.Errorf("owner not marked as party in the friend's room")
	}
}

func TestConnLimitsAndRate(t *testing.T) {
	e := newEnv(t)
	for i := 0; i < shared.MaxConnsPerIp; i++ {
		e.connect("7.7.7.7", byte(i+1))
	}
	if _, err := e.h.Open("7.7.7.7", &fakeSink{}, e.clk.Now()); err != ErrFull {
		t.Fatalf("connection over max_conns_per_ip: %v", err)
	}
	a := e.online("8.8.8.8", 1)
	big := make([]byte, shared.MaxMsgBytes+1)
	a.s.Handle(big, e.clk.Now())
	if e.h.Stats.Drops[DropSize].Load() != 1 {
		t.Errorf("oversized frame not dropped")
	}
	for i := 0; i < 10*shared.MaxMsgsPerS && !a.sink.closed; i++ {
		a.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Ping{Ping: &pb.Ping{}}})
	}
	if refused(a.sink.take()) != pb.RefuseReason_REFUSE_RATE || !a.sink.closed {
		t.Errorf("flood not closed")
	}
}

func TestRenameAndDots(t *testing.T) {
	e := newEnv(t)
	a := e.online("1.1.1.1", 1)
	b := e.online("1.1.1.2", 2)
	a.sink.take()
	a.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Rename{Rename: &pb.Rename{Name: &pb.Name{Adj: 5, Noun: 6, Num: 7}}}})
	if got := a.sink.take(); got[0].GetNameSet().GetName().GetNum() != 7 {
		t.Fatalf("rename: %v", got)
	}
	if got := b.sink.take(); got[0].GetPeerJoin().GetName().GetAdj() != 5 {
		t.Fatalf("b sees the new name: %v", got)
	}
	a.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Rename{Rename: &pb.Rename{Name: &pb.Name{Adj: 1, Noun: 1, Num: 1}}}})
	if refused(a.sink.take()) != pb.RefuseReason_REFUSE_RENAME || a.sink.closed {
		t.Fatalf("second rename today must be refused without closing")
	}
	a.pose(0, 0)
	b.pose(0, shared.AoiM*3)
	dots := 0
	for i := 0; i < shared.MapEveryS*shared.SendHz+1; i++ {
		e.tick()
		for _, m := range a.sink.take() {
			if d := m.GetDots(); d != nil && len(d.Dots) == 1 && d.Dots[0].Slot == b.s.slot {
				dots++
			}
		}
	}
	if dots < 1 || dots > 2 {
		t.Errorf("dots of a far peer every map_every_s: %d in %d s", dots, shared.MapEveryS)
	}
}

func TestCitiesInfo(t *testing.T) {
	e := newEnv(t)
	e.online("1.1.1.1", 1)
	ci := e.h.Cities(e.clk.Now())
	if ci.Cities[0].Online != 1 || ci.CityOfDay == "" || ci.Cities[0].Meet == "" {
		t.Fatalf("%+v", ci)
	}
}

func TestSlowSinkIsClosed(t *testing.T) {
	e := newEnv(t)
	a := e.online("1.1.1.1", 1)
	a.sink.full = true
	a.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Ping{Ping: &pb.Ping{}}})
	if !a.sink.closed {
		t.Fatal("a sink that cannot take a frame must be closed")
	}
}
