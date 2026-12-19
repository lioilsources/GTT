package bots

import (
	"fmt"
	"io"
	"log/slog"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"coop/internal/clock"
	"coop/internal/hub"
	"coop/internal/pb"
	"coop/internal/shared"
	"coop/internal/store"
)

type sink struct{ b *Bot }

func (s sink) Send(f []byte) bool { s.b.Receive(f); return true }
func (s sink) Close()             {}

// Bots and the hub in one process with a fake clock: everyone gets in, the clustered bots see
// each other, nothing is refused or dropped.
func TestBotsAgainstHub(t *testing.T) {
	st, err := store.Open(filepath.Join(t.TempDir(), "coop.db"))
	if err != nil {
		t.Fatal(err)
	}
	defer st.Close()
	clk := clock.NewFake(time.Date(2026, 11, 29, 20, 1, 0, 0, time.UTC))
	h := hub.New(st, strings.NewReader("012345"), slog.New(slog.NewTextHandler(io.Discard, nil)))
	var bots []*Bot
	var sess []*hub.Session
	// Ten bots per city, half of them clustered: each clustered bot has four clustered peers.
	for i := 0; i < 10*len(shared.Cities); i++ {
		b := New(1, i, i%len(shared.Cities), i%2 == 0)
		s, err := h.Open("10.0.0."+string(rune('a'+i)), sink{b}, clk.Now())
		if err != nil {
			t.Fatal(err)
		}
		for _, f := range b.Start() {
			s.Handle(f, clk.Now())
		}
		bots, sess = append(bots, b), append(sess, s)
	}
	dt := time.Second / shared.SendHz
	for k := 0; k < 20*shared.SendHz; k++ {
		now := clk.Add(dt)
		for i, b := range bots {
			for _, f := range b.Step(now.UnixMilli(), dt.Seconds()) {
				sess[i].Handle(f, now)
			}
		}
		h.Tick(now)
	}
	for i, b := range bots {
		if !b.Welcomed || !b.Joined || b.Refused != pb.RefuseReason_REFUSE_NONE {
			t.Fatalf("bot %d: welcomed=%v joined=%v refused=%v", i, b.Welcomed, b.Joined, b.Refused)
		}
		if b.Cluster && len(b.PeersSeen) < 4 {
			t.Errorf("clustered bot %d in %s sees %d peers", i, shared.Cities[b.City].ID, len(b.PeersSeen))
		}
	}
	for d := range h.Stats.Drops {
		if n := h.Stats.Drops[d].Load(); n != 0 {
			t.Errorf("%d drops for %s", n, hub.DropName(d))
		}
	}
}

// S3 bots (specs/coop.md v5) leave a result, a sign and a trace that the server accepts.
func TestS3BotsLeaveData(t *testing.T) {
	st, err := store.Open(filepath.Join(t.TempDir(), "coop.db"))
	if err != nil {
		t.Fatal(err)
	}
	defer st.Close()
	clk := clock.NewFake(time.Date(2026, 11, 29, 20, 1, 0, 0, time.UTC))
	h := hub.New(st, strings.NewReader("012345"), slog.New(slog.NewTextHandler(io.Discard, nil)))
	var bots []*Bot
	var sess []*hub.Session
	for i := 0; i < 4; i++ {
		b := New(2, i, 0, false)
		b.S3 = true
		if i%2 == 1 {
			b.At = &[2]float64{100, -50}
		}
		s, err := h.Open("10.0.1."+string(rune('a'+i)), sink{b}, clk.Now())
		if err != nil {
			t.Fatal(err)
		}
		for _, f := range b.Start() {
			s.Handle(f, clk.Now())
		}
		bots, sess = append(bots, b), append(sess, s)
	}
	dt := time.Second / shared.SendHz
	for k := 0; k < 50*shared.SendHz; k++ {
		now := clk.Add(dt)
		for i, b := range bots {
			for _, f := range b.Step(now.UnixMilli(), dt.Seconds()) {
				sess[i].Handle(f, now)
			}
		}
		h.Tick(now)
	}
	for i, b := range bots {
		if !b.NoteSent || !b.ResultSent || b.TraceParts < 3 || b.NotesIn != 1 || b.BoardsIn != 1 {
			t.Errorf("bot %d: note=%v result=%v parts=%d notes=%d boards=%d", i, b.NoteSent, b.ResultSent, b.TraceParts, b.NotesIn, b.BoardsIn)
		}
	}
	for tb, want := range map[string]int{"notes": 4, "traces": 4, "challenges": 4} {
		if n, _ := st.Count(tb); n != want {
			t.Errorf("%s: %d, want %d", tb, n, want)
		}
	}
	for d := range h.Stats.Drops {
		if n := h.Stats.Drops[d].Load(); n != 0 {
			t.Errorf("%d drops for %s", n, hub.DropName(d))
		}
	}
}

// S5 bots (specs/coop.md v7): three bots park around the meetup landmark and bot 0 takes the group
// photo, everyone gets MeetShotGo; two crew bots drive in a line and their week grows.
func TestS5BotsMeetAndConvoy(t *testing.T) {
	st, err := store.Open(filepath.Join(t.TempDir(), "coop.db"))
	if err != nil {
		t.Fatal(err)
	}
	defer st.Close()
	clk := clock.NewFake(time.Date(2026, 11, 29, 20, 1, 0, 0, time.UTC)) // a meetup is on
	h := hub.New(st, strings.NewReader("012345"), slog.New(slog.NewTextHandler(io.Discard, nil)))
	code := []byte("012345")
	if err := st.NewParty(code, []byte("owner-0123456789"), clk.Now()); err != nil {
		t.Fatal(err)
	}
	var bots []*Bot
	var sess []*hub.Session
	for i := 0; i < 5; i++ {
		b := New(3, i, 1, true)
		if i < 3 {
			b.Park, b.Shoot = true, i == 0
		} else {
			b.Party, b.At, b.N = code, &[2]float64{0, 0}, i-3
		}
		s, err := h.Open("10.0.2."+string(rune('a'+i)), sink{b}, clk.Now())
		if err != nil {
			t.Fatal(err)
		}
		for _, f := range b.Start() {
			s.Handle(f, clk.Now())
		}
		bots, sess = append(bots, b), append(sess, s)
	}
	dt := time.Second / shared.SendHz
	for k := 0; k < 30*shared.SendHz; k++ {
		now := clk.Add(dt)
		for i, b := range bots {
			for _, f := range b.Step(now.UnixMilli(), dt.Seconds()) {
				sess[i].Handle(f, now)
			}
		}
		h.Tick(now)
	}
	if !bots[0].ShotSent || bots[1].ShotSent {
		t.Errorf("shots sent: %v %v", bots[0].ShotSent, bots[1].ShotSent)
	}
	for i := 0; i < 3; i++ {
		if bots[i].ShotsIn != 1 {
			t.Errorf("parked bot %d got %d MeetShotGo", i, bots[i].ShotsIn)
		}
	}
	// 30 s at 12 m/s, two members: about 2 × 360 m; the last push is up to party_week_push_s old
	for i := 3; i < 5; i++ {
		if dm := bots[i].PartyWeekDm; dm < 4000 || bots[i].PartyWeeksIn < 2 {
			t.Errorf("crew bot %d: week %d dm in %d messages", i, dm, bots[i].PartyWeeksIn)
		}
	}
	for d := range h.Stats.Drops {
		if n := h.Stats.Drops[d].Load(); n != 0 {
			t.Errorf("%d drops for %s", n, hub.DropName(d))
		}
	}
}

// Race bots (specs/coop.md v8 "Závody"): eight people in one race, all in the same field, every
// checkpoint accepted, the same order for everyone at the end; the data budget of the race holds.
func TestRaceBotsEightPeople(t *testing.T) {
	st, err := store.Open(filepath.Join(t.TempDir(), "coop.db"))
	if err != nil {
		t.Fatal(err)
	}
	defer st.Close()
	clk := clock.NewFake(time.Date(2026, 11, 29, 20, 1, 0, 0, time.UTC))
	h := hub.New(st, strings.NewReader("0123456789abcdef"), slog.New(slog.NewTextHandler(io.Discard, nil)))
	var bots []*Bot
	var sess []*hub.Session
	for i := 0; i < 8; i++ {
		b := New(1, i, 0, false)
		b.Race = &RaceBot{Announce: i == 0, Laps: 2}
		s, err := h.Open("10.0.1."+string(rune('a'+i)), sink{b}, clk.Now())
		if err != nil {
			t.Fatal(err)
		}
		for _, f := range b.Start() {
			s.Handle(f, clk.Now())
		}
		bots, sess = append(bots, b), append(sess, s)
	}
	dt := time.Second / shared.SendHz
	secs := 6 * 60
	for k := 0; k < secs*shared.SendHz; k++ {
		now := clk.Add(dt)
		for i, b := range bots {
			for _, f := range b.Step(now.UnixMilli(), dt.Seconds()) {
				sess[i].Handle(f, now)
			}
		}
		h.Tick(now)
	}
	var order string
	for i, b := range bots {
		r := b.Race
		if r.Ends != 1 || r.FieldSize != 8 || r.Refusals != 0 || (i == 7 && !r.finished) {
			t.Fatalf("bot %d: ends %d field %d refusals %d finished %v", i, r.Ends, r.FieldSize, r.Refusals, r.finished)
		}
		o := fmt.Sprint(r.Order)
		if i > 0 && o != order {
			t.Errorf("bot %d order %s, bot 0 %s", i, o, order)
		}
		order = o
		mbh := float64(b.TxBytes+b.RxBytes) / float64(secs) * 3600 / 1e6
		if mbh > 8 {
			t.Errorf("bot %d: %.2f MB/h over the data budget", i, mbh)
		}
	}
	for d := range h.Stats.Drops {
		if n := h.Stats.Drops[d].Load(); n != 0 {
			t.Errorf("%d drops for %s", n, hub.DropName(d))
		}
	}
	t.Logf("order %s", order)
}
