package store

import (
	"path/filepath"
	"testing"
	"time"

	"coop/internal/shared"
)

func TestPartyWeekAddsAndExpires(t *testing.T) {
	s := open(t)
	code := []byte{1, 2, 3, 4, 5, 6}
	if dm, err := s.PartyWeek(code, 2970); err != nil || dm != 0 {
		t.Fatalf("empty: %d %v", dm, err)
	}
	start := int64(1795996800) // Monday 2026-11-30 00:00 UTC
	if dm, err := s.AddPartyWeek(code, 2970, start, 1200); err != nil || dm != 1200 {
		t.Fatalf("first add: %d %v", dm, err)
	}
	if dm, _ := s.AddPartyWeek(code, 2970, start, 34); dm != 1234 {
		t.Errorf("second add: %d", dm)
	}
	if dm, _ := s.AddPartyWeek(code, 2971, start+7*86400, 5); dm != 5 {
		t.Errorf("next week starts from zero: %d", dm)
	}
	if dm, _ := s.PartyWeek(code, 2970); dm != 1234 {
		t.Errorf("read: %d", dm)
	}
	// keep_party_week_days after the start of the week the row goes
	at := time.Unix(start+shared.KeepPartyWeekDays*86400+1, 0)
	if _, err := s.Purge(at); err != nil {
		t.Fatal(err)
	}
	if dm, _ := s.PartyWeek(code, 2970); dm != 0 {
		t.Errorf("week after retention: %d", dm)
	}
	if dm, _ := s.PartyWeek(code, 2971); dm != 5 {
		t.Errorf("newer week purged: %d", dm)
	}
}

// The S4 database (no party_weeks) opens with the S5 schema and keeps every row.
func TestSchemaS4ToS5KeepsData(t *testing.T) {
	path := filepath.Join(t.TempDir(), "coop.db")
	s, err := Open(path)
	if err != nil {
		t.Fatal(err)
	}
	a := player(t, s, 1, t0)
	if err := s.NewParty([]byte{9, 9, 9, 9, 9, 9}, a, t0); err != nil {
		t.Fatal(err)
	}
	if _, err := s.AddResult(0, 1, a, Score{Stars: 3, Score: 5, Ms: 5}, 1, t0); err != nil {
		t.Fatal(err)
	}
	if err := s.Exec(`DROP TABLE party_weeks`); err != nil { // as created by S4
		t.Fatal(err)
	}
	s.Close()
	s, err = Open(path)
	if err != nil {
		t.Fatal(err)
	}
	defer s.Close()
	for tab, want := range map[string]int{"players": 1, "parties": 1, "party_members": 1, "records": 2, "challenges": 1} {
		if n, _ := s.Count(tab); n != want {
			t.Errorf("%s after reopen: %d, want %d", tab, n, want)
		}
	}
	if dm, err := s.AddPartyWeek([]byte{9, 9, 9, 9, 9, 9}, 2970, 1795996800, 7); err != nil || dm != 7 {
		t.Errorf("party week on the old database: %d %v", dm, err)
	}
}
