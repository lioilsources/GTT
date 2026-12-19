// Package bots drives one test player of coopbots without any network or clock: the caller
// gives the time and carries the frames (specs/coop.md, docs/coop.md "Měření").
package bots

import (
	"math"
	"math/rand/v2"

	"google.golang.org/protobuf/proto"

	"coop/internal/pb"
	"coop/internal/rules"
	"coop/internal/shared"
)

// Bot is one simulated player.
type Bot struct {
	rng     *rand.Rand
	id, key []byte
	City    int
	Cluster bool // circles the current meetup landmark instead of roaming between spots
	// S3 (specs/coop.md v5): also leaves a result, a sign and its trace (TracePart every trace_part_s).
	S3 bool
	// At (metres) makes the bot circle this point (radius 60 m) instead of roaming; nil = off.
	At *[2]float64
	// S5 (specs/coop.md v7 "Srazy"): Park stands still on a small ring around the meetup landmark
	// (or At) instead of circling, posing at idle_send_hz; Shoot sends one MeetShot once parked
	// (with At: the meetup candidate nearest to it); Party joins this crew (6 bytes) and drives at a
	// common speed close behind the other bots of the run (a convoy for the crew week).
	Park, Shoot bool
	Party       []byte
	CrewSpeed   float64 // m/s of the crew bots (0 = 12)
	N           int     // bot number in the run (ring slot, convoy order)
	// Race (specs/coop.md v8): race mode, see race.go; nil = off.
	Race *RaceBot

	x, y, heading, speed float64
	target               int
	phase                float64
	seq                  uint32
	nextSignalMs         int64

	Welcomed, Joined bool
	Refused          pb.RefuseReason
	Slot             uint32
	PeersSeen        map[uint32]bool
	RxMsgs, RxBytes  int64
	TxMsgs, TxBytes  int64
	PosesIn          int64
	// S3 counters
	ResultSent, NoteSent bool
	TraceParts           int
	BoardsIn, NotesIn    int
	TracesIn             int
	// S5 counters
	ShotSent     bool
	ShotsIn      int
	PartyWeekDm  uint64
	PartyWeeksIn int
	parkedMs     int64
	lined        bool
	lastPoseMs   int64

	joinedMs   int64
	part       []rules.TraceSample // samples of the part being filled (T from the part start)
	partAt     int64               // unix ms of the first sample of the part
	lastSample int64               // unix ms of the last sample sent or kept (0 = none)
}

// New makes bot number n of the run.
func New(seed uint64, n int, city int, cluster bool) *Bot {
	r := rand.New(rand.NewPCG(seed, uint64(n)))
	b := &Bot{rng: r, id: make([]byte, 16), key: make([]byte, 32), City: city, Cluster: cluster, PeersSeen: map[uint32]bool{}, N: n}
	for i := range b.id {
		b.id[i] = byte(r.Uint32())
	}
	for i := range b.key {
		b.key[i] = byte(r.Uint32())
	}
	c := shared.Cities[city]
	s := c.Spots[r.IntN(len(c.Spots))]
	b.x, b.y = float64(s.XDm)/10, float64(s.YDm)/10
	b.target = r.IntN(len(c.Spots))
	b.speed = 9 + r.Float64()*6
	b.phase = r.Float64() * 2 * math.Pi
	return b
}

func (b *Bot) frame(m *pb.ClientMsg) []byte {
	f, _ := proto.Marshal(m)
	b.TxMsgs++
	b.TxBytes += int64(len(f))
	return f
}

// Start returns Hello and Join.
func (b *Bot) Start() [][]byte {
	name := &pb.Name{Adj: uint32(b.rng.IntN(shared.NameAdjectives)), Noun: uint32(b.rng.IntN(shared.NameNouns)), Num: uint32(1 + b.rng.IntN(shared.NameNumMax))}
	look := &pb.Look{Car: uint32(b.rng.IntN(len(shared.Cars))), Paint: uint32(b.rng.IntN(8))}
	return [][]byte{
		b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_Hello{Hello: &pb.Hello{Protocol: shared.Protocol, Id: b.id, Key: b.key, Name: name, Look: look}}}),
		b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_Join{Join: &pb.Join{City: uint32(b.City), Party: b.Party}}}),
	}
}

// meetCentre: the point the bot circles or parks at and the meetup landmark index near it (-1 =
// none): At with the candidate nearest to it, else the current or next meetup landmark.
func (b *Bot) meetCentre(nowMs int64) (cx, cy float64, lm int) {
	c := shared.Cities[b.City]
	if b.At != nil {
		cx, cy, lm = b.At[0], b.At[1], -1
		best := math.Inf(1)
		for _, i := range c.Meet {
			l := c.Landmarks[i]
			if d := math.Hypot(float64(l.XDm)/10-cx, float64(l.YDm)/10-cy); d < best {
				best, lm = d, i
			}
		}
		return cx, cy, lm
	}
	m := rules.MeetAt(c.ID, nowMs/1000, len(c.Meet), shared.MeetMin, shared.MeetNoticeMin)
	l := c.Landmarks[c.Meet[m.Pick]]
	return float64(l.XDm) / 10, float64(l.YDm) / 10, c.Meet[m.Pick]
}

// Step moves the bot by dt seconds at unix time nowMs and returns its frames (a pose, sometimes
// a signal). Call it send_hz times a second.
func (b *Bot) Step(nowMs int64, dt float64) [][]byte {
	c := shared.Cities[b.City]
	var out [][]byte
	if b.Joined && b.joinedMs == 0 {
		b.joinedMs = nowMs
	}
	if b.Race != nil {
		out = append(out, b.raceStep(nowMs)...)
	} else if b.Park && (b.At != nil || len(c.Meet) > 0) {
		// S5: stand on a ring of 18 m around the landmark, one slot per bot, pose at idle_send_hz
		cx, cy, lm := b.meetCentre(nowMs)
		a := float64(b.N) * 2 * math.Pi / 7
		b.x, b.y, b.heading, b.speed = cx+18*math.Cos(a), cy+18*math.Sin(a), math.Atan2(-math.Cos(a), -math.Sin(a)), 0 // facing the landmark
		if b.parkedMs == 0 && b.Joined {
			b.parkedMs = nowMs
		}
		on := b.At != nil || rules.MeetAt(c.ID, nowMs/1000, len(c.Meet), shared.MeetMin, shared.MeetNoticeMin).Phase == "on"
		if b.Shoot && on && !b.ShotSent && lm >= 0 && b.parkedMs != 0 && nowMs-b.parkedMs >= 3000 {
			b.ShotSent = true
			out = append(out, b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_MeetShot{MeetShot: &pb.MeetShot{Landmark: uint32(lm)}}}))
		}
		if nowMs-b.lastPoseMs < 1000/shared.IdleSendHz {
			return out
		}
	} else if b.At != nil || (b.Cluster && len(c.Meet) > 0) {
		cx, cy, _ := b.meetCentre(nowMs)
		if b.Party != nil {
			b.speed = 12 // one speed for the crew, the bots stay in a line
			if b.CrewSpeed > 0 {
				b.speed = b.CrewSpeed
			}
			if !b.lined {
				b.lined, b.phase = true, -float64(b.N)*0.25 // 15 m apart on the 60 m circle
			}
		}
		b.phase += dt * b.speed / 60
		nx := cx + 60*math.Cos(b.phase)
		ny := cy + 60*math.Sin(b.phase)
		b.heading = math.Atan2(nx-b.x, ny-b.y)
		b.x, b.y = nx, ny
	} else {
		t := c.Spots[b.target]
		dx, dy := float64(t.XDm)/10-b.x, float64(t.YDm)/10-b.y
		d := math.Hypot(dx, dy)
		step := b.speed * dt
		if d <= step {
			b.x, b.y = float64(t.XDm)/10, float64(t.YDm)/10
			b.target = b.rng.IntN(len(c.Spots))
		} else {
			b.x += dx / d * step
			b.y += dy / d * step
			b.heading = math.Atan2(dx, dy)
		}
	}
	b.seq++
	b.lastPoseMs = nowMs
	h := math.Mod(b.heading/(2*math.Pi)+1, 1) * 1024
	out = append(out, b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_Pose{Pose: &pb.Pose{
		Seq: b.seq, TMs: uint32(nowMs) & 0xFFFF, XDm: int32(math.Round(b.x * 10)), YDm: int32(math.Round(b.y * 10)),
		Heading: uint32(h) & 1023, SpeedCms: int32(b.speed * 100), Flags: uint32(pb.PoseFlag_POSE_FLAG_LIGHTS),
	}}}))
	if b.Joined && nowMs >= b.nextSignalMs && b.Race == nil {
		if b.nextSignalMs != 0 {
			kinds := []pb.SignalKind{pb.SignalKind_SIGNAL_HELLO, pb.SignalKind_SIGNAL_THANKS, pb.SignalKind_SIGNAL_NICE, pb.SignalKind_SIGNAL_FOLLOW_ME}
			out = append(out, b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_Signal{Signal: &pb.Signal{Kind: kinds[b.rng.IntN(len(kinds))]}}}))
		}
		b.nextSignalMs = nowMs + 20000 + b.rng.Int64N(40000)
	}
	if b.S3 && b.Joined {
		out = append(out, b.stepS3(nowMs, uint32(h)&1023)...)
	}
	return out
}

// stepS3: a result after 6 s, a sign after 3 s (at the car), trace samples at trace_hz and a
// TracePart every trace_part_s (specs/coop.md v5).
func (b *Bot) stepS3(nowMs int64, heading uint32) [][]byte {
	var out [][]byte
	c := shared.Cities[b.City]
	if b.joinedMs == 0 {
		b.joinedMs = nowMs
	}
	x, y := int32(math.Round(b.x*10)), int32(math.Round(b.y*10))
	if !b.NoteSent && nowMs-b.joinedMs >= 3000 {
		b.NoteSent = true
		kinds := []pb.NoteKind{pb.NoteKind_NOTE_MEET, pb.NoteKind_NOTE_VIEW, pb.NoteKind_NOTE_TRAM, pb.NoteKind_NOTE_BUMPY}
		out = append(out, b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_NotePut{NotePut: &pb.NotePut{Kind: kinds[b.rng.IntN(len(kinds))], XDm: x, YDm: y}}}))
	}
	if !b.ResultSent && nowMs-b.joinedMs >= 6000 {
		b.ResultSent = true
		best, bd := -1, math.Inf(1)
		for i, s := range c.Spots {
			if s.Minigame < 0 {
				continue
			}
			if d := math.Hypot(float64(s.XDm)/10-b.x, float64(s.YDm)/10-b.y); d < bd {
				best, bd = i, d
			}
		}
		if best >= 0 {
			out = append(out, b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_Result{Result: &pb.Result{
				Spot: uint32(best), Stars: uint32(1 + b.rng.IntN(3)), Score: int32(50 + b.rng.IntN(200)), Ms: uint32(60000 + b.rng.IntN(60000)), Seed: b.rng.Uint32(),
			}}}))
		}
	}
	every := int64(1000 / shared.TraceHz)
	if b.lastSample != 0 && nowMs-b.lastSample < every {
		return out
	}
	if len(b.part) == 0 {
		b.partAt = nowMs
	}
	b.part = append(b.part, rules.TraceSample{T: (nowMs - b.partAt) / 100, X: x, Y: y, Heading: heading})
	gap := int64(0)
	if b.lastSample != 0 && len(b.part) == 1 {
		gap = (nowMs - b.lastSample) / 100
	}
	if len(b.part) == 1 {
		b.part[0].T = -gap // remember the gap of this part in the first sample until it is sent
	}
	b.lastSample = nowMs
	if nowMs-b.partAt >= shared.TracePartS*1000 || len(b.part) >= shared.TracePartMax {
		g := -b.part[0].T
		b.part[0].T = 0
		px, py, ph, pl, d := rules.EncodeTrace(b.part)
		out = append(out, b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_TracePart{TracePart: &pb.TracePart{GapDs: uint32(max(0, g)), XDm: px, YDm: py, Heading: ph, Layer: pl, D: d}}}))
		b.TraceParts++
		b.part = b.part[:0]
	}
	return out
}

// Ping is the keep-alive frame (every ping_s).
func (b *Bot) Ping(nowMs int64) []byte {
	return b.frame(&pb.ClientMsg{Body: &pb.ClientMsg_Ping{Ping: &pb.Ping{TMs: uint32(nowMs)}}})
}

// Receive counts a frame from the server.
func (b *Bot) Receive(f []byte) {
	b.RxMsgs++
	b.RxBytes += int64(len(f))
	var m pb.ServerMsg
	if proto.Unmarshal(f, &m) != nil {
		return
	}
	if b.Race != nil {
		b.raceReceive(&m)
	}
	switch x := m.Body.(type) {
	case *pb.ServerMsg_Welcome:
		b.Welcomed = true
	case *pb.ServerMsg_Room:
		b.Joined, b.Slot = true, x.Room.Slot
	case *pb.ServerMsg_Refused:
		b.Refused = x.Refused.Reason
	case *pb.ServerMsg_Board:
		b.BoardsIn++
	case *pb.ServerMsg_Notes:
		b.NotesIn++
	case *pb.ServerMsg_Traces:
		b.TracesIn++
	case *pb.ServerMsg_MeetShotGo:
		b.ShotsIn++
	case *pb.ServerMsg_PartyWeek:
		b.PartyWeeksIn++
		b.PartyWeekDm = x.PartyWeek.Dm
	case *pb.ServerMsg_Poses:
		for _, p := range x.Poses.Poses {
			b.PeersSeen[p.Slot] = true
			b.PosesIn++
		}
	}
}
