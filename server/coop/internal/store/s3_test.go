package store

import (
	"errors"
	"path/filepath"
	"testing"
	"time"

	"coop/internal/shared"
)

func player(t *testing.T, s *Store, n byte, now time.Time) []byte {
	id := make([]byte, 16)
	for i := range id {
		id[i] = n
	}
	if _, err := s.Hello(id, []byte{n}, Name{Adj: uint32(n), Noun: 1, Num: 2}, Look{}, now); err != nil {
		t.Fatal(err)
	}
	return id
}

func TestResultsRecordsAndChallenges(t *testing.T) {
	s := open(t)
	a, b := player(t, s, 1, t0), player(t, s, 2, t0)
	out, err := s.AddResult(0, 4, a, Score{Stars: 2, Score: 150, Ms: 90000}, 7, t0)
	if err != nil || !out.Day || !out.All || !out.Challenge {
		t.Fatalf("first result: %+v %v", out, err)
	}
	// a tie keeps the older record, a worse result keeps the own challenge
	out, _ = s.AddResult(0, 4, b, Score{Stars: 2, Score: 150, Ms: 90000}, 8, t0.Add(time.Minute))
	if out.Day || out.All || !out.Challenge {
		t.Errorf("tie: %+v", out)
	}
	out, _ = s.AddResult(0, 4, a, Score{Stars: 1, Score: 999, Ms: 1}, 9, t0.Add(2*time.Minute))
	if out.Day || out.All || out.Challenge {
		t.Errorf("worse: %+v", out)
	}
	// the next UTC day: a worse result is the record of that day, not of all time
	day2 := t0.Add(5 * time.Hour)
	out, _ = s.AddResult(0, 4, b, Score{Stars: 1, Score: 10, Ms: 1000}, 10, day2)
	if !out.Day || out.All {
		t.Errorf("next day: %+v", out)
	}
	recs, chs, err := s.Board(0, 2, day2)
	if err != nil {
		t.Fatal(err)
	}
	if len(recs) != 1 || recs[0].Spot != 4 || string(recs[0].Day.ID) != string(b) || string(recs[0].All.ID) != string(a) || recs[0].All.Score.Score != 150 {
		t.Fatalf("records: %+v", recs)
	}
	if len(chs) != 2 || string(chs[0].ID) != string(a) || chs[0].Seed != 7 || string(chs[1].ID) != string(b) || chs[1].Seed != 8 {
		t.Fatalf("challenges: %+v", chs)
	}
	if chs[0].AgeS != uint32(day2.Sub(t0).Seconds()) {
		t.Errorf("age %d", chs[0].AgeS)
	}
	_, chs, _ = s.Board(0, 1, day2)
	if len(chs) != 1 || string(chs[0].ID) != string(a) {
		t.Errorf("per spot 1: %+v", chs)
	}
	// a week later the challenges and the day records are gone, the all-time record stays
	later := t0.Add(time.Duration(shared.KeepChallengeDays)*24*time.Hour + 6*time.Hour)
	recs, chs, _ = s.Board(0, 2, later)
	if len(chs) != 0 || len(recs) != 1 || recs[0].Day != nil || recs[0].All == nil {
		t.Errorf("a week later: %+v %+v", recs, chs)
	}
	if _, err := s.Purge(later); err != nil {
		t.Fatal(err)
	}
	if n, _ := s.Count("challenges"); n != 0 {
		t.Errorf("challenges after purge: %d", n)
	}
	if n, _ := s.Count("records"); n != 1 {
		t.Errorf("records after purge: %d (the all-time one stays)", n)
	}
}

func TestNotesMaxThanksAndPurge(t *testing.T) {
	s := open(t)
	a, b := player(t, s, 1, t0), player(t, s, 2, t0)
	var ids []uint32
	for i := 0; i < shared.NotesMax+1; i++ {
		id, removed, err := s.PutNote(Note{City: 1, ID: a, Kind: 1, XDm: int32(i * 100)}, t0.Add(time.Duration(i)*time.Minute))
		if err != nil {
			t.Fatal(err)
		}
		if want := 0; i == shared.NotesMax {
			want = 1
			if removed != want {
				t.Errorf("note %d removed %d, want %d", i, removed, want)
			}
		}
		ids = append(ids, id)
	}
	if n, _ := s.Count("notes"); n != shared.NotesMax {
		t.Errorf("notes: %d, want %d", n, shared.NotesMax)
	}
	if ids[0] == ids[len(ids)-1] || ids[len(ids)-1] != ids[0]+uint32(shared.NotesMax) {
		t.Errorf("ids are not fresh: %v", ids)
	}
	if _, ok, _ := s.NoteByID(ids[0], t0.Add(time.Hour)); ok {
		t.Errorf("the oldest sign is still there")
	}
	ns, err := s.NotesNear(1, b, 0, 0, true, 15, 10, t0.Add(time.Hour))
	if err != nil {
		t.Fatal(err)
	}
	if len(ns) != 1 || ns[0].Note != ids[1] || ns[0].XDm != 100 {
		t.Fatalf("near (15 m): %+v", ns)
	}
	own, _ := s.NotesNear(1, a, 0, 0, true, 25, 0, t0.Add(time.Hour))
	if len(own) != shared.NotesMax {
		t.Errorf("own signs always come: %d", len(own))
	}
	n := ns[0]
	if err := s.Thank(n, b, false, t0.Add(time.Hour)); err != nil {
		t.Fatal(err)
	}
	if err := s.Thank(n, b, false, t0.Add(time.Hour)); !errors.Is(err, ErrThanked) {
		t.Errorf("second thank: %v", err)
	}
	if err := s.Thank(n, a, false, t0.Add(time.Hour)); !errors.Is(err, ErrThanked) {
		t.Errorf("own thank: %v", err)
	}
	ns, _ = s.NotesNear(1, b, 0, 0, true, 15, 10, t0.Add(time.Hour))
	if ns[0].Thanks != 1 || !ns[0].Thanked {
		t.Errorf("thanks: %+v", ns[0])
	}
	got, err := s.TakeThanks(a)
	if err != nil || len(got) != 1 || string(got[0].ID) != string(b) || got[0].Note != n.Note || got[0].Name.Adj != 2 {
		t.Fatalf("take thanks: %+v %v", got, err)
	}
	if got, _ := s.TakeThanks(a); len(got) != 0 {
		t.Errorf("thanks delivered twice")
	}
	if ok, _ := s.DelNote(ids[1], b); ok {
		t.Errorf("deleted someone else's sign")
	}
	if ok, _ := s.DelNote(ids[1], a); !ok {
		t.Errorf("own sign not deleted")
	}
	week := t0.Add(time.Duration(shared.KeepNoteDays)*24*time.Hour + 2*time.Hour) // after the signs and the thank
	if ns, _ := s.NotesNear(1, b, 0, 0, false, 0, 10, week); len(ns) != 0 {
		t.Errorf("signs after a week: %+v", ns)
	}
	if _, err := s.Purge(week); err != nil {
		t.Fatal(err)
	}
	for _, tb := range []string{"notes", "note_thanks"} {
		if n, _ := s.Count(tb); n != 0 {
			t.Errorf("%s after purge: %d", tb, n)
		}
	}
}

func TestTracesReplaceAndExpire(t *testing.T) {
	s := open(t)
	a := player(t, s, 1, t0)
	if err := s.PutTrace(2, a, []byte{1}, t0); err != nil {
		t.Fatal(err)
	}
	if err := s.PutTrace(2, a, []byte{2}, t0.Add(time.Minute)); err != nil {
		t.Fatal(err)
	}
	if err := s.PutTrace(3, a, []byte{3}, t0.Add(time.Minute)); err != nil {
		t.Fatal(err)
	}
	rs, err := s.Traces(2, 10, t0.Add(3*time.Hour))
	if err != nil || len(rs) != 1 || rs[0].Poses[0] != 2 || rs[0].AgeS != uint32((3*time.Hour-time.Minute).Seconds()) {
		t.Fatalf("traces: %+v %v", rs, err)
	}
	late := t0.Add(time.Duration(shared.KeepTraceH)*time.Hour + 2*time.Minute)
	if rs, _ := s.Traces(2, 10, late); len(rs) != 0 {
		t.Errorf("traces after 72 h: %d", len(rs))
	}
	if _, err := s.Purge(late); err != nil {
		t.Fatal(err)
	}
	if n, _ := s.Count("traces"); n != 0 {
		t.Errorf("traces after purge: %d", n)
	}
	_ = s.PutTrace(2, a, []byte{4}, late)
	if err := s.ClearTraces(a); err != nil {
		t.Fatal(err)
	}
	if n, _ := s.Count("traces"); n != 0 {
		t.Errorf("traces after clear: %d", n)
	}
}

// The S2 database (records … traces from S0, no note_thanks, no counters) opens with the S3 schema
// and keeps every row; the first sign gets id 1 even with S0 sign rows present.
func TestSchemaS2ToS3KeepsData(t *testing.T) {
	path := filepath.Join(t.TempDir(), "coop.db")
	s, err := Open(path)
	if err != nil {
		t.Fatal(err)
	}
	a := player(t, s, 1, t0)
	if _, err := s.AddResult(0, 1, a, Score{Stars: 3, Score: 5, Ms: 5}, 1, t0); err != nil {
		t.Fatal(err)
	}
	for _, q := range []string{`DROP TABLE note_thanks`, `DROP TABLE counters`, `DROP INDEX records_spot`, `DROP INDEX notes_city`} {
		if err := s.Exec(q); err != nil { // as created by S2
			t.Fatal(err)
		}
	}
	s.Close()
	s, err = Open(path)
	if err != nil {
		t.Fatal(err)
	}
	defer s.Close()
	if n, _ := s.Count("players"); n != 1 {
		t.Errorf("players after reopen: %d", n)
	}
	if n, _ := s.Count("records"); n != 2 {
		t.Errorf("records after reopen: %d", n)
	}
	id, _, err := s.PutNote(Note{City: 0, ID: a, Kind: 2}, t0)
	if err != nil || id != 1 {
		t.Errorf("first sign: %d %v", id, err)
	}
}
