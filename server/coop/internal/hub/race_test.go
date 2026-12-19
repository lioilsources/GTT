package hub

import (
	"fmt"
	"sort"
	"testing"
	"time"

	"coop/internal/pb"
	"coop/internal/shared"
)

const (
	tLen = 25000 // lap length in dm, within race.len_m.short of nyc track 0
	tNcp = 10
	tFp  = 777
)

func (c *client) raceNew(collisions bool) {
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceNew{RaceNew: &pb.RaceNew{Track: 0, Laps: 2, Collisions: collisions, Fp: tFp, Tier: 1, Ncp: tNcp, LenDm: tLen}}})
}

func (c *client) raceJoin(id, fp, tier uint32) {
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceJoin{RaceJoin: &pb.RaceJoin{Race: id, Fp: fp, Tier: tier}}})
}

func (c *client) raceReady(id uint32) {
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceReady{RaceReady: &pb.RaceReady{Race: id}}})
}

func (c *client) raceCp(id, lap, cp, ms uint32) {
	c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceCp{RaceCp: &pb.RaceCp{Race: id, Lap: lap, Cp: cp, Ms: ms}}})
}

func raceOf[T any](ms []*pb.ServerMsg, get func(*pb.ServerMsg) T, zero func(T) bool) []T {
	var out []T
	for _, m := range ms {
		if v := get(m); !zero(v) {
			out = append(out, v)
		}
	}
	return out
}

func opens(ms []*pb.ServerMsg) []*pb.RaceOpen {
	return raceOf(ms, (*pb.ServerMsg).GetRaceOpen, func(v *pb.RaceOpen) bool { return v == nil })
}

func fields(ms []*pb.ServerMsg) []*pb.RaceField {
	return raceOf(ms, (*pb.ServerMsg).GetRaceField, func(v *pb.RaceField) bool { return v == nil })
}

func refuses(ms []*pb.ServerMsg) []*pb.RaceRefuse {
	return raceOf(ms, (*pb.ServerMsg).GetRaceRefuse, func(v *pb.RaceRefuse) bool { return v == nil })
}

func states(ms []*pb.ServerMsg) []*pb.RaceState {
	return raceOf(ms, (*pb.ServerMsg).GetRaceState, func(v *pb.RaceState) bool { return v == nil })
}

func ends(ms []*pb.ServerMsg) []*pb.RaceEnd {
	return raceOf(ms, (*pb.ServerMsg).GetRaceEnd, func(v *pb.RaceEnd) bool { return v == nil })
}

// people: n clients of protocol 6 in city 0 (one room), each from its own address.
func (e *env) people(n int, from byte) []*client {
	var out []*client
	for i := 0; i < n; i++ {
		out = append(out, e.online(fmt.Sprintf("10.0.0.%d", int(from)+i), from+byte(i)))
	}
	return out
}

// advance moves the fake clock by d in hub ticks.
func (e *env) advance(d time.Duration) {
	for end := e.clk.Now().Add(d); e.clk.Now().Before(end); {
		e.tick()
	}
}

func drain(cs ...*client) {
	for _, c := range cs {
		c.sink.take()
	}
}

// A race in a room: everyone of protocol 6 gets the offer, an older client does not; a second
// announcement in the room gets RACE_REFUSE_BUSY with the running race (Z14).
func TestRaceOpenAndBusy(t *testing.T) {
	e := newEnv(t)
	ps := e.people(2, 1)
	old := e.connect("10.0.1.1", 50)
	old.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Hello{Hello: &pb.Hello{Protocol: 5, Id: old.id, Key: make([]byte, 32), Name: &pb.Name{Num: 1}}}})
	old.join(0, nil)
	drain(old)
	ps[0].raceNew(false)
	now := e.clk.Now().UnixMilli()
	for _, c := range ps {
		o := opens(c.sink.take())
		if len(o) != 1 || o[0].Phase != pb.RacePhase_RACE_OPEN || o[0].From != ps[0].s.slot || o[0].Laps != 2 ||
			int64(o[0].StartMs) != now+(shared.RaceOfferS+shared.RaceGatherS)*1000 || o[0].People != 1 {
			t.Fatalf("slot %d: %+v", c.s.slot, o)
		}
	}
	if o := opens(old.sink.take()); len(o) != 0 {
		t.Errorf("protocol 5 got the offer")
	}
	ps[1].raceNew(true)
	got := ps[1].sink.take()
	if r := refuses(got); len(r) != 1 || r[0].Reason != pb.RaceRefuseReason_RACE_REFUSE_BUSY {
		t.Fatalf("second RaceNew: %+v", r)
	}
	if o := opens(got); len(o) != 1 || o[0].Collisions {
		t.Errorf("busy without the running race: %+v", o)
	}
	// who comes into the room while it lasts sees it
	late := e.connect("10.0.1.2", 60)
	late.hello()
	late.join(0, nil)
	if o := opens(late.sink.take()); len(o) != 1 {
		t.Errorf("late joiner: %+v", o)
	}
	if e.h.Races() != 1 {
		t.Errorf("races %d", e.h.Races())
	}
}

// Alone in the room the offer is skipped: gather at once, T0 = now + gather_s, computer drivers fill.
func TestRaceAloneSkipsTheOffer(t *testing.T) {
	e := newEnv(t)
	a := e.people(1, 1)[0]
	a.raceNew(false)
	got := a.sink.take()
	o := opens(got)
	if len(o) != 1 || o[0].Phase != pb.RacePhase_RACE_GATHER || int64(o[0].StartMs) != e.clk.Now().UnixMilli()+shared.RaceGatherS*1000 {
		t.Fatalf("alone: %+v", o)
	}
	f := fields(got)
	if len(f) != 1 || len(f[0].Racers) != 1 || f[0].Ai != shared.RaceField-1 || f[0].Level != 2 {
		t.Fatalf("field: %+v", f)
	}
}

// Entries: the ninth person gets RACE_REFUSE_FULL, another pack RACE_REFUSE_PACK, a blocked
// meeting RACE_REFUSE_FULL too; after the entries close RACE_REFUSE_CLOSED.
func TestRaceFullPackBlockClosed(t *testing.T) {
	e := newEnv(t)
	ps := e.people(11, 1)
	ps[0].raceNew(false)
	id := opens(ps[0].sink.take())[0].Race
	// ps[10] blocks ps[0] (the announcer): its entry looks full
	ps[10].msg(&pb.ClientMsg{Body: &pb.ClientMsg_Block{Block: &pb.Block{Id: ps[0].id, On: true}}})
	drain(ps...)
	ps[10].raceJoin(id, tFp, 0)
	if r := refuses(ps[10].sink.take()); len(r) != 1 || r[0].Reason != pb.RaceRefuseReason_RACE_REFUSE_FULL {
		t.Fatalf("blocked: %+v", r)
	}
	ps[1].raceJoin(id, tFp+1, 0)
	if r := refuses(ps[1].sink.take()); len(r) != 1 || r[0].Reason != pb.RaceRefuseReason_RACE_REFUSE_PACK {
		t.Fatalf("pack: %+v", r)
	}
	for i := 1; i < 8; i++ {
		ps[i].raceJoin(id, tFp, uint32(i%5))
	}
	f := fields(ps[0].sink.take())
	if len(f) != 7 || len(f[6].Racers) != 8 {
		t.Fatalf("fields after 7 joins: %d, %+v", len(f), f[len(f)-1])
	}
	ps[8].raceJoin(id, tFp, 0)
	if r := refuses(ps[8].sink.take()); len(r) != 1 || r[0].Reason != pb.RaceRefuseReason_RACE_REFUSE_FULL {
		t.Fatalf("ninth: %+v", r)
	}
	drain(ps...)
	e.advance(shared.RaceOfferS * time.Second)
	ps[9].raceJoin(id, tFp, 0)
	if r := refuses(ps[9].sink.take()); len(r) != 1 || r[0].Reason != pb.RaceRefuseReason_RACE_REFUSE_CLOSED {
		t.Fatalf("closed: %+v", r)
	}
	// the gather: eight people, no computer driver, level from the lower median of the tiers
	f = fields(ps[3].sink.take())
	if len(f) != 1 || f[0].Ai != 0 || len(f[0].Racers) != 8 {
		t.Fatalf("gather field: %+v", f)
	}
}

// Grid order = arrival order on the grid; whoever is not standing at the lights gets the next free
// slot; computer drivers stand behind the people. Racers get each other's poses at the full rate
// at any distance once the field is set.
func TestRaceGridOrderAndFullRatePoses(t *testing.T) {
	e := newEnv(t)
	ps := e.people(3, 1)
	ps[0].raceNew(false)
	id := opens(ps[0].sink.take())[0].Race
	ps[1].raceJoin(id, tFp, 2)
	ps[2].raceJoin(id, tFp, 0)
	e.advance(shared.RaceOfferS * time.Second)
	drain(ps...)
	ps[2].raceReady(id)
	ps[0].raceReady(id)
	f := fields(ps[1].sink.take())
	if len(f) != 2 {
		t.Fatalf("grid fields: %d", len(f))
	}
	last := f[1]
	if last.Racers[2].Grid != 0 || last.Racers[0].Grid != 1 || last.Racers[1].Grid != -1 || last.Ai != 5 || last.Level != 2 {
		t.Fatalf("grid after ready: %+v", last)
	}
	// far apart (over aoi_m): the racers still see each other, every tick
	ps[0].pose(0, 0)
	ps[1].pose(shared.AoiM*3, 0)
	ps[2].pose(-shared.AoiM*3, 0)
	drain(ps...)
	e.tick()
	if p := posesOf(ps[0].sink.take()); p[ps[1].s.slot] == nil || p[ps[2].s.slot] == nil {
		t.Fatalf("racers far apart: %+v", p)
	}
	e.advance((shared.RaceGatherS - shared.RaceLightsS) * time.Second)
	f = fields(ps[1].sink.take())
	if len(f) != 1 || f[0].Racers[1].Grid != 2 {
		t.Fatalf("lights field: %+v", f)
	}
}

// The run: checkpoints in order, two laps, the order of the people in RaceEnd and the track
// records (RaceEnd.record, Board.races); a lap faster than len / max_speed is out of bounds (dnf).
func TestRaceRunEndAndRecords(t *testing.T) {
	e := newEnv(t)
	ps := e.people(3, 1)
	ps[0].raceNew(false)
	o := opens(ps[0].sink.take())[0]
	id, t0 := o.Race, int64(o.StartMs)
	ps[1].raceJoin(id, tFp, 1)
	ps[2].raceJoin(id, tFp, 1)
	e.advance(time.Duration(t0-e.clk.Now().UnixMilli()) * time.Millisecond)
	drain(ps...)
	type ev struct {
		c  *client
		st uint32
		ms uint32
	}
	var evs []ev
	for step := uint32(1); step <= 2*tNcp; step++ {
		evs = append(evs, ev{ps[1], step, 50000 * step / tNcp}, ev{ps[0], step, 60000 * step / tNcp})
	}
	sort.Slice(evs, func(i, j int) bool { return evs[i].ms < evs[j].ms })
	for _, v := range evs {
		for e.clk.Now().UnixMilli() < t0+int64(v.ms) {
			e.tick()
		}
		v.c.raceCp(id, (v.st-1)/tNcp, v.st%tNcp, uint32(e.clk.Now().UnixMilli()-t0))
	}
	got := ps[2].sink.take()
	if len(states(got)) == 0 {
		t.Fatalf("no RaceState")
	}
	// ps[2] gives up during the run: last
	ps[2].msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceLeave{RaceLeave: &pb.RaceLeave{Race: id}}})
	got = ps[0].sink.take()
	en := ends(got)
	if len(en) != 1 {
		e.advance(time.Second)
		en = ends(ps[0].sink.take())
	}
	if len(en) != 1 {
		t.Fatalf("no RaceEnd")
	}
	if want := []uint32{1, 0, 2}; fmt.Sprint(en[0].Order) != fmt.Sprint(want) {
		t.Errorf("order %v, want %v", en[0].Order, want)
	}
	rec := en[0].Record
	if rec == nil || rec.All == nil || rec.Day == nil || string(rec.All.Id) != string(ps[1].id) || rec.All.Ms == 0 || rec.All.LapMs == 0 {
		t.Fatalf("record: %+v", rec)
	}
	ps[0].msg(&pb.ClientMsg{Body: &pb.ClientMsg_BoardGet{}})
	var b *pb.Board
	for _, m := range ps[0].sink.take() {
		if m.GetBoard() != nil {
			b = m.GetBoard()
		}
	}
	if b == nil || len(b.Races) != 1 || b.Races[0].Track != 0 || b.Races[0].All.Ms != rec.All.Ms {
		t.Fatalf("board races: %+v", b)
	}
	// results closed by everyone (RaceLeave in done) frees the room: a new race can be announced
	for _, c := range ps {
		c.msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceLeave{RaceLeave: &pb.RaceLeave{Race: id}}})
	}
	if e.h.Races() != 0 {
		t.Fatalf("race kept after everyone left the results")
	}
}

// Bounds: a lap faster than len / max_speed, a checkpoint out of order and a clock far from the
// server's put the racer out (dnf); a rematch in phase done replaces the finished race.
func TestRaceBoundsAndRematch(t *testing.T) {
	e := newEnv(t)
	ps := e.people(2, 1)
	ps[0].raceNew(false)
	o := opens(ps[0].sink.take())[0]
	id, t0 := o.Race, int64(o.StartMs)
	ps[1].raceJoin(id, tFp, 1)
	e.advance(time.Duration(t0-e.clk.Now().UnixMilli()) * time.Millisecond)
	e.advance(5 * time.Second)
	drain(ps...)
	ms := uint32(e.clk.Now().UnixMilli() - t0)
	ps[0].raceCp(id, 0, 2, ms) // skips checkpoint 1
	ps[1].raceCp(id, 0, 1, ms+uint32(shared.RaceClockTolMs)+500)
	e.advance(time.Second)
	st := states(ps[0].sink.take())
	if len(st) == 0 {
		t.Fatalf("no state")
	}
	rows := st[len(st)-1].Rows
	if rows[0].Out != pb.RaceOut_RACE_OUT_DNF || rows[1].Out != pb.RaceOut_RACE_OUT_DNF {
		t.Fatalf("bounds: %+v", rows)
	}
	// both out: everyone settled → done → RaceEnd
	if en := ends(ps[1].sink.take()); len(en) != 1 {
		t.Fatalf("no RaceEnd after both out")
	}
	ps[1].raceNew(true)
	o2 := opens(ps[0].sink.take())
	if len(o2) != 2 || o2[0].Race != id || o2[0].Phase != pb.RacePhase_RACE_NONE {
		t.Fatalf("finished race not freed: %+v", o2)
	}
	if o := o2[1:]; o[0].Race == id || !o[0].Collisions {
		t.Fatalf("rematch: %+v", o)
	}
}

// A racer who drops out during the run is out (away) after race.away_s; one who comes back sooner
// gets the field and the progress again.
func TestRaceAwayAndBack(t *testing.T) {
	e := newEnv(t)
	ps := e.people(3, 1)
	ps[0].raceNew(false)
	o := opens(ps[0].sink.take())[0]
	id, t0 := o.Race, int64(o.StartMs)
	ps[1].raceJoin(id, tFp, 1)
	ps[2].raceJoin(id, tFp, 1)
	e.advance(time.Duration(t0-e.clk.Now().UnixMilli()) * time.Millisecond)
	ps[1].s.Close(e.clk.Now())
	ps[2].s.Close(e.clk.Now())
	e.advance(time.Second)
	back := e.connect("10.0.0.3", 3) // ps[2] again
	back.hello()
	back.join(0, nil)
	got := back.sink.take()
	if len(opens(got)) != 1 || len(fields(got)) != 1 || len(states(got)) != 1 {
		t.Fatalf("back: open %d field %d state %d", len(opens(got)), len(fields(got)), len(states(got)))
	}
	e.advance(shared.RaceAwayS * time.Second)
	st := states(ps[0].sink.take())
	if len(st) == 0 {
		t.Fatalf("no state")
	}
	rows := st[len(st)-1].Rows
	if rows[1].Out != pb.RaceOut_RACE_OUT_AWAY || rows[2].Out != pb.RaceOut_RACE_OUT_NONE {
		t.Fatalf("away: %+v", rows)
	}
}

// Derby: own damage only grows and at most once per dmg_rate_s; hits on computer drivers go to
// every racer with who hit; bad requests are dropped. Range checks of RaceNew.
func TestRaceDerbyAndRange(t *testing.T) {
	e := newEnv(t)
	ps := e.people(2, 1)
	drops := e.h.Stats.Drops[DropRange].Load()
	ps[0].msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceNew{RaceNew: &pb.RaceNew{Track: 99, Laps: 2, Fp: 1, Ncp: 5, LenDm: tLen}}})
	ps[0].msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceNew{RaceNew: &pb.RaceNew{Track: 0, Laps: 2, Fp: 1, Ncp: 5, LenDm: 100}}})
	ps[0].msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceNew{RaceNew: &pb.RaceNew{Track: 0, Laps: shared.RaceLapsMax + 1, Fp: 1, Ncp: 5, LenDm: tLen}}})
	if got := e.h.Stats.Drops[DropRange].Load() - drops; got != 3 || e.h.Races() != 0 {
		t.Fatalf("range drops %d, races %d", got, e.h.Races())
	}
	ps[0].raceNew(true)
	o := opens(ps[0].sink.take())[0]
	id, t0 := o.Race, int64(o.StartMs)
	ps[1].raceJoin(id, tFp, 0)
	e.advance(time.Duration(t0-e.clk.Now().UnixMilli())*time.Millisecond + shared.RaceDerbyGraceS*time.Second)
	drain(ps...)
	ms := uint32(e.clk.Now().UnixMilli() - t0)
	ps[1].msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceHit{RaceHit: &pb.RaceHit{Race: id, K: 0, Ms: ms, Dv: 80, By: 1}}})
	ps[0].msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceHit{RaceHit: &pb.RaceHit{Race: id, K: 1, Ms: ms, Dv: 60}}}) // was hit
	for _, c := range ps {
		var hs []*pb.RaceHit
		for _, m := range c.sink.take() {
			if h := m.GetRaceHit(); h != nil {
				hs = append(hs, h)
			}
		}
		if len(hs) != 2 || hs[0].By != 2 || hs[0].Dv != 80 || hs[1].By != 0 || hs[1].K != 1 {
			t.Fatalf("hit relay: %+v", hs)
		}
	}
	ps[0].msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceDmg{RaceDmg: &pb.RaceDmg{Race: id, Hp: 300}}})
	ps[0].msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceDmg{RaceDmg: &pb.RaceDmg{Race: id, Hp: 400}}}) // too soon
	e.advance(time.Duration(shared.RaceDerbyDmgRateS) * time.Second)
	ps[0].msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceDmg{RaceDmg: &pb.RaceDmg{Race: id, Hp: 200}}}) // lower
	e.advance(time.Second)
	st := states(ps[1].sink.take())
	if len(st) == 0 || st[len(st)-1].Rows[0].Hp != 300 {
		t.Fatalf("hp: %+v", st)
	}
	ps[0].msg(&pb.ClientMsg{Body: &pb.ClientMsg_RaceDmg{RaceDmg: &pb.RaceDmg{Race: id, Hp: uint32(shared.RaceDerbyHp)}}})
	e.advance(time.Second)
	st = states(ps[1].sink.take())
	if len(st) == 0 || st[len(st)-1].Rows[0].Out != pb.RaceOut_RACE_OUT_WRECKED {
		t.Fatalf("wrecked: %+v", st)
	}
}

// v9: INVITE_RACE carries the track (THING_RACE); only clients of protocol 6 get it, a landmark
// invitation of an older client still goes to everyone, a track out of the city list is dropped.
func TestRaceInvitation(t *testing.T) {
	e := newEnv(t)
	ps := e.people(2, 1)
	old := e.connect("10.0.1.1", 50)
	old.msg(&pb.ClientMsg{Body: &pb.ClientMsg_Hello{Hello: &pb.Hello{Protocol: 5, Id: old.id, Key: make([]byte, 32), Name: &pb.Name{Num: 1}}}})
	old.join(0, nil)
	for _, c := range []*client{ps[0], ps[1], old} {
		c.pose(0, 0)
	}
	drain(ps[0], ps[1], old)
	ps[0].signal(pb.SignalKind_SIGNAL_INVITE_RACE, 0, &pb.Thing{Kind: pb.ThingKind_THING_RACE, Index: 1})
	if got := ps[1].sink.take(); len(got) != 1 || got[0].GetSignal().GetSignal().GetThing().GetKind() != pb.ThingKind_THING_RACE {
		t.Fatalf("protocol 6 peer: %v", got)
	}
	if got := old.sink.take(); len(got) != 0 {
		t.Errorf("protocol 5 got a track invitation: %v", got)
	}
	e.clk.Add(shared.SignalMinMs * time.Millisecond)
	ps[0].signal(pb.SignalKind_SIGNAL_INVITE_RACE, old.s.slot, &pb.Thing{Kind: pb.ThingKind_THING_RACE, Index: 0})
	if got := old.sink.take(); len(got) != 0 {
		t.Errorf("direct track invitation reached protocol 5: %v", got)
	}
	e.clk.Add(shared.SignalMinMs * time.Millisecond)
	old.signal(pb.SignalKind_SIGNAL_INVITE_RACE, 0, &pb.Thing{Kind: pb.ThingKind_THING_LANDMARK, Index: 0})
	if got := ps[0].sink.take(); len(got) != 1 {
		t.Errorf("landmark invitation of an older client: %v", got)
	}
	drops := e.h.Stats.Drops[DropRange].Load()
	e.clk.Add(shared.SignalMinMs * time.Millisecond)
	ps[1].signal(pb.SignalKind_SIGNAL_INVITE_RACE, 0, &pb.Thing{Kind: pb.ThingKind_THING_RACE, Index: uint32(len(shared.Cities[0].RaceKinds))})
	if e.h.Stats.Drops[DropRange].Load() != drops+1 {
		t.Errorf("track out of the list not dropped")
	}
}
