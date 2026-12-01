package hub

// S5 (specs/coop.md v7 "Srazy"): the group photo at the meetup and the crew goal for the week. The
// server only relays the photo signal to everyone around the landmark (the photos stay on the
// devices, nothing is stored) and adds up the kilometres a crew drives in a convoy per UTC week
// (memory, written to SQLite every party_week_flush_s). No rules here (C7): the clients know the
// meetup hour, count the cars in the shot and pay the rewards.

import (
	"math"
	"time"

	"coop/internal/pb"
	"coop/internal/rules"
	"coop/internal/shared"
)

// s5hub is the S5 part of the hub, below h.mu.
type s5hub struct {
	weeks   map[string]*partyWeek // crew code → its current week
	flushAt time.Time
}

// partyWeek is one crew's week: dm in total (stored + pending), pending not yet written.
type partyWeek struct {
	week, startS int64
	dm, pending  int64
	pushedDm     int64
	pushAt       time.Time
}

// stale: a pose older than this does not count for a convoy (as the speed check after a pause).
const convoyFresh = 2 * time.Second

func goalDm() uint64 { return uint64(math.Round(shared.PartyWeekKm * 10000)) }

// isMeet: the landmark is a meetup candidate of the city.
func isMeet(c shared.City, lm uint32) bool {
	for _, i := range c.Meet {
		if i == int(lm) {
			return true
		}
	}
	return false
}

func poseDist(p *pb.Pose, xDm, yDm int32) float64 {
	return math.Hypot(float64(p.XDm)-float64(xDm), float64(p.YDm)-float64(yDm)) / 10
}

// meetShot: MeetShot{landmark} → MeetShotGo to everyone of the instance around the landmark.
func (s *Session) meetShot(m *pb.MeetShot, now time.Time) {
	h := s.h
	if s.room == nil || s.protocol < 5 {
		h.drop(DropOrder)
		return
	}
	c := shared.Cities[s.room.city]
	if int(m.Landmark) >= len(c.Landmarks) || !isMeet(c, m.Landmark) {
		h.drop(DropRange)
		return
	}
	lm := c.Landmarks[m.Landmark]
	r := shared.MeetPhotoM * 1.5
	if s.pose == nil || poseDist(s.pose, lm.XDm, lm.YDm) > r {
		h.drop(DropRange)
		return
	}
	if s.room.shots == nil {
		s.room.shots = map[uint32]time.Time{}
	}
	if last, ok := s.room.shots[m.Landmark]; ok && now.Sub(last) < shared.MeetShotMinS*time.Second {
		h.drop(DropSoon)
		return
	}
	s.room.shots[m.Landmark] = now
	out := &pb.ServerMsg{Body: &pb.ServerMsg_MeetShotGo{MeetShotGo: &pb.MeetShotGo{
		From: s.slot, Landmark: m.Landmark, AtMs: ms(now) + shared.MeetShotLeadMs,
	}}}
	for _, slot := range sortedSlots(s.room) {
		o := s.room.members[slot]
		if o.protocol < 5 || o.pose == nil || poseDist(o.pose, lm.XDm, lm.YDm) > r || (o != s && s.blocks(o)) {
			continue
		}
		o.send(out)
	}
}

// convoy adds the own distance of an accepted pose to the crew's week when another member of the
// same crew drives next to this player (specs/coop.md v7 "Cíl party na týden"). q is the previous
// pose and qAt when it came.
func (s *Session) convoy(q *pb.Pose, qAt time.Time, p *pb.Pose, now time.Time) {
	if s.party == "" || s.room == nil || q == nil || now.Sub(qAt) >= convoyFresh ||
		math.Abs(float64(p.SpeedCms))/100 < shared.ConvoyMinMps {
		return
	}
	together := false
	for _, o := range s.room.members {
		if o == s || o.party != s.party || o.pose == nil || now.Sub(o.poseAt) >= convoyFresh || o.pose.Layer != p.Layer ||
			math.Abs(float64(o.pose.SpeedCms))/100 < shared.ConvoyMinMps || s.blocks(o) {
			continue
		}
		if poseDist(o.pose, p.XDm, p.YDm) <= shared.ConvoyM {
			together = true
			break
		}
	}
	if !together {
		return
	}
	d := int64(math.Round(math.Hypot(float64(p.XDm)-float64(q.XDm), float64(p.YDm)-float64(q.YDm))))
	if d <= 0 {
		return
	}
	w := s.h.week(s.party, now)
	w.dm += d
	w.pending += d
}

// week returns the crew's current week, loading it from the store; a new week writes the old one.
func (h *Hub) week(code string, now time.Time) *partyWeek {
	if h.s5.weeks == nil {
		h.s5.weeks = map[string]*partyWeek{}
	}
	wk, start, _ := rules.Week(now.Unix())
	w := h.s5.weeks[code]
	if w != nil && w.week == wk {
		return w
	}
	if w != nil {
		h.flushWeek(code, w)
	}
	dm, err := h.store.PartyWeek([]byte(code), wk)
	if err != nil {
		h.log.Error("party week", "err", err)
	}
	w = &partyWeek{week: wk, startS: start, dm: dm, pushedDm: dm}
	h.s5.weeks[code] = w
	return w
}

func (h *Hub) flushWeek(code string, w *partyWeek) {
	if w.pending == 0 {
		return
	}
	if _, err := h.store.AddPartyWeek([]byte(code), w.week, w.startS, w.pending); err != nil {
		h.log.Error("party week", "err", err)
		return
	}
	w.pending = 0
}

// sendPartyWeek sends the own crew's week (protocol 5 and later).
func (s *Session) sendPartyWeek(now time.Time) {
	if s.party == "" || s.protocol < 5 {
		return
	}
	w := s.h.week(s.party, now)
	s.send(&pb.ServerMsg{Body: &pb.ServerMsg_PartyWeek{PartyWeek: &pb.PartyWeek{
		Week: uint32(w.week), Dm: uint64(w.dm), GoalDm: goalDm(),
	}}})
}

// s5Tick pushes grown crew weeks (at most every party_week_push_s) and writes them every
// party_week_flush_s; weeks of crews with nobody online and nothing pending are forgotten.
func (h *Hub) s5Tick(now time.Time) {
	if len(h.s5.weeks) == 0 {
		return
	}
	wk, _, _ := rules.Week(now.Unix())
	for code, w := range h.s5.weeks {
		if w.week != wk {
			h.flushWeek(code, w)
			delete(h.s5.weeks, code)
			continue
		}
		if w.dm == w.pushedDm || now.Sub(w.pushAt) < shared.PartyWeekPushS*time.Second {
			continue
		}
		w.pushedDm, w.pushAt = w.dm, now
		msg := &pb.ServerMsg{Body: &pb.ServerMsg_PartyWeek{PartyWeek: &pb.PartyWeek{Week: uint32(w.week), Dm: uint64(w.dm), GoalDm: goalDm()}}}
		for _, o := range h.online {
			if o.party == code && o.protocol >= 5 {
				o.send(msg)
			}
		}
	}
	if now.Sub(h.s5.flushAt) < shared.PartyWeekFlushS*time.Second {
		return
	}
	h.s5.flushAt = now
	for code, w := range h.s5.weeks {
		h.flushWeek(code, w)
		if w.pending != 0 {
			continue
		}
		online := false
		for _, o := range h.online {
			if o.party == code {
				online = true
				break
			}
		}
		if !online {
			delete(h.s5.weeks, code)
		}
	}
}

// Flush writes every pending crew week (server shutdown).
func (h *Hub) Flush() {
	h.mu.Lock()
	defer h.mu.Unlock()
	for code, w := range h.s5.weeks {
		h.flushWeek(code, w)
	}
}
