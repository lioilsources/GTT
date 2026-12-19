// Package hub is the Spolu relay (specs/coop.md v7): identities, city rooms with instances, poses
// sent to the area of interest, template signals, parties, contacts, records, signs, traces, games
// together (S4), the meetup photo and crew weeks (S5) and the server limits. It knows no
// network and no clock: the web layer feeds it frames and the time, tests do the same.
package hub

import (
	"crypto/sha256"
	"errors"
	"io"
	"log/slog"
	"math"
	"sort"
	"sync"
	"sync/atomic"
	"time"

	"google.golang.org/protobuf/proto"

	"coop/internal/pb"
	"coop/internal/rules"
	"coop/internal/schema"
	"coop/internal/shared"
	"coop/internal/store"
)

// Sink takes the frames for one connection. Send must not block; false means the connection is
// too slow and is closed.
type Sink interface {
	Send(frame []byte) bool
	Close()
}

// ErrFull: too many connections from one address (the caller answers REFUSE_FULL).
var ErrFull = errors.New("hub: too many connections from this address")

// Drop reasons counted in Stats.
const (
	DropSize = iota
	DropRate
	DropParse
	DropBounds
	DropSpeed
	DropSeq
	DropSignal
	DropRange
	DropOrder
	DropSoon  // S3: a result, sign or query sooner than its tuning interval
	DropMatch // S4: a match message that does not fit the match (seat, ply, state)
	nDrops
)

var dropNames = [nDrops]string{"size", "rate", "parse", "bounds", "speed", "seq", "signal", "range", "order", "soon", "match"}

// DropName is the metric label of a drop reason.
func DropName(i int) string { return dropNames[i] }

// Stats are counters for /metrics and coopbots.
type Stats struct {
	Conns, Players                     atomic.Int64
	MsgsIn, BytesIn, MsgsOut, BytesOut atomic.Int64
	Drops                              [nDrops]atomic.Int64
}

// Hub holds every room. All state below mu.
type Hub struct {
	store *store.Store
	rand  io.Reader
	log   *slog.Logger
	Stats Stats

	mu      sync.Mutex
	rooms   map[uint32][]*room // city → instances
	online  map[string]*Session
	byIP    map[string]int
	tick    uint64
	s4      s4hub
	s5      s5hub
	raceSeq uint32 // last race id (protocol 6)
}

type room struct {
	city, instance uint32
	members        map[uint32]*Session // slot → session
	lastDots       time.Time
	shots          map[uint32]time.Time // S5: last MeetShot per landmark
	race           *roomRace            // protocol 6: the one race of the room (nil = none)
}

// New makes a hub. rnd supplies party codes (crypto/rand.Reader in the server).
func New(st *store.Store, rnd io.Reader, log *slog.Logger) *Hub {
	return &Hub{store: st, rand: rnd, log: log, rooms: map[uint32][]*room{}, online: map[string]*Session{}, byIP: map[string]int{},
		s4: s4hub{matches: map[uint32]*match{}, of: map[string]*match{}}}
}

// Session is one connection.
type Session struct {
	h    *Hub
	sink Sink
	ip   string

	// connection goroutine only
	tokens  float64
	tokAt   time.Time
	strikes int
	hello   bool
	closed  bool

	// below h.mu
	id         []byte
	name       *pb.Name
	look       *pb.Look
	room       *room
	slot       uint32
	color      uint32
	party      string
	pose       *pb.Pose
	fwd        *pb.Pose // pose as forwarded to peers
	poseAt     time.Time
	poseSeq    uint32 // server counter of accepted poses, for "changed since last sent"
	posed      bool
	sent       map[*Session]uint32
	blocked    map[string]bool
	lastSignal time.Time
	district   uint32 // Where.district (v4), only for contacts
	s3         s3state
	protocol   uint32 // Hello.protocol (S4 messages go only to protocol 4 and later)
}

// Open registers a connection from ip.
func (h *Hub) Open(ip string, sink Sink, now time.Time) (*Session, error) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.byIP[ip] >= shared.MaxConnsPerIp {
		return nil, ErrFull
	}
	h.byIP[ip]++
	h.Stats.Conns.Add(1)
	return &Session{h: h, sink: sink, ip: ip, tokens: shared.MaxMsgsPerS, tokAt: now, sent: map[*Session]uint32{}, blocked: map[string]bool{}}, nil
}

// Refuse sends Refused and closes (also usable before a session exists).
func Refuse(sink Sink, r pb.RefuseReason) {
	b, _ := proto.Marshal(&pb.ServerMsg{Body: &pb.ServerMsg_Refused{Refused: &pb.Refused{Reason: r}}})
	sink.Send(b)
	sink.Close()
}

func ms(t time.Time) uint64 { return uint64(t.UnixMilli()) }

func (s *Session) send(m *pb.ServerMsg) {
	b, err := proto.Marshal(m)
	if err != nil {
		return
	}
	if !s.sink.Send(b) {
		s.sink.Close()
		return
	}
	s.h.Stats.MsgsOut.Add(1)
	s.h.Stats.BytesOut.Add(int64(len(b)))
}

func (s *Session) refuse(r pb.RefuseReason) {
	s.closed = true
	Refuse(s.sink, r)
}

func (h *Hub) drop(i int) { h.Stats.Drops[i].Add(1) }

// Handle takes one frame. Only the connection's own goroutine calls it.
func (s *Session) Handle(b []byte, now time.Time) {
	h := s.h
	if s.closed {
		return
	}
	h.Stats.MsgsIn.Add(1)
	h.Stats.BytesIn.Add(int64(len(b)))
	if len(b) > shared.MaxMsgBytes {
		h.drop(DropSize)
		return
	}
	// token bucket: capacity and rate max_msgs_per_s; repeated overflow closes the socket
	s.tokens = math.Min(shared.MaxMsgsPerS, s.tokens+now.Sub(s.tokAt).Seconds()*shared.MaxMsgsPerS)
	s.tokAt = now
	if s.tokens < 1 {
		h.drop(DropRate)
		if s.strikes++; s.strikes > 4*shared.MaxMsgsPerS {
			s.refuse(pb.RefuseReason_REFUSE_RATE)
		}
		return
	}
	s.tokens--
	if s.strikes > 0 {
		s.strikes--
	}
	var m pb.ClientMsg
	if err := proto.Unmarshal(b, &m); err != nil {
		h.drop(DropParse)
		if !s.hello {
			s.refuse(pb.RefuseReason_REFUSE_BAD_HELLO)
		}
		return
	}
	if !s.hello {
		s.handleHello(m.GetHello(), now)
		return
	}
	h.mu.Lock()
	defer h.mu.Unlock()
	switch body := m.Body.(type) {
	case *pb.ClientMsg_Join:
		s.join(body.Join, now)
	case *pb.ClientMsg_Pose:
		s.posed = true
		s.acceptPose(body.Pose, now)
	case *pb.ClientMsg_Look:
		if !validLook(body.Look) {
			h.drop(DropRange)
			return
		}
		s.look = body.Look
		s.announce()
	case *pb.ClientMsg_Signal:
		s.signal(body.Signal, now)
	case *pb.ClientMsg_Ping:
		s.send(&pb.ServerMsg{Body: &pb.ServerMsg_Pong{Pong: &pb.Pong{TMs: body.Ping.TMs, ServerMs: ms(now)}}})
	case *pb.ClientMsg_Block:
		if len(body.Block.Id) != schema.BytesLen("coop.Block.id") {
			h.drop(DropRange)
			return
		}
		if body.Block.On {
			s.blocked[string(body.Block.Id)] = true
			if m := h.s4.of[string(s.id)]; m != nil && m.seatOf(string(body.Block.Id)) != 0 {
				h.endMatch(m, pb.EndReason_END_LEFT, 0) // a block ends a game together (S4)
			}
			if err := h.store.RemoveContact(s.id, body.Block.Id); err != nil {
				h.log.Error("block", "err", err)
			}
			s.sendContacts()
			if o := h.online[string(body.Block.Id)]; o != nil {
				o.sendContacts()
			}
		} else {
			delete(s.blocked, string(body.Block.Id))
		}
	case *pb.ClientMsg_PartyNew:
		s.newParty(now)
	case *pb.ClientMsg_Rename:
		s.rename(body.Rename.GetName(), now)
	case *pb.ClientMsg_Contact:
		s.contact(body.Contact, now)
	case *pb.ClientMsg_ContactsGet:
		s.sendContacts()
	case *pb.ClientMsg_PartyLeave:
		s.leaveParty()
	case *pb.ClientMsg_Result:
		s.result(body.Result, now)
	case *pb.ClientMsg_BoardGet:
		if s.soon(&s.s3.boardAt, now) {
			return
		}
		s.sendBoard(now)
	case *pb.ClientMsg_NotePut:
		s.notePut(body.NotePut, now)
	case *pb.ClientMsg_NotesGet:
		if s.soon(&s.s3.notesAt, now) {
			return
		}
		s.sendNotes(now)
	case *pb.ClientMsg_NoteThank:
		s.noteThank(body.NoteThank, now)
	case *pb.ClientMsg_NoteDel:
		s.noteDel(body.NoteDel, now)
	case *pb.ClientMsg_TracePart:
		s.tracePart(body.TracePart, now)
	case *pb.ClientMsg_TracesGet:
		if s.soon(&s.s3.tracesAt, now) {
			return
		}
		s.sendTraces(now)
	case *pb.ClientMsg_TraceClear:
		s.traceClear()
	case *pb.ClientMsg_MatchNew:
		s.matchNew(body.MatchNew, now)
	case *pb.ClientMsg_MatchReady:
		s.matchReady(body.MatchReady, now)
	case *pb.ClientMsg_MatchProgress:
		s.matchProgress(body.MatchProgress)
	case *pb.ClientMsg_MatchDone:
		s.matchDone(body.MatchDone, now)
	case *pb.ClientMsg_MatchLeave:
		s.matchLeave(body.MatchLeave, now)
	case *pb.ClientMsg_Move:
		s.move(body.Move, now)
	case *pb.ClientMsg_MoveAck:
		s.moveAck(body.MoveAck, now)
	case *pb.ClientMsg_MeetShot:
		s.meetShot(body.MeetShot, now)
	case *pb.ClientMsg_RaceNew:
		s.raceNew(body.RaceNew, now)
	case *pb.ClientMsg_RaceJoin:
		s.raceJoin(body.RaceJoin, now)
	case *pb.ClientMsg_RaceReady:
		s.raceReady(body.RaceReady, now)
	case *pb.ClientMsg_RaceCp:
		s.raceCp(body.RaceCp, now)
	case *pb.ClientMsg_RaceLeave:
		s.raceLeave(body.RaceLeave, now)
	case *pb.ClientMsg_RaceDmg:
		s.raceDmg(body.RaceDmg, now)
	case *pb.ClientMsg_RaceHit:
		s.raceHit(body.RaceHit, now)
	case *pb.ClientMsg_Where:
		if s.room == nil || int(body.Where.District) > len(shared.Cities[s.room.city].Districts) {
			h.drop(DropRange)
			return
		}
		s.district = body.Where.District
	default:
		h.drop(DropOrder)
	}
}

func validName(n *pb.Name) bool {
	return n != nil && n.Adj < shared.NameAdjectives && n.Noun < shared.NameNouns && n.Num >= 1 && n.Num <= shared.NameNumMax
}

func validLook(l *pb.Look) bool {
	return l != nil && int(l.Car) < len(shared.Cars) && l.Paint < 256 && l.Wheels < 256 && l.Decal < 256
}

func (s *Session) handleHello(m *pb.Hello, now time.Time) {
	h := s.h
	if m == nil {
		h.drop(DropOrder)
		s.refuse(pb.RefuseReason_REFUSE_BAD_HELLO)
		return
	}
	if m.Protocol < shared.ProtocolMin {
		s.refuse(pb.RefuseReason_REFUSE_UPDATE)
		return
	}
	if m.Look == nil {
		m.Look = &pb.Look{}
	}
	if len(m.Id) != schema.BytesLen("coop.Hello.id") || len(m.Key) != schema.BytesLen("coop.Hello.key") || !validName(m.Name) || !validLook(m.Look) {
		h.drop(DropRange)
		s.refuse(pb.RefuseReason_REFUSE_BAD_HELLO)
		return
	}
	kh := sha256.Sum256(m.Key)
	p, err := h.store.Hello(m.Id, kh[:], store.Name{Adj: m.Name.Adj, Noun: m.Name.Noun, Num: m.Name.Num},
		store.Look{Car: m.Look.Car, Paint: m.Look.Paint, Wheels: m.Look.Wheels, Decal: m.Look.Decal}, now)
	if errors.Is(err, store.ErrBadKey) {
		s.refuse(pb.RefuseReason_REFUSE_BAD_KEY)
		return
	}
	if err != nil {
		h.log.Error("hello", "err", err)
		s.closed = true
		s.sink.Close()
		return
	}
	h.mu.Lock()
	defer h.mu.Unlock()
	if old := h.online[string(m.Id)]; old != nil {
		// the same device again (a new tab or a reconnect before the old socket timed out)
		old.leave(now)
		old.sink.Close()
	} else {
		h.Stats.Players.Add(1)
	}
	s.hello = true
	s.id = m.Id
	s.protocol = m.Protocol
	s.name = &pb.Name{Adj: p.Name.Adj, Noun: p.Name.Noun, Num: p.Name.Num}
	s.look = m.Look
	h.online[string(m.Id)] = s
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_Welcome{Welcome: &pb.Welcome{Protocol: shared.Protocol, ServerMs: ms(now), Name: s.name}}})
}

// Close ends the session (socket gone).
func (s *Session) Close(now time.Time) {
	h := s.h
	h.mu.Lock()
	defer h.mu.Unlock()
	s.closed = true
	h.byIP[s.ip]--
	if h.byIP[s.ip] <= 0 {
		delete(h.byIP, s.ip)
	}
	h.Stats.Conns.Add(-1)
	if s.hello {
		s.leave(now)
		if h.online[string(s.id)] == s {
			delete(h.online, string(s.id))
			h.Stats.Players.Add(-1)
			s.matchAway(now) // a replaced session (same id again) is no absence
		}
		if err := h.store.Seen(s.id, now); err != nil {
			h.log.Error("seen", "err", err)
		}
	}
}

func (s *Session) leave(now time.Time) {
	r := s.room
	if r == nil {
		return
	}
	s.raceExit(r, now)
	delete(r.members, s.slot)
	for _, o := range r.members {
		delete(o.sent, s)
		o.send(&pb.ServerMsg{Body: &pb.ServerMsg_PeerLeave{PeerLeave: &pb.PeerLeave{Slot: s.slot}}})
	}
	s.room, s.slot, s.pose, s.sent, s.district = nil, 0, nil, map[*Session]uint32{}, 0
	if len(r.members) == 0 {
		list := s.h.rooms[r.city]
		for i, x := range list {
			if x == r {
				s.h.rooms[r.city] = append(list[:i], list[i+1:]...)
				break
			}
		}
	}
}

func (s *Session) blocks(o *Session) bool {
	return s.blocked[string(o.id)] || o.blocked[string(s.id)]
}

func (s *Session) peerJoin(o *Session) *pb.PeerJoin {
	return &pb.PeerJoin{Slot: o.slot, Id: o.id, Name: o.name, Look: o.look, Color: o.color, Party: s.party != "" && s.party == o.party}
}

// announce sends the own PeerJoin again (look or name changed).
func (s *Session) announce() {
	if s.room == nil {
		return
	}
	for _, o := range s.room.members {
		if o != s && !o.blocks(s) {
			o.send(&pb.ServerMsg{Body: &pb.ServerMsg_PeerJoin{PeerJoin: o.peerJoin(s)}})
		}
	}
}

func (s *Session) join(j *pb.Join, now time.Time) {
	h := s.h
	if int(j.City) >= len(shared.Cities) {
		h.drop(DropRange)
		return
	}
	if n := len(j.Party); n != 0 {
		if n != schema.BytesLen("coop.Join.party") {
			h.drop(DropRange)
			return
		}
		switch err := h.store.JoinParty(j.Party, s.id, now); {
		case err == nil:
			s.party = string(j.Party)
		case errors.Is(err, store.ErrNoParty):
			s.party = ""
		default:
			h.log.Error("join party", "err", err)
		}
	}
	s.leave(now)
	prefer := s.raceRoom(j.City)
	if prefer == nil {
		prefer = s.matchRoom(j.City)
	}
	r := h.pick(j.City, s.party, prefer)
	s.room = r
	s.slot = freeSlot(r)
	s.color = freeColor(r)
	s.pose, s.posed = nil, false
	peers := make([]*pb.PeerJoin, 0, len(r.members))
	for _, slot := range sortedSlots(r) {
		o := r.members[slot]
		if !s.blocks(o) {
			peers = append(peers, s.peerJoin(o))
		}
	}
	r.members[s.slot] = s
	s.s3.trace = nil // a trace belongs to one city
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_Room{Room: &pb.Room{City: r.city, Instance: r.instance, Slot: s.slot, Peers: peers, Party: []byte(s.party)}}})
	s.announce()
	s.deliverThanks()
	s.matchBack(now)
	s.sendPartyWeek(now)
	s.raceEnter(now)
}

// pick: the instance of the match opponent (S4) or with a party member and room, else the fullest
// with room, else a new one.
func (h *Hub) pick(city uint32, party string, prefer *room) *room {
	if prefer != nil && len(prefer.members) < shared.RoomMax {
		return prefer
	}
	var best *room
	for _, r := range h.rooms[city] {
		if len(r.members) >= shared.RoomMax {
			continue
		}
		if party != "" {
			for _, o := range r.members {
				if o.party == party {
					return r
				}
			}
		}
		if best == nil || len(r.members) > len(best.members) {
			best = r
		}
	}
	if best != nil {
		return best
	}
	used := map[uint32]bool{}
	for _, r := range h.rooms[city] {
		used[r.instance] = true
	}
	var inst uint32
	for used[inst] {
		inst++
	}
	r := &room{city: city, instance: inst, members: map[uint32]*Session{}}
	h.rooms[city] = append(h.rooms[city], r)
	return r
}

func freeSlot(r *room) uint32 {
	for s := uint32(1); ; s++ {
		if r.members[s] == nil {
			return s
		}
	}
}

// freeColor: the least used ring colour in the room, the lowest on a tie.
func freeColor(r *room) uint32 {
	var n [8]int
	for _, o := range r.members {
		n[o.color%8]++
	}
	best := 0
	for c := 1; c < 8; c++ {
		if n[c] < n[best] {
			best = c
		}
	}
	return uint32(best)
}

func sortedSlots(r *room) []uint32 {
	out := make([]uint32, 0, len(r.members))
	for s := range r.members {
		out = append(out, s)
	}
	sort.Slice(out, func(i, j int) bool { return out[i] < out[j] })
	return out
}

func (s *Session) acceptPose(p *pb.Pose, now time.Time) {
	h := s.h
	if s.room == nil {
		h.drop(DropOrder)
		return
	}
	c := shared.Cities[s.room.city]
	m := int64(shared.BoundsMarginM * 10)
	if int64(p.XDm) < int64(c.MinXDm)-m || int64(p.XDm) > int64(c.MaxXDm)+m || int64(p.YDm) < int64(c.MinYDm)-m || int64(p.YDm) > int64(c.MaxYDm)+m {
		h.drop(DropBounds)
		return
	}
	if p.Heading > 1023 || p.TMs > 65535 || (p.Status == pb.Status_STATUS_MINIGAME && int(p.Minigame) >= len(shared.Minigames)) || p.Layer < -8 || p.Layer > 8 {
		h.drop(DropRange)
		return
	}
	if q := s.pose; q != nil {
		if int32(p.Seq-q.Seq) <= 0 {
			h.drop(DropSeq)
			return
		}
		dt := now.Sub(s.poseAt).Seconds()
		if dt < 2 {
			d := math.Hypot(float64(p.XDm)-float64(q.XDm), float64(p.YDm)-float64(q.YDm)) / 10
			if d > shared.MaxSpeedMps*math.Max(dt, 0.25)+5 {
				h.drop(DropSpeed)
				return
			}
		}
	}
	if math.Abs(float64(p.SpeedCms))/100 > shared.MaxSpeedMps {
		h.drop(DropSpeed)
		return
	}
	q, qAt := s.pose, s.poseAt
	s.pose, s.poseAt = p, now
	s.convoy(q, qAt, p, now)
	s.poseSeq++
	// peers get the pose without seq (order by t_ms; saves bytes of the data budget)
	fw := proto.Clone(p).(*pb.Pose)
	fw.Seq = 0
	s.fwd = fw
}

func (s *Session) near(o *Session) (float64, bool) {
	if s.pose == nil || o.pose == nil {
		return 0, false
	}
	d := math.Hypot(float64(s.pose.XDm)-float64(o.pose.XDm), float64(s.pose.YDm)-float64(o.pose.YDm)) / 10
	return d, d <= shared.AoiM
}

// thingOK checks the thing a signal kind needs (specs/coop.md "Signály").
func thingOK(k pb.SignalKind, t *pb.Thing, city int) bool {
	c := shared.Cities[city]
	kind, idx := pb.ThingKind_THING_NONE, -1
	if t != nil {
		kind, idx = t.Kind, int(t.Index)
	}
	switch k {
	case pb.SignalKind_SIGNAL_INVITE_GAME:
		return kind == pb.ThingKind_THING_SPOT && idx < len(c.Spots) && c.Spots[idx].Minigame >= 0
	case pb.SignalKind_SIGNAL_INVITE_PHOTO:
		return kind == pb.ThingKind_THING_SPOT && idx < len(c.Spots) && c.Spots[idx].Kind == "photo"
	case pb.SignalKind_SIGNAL_INVITE_RACE:
		// v9: the track (protocol 6); older clients still invite to a landmark
		return (kind == pb.ThingKind_THING_RACE && idx < len(c.RaceKinds)) || (kind == pb.ThingKind_THING_LANDMARK && idx < len(c.Landmarks))
	case pb.SignalKind_SIGNAL_INVITE_MEET:
		return kind == pb.ThingKind_THING_LANDMARK && idx < len(c.Landmarks)
	case pb.SignalKind_SIGNAL_INVITE_CONVOY:
		return kind == pb.ThingKind_THING_DISTRICT && idx < len(c.Districts)
	}
	_, known := pb.SignalKind_name[int32(k)]
	return known && k != pb.SignalKind_SIGNAL_NONE && kind == pb.ThingKind_THING_NONE
}

func (s *Session) signal(sig *pb.Signal, now time.Time) {
	h := s.h
	if s.room == nil {
		h.drop(DropOrder)
		return
	}
	if !s.lastSignal.IsZero() && now.Sub(s.lastSignal) < shared.SignalMinMs*time.Millisecond {
		h.drop(DropSignal)
		return
	}
	if !thingOK(sig.Kind, sig.Thing, int(s.room.city)) {
		h.drop(DropRange)
		return
	}
	// v6: a mode only on INVITE_GAME, a table only for a table game
	if _, known := pb.MatchMode_name[int32(sig.Mode)]; !known || (sig.Mode != pb.MatchMode_MATCH_VERSUS && sig.Kind != pb.SignalKind_SIGNAL_INVITE_GAME) ||
		(sig.Mode == pb.MatchMode_MATCH_TABLE && !isTable(uint32(shared.Cities[s.room.city].Spots[sig.Thing.Index].Minigame))) {
		h.drop(DropRange)
		return
	}
	s.lastSignal = now
	in := &pb.ServerMsg{Body: &pb.ServerMsg_Signal{Signal: &pb.SignalIn{From: s.slot, Signal: sig}}}
	// v9: a track invitation only to clients that know tracks (protocol 6)
	knows := func(o *Session) bool { return sig.Thing == nil || sig.Thing.Kind != pb.ThingKind_THING_RACE || o.protocol >= 6 }
	if sig.To != 0 {
		if o := s.room.members[sig.To]; o != nil && o != s && !s.blocks(o) && knows(o) {
			o.send(in)
		}
		return
	}
	for _, o := range s.room.members {
		if _, ok := s.near(o); ok && o != s && !s.blocks(o) && knows(o) {
			o.send(in)
		}
	}
}

func (s *Session) newParty(now time.Time) {
	h := s.h
	code := make([]byte, shared.PartyCodeBytes)
	if _, err := io.ReadFull(h.rand, code); err != nil {
		h.log.Error("party code", "err", err)
		return
	}
	if err := h.store.NewParty(code, s.id, now); err != nil {
		h.log.Error("new party", "err", err)
		return
	}
	s.party = string(code)
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_PartyCode{PartyCode: &pb.PartyCode{Code: code}}})
	s.reannounce()
	s.sendPartyWeek(now)
}

// leaveParty: PartyLeave (v4). The membership goes, the code stays valid for the others.
func (s *Session) leaveParty() {
	if s.party == "" {
		return
	}
	if err := s.h.store.LeaveParty([]byte(s.party), s.id); err != nil {
		s.h.log.Error("leave party", "err", err)
	}
	s.party = ""
	s.reannounce()
}

// reannounce sends PeerJoin both ways after the own party changed (the party flag is per pair).
func (s *Session) reannounce() {
	if s.room == nil {
		return
	}
	s.announce()
	for _, slot := range sortedSlots(s.room) {
		o := s.room.members[slot]
		if o != s && !s.blocks(o) {
			s.send(&pb.ServerMsg{Body: &pb.ServerMsg_PeerJoin{PeerJoin: s.peerJoin(o)}})
		}
	}
}

// contact: Contact{id, on} (specs/coop.md v4 "Kontakty").
func (s *Session) contact(c *pb.Contact, now time.Time) {
	h := s.h
	if len(c.Id) != schema.BytesLen("coop.Contact.id") || string(c.Id) == string(s.id) {
		h.drop(DropRange)
		return
	}
	o := h.online[string(c.Id)]
	if !c.On {
		if err := h.store.RemoveContact(s.id, c.Id); err != nil {
			h.log.Error("contact", "err", err)
			return
		}
		s.sendContacts()
		if o != nil {
			o.sendContacts()
		}
		return
	}
	if o != nil && s.blocks(o) {
		h.drop(DropRange)
		return
	}
	mutual, err := h.store.WantContact(s.id, c.Id, now)
	switch {
	case errors.Is(err, store.ErrNoPlayer), errors.Is(err, store.ErrContactsFull):
		h.drop(DropRange)
		return
	case err != nil:
		h.log.Error("contact", "err", err)
		return
	}
	s.sendContacts()
	if o == nil {
		return
	}
	if mutual {
		o.sendContacts()
	} else if o.room != nil && o.room == s.room {
		o.send(&pb.ServerMsg{Body: &pb.ServerMsg_ContactOffer{ContactOffer: &pb.ContactOffer{From: s.slot, Id: s.id}}})
	}
}

// sendContacts answers the contact list: presence, city, district and pose only for mutual contacts.
func (s *Session) sendContacts() {
	h := s.h
	rows, err := h.store.Contacts(s.id)
	if err != nil {
		h.log.Error("contacts", "err", err)
		return
	}
	list := make([]*pb.ContactInfo, 0, len(rows))
	for _, r := range rows {
		ci := &pb.ContactInfo{Id: r.ID, Name: &pb.Name{Adj: r.Name.Adj, Noun: r.Name.Noun, Num: r.Name.Num}, Pending: r.Pending}
		if o := h.online[string(r.ID)]; o != nil && !r.Pending && !s.blocks(o) {
			ci.Online = true
			if o.room != nil {
				ci.City, ci.District = o.room.city, o.district
				if o.pose != nil {
					ci.XDm, ci.YDm = o.pose.XDm, o.pose.YDm
				}
			}
		}
		list = append(list, ci)
	}
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_Contacts{Contacts: &pb.Contacts{List: list}}})
}

func (s *Session) rename(n *pb.Name, now time.Time) {
	h := s.h
	if !validName(n) {
		h.drop(DropRange)
		return
	}
	err := h.store.Rename(s.id, store.Name{Adj: n.Adj, Noun: n.Noun, Num: n.Num}, now)
	if errors.Is(err, store.ErrRenameLimit) {
		s.send(&pb.ServerMsg{Body: &pb.ServerMsg_Refused{Refused: &pb.Refused{Reason: pb.RefuseReason_REFUSE_RENAME}}})
		return
	}
	if err != nil {
		h.log.Error("rename", "err", err)
		return
	}
	s.name = n
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_NameSet{NameSet: &pb.NameSet{Name: n}}})
	s.announce()
}

type cand struct {
	o      *Session
	d      float64
	racing bool // protocol 6: both race in the room race (full rate, any distance)
}

// Tick sends poses and map dots; the server calls it send_hz times a second.
func (h *Hub) Tick(now time.Time) {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.tick++
	h.matchTick(now)
	h.s5Tick(now)
	h.raceTick(now)
	farEvery := uint64(max(1, shared.SendHz/shared.FarHz))
	var cs []cand
	for _, list := range h.rooms {
		for _, r := range list {
			dots := now.Sub(r.lastDots) >= shared.MapEveryS*time.Second
			if dots {
				r.lastDots = now
			}
			for _, s := range r.members {
				cs = cs[:0]
				for _, o := range r.members {
					if o == s || o.pose == nil || s.blocks(o) {
						continue
					}
					if racing(s, o) {
						d, _ := s.near(o)
						cs = append(cs, cand{o, d, true})
					} else if d, ok := s.near(o); ok {
						cs = append(cs, cand{o, d, false})
					}
				}
				sort.Slice(cs, func(i, j int) bool {
					if cs[i].racing != cs[j].racing {
						return cs[i].racing
					}
					if cs[i].d != cs[j].d {
						return cs[i].d < cs[j].d
					}
					return cs[i].o.slot < cs[j].o.slot
				})
				var poses []*pb.PeerPose
				for i, c := range cs {
					if !c.racing && i >= shared.AoiFull && h.tick%farEvery != 0 {
						continue
					}
					if s.sent[c.o] == c.o.poseSeq {
						continue
					}
					s.sent[c.o] = c.o.poseSeq
					poses = append(poses, &pb.PeerPose{Slot: c.o.slot, Pose: c.o.fwd})
				}
				if len(poses) > 0 {
					s.send(&pb.ServerMsg{Body: &pb.ServerMsg_Poses{Poses: &pb.Poses{ServerMs: ms(now), Poses: poses}}})
				}
				if dots {
					var ds []*pb.Dot
					for _, slot := range sortedSlots(r) {
						o := r.members[slot]
						if o != s && o.pose != nil && !s.blocks(o) {
							ds = append(ds, &pb.Dot{Slot: o.slot, XDm: o.pose.XDm, YDm: o.pose.YDm})
						}
					}
					if len(ds) > 0 {
						s.send(&pb.ServerMsg{Body: &pb.ServerMsg_Dots{Dots: &pb.Dots{Dots: ds}}})
					}
				}
			}
		}
	}
}

// CityInfo is one city of /v1/cities.
type CityInfo struct {
	ID       string `json:"id"`
	Online   int    `json:"online"`
	Meet     string `json:"meet"`
	MeetFrom int64  `json:"meetStartS"`
	Phase    string `json:"meetPhase"`
}

// Cities is the body of /v1/cities: people per city, the city of the day and the meetups.
type Cities struct {
	ServerMs  uint64     `json:"serverMs"`
	CityOfDay string     `json:"cityOfDay"`
	Cities    []CityInfo `json:"cities"`
}

func (h *Hub) Cities(now time.Time) Cities {
	h.mu.Lock()
	defer h.mu.Unlock()
	out := Cities{ServerMs: ms(now), CityOfDay: shared.Cities[rules.CityOfDay(now.Unix(), len(shared.Cities))].ID}
	for i, c := range shared.Cities {
		n := 0
		for _, r := range h.rooms[uint32(i)] {
			n += len(r.members)
		}
		ci := CityInfo{ID: c.ID, Online: n}
		if len(c.Meet) > 0 {
			m := rules.MeetAt(c.ID, now.Unix(), len(c.Meet), shared.MeetMin, shared.MeetNoticeMin)
			ci.Meet, ci.MeetFrom, ci.Phase = c.Landmarks[c.Meet[m.Pick]].ID, m.StartS, m.Phase
		}
		out.Cities = append(out.Cities, ci)
	}
	return out
}

// Rooms counts instances (for /metrics).
func (h *Hub) Rooms() int {
	h.mu.Lock()
	defer h.mu.Unlock()
	n := 0
	for _, l := range h.rooms {
		n += len(l)
	}
	return n
}
