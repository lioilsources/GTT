package bots

// Race mode of coopbots (specs/coop.md v8 "Závody", Prompts/10 chapter 10): bot 0 announces a race
// on track 0 of the city, the others enter it from RaceOpen; everyone stands on the grid, reports
// ready, and from T0 drives a circle as long as the lap (the bots have no city packs), sending the
// checkpoints in time. It measures the data budget of a race with 8 people.

import (
	"math"

	"coop/internal/pb"
	"coop/internal/shared"
)

// RaceBot is the race state of one bot (Bot.Race != nil turns the race mode on).
type RaceBot struct {
	Announce bool // this bot announces the race (bot 0)
	Laps     uint32

	lenDm, ncp     uint32
	cx, cy, radius float64
	id             uint32
	t0             int64
	entered        bool
	readySent      bool
	lap, cp        uint32
	finished       bool
	announced      bool
	joinSent       bool
	over           bool // RaceEnd came: no more checkpoints
	s              float64
	moved          bool

	// counters
	Opens, Fields, States, Ends, Refusals int
	Order                                 []uint32
	FieldSize                             int
	FinishMs                              int64
}

// raceTrack: lap length in the middle of the band of track 0's kind and a checkpoint every 150 m.
func (r *RaceBot) setup(city int) {
	c := shared.Cities[city]
	band := shared.RaceLenM["short"]
	if len(c.RaceKinds) > 0 {
		band = shared.RaceLenM[c.RaceKinds[0]]
	}
	r.lenDm = uint32((band[0] + band[1]) / 2 * 10)
	r.ncp = max(1, r.lenDm/uint32(shared.RaceCpEveryM*10))
	r.radius = float64(r.lenDm) / 10 / (2 * math.Pi)
	if r.Laps == 0 {
		r.Laps = 2
	}
}

func (b *Bot) raceStep(nowMs int64) [][]byte {
	r := b.Race
	var out [][]byte
	if r.lenDm == 0 {
		r.setup(b.City)
		s := shared.Cities[b.City].Spots[0]
		r.cx, r.cy = float64(s.XDm)/10, float64(s.YDm)/10
		if b.At != nil {
			r.cx, r.cy = b.At[0], b.At[1]
		}
	}
	if !b.Joined {
		r.place(b, -float64(1+b.N/2)*shared.RaceGridRowM)
		return nil
	}
	if r.Announce && !r.announced && nowMs-b.joinedAt() >= 3000 {
		r.announced, r.entered = true, true
		out = append(out, b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_RaceNew{RaceNew: &pb.RaceNew{
			Track: 0, Laps: r.Laps, Fp: 12345, Tier: uint32(b.N % 5), Ncp: r.ncp, LenDm: r.lenDm}}}))
	}
	if r.id != 0 && !r.entered && !r.joinSent {
		r.joinSent = true
		out = append(out, b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_RaceJoin{RaceJoin: &pb.RaceJoin{Race: r.id, Fp: 12345, Tier: uint32(b.N % 5)}}}))
	}
	// where on the circle: behind the line on the grid before T0, then s = speed · t
	speed := 18 + float64(b.N%8)*1.5
	if !r.moved {
		r.s = -float64(1+b.N/2) * shared.RaceGridRowM
	}
	b.speed = 0
	if r.id != 0 && r.t0 != 0 && nowMs >= r.t0 && !r.finished && !r.over {
		r.s, r.moved = -float64(1+b.N/2)*shared.RaceGridRowM+speed*float64(nowMs-r.t0)/1000, true
		b.speed = speed
	}
	s := r.s
	if r.id != 0 && r.entered && !r.readySent && r.t0 != 0 && nowMs >= r.t0-(shared.RaceGatherS-5)*1000 {
		r.readySent = true
		out = append(out, b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_RaceReady{RaceReady: &pb.RaceReady{Race: r.id}}}))
	}
	lapM := float64(r.lenDm) / 10
	if b.speed > 0 {
		// checkpoints passed by now, in order
		for !r.finished {
			next := r.cp + 1
			lap := r.lap
			at := float64(next) * lapM / float64(r.ncp)
			if next >= r.ncp {
				next, at = 0, lapM
			}
			if s < float64(lap)*lapM+at {
				break
			}
			ms := uint32(nowMs - r.t0)
			out = append(out, b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_RaceCp{RaceCp: &pb.RaceCp{Race: r.id, Lap: lap, Cp: next, Ms: ms}}}))
			r.cp = next
			if next == 0 {
				r.lap++
				if r.lap == r.Laps {
					r.finished, r.FinishMs = true, int64(ms)
				}
			}
		}
	}
	r.place(b, s)
	return out
}

// place puts the bot at distance s along the circle (counter-clockwise from the line).
func (r *RaceBot) place(b *Bot, s float64) {
	a := s / r.radius
	b.x, b.y = r.cx+r.radius*math.Cos(a), r.cy+r.radius*math.Sin(a)
	b.heading = math.Atan2(-math.Sin(a), math.Cos(a)) // tangent (heading from north, clockwise)
}

func (b *Bot) joinedAt() int64 {
	if b.joinedMs == 0 {
		return math.MaxInt64 / 2
	}
	return b.joinedMs
}

func (b *Bot) raceReceive(m *pb.ServerMsg) {
	r := b.Race
	switch x := m.Body.(type) {
	case *pb.ServerMsg_RaceOpen:
		r.Opens++
		if r.id == 0 || r.id == x.RaceOpen.Race {
			r.id, r.t0 = x.RaceOpen.Race, int64(x.RaceOpen.StartMs)
		}
	case *pb.ServerMsg_RaceField:
		r.Fields++
		r.FieldSize = len(x.RaceField.Racers)
		for _, rc := range x.RaceField.Racers {
			if rc.Slot == b.Slot && rc.Slot != 0 {
				r.entered = true
			}
		}
	case *pb.ServerMsg_RaceState:
		r.States++
	case *pb.ServerMsg_RaceEnd:
		r.Ends++
		r.over = true
		r.Order = x.RaceEnd.Order
	case *pb.ServerMsg_RaceRefuse:
		r.Refusals++
	}
}
