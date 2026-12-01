package hub

import (
	"testing"
	"time"

	"coop/internal/pb"
	"coop/internal/rules"
	"coop/internal/shared"
)

func shotsOf(ms []*pb.ServerMsg) []*pb.MeetShotGo {
	var out []*pb.MeetShotGo
	for _, m := range ms {
		if g := m.GetMeetShotGo(); g != nil {
			out = append(out, g)
		}
	}
	return out
}

func weeksOf(ms []*pb.ServerMsg) []*pb.PartyWeek {
	var out []*pb.PartyWeek
	for _, m := range ms {
		if w := m.GetPartyWeek(); w != nil {
			out = append(out, w)
		}
	}
	return out
}

// moving: a pose with a speed (m/s) on a road layer.
func (c *client) moving(xm, ym, mps float64, layer int32) {
	c.seq++
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Pose{Pose: &pb.Pose{Seq: c.seq, XDm: int32(xm * 10), YDm: int32(ym * 10), SpeedCms: int32(mps * 100), Layer: layer}}})
}

func (c *client) shot(lm uint32) {
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_MeetShot{MeetShot: &pb.MeetShot{Landmark: lm}}})
}

// The group photo (specs/coop.md v7): everyone around a meetup landmark gets MeetShotGo with a
// common time; far, blocked, old-protocol players and a second shot too soon do not.
func TestMeetShotGoesToEveryoneAround(t *testing.T) {
	e := newEnv(t)
	c := shared.Cities[0]
	if len(c.Meet) < 2 {
		t.Skip("city 0 has no two meetup candidates")
	}
	li := uint32(c.Meet[0])
	lm := c.Landmarks[li]
	x, y := float64(lm.XDm)/10, float64(lm.YDm)/10
	a, b, far, blk := e.online("1.1.1.1", 1), e.online("1.1.1.2", 2), e.online("1.1.1.3", 3), e.online("1.1.1.4", 4)
	old := e.connect("1.1.1.5", 5)
	old.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Hello{Hello: &pb.Hello{Protocol: 4, Id: old.id, Key: make([]byte, 32), Name: &pb.Name{Num: 1}}}})
	old.join(0, nil)
	a.pose(x+10, y)
	b.pose(x-shared.MeetPhotoM, y) // within 1.5 × meet_photo_m
	far.pose(x+shared.MeetPhotoM*2, y)
	blk.pose(x, y+5)
	old.pose(x, y-5)
	blk.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Block{Block: &pb.Block{Id: a.id, On: true}}})
	for _, w := range []*client{a, b, far, blk, old} {
		w.sink.take()
	}
	a.shot(li)
	want := uint64(e.clk.Now().UnixMilli()) + shared.MeetShotLeadMs
	for _, w := range []*client{a, b} {
		g := shotsOf(w.sink.take())
		if len(g) != 1 || g[0].Landmark != li || g[0].From != a.s.slot || g[0].AtMs != want {
			t.Fatalf("slot %d: %+v", w.s.slot, g)
		}
	}
	for _, w := range []*client{far, blk, old} {
		if g := shotsOf(w.sink.take()); len(g) != 0 {
			t.Errorf("slot %d got a shot: %+v", w.s.slot, g)
		}
	}
	// a second shot at the same landmark within meet_shot_min_s is dropped, after it goes
	e.clk.Add(time.Second)
	b.shot(li)
	if g := shotsOf(a.sink.take()); len(g) != 0 || e.h.Stats.Drops[DropSoon].Load() != 1 {
		t.Errorf("too soon: %+v, drops %d", g, e.h.Stats.Drops[DropSoon].Load())
	}
	e.clk.Add(shared.MeetShotMinS * time.Second)
	b.shot(li)
	if g := shotsOf(a.sink.take()); len(g) != 1 || g[0].From != b.s.slot {
		t.Errorf("after meet_shot_min_s: %+v", g)
	}
	// far from the landmark, not a meetup candidate, out of the list, an old protocol: dropped
	before := e.h.Stats.Drops[DropRange].Load()
	far.shot(li)
	notMeet := -1
	for i := range c.Landmarks {
		if !isMeet(c, uint32(i)) {
			notMeet = i
			break
		}
	}
	if notMeet >= 0 {
		a.shot(uint32(notMeet))
	} else {
		a.shot(uint32(len(c.Landmarks))) // count the drop anyway
	}
	a.shot(uint32(len(c.Landmarks)))
	if got := e.h.Stats.Drops[DropRange].Load() - before; got != 3 {
		t.Errorf("range drops: %d", got)
	}
	order := e.h.Stats.Drops[DropOrder].Load()
	old.shot(li)
	if e.h.Stats.Drops[DropOrder].Load() != order+1 {
		t.Errorf("protocol 4 MeetShot not dropped")
	}
}

// The crew week (specs/coop.md v7): two crew members driving together add their own distance; a
// member alone, a stranger, a slow member or a member on another layer adds nothing. The week is
// pushed at most every party_week_push_s, written every party_week_flush_s, kept after a restart and
// starts from zero on Monday 00:00 UTC.
func TestPartyWeekCountsTheConvoy(t *testing.T) {
	e := newEnv(t)
	a := e.online("2.1.1.1", 1)
	a.msg(&pb.ClientMsg{Body: &pb.ClientMsg_PartyNew{PartyNew: &pb.PartyNew{}}})
	code := []byte(a.s.party)
	if w := weeksOf(a.sink.take()); len(w) != 1 || w[0].Dm != 0 || w[0].GoalDm != uint64(shared.PartyWeekKm*10000) {
		t.Fatalf("week after PartyNew: %+v", w)
	}
	b := e.connect("2.1.1.2", 2)
	b.hello()
	b.join(0, code)
	if w := weeksOf(b.sink.take()); len(w) != 1 || w[0].Dm != 0 {
		t.Fatalf("week after Join: %+v", w)
	}
	stranger := e.online("2.1.1.3", 3)
	wk, _, _ := rules.Week(e.clk.Now().Unix())

	step := 10.0 // m per tick at send_hz (80 m/s cap: 10 m in 125 ms is fine)
	mps := step * shared.SendHz
	drive := func(n int, y0 float64, bSpeed float64, bLayer int32) {
		for i := 0; i < n; i++ {
			y := y0 + float64(i)*step
			a.moving(0, y, mps, 0)
			b.moving(5, y, bSpeed, bLayer)
			stranger.moving(-5, y, mps, 0)
			e.tick()
		}
	}
	// 1. together for 20 poses: each adds 19 steps (the first pose has nothing before it)
	drive(20, 0, mps, 0)
	got := e.h.s5.weeks[string(code)]
	if got == nil || got.dm != int64(2*19*step*10) {
		t.Fatalf("together: %+v", got)
	}
	// 2. b too slow: nothing (a's first pose still sees b's last fast pose: one step)
	dm := got.dm
	drive(10, 200, shared.ConvoyMinMps/2, 0)
	if got.dm != dm+int64(step*10) {
		t.Errorf("slow member added %d", got.dm-dm)
	}
	// 3. b on a bridge above: nothing
	dm = got.dm
	drive(10, 300, mps, 1)
	if got.dm != dm {
		t.Errorf("member on another layer added %d", got.dm-dm)
	}
	dm = got.dm
	// pushes: both members, protocol 5, at most every party_week_push_s
	pa, pb5, ps := weeksOf(a.sink.take()), weeksOf(b.sink.take()), weeksOf(stranger.sink.take())
	if len(pa) == 0 || len(pb5) == 0 || len(ps) != 0 {
		t.Fatalf("pushes a %d b %d stranger %d", len(pa), len(pb5), len(ps))
	}
	secs := 40 / float64(shared.SendHz) // 40 ticks so far
	if most := int(secs/float64(shared.PartyWeekPushS)) + 1; len(pa) > most {
		t.Errorf("%d pushes in %.0f s", len(pa), secs)
	}
	// after party_week_push_s the grown total goes out
	e.clk.Add(shared.PartyWeekPushS * time.Second)
	e.h.Tick(e.clk.Now())
	if last := weeksOf(a.sink.take()); len(last) != 1 || last[0].Week != uint32(wk) || last[0].Dm != uint64(dm) {
		t.Errorf("push after party_week_push_s %+v, want %d", last, dm)
	}
	// written after party_week_flush_s, and read again by a fresh hub (restart)
	e.clk.Add(shared.PartyWeekFlushS * time.Second)
	e.h.Tick(e.clk.Now())
	if v, _ := e.h.store.PartyWeek(code, wk); v != dm {
		t.Errorf("stored %d, want %d", v, dm)
	}
	h2 := New(e.h.store, &zeroRand{}, e.h.log)
	if w := h2.week(string(code), e.clk.Now()); w.dm != dm {
		t.Errorf("after restart %d", w.dm)
	}
	// Flush writes what is pending
	drive(5, 400, mps, 0)
	e.h.Flush()
	if v, _ := e.h.store.PartyWeek(code, wk); v != got.dm {
		t.Errorf("after Flush %d, want %d", v, got.dm)
	}
	// next Monday: from zero
	_, _, end := rules.Week(e.clk.Now().Unix())
	e.clk.Add(time.Unix(end+1, 0).Sub(e.clk.Now()))
	b.sink.take()
	b.join(0, code)
	if w := weeksOf(b.sink.take()); len(w) != 1 || w[0].Week != uint32(wk+1) || w[0].Dm != 0 {
		t.Errorf("next week: %+v", w)
	}
}
