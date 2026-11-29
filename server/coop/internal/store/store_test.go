package store

import (
	"errors"
	"path/filepath"
	"testing"
	"time"
)

var t0 = time.Date(2026, 11, 29, 20, 0, 0, 0, time.UTC)

func open(t *testing.T) *Store {
	s, err := Open(filepath.Join(t.TempDir(), "coop.db"))
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { s.Close() })
	return s
}

func TestHelloKeepsNameChecksKey(t *testing.T) {
	s := open(t)
	id := []byte("0123456789abcdef")
	p, err := s.Hello(id, []byte("hash-a"), Name{1, 2, 3}, Look{Car: 4}, t0)
	if err != nil || p.Name != (Name{1, 2, 3}) {
		t.Fatalf("new: %+v %v", p, err)
	}
	p, err = s.Hello(id, []byte("hash-a"), Name{9, 9, 9}, Look{Car: 5}, t0.Add(time.Hour))
	if err != nil || p.Name != (Name{1, 2, 3}) || p.Look.Car != 5 {
		t.Fatalf("known id keeps its name: %+v %v", p, err)
	}
	if _, err := s.Hello(id, []byte("hash-b"), Name{}, Look{}, t0); !errors.Is(err, ErrBadKey) {
		t.Fatalf("other key: %v", err)
	}
}

func TestRenameOncePerDay(t *testing.T) {
	s := open(t)
	id := []byte("0123456789abcdef")
	if _, err := s.Hello(id, []byte("h"), Name{1, 1, 1}, Look{}, t0); err != nil {
		t.Fatal(err)
	}
	if err := s.Rename(id, Name{2, 2, 2}, t0); err != nil {
		t.Fatal(err)
	}
	if err := s.Rename(id, Name{3, 3, 3}, t0.Add(3*time.Hour)); !errors.Is(err, ErrRenameLimit) {
		t.Fatalf("second rename the same day: %v", err)
	}
	if err := s.Rename(id, Name{3, 3, 3}, t0.Add(5*time.Hour)); err != nil {
		t.Fatalf("next UTC day: %v", err)
	}
	p, _ := s.Hello(id, []byte("h"), Name{}, Look{}, t0.Add(6*time.Hour))
	if p.Name != (Name{3, 3, 3}) {
		t.Fatalf("name %+v", p.Name)
	}
}

func TestParty(t *testing.T) {
	s := open(t)
	if err := s.NewParty([]byte("abcdef"), []byte("owner"), t0); err != nil {
		t.Fatal(err)
	}
	if err := s.JoinParty([]byte("abcdef"), []byte("guest"), t0); err != nil {
		t.Fatal(err)
	}
	if err := s.JoinParty([]byte("zzzzzz"), []byte("guest"), t0); !errors.Is(err, ErrNoParty) {
		t.Fatalf("unknown code: %v", err)
	}
	if n, _ := s.Count("party_members"); n != 2 {
		t.Fatalf("members %d", n)
	}
}

// Retention: traces 72 h, notes and challenges a week, profiles a year after the last visit.
func TestPurge(t *testing.T) {
	s := open(t)
	old, fresh := []byte("old-player-00000"), []byte("new-player-00000")
	if _, err := s.Hello(old, []byte("h"), Name{}, Look{}, t0.AddDate(-1, 0, -1)); err != nil {
		t.Fatal(err)
	}
	if _, err := s.Hello(fresh, []byte("h"), Name{}, Look{}, t0.AddDate(0, 0, -300)); err != nil {
		t.Fatal(err)
	}
	ins := func(q string, age time.Duration) {
		if err := s.Exec(q, t0.Add(-age).Unix()); err != nil {
			t.Fatal(err)
		}
	}
	ins(`INSERT INTO traces (city, id, poses, created_s) VALUES (0, x'00', x'00', ?)`, 73*time.Hour)
	ins(`INSERT INTO traces (city, id, poses, created_s) VALUES (0, x'00', x'00', ?)`, 71*time.Hour)
	ins(`INSERT INTO notes (city, id, template, thing_kind, thing, x_dm, y_dm, created_s) VALUES (0, x'00', 1, 0, 0, 0, 0, ?)`, 8*24*time.Hour)
	ins(`INSERT INTO notes (city, id, template, thing_kind, thing, x_dm, y_dm, created_s) VALUES (0, x'00', 1, 0, 0, 0, 0, ?)`, 6*24*time.Hour)
	ins(`INSERT INTO challenges (city, spot, id, seed, stars, score, ms, created_s) VALUES (0, 0, x'00', 1, 1, 1, 1, ?)`, 8*24*time.Hour)
	n, err := s.Purge(t0)
	if err != nil {
		t.Fatal(err)
	}
	if n != 4 {
		t.Errorf("purged %d rows, want 4 (trace, note, challenge, old profile)", n)
	}
	for table, want := range map[string]int{"traces": 1, "notes": 1, "challenges": 0, "players": 1} {
		if got, _ := s.Count(table); got != want {
			t.Errorf("%s: %d rows, want %d", table, got, want)
		}
	}
}
