// Package store keeps the durable part of Spolu in SQLite (modernc.org/sqlite, no cgo):
// players, parties, contacts and consents, records and challenges, notes and traces, crew weeks (specs/coop.md "Data na
// serveru"). Positions are never stored. Every time comes from the caller.
package store

import (
	"database/sql"
	"errors"
	"fmt"
	"time"

	_ "modernc.org/sqlite"

	"coop/internal/shared"
)

// ErrBadKey: the id is known with another key.
var ErrBadKey = errors.New("store: id known with another key")

// ErrRenameLimit: no rename left today.
var ErrRenameLimit = errors.New("store: rename limit for today")

// Name and Look mirror the protocol messages.
type Name struct{ Adj, Noun, Num uint32 }
type Look struct{ Car, Paint, Wheels, Decal uint32 }

// Player is a stored profile.
type Player struct {
	ID   []byte
	Name Name
	Look Look
}

type Store struct{ db *sql.DB }

const schemaSQL = `
PRAGMA journal_mode = WAL;
PRAGMA busy_timeout = 5000;
CREATE TABLE IF NOT EXISTS players (
  id BLOB PRIMARY KEY,
  key_hash BLOB NOT NULL,
  adj INTEGER NOT NULL, noun INTEGER NOT NULL, num INTEGER NOT NULL,
  car INTEGER NOT NULL DEFAULT 0, paint INTEGER NOT NULL DEFAULT 0,
  wheels INTEGER NOT NULL DEFAULT 0, decal INTEGER NOT NULL DEFAULT 0,
  created_s INTEGER NOT NULL, seen_s INTEGER NOT NULL,
  rename_day INTEGER NOT NULL DEFAULT -1, renames INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS parties (
  code BLOB PRIMARY KEY,
  owner BLOB NOT NULL,
  created_s INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS party_members (
  code BLOB NOT NULL, id BLOB NOT NULL, joined_s INTEGER NOT NULL,
  PRIMARY KEY (code, id)
);
CREATE TABLE IF NOT EXISTS contacts (
  a BLOB NOT NULL, b BLOB NOT NULL, created_s INTEGER NOT NULL,
  PRIMARY KEY (a, b)
);
CREATE TABLE IF NOT EXISTS contact_wants (
  a BLOB NOT NULL, b BLOB NOT NULL, created_s INTEGER NOT NULL,
  PRIMARY KEY (a, b)
);
CREATE INDEX IF NOT EXISTS contact_wants_b ON contact_wants (b);
CREATE INDEX IF NOT EXISTS contacts_b ON contacts (b);
CREATE TABLE IF NOT EXISTS records (
  city INTEGER NOT NULL, spot INTEGER NOT NULL, day INTEGER NOT NULL,
  id BLOB NOT NULL, stars INTEGER NOT NULL, score INTEGER NOT NULL, ms INTEGER NOT NULL,
  created_s INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS challenges (
  city INTEGER NOT NULL, spot INTEGER NOT NULL, id BLOB NOT NULL, seed INTEGER NOT NULL,
  stars INTEGER NOT NULL, score INTEGER NOT NULL, ms INTEGER NOT NULL, created_s INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS notes (
  city INTEGER NOT NULL, id BLOB NOT NULL, template INTEGER NOT NULL, thing_kind INTEGER NOT NULL,
  thing INTEGER NOT NULL, x_dm INTEGER NOT NULL, y_dm INTEGER NOT NULL, created_s INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS traces (
  city INTEGER NOT NULL, id BLOB NOT NULL, poses BLOB NOT NULL, created_s INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS traces_created ON traces (created_s);
CREATE INDEX IF NOT EXISTS notes_created ON notes (created_s);
CREATE INDEX IF NOT EXISTS challenges_created ON challenges (created_s);
CREATE INDEX IF NOT EXISTS players_seen ON players (seen_s);
CREATE TABLE IF NOT EXISTS note_thanks (
  note INTEGER NOT NULL, author BLOB NOT NULL, thanker BLOB NOT NULL, kind INTEGER NOT NULL,
  created_s INTEGER NOT NULL, delivered INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (note, thanker)
);
CREATE INDEX IF NOT EXISTS note_thanks_author ON note_thanks (author, delivered);
CREATE TABLE IF NOT EXISTS counters (name TEXT PRIMARY KEY, v INTEGER NOT NULL);
CREATE INDEX IF NOT EXISTS records_spot ON records (city, spot, day);
CREATE INDEX IF NOT EXISTS challenges_spot ON challenges (city, spot, id);
CREATE INDEX IF NOT EXISTS notes_city ON notes (city);
CREATE INDEX IF NOT EXISTS notes_id ON notes (id);
CREATE INDEX IF NOT EXISTS traces_city ON traces (city, id);
CREATE TABLE IF NOT EXISTS race_records (
  city INTEGER NOT NULL, track INTEGER NOT NULL, day INTEGER NOT NULL, fp INTEGER NOT NULL,
  id BLOB NOT NULL, ms INTEGER NOT NULL, lap_ms INTEGER NOT NULL, created_s INTEGER NOT NULL,
  PRIMARY KEY (city, track, day)
);
CREATE TABLE IF NOT EXISTS party_weeks (
  code BLOB NOT NULL, week INTEGER NOT NULL, dm INTEGER NOT NULL, start_s INTEGER NOT NULL,
  PRIMARY KEY (code, week)
);
`

// Open opens (and creates) the database at path; ":memory:" works for tests.
func Open(path string) (*Store, error) {
	db, err := sql.Open("sqlite", path)
	if err != nil {
		return nil, fmt.Errorf("store: open %s: %w", path, err)
	}
	db.SetMaxOpenConns(1) // one writer; the server writes rarely (hello, rename, party)
	if _, err := db.Exec(schemaSQL); err != nil {
		db.Close()
		return nil, fmt.Errorf("store: schema: %w", err)
	}
	return &Store{db: db}, nil
}

func (s *Store) Close() error { return s.db.Close() }

// Hello loads or creates the player. A known id keeps its stored name and gets the new look.
func (s *Store) Hello(id, keyHash []byte, name Name, look Look, now time.Time) (Player, error) {
	tx, err := s.db.Begin()
	if err != nil {
		return Player{}, fmt.Errorf("store: hello: %w", err)
	}
	defer tx.Rollback()
	var kh []byte
	p := Player{ID: id, Look: look}
	err = tx.QueryRow(`SELECT key_hash, adj, noun, num FROM players WHERE id = ?`, id).Scan(&kh, &p.Name.Adj, &p.Name.Noun, &p.Name.Num)
	switch {
	case errors.Is(err, sql.ErrNoRows):
		p.Name = name
		_, err = tx.Exec(`INSERT INTO players (id, key_hash, adj, noun, num, car, paint, wheels, decal, created_s, seen_s)
			VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`, id, keyHash, name.Adj, name.Noun, name.Num,
			look.Car, look.Paint, look.Wheels, look.Decal, now.Unix(), now.Unix())
	case err != nil:
	case string(kh) != string(keyHash):
		return Player{}, ErrBadKey
	default:
		_, err = tx.Exec(`UPDATE players SET car = ?, paint = ?, wheels = ?, decal = ?, seen_s = ? WHERE id = ?`,
			look.Car, look.Paint, look.Wheels, look.Decal, now.Unix(), id)
	}
	if err != nil {
		return Player{}, fmt.Errorf("store: hello: %w", err)
	}
	return p, tx.Commit()
}

// Seen updates the last-seen time (on leave).
func (s *Store) Seen(id []byte, now time.Time) error {
	_, err := s.db.Exec(`UPDATE players SET seen_s = ? WHERE id = ?`, now.Unix(), id)
	if err != nil {
		return fmt.Errorf("store: seen: %w", err)
	}
	return nil
}

// Rename sets a new name if the player has a rename left for the UTC day of now.
func (s *Store) Rename(id []byte, name Name, now time.Time) error {
	day := now.Unix() / 86400
	res, err := s.db.Exec(`UPDATE players SET adj = ?, noun = ?, num = ?,
		renames = CASE WHEN rename_day = ? THEN renames + 1 ELSE 1 END, rename_day = ?
		WHERE id = ? AND (rename_day <> ? OR renames < ?)`,
		name.Adj, name.Noun, name.Num, day, day, id, day, shared.RenamePerDay)
	if err != nil {
		return fmt.Errorf("store: rename: %w", err)
	}
	if n, _ := res.RowsAffected(); n == 0 {
		return ErrRenameLimit
	}
	return nil
}

// NewParty stores a party with its owner as the first member.
func (s *Store) NewParty(code, owner []byte, now time.Time) error {
	if _, err := s.db.Exec(`INSERT INTO parties (code, owner, created_s) VALUES (?, ?, ?)`, code, owner, now.Unix()); err != nil {
		return fmt.Errorf("store: new party: %w", err)
	}
	return s.JoinParty(code, owner, now)
}

// JoinParty adds a member; false when the code is unknown.
func (s *Store) JoinParty(code, id []byte, now time.Time) error {
	var n int
	if err := s.db.QueryRow(`SELECT COUNT(*) FROM parties WHERE code = ?`, code).Scan(&n); err != nil {
		return fmt.Errorf("store: join party: %w", err)
	}
	if n == 0 {
		return ErrNoParty
	}
	if _, err := s.db.Exec(`INSERT OR IGNORE INTO party_members (code, id, joined_s) VALUES (?, ?, ?)`, code, id, now.Unix()); err != nil {
		return fmt.Errorf("store: join party: %w", err)
	}
	return nil
}

// ErrNoParty: unknown party code.
var ErrNoParty = errors.New("store: unknown party")

// LeaveParty forgets the membership of id in the party (the code stays valid for the others).
func (s *Store) LeaveParty(code, id []byte) error {
	if _, err := s.db.Exec(`DELETE FROM party_members WHERE code = ? AND id = ?`, code, id); err != nil {
		return fmt.Errorf("store: leave party: %w", err)
	}
	return nil
}

// ErrNoPlayer: the other id has no profile.
var ErrNoPlayer = errors.New("store: unknown player")

// ErrContactsFull: coop.contacts_max contacts and pending consents reached.
var ErrContactsFull = errors.New("store: too many contacts")

// pair orders two ids so a contact is stored once.
func pair(a, b []byte) ([]byte, []byte) {
	if string(a) > string(b) {
		return b, a
	}
	return a, b
}

// WantContact stores the consent of from to be contacts with to (specs/coop.md v4 "Kontakty").
// When to has consented already the contact is made and both consents go; mutual reports a
// contact (also one that existed before).
func (s *Store) WantContact(from, to []byte, now time.Time) (mutual bool, err error) {
	tx, err := s.db.Begin()
	if err != nil {
		return false, fmt.Errorf("store: want contact: %w", err)
	}
	defer tx.Rollback()
	var n int
	if err := tx.QueryRow(`SELECT COUNT(*) FROM players WHERE id = ?`, to).Scan(&n); err != nil {
		return false, fmt.Errorf("store: want contact: %w", err)
	}
	if n == 0 {
		return false, ErrNoPlayer
	}
	a, b := pair(from, to)
	if err := tx.QueryRow(`SELECT COUNT(*) FROM contacts WHERE a = ? AND b = ?`, a, b).Scan(&n); err != nil {
		return false, fmt.Errorf("store: want contact: %w", err)
	}
	if n > 0 {
		return true, nil
	}
	var mine int
	if err := tx.QueryRow(`SELECT (SELECT COUNT(*) FROM contacts WHERE a = ? OR b = ?) + (SELECT COUNT(*) FROM contact_wants WHERE a = ?)`,
		from, from, from).Scan(&mine); err != nil {
		return false, fmt.Errorf("store: want contact: %w", err)
	}
	if err := tx.QueryRow(`SELECT COUNT(*) FROM contact_wants WHERE a = ? AND b = ?`, to, from).Scan(&n); err != nil {
		return false, fmt.Errorf("store: want contact: %w", err)
	}
	if n > 0 {
		if mine >= shared.ContactsMax {
			return false, ErrContactsFull
		}
		if _, err := tx.Exec(`DELETE FROM contact_wants WHERE (a = ? AND b = ?) OR (a = ? AND b = ?)`, from, to, to, from); err != nil {
			return false, fmt.Errorf("store: want contact: %w", err)
		}
		if _, err := tx.Exec(`INSERT INTO contacts (a, b, created_s) VALUES (?, ?, ?)`, a, b, now.Unix()); err != nil {
			return false, fmt.Errorf("store: want contact: %w", err)
		}
		return true, tx.Commit()
	}
	if err := tx.QueryRow(`SELECT COUNT(*) FROM contact_wants WHERE a = ? AND b = ?`, from, to).Scan(&n); err != nil {
		return false, fmt.Errorf("store: want contact: %w", err)
	}
	if n == 0 && mine >= shared.ContactsMax {
		return false, ErrContactsFull
	}
	if _, err := tx.Exec(`INSERT OR REPLACE INTO contact_wants (a, b, created_s) VALUES (?, ?, ?)`, from, to, now.Unix()); err != nil {
		return false, fmt.Errorf("store: want contact: %w", err)
	}
	return false, tx.Commit()
}

// RemoveContact deletes the contact of a and b and the consents of both.
func (s *Store) RemoveContact(x, y []byte) error {
	a, b := pair(x, y)
	if _, err := s.db.Exec(`DELETE FROM contacts WHERE a = ? AND b = ?`, a, b); err != nil {
		return fmt.Errorf("store: remove contact: %w", err)
	}
	if _, err := s.db.Exec(`DELETE FROM contact_wants WHERE (a = ? AND b = ?) OR (a = ? AND b = ?)`, x, y, y, x); err != nil {
		return fmt.Errorf("store: remove contact: %w", err)
	}
	return nil
}

// Contact is one row of the contact list of a player.
type Contact struct {
	ID      []byte
	Name    Name
	Pending bool // only the owner of the list has consented
}

// Contacts lists the contacts of id and its own pending consents, ordered by id.
func (s *Store) Contacts(id []byte) ([]Contact, error) {
	rows, err := s.db.Query(`
		SELECT o, p.adj, p.noun, p.num, pending FROM (
			SELECT CASE WHEN a = ? THEN b ELSE a END AS o, 0 AS pending FROM contacts WHERE a = ? OR b = ?
			UNION ALL
			SELECT b AS o, 1 AS pending FROM contact_wants WHERE a = ?
		) JOIN players p ON p.id = o ORDER BY o`, id, id, id, id)
	if err != nil {
		return nil, fmt.Errorf("store: contacts: %w", err)
	}
	defer rows.Close()
	var out []Contact
	for rows.Next() {
		var c Contact
		var pend int
		if err := rows.Scan(&c.ID, &c.Name.Adj, &c.Name.Noun, &c.Name.Num, &pend); err != nil {
			return nil, fmt.Errorf("store: contacts: %w", err)
		}
		c.Pending = pend != 0
		out = append(out, c)
	}
	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("store: contacts: %w", err)
	}
	return out, nil
}

// Purge removes what is past its retention (specs/coop.md, tuning coop.keep_*) and returns the
// number of rows removed.
func (s *Store) Purge(now time.Time) (int64, error) {
	t := now.Unix()
	steps := []struct {
		q   string
		arg int64
	}{
		{`DELETE FROM traces WHERE created_s < ?`, t - shared.KeepTraceH*3600},
		{`DELETE FROM notes WHERE created_s < ?`, t - shared.KeepNoteDays*86400},
		{`DELETE FROM challenges WHERE created_s < ?`, t - shared.KeepChallengeDays*86400},
		{`DELETE FROM records WHERE created_s < ? AND day >= 0`, t - shared.KeepChallengeDays*86400},
		{`DELETE FROM race_records WHERE created_s < ? AND day >= 0`, t - shared.KeepChallengeDays*86400},
		{`DELETE FROM party_members WHERE id IN (SELECT id FROM players WHERE seen_s < ?)`, t - shared.KeepProfileDays*86400},
		{`DELETE FROM contacts WHERE a IN (SELECT id FROM players WHERE seen_s < ?) OR b IN (SELECT id FROM players WHERE seen_s < ?)`, t - shared.KeepProfileDays*86400},
		{`DELETE FROM contact_wants WHERE a IN (SELECT id FROM players WHERE seen_s < ?) OR b IN (SELECT id FROM players WHERE seen_s < ?)`, t - shared.KeepProfileDays*86400},
		{`DELETE FROM contact_wants WHERE created_s < ?`, t - shared.KeepChallengeDays*86400},
		{`DELETE FROM note_thanks WHERE created_s < ?`, t - shared.KeepNoteDays*86400},
		{`DELETE FROM party_weeks WHERE start_s < ?`, t - shared.KeepPartyWeekDays*86400},
		{`DELETE FROM players WHERE seen_s < ?`, t - shared.KeepProfileDays*86400},
	}
	var total int64
	for _, st := range steps {
		args := []any{st.arg}
		if n := countQ(st.q); n > 1 {
			args = append(args, st.arg)
		}
		res, err := s.db.Exec(st.q, args...)
		if err != nil {
			return total, fmt.Errorf("store: purge: %w", err)
		}
		n, _ := res.RowsAffected()
		total += n
	}
	// S3: what belongs to a profile that is gone (the all-time records have no own deadline).
	for _, q := range []string{
		`DELETE FROM records WHERE id NOT IN (SELECT id FROM players)`,
		`DELETE FROM race_records WHERE id NOT IN (SELECT id FROM players)`,
		`DELETE FROM challenges WHERE id NOT IN (SELECT id FROM players)`,
		`DELETE FROM notes WHERE id NOT IN (SELECT id FROM players)`,
		`DELETE FROM traces WHERE id NOT IN (SELECT id FROM players)`,
	} {
		res, err := s.db.Exec(q)
		if err != nil {
			return total, fmt.Errorf("store: purge: %w", err)
		}
		n, _ := res.RowsAffected()
		total += n
	}
	return total, nil
}

func countQ(q string) int {
	n := 0
	for _, c := range q {
		if c == '?' {
			n++
		}
	}
	return n
}

// Exec runs a statement (tests and later phases).
func (s *Store) Exec(q string, args ...any) error {
	_, err := s.db.Exec(q, args...)
	return err
}

// Count returns SELECT COUNT(*) FROM table.
func (s *Store) Count(table string) (int, error) {
	var n int
	err := s.db.QueryRow(`SELECT COUNT(*) FROM ` + table).Scan(&n)
	return n, err
}
