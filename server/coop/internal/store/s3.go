package store

// S3 (specs/coop.md v5 "Město žije i o samotě"): records and challenges, signs and their thanks,
// traces. The tables come from S0 (records, challenges, notes, traces) and S3 (note_thanks,
// counters); every time comes from the caller.

import (
	"database/sql"
	"errors"
	"fmt"
	"sort"
	"time"

	"coop/internal/rules"
	"coop/internal/shared"
)

// Score is one minigame result (stars, score, played ms).
type Score struct {
	Stars uint32
	Score int32
	Ms    uint32
}

func beats(a, b Score) bool {
	return rules.Beats(rules.Score{Stars: int(a.Stars), Score: int(a.Score), Ms: int(a.Ms)},
		rules.Score{Stars: int(b.Stars), Score: int(b.Score), Ms: int(b.Ms)})
}

// Best is a result with its player.
type Best struct {
	ID   []byte
	Name Name
	Score
}

// ResultOut says which records a result set.
type ResultOut struct{ Day, All, Challenge bool }

// AddResult keeps the best result of the UTC day (day = floor(t/86400)) and of all time (day = -1)
// per spot, and the best result of the player per spot in the last keep_challenge_days (the
// challenge, with its seed). A tie keeps the older row.
func (s *Store) AddResult(city, spot uint32, id []byte, sc Score, seed uint32, now time.Time) (ResultOut, error) {
	var out ResultOut
	tx, err := s.db.Begin()
	if err != nil {
		return out, fmt.Errorf("store: result: %w", err)
	}
	defer tx.Rollback()
	t := now.Unix()
	for _, day := range []int64{t / 86400, -1} {
		var old Score
		err := tx.QueryRow(`SELECT stars, score, ms FROM records WHERE city = ? AND spot = ? AND day = ?`, city, spot, day).Scan(&old.Stars, &old.Score, &old.Ms)
		if err != nil && !errors.Is(err, sql.ErrNoRows) {
			return out, fmt.Errorf("store: result: %w", err)
		}
		if err == nil && !beats(sc, old) {
			continue
		}
		if _, err := tx.Exec(`DELETE FROM records WHERE city = ? AND spot = ? AND day = ?`, city, spot, day); err != nil {
			return out, fmt.Errorf("store: result: %w", err)
		}
		if _, err := tx.Exec(`INSERT INTO records (city, spot, day, id, stars, score, ms, created_s) VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
			city, spot, day, id, sc.Stars, sc.Score, sc.Ms, t); err != nil {
			return out, fmt.Errorf("store: result: %w", err)
		}
		if day < 0 {
			out.All = true
		} else {
			out.Day = true
		}
	}
	var old Score
	var created int64
	err = tx.QueryRow(`SELECT stars, score, ms, created_s FROM challenges WHERE city = ? AND spot = ? AND id = ?`, city, spot, id).Scan(&old.Stars, &old.Score, &old.Ms, &created)
	if err != nil && !errors.Is(err, sql.ErrNoRows) {
		return out, fmt.Errorf("store: result: %w", err)
	}
	if err != nil || beats(sc, old) || created < t-shared.KeepChallengeDays*86400 {
		if _, err := tx.Exec(`DELETE FROM challenges WHERE city = ? AND spot = ? AND id = ?`, city, spot, id); err != nil {
			return out, fmt.Errorf("store: result: %w", err)
		}
		if _, err := tx.Exec(`INSERT INTO challenges (city, spot, id, seed, stars, score, ms, created_s) VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
			city, spot, id, seed, sc.Stars, sc.Score, sc.Ms, t); err != nil {
			return out, fmt.Errorf("store: result: %w", err)
		}
		out.Challenge = true
	}
	return out, tx.Commit()
}

// SpotRecord is the best of the day and of all time at one spot (nil = none).
type SpotRecord struct {
	Spot     uint32
	Day, All *Best
}

// Challenge is a result of the last week that others can try to beat.
type Challenge struct {
	Spot uint32
	Best
	Seed uint32
	AgeS uint32
}

// Board lists the records of today and of all time and the best perSpot challenges per spot of
// the city, spots in order. Rows of players without a profile are left out.
func (s *Store) Board(city uint32, perSpot int, now time.Time) ([]SpotRecord, []Challenge, error) {
	t := now.Unix()
	rows, err := s.db.Query(`SELECT r.spot, r.day, r.id, p.adj, p.noun, p.num, r.stars, r.score, r.ms
		FROM records r JOIN players p ON p.id = r.id WHERE r.city = ? AND (r.day = ? OR r.day = -1) ORDER BY r.spot`, city, t/86400)
	if err != nil {
		return nil, nil, fmt.Errorf("store: board: %w", err)
	}
	by := map[uint32]*SpotRecord{}
	var recs []*SpotRecord
	for rows.Next() {
		var spot uint32
		var day int64
		b := &Best{}
		if err := rows.Scan(&spot, &day, &b.ID, &b.Name.Adj, &b.Name.Noun, &b.Name.Num, &b.Stars, &b.Score.Score, &b.Ms); err != nil {
			rows.Close()
			return nil, nil, fmt.Errorf("store: board: %w", err)
		}
		r := by[spot]
		if r == nil {
			r = &SpotRecord{Spot: spot}
			by[spot] = r
			recs = append(recs, r)
		}
		if day < 0 {
			r.All = b
		} else {
			r.Day = b
		}
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, nil, fmt.Errorf("store: board: %w", err)
	}
	out := make([]SpotRecord, len(recs))
	for i, r := range recs {
		out[i] = *r
	}
	rows, err = s.db.Query(`SELECT c.spot, c.id, p.adj, p.noun, p.num, c.stars, c.score, c.ms, c.seed, c.created_s
		FROM challenges c JOIN players p ON p.id = c.id WHERE c.city = ? AND c.created_s >= ?`, city, t-shared.KeepChallengeDays*86400)
	if err != nil {
		return nil, nil, fmt.Errorf("store: board: %w", err)
	}
	defer rows.Close()
	var all []Challenge
	for rows.Next() {
		var c Challenge
		var created int64
		if err := rows.Scan(&c.Spot, &c.ID, &c.Name.Adj, &c.Name.Noun, &c.Name.Num, &c.Stars, &c.Score.Score, &c.Ms, &c.Seed, &created); err != nil {
			return nil, nil, fmt.Errorf("store: board: %w", err)
		}
		c.AgeS = uint32(max(0, t-created))
		all = append(all, c)
	}
	if err := rows.Err(); err != nil {
		return nil, nil, fmt.Errorf("store: board: %w", err)
	}
	sort.SliceStable(all, func(i, j int) bool {
		if all[i].Spot != all[j].Spot {
			return all[i].Spot < all[j].Spot
		}
		if beats(all[i].Score, all[j].Score) != beats(all[j].Score, all[i].Score) {
			return beats(all[i].Score, all[j].Score)
		}
		return string(all[i].ID) < string(all[j].ID)
	})
	var chs []Challenge
	n := 0
	for i, c := range all {
		if i > 0 && c.Spot != all[i-1].Spot {
			n = 0
		}
		if n < perSpot {
			chs = append(chs, c)
		}
		n++
	}
	return out, chs, nil
}

// Note is a sign left by a player.
type Note struct {
	Note      uint32
	City      uint32
	ID        []byte
	Name      Name
	Kind      uint32
	ThingKind uint32
	Thing     uint32
	XDm, YDm  int32
	AgeS      uint32
	Thanks    uint32
	Thanked   bool // by the asking player
}

// nextID draws the next number of a counter (sign ids are never reused, so a thank cannot land
// on a later sign).
func nextID(tx *sql.Tx, name string) (int64, error) {
	if _, err := tx.Exec(`INSERT INTO counters (name, v) VALUES (?, 0) ON CONFLICT(name) DO NOTHING`, name); err != nil {
		return 0, err
	}
	if _, err := tx.Exec(`UPDATE counters SET v = v + 1 WHERE name = ?`, name); err != nil {
		return 0, err
	}
	var v int64
	err := tx.QueryRow(`SELECT v FROM counters WHERE name = ?`, name).Scan(&v)
	return v, err
}

// PutNote stores a sign; with notes_max signs of the player already (any city) the oldest go.
// It returns the new id and how many old signs were taken down.
func (s *Store) PutNote(n Note, now time.Time) (uint32, int, error) {
	tx, err := s.db.Begin()
	if err != nil {
		return 0, 0, fmt.Errorf("store: put note: %w", err)
	}
	defer tx.Rollback()
	var have int
	if err := tx.QueryRow(`SELECT COUNT(*) FROM notes WHERE id = ?`, n.ID).Scan(&have); err != nil {
		return 0, 0, fmt.Errorf("store: put note: %w", err)
	}
	removed := 0
	if over := have - shared.NotesMax + 1; over > 0 {
		res, err := tx.Exec(`DELETE FROM notes WHERE rowid IN (SELECT rowid FROM notes WHERE id = ? ORDER BY created_s, rowid LIMIT ?)`, n.ID, over)
		if err != nil {
			return 0, 0, fmt.Errorf("store: put note: %w", err)
		}
		k, _ := res.RowsAffected()
		removed = int(k)
	}
	id, err := nextID(tx, "note")
	if err != nil {
		return 0, 0, fmt.Errorf("store: put note: %w", err)
	}
	if _, err := tx.Exec(`INSERT INTO notes (rowid, city, id, template, thing_kind, thing, x_dm, y_dm, created_s) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		id, n.City, n.ID, n.Kind, n.ThingKind, n.Thing, n.XDm, n.YDm, now.Unix()); err != nil {
		return 0, 0, fmt.Errorf("store: put note: %w", err)
	}
	return uint32(id), removed, tx.Commit()
}

// DelNote takes down an own sign; false when there is no such sign of id.
func (s *Store) DelNote(note uint32, id []byte) (bool, error) {
	res, err := s.db.Exec(`DELETE FROM notes WHERE rowid = ? AND id = ?`, note, id)
	if err != nil {
		return false, fmt.Errorf("store: del note: %w", err)
	}
	n, _ := res.RowsAffected()
	return n > 0, nil
}

const noteCols = `n.rowid, n.city, n.id, p.adj, p.noun, p.num, n.template, n.thing_kind, n.thing, n.x_dm, n.y_dm, n.created_s,
	(SELECT COUNT(*) FROM note_thanks t WHERE t.note = n.rowid),
	(SELECT COUNT(*) FROM note_thanks t WHERE t.note = n.rowid AND t.thanker = ?)`

func scanNotes(rows *sql.Rows, t int64) ([]Note, error) {
	defer rows.Close()
	var out []Note
	for rows.Next() {
		var n Note
		var created int64
		var thanked int
		if err := rows.Scan(&n.Note, &n.City, &n.ID, &n.Name.Adj, &n.Name.Noun, &n.Name.Num, &n.Kind, &n.ThingKind, &n.Thing,
			&n.XDm, &n.YDm, &created, &n.Thanks, &thanked); err != nil {
			return nil, err
		}
		n.AgeS = uint32(max(0, t-created))
		n.Thanked = thanked > 0
		out = append(out, n)
	}
	return out, rows.Err()
}

// NoteByID returns a live sign (ok false when gone).
func (s *Store) NoteByID(note uint32, now time.Time) (Note, bool, error) {
	t := now.Unix()
	rows, err := s.db.Query(`SELECT `+noteCols+` FROM notes n JOIN players p ON p.id = n.id WHERE n.rowid = ? AND n.created_s >= ?`,
		[]byte{}, note, t-shared.KeepNoteDays*86400)
	if err != nil {
		return Note{}, false, fmt.Errorf("store: note: %w", err)
	}
	ns, err := scanNotes(rows, t)
	if err != nil {
		return Note{}, false, fmt.Errorf("store: note: %w", err)
	}
	if len(ns) == 0 {
		return Note{}, false, nil
	}
	return ns[0], true, nil
}

// NotesNear lists the live signs of a city within rangeM of (x, y) (decimetres), nearest first, at
// most max of others; the asker's own signs of the city always come along. hasPose false = no
// distance filter (the asker has not driven yet).
func (s *Store) NotesNear(city uint32, me []byte, x, y int32, hasPose bool, rangeM float64, maxN int, now time.Time) ([]Note, error) {
	t := now.Unix()
	rows, err := s.db.Query(`SELECT `+noteCols+` FROM notes n JOIN players p ON p.id = n.id WHERE n.city = ? AND n.created_s >= ?`,
		me, city, t-shared.KeepNoteDays*86400)
	if err != nil {
		return nil, fmt.Errorf("store: notes: %w", err)
	}
	all, err := scanNotes(rows, t)
	if err != nil {
		return nil, fmt.Errorf("store: notes: %w", err)
	}
	d2 := func(n Note) float64 {
		dx, dy := float64(n.XDm-x)/10, float64(n.YDm-y)/10
		return dx*dx + dy*dy
	}
	sort.SliceStable(all, func(i, j int) bool {
		if d2(all[i]) != d2(all[j]) {
			return d2(all[i]) < d2(all[j])
		}
		return all[i].Note < all[j].Note
	})
	var out []Note
	others := 0
	for _, n := range all {
		if string(n.ID) == string(me) {
			out = append(out, n)
			continue
		}
		if others >= maxN || (hasPose && d2(n) > rangeM*rangeM) {
			continue
		}
		others++
		out = append(out, n)
	}
	return out, nil
}

// ErrThanked: this player thanked for the sign already (or it is the own sign).
var ErrThanked = errors.New("store: thanked already")

// Thank stores a thank of thanker for a sign. delivered = the author got it already (online).
func (s *Store) Thank(n Note, thanker []byte, delivered bool, now time.Time) error {
	if string(n.ID) == string(thanker) {
		return ErrThanked
	}
	d := 0
	if delivered {
		d = 1
	}
	res, err := s.db.Exec(`INSERT OR IGNORE INTO note_thanks (note, author, thanker, kind, created_s, delivered) VALUES (?, ?, ?, ?, ?, ?)`,
		n.Note, n.ID, thanker, n.Kind, now.Unix(), d)
	if err != nil {
		return fmt.Errorf("store: thank: %w", err)
	}
	if k, _ := res.RowsAffected(); k == 0 {
		return ErrThanked
	}
	return nil
}

// Thank is one thank for a sign of the author, from a thanker.
type Thank struct {
	Note uint32
	ID   []byte // the thanker
	Name Name
	Kind uint32
}

// TakeThanks returns the thanks for the author's signs not delivered yet and marks them delivered.
func (s *Store) TakeThanks(author []byte) ([]Thank, error) {
	tx, err := s.db.Begin()
	if err != nil {
		return nil, fmt.Errorf("store: thanks: %w", err)
	}
	defer tx.Rollback()
	rows, err := tx.Query(`SELECT t.note, t.thanker, COALESCE(p.adj, 0), COALESCE(p.noun, 0), COALESCE(p.num, 1), t.kind
		FROM note_thanks t LEFT JOIN players p ON p.id = t.thanker WHERE t.author = ? AND t.delivered = 0 ORDER BY t.created_s, t.note`, author)
	if err != nil {
		return nil, fmt.Errorf("store: thanks: %w", err)
	}
	var out []Thank
	for rows.Next() {
		var th Thank
		if err := rows.Scan(&th.Note, &th.ID, &th.Name.Adj, &th.Name.Noun, &th.Name.Num, &th.Kind); err != nil {
			rows.Close()
			return nil, fmt.Errorf("store: thanks: %w", err)
		}
		out = append(out, th)
	}
	rows.Close()
	if len(out) == 0 {
		return nil, nil
	}
	if _, err := tx.Exec(`UPDATE note_thanks SET delivered = 1 WHERE author = ? AND delivered = 0`, author); err != nil {
		return nil, fmt.Errorf("store: thanks: %w", err)
	}
	return out, tx.Commit()
}

// TraceRow is a stored trace: the encoded samples (a marshalled Trace without name and age).
type TraceRow struct {
	ID    []byte
	Name  Name
	Poses []byte
	AgeS  uint32
}

// PutTrace replaces the trace of a player in a city (one per player and city: the last minutes).
func (s *Store) PutTrace(city uint32, id, poses []byte, now time.Time) error {
	tx, err := s.db.Begin()
	if err != nil {
		return fmt.Errorf("store: put trace: %w", err)
	}
	defer tx.Rollback()
	if _, err := tx.Exec(`DELETE FROM traces WHERE city = ? AND id = ?`, city, id); err != nil {
		return fmt.Errorf("store: put trace: %w", err)
	}
	if _, err := tx.Exec(`INSERT INTO traces (city, id, poses, created_s) VALUES (?, ?, ?, ?)`, city, id, poses, now.Unix()); err != nil {
		return fmt.Errorf("store: put trace: %w", err)
	}
	return tx.Commit()
}

// ClearTraces deletes every trace of a player (the traces switch went off).
func (s *Store) ClearTraces(id []byte) error {
	if _, err := s.db.Exec(`DELETE FROM traces WHERE id = ?`, id); err != nil {
		return fmt.Errorf("store: clear traces: %w", err)
	}
	return nil
}

// Traces lists the live traces of a city, newest first (at most limit rows).
func (s *Store) Traces(city uint32, limit int, now time.Time) ([]TraceRow, error) {
	t := now.Unix()
	rows, err := s.db.Query(`SELECT tr.id, p.adj, p.noun, p.num, tr.poses, tr.created_s FROM traces tr JOIN players p ON p.id = tr.id
		WHERE tr.city = ? AND tr.created_s >= ? ORDER BY tr.created_s DESC LIMIT ?`, city, t-shared.KeepTraceH*3600, limit)
	if err != nil {
		return nil, fmt.Errorf("store: traces: %w", err)
	}
	defer rows.Close()
	var out []TraceRow
	for rows.Next() {
		var r TraceRow
		var created int64
		if err := rows.Scan(&r.ID, &r.Name.Adj, &r.Name.Noun, &r.Name.Num, &r.Poses, &created); err != nil {
			return nil, fmt.Errorf("store: traces: %w", err)
		}
		r.AgeS = uint32(max(0, t-created))
		out = append(out, r)
	}
	return out, rows.Err()
}
