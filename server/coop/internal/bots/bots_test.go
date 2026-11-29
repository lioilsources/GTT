package bots

import (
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
	for i := 0; i < 40; i++ {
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
