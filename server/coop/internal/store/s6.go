package store

// Races (specs/coop.md v8 "Závody", Prompts/10 chapter 10): only the track records are stored; the
// race itself lives in memory. One row per (city, track, day): day = floor(t/86400) for the record
// of the UTC day, -1 for all time. A record of another track fingerprint (another pack version) is
// replaced by any finished race of the current one.

import (
	"database/sql"
	"errors"
	"fmt"
	"time"
)

// RaceBest is a race time with its best lap and player.
type RaceBest struct {
	ID    []byte
	Name  Name
	Ms    uint32
	LapMs uint32
}

// RaceRecord is the best of the day and of all time on one track (nil = none).
type RaceRecord struct {
	Track    uint32
	Day, All *RaceBest
}

// RaceOut says which records a race time set.
type RaceOut struct{ Day, All bool }

// AddRaceTime keeps the shortest race time of the UTC day and of all time per track. A tie keeps
// the older row; a row of another fp is always replaced.
func (s *Store) AddRaceTime(city, track, fp uint32, id []byte, ms, lapMs uint32, now time.Time) (RaceOut, error) {
	var out RaceOut
	tx, err := s.db.Begin()
	if err != nil {
		return out, fmt.Errorf("store: race time: %w", err)
	}
	defer tx.Rollback()
	t := now.Unix()
	for _, day := range []int64{t / 86400, -1} {
		var oldMs, oldFp uint32
		err := tx.QueryRow(`SELECT ms, fp FROM race_records WHERE city = ? AND track = ? AND day = ?`, city, track, day).Scan(&oldMs, &oldFp)
		if err != nil && !errors.Is(err, sql.ErrNoRows) {
			return out, fmt.Errorf("store: race time: %w", err)
		}
		if err == nil && oldFp == fp && ms >= oldMs {
			continue
		}
		if _, err := tx.Exec(`INSERT OR REPLACE INTO race_records (city, track, day, fp, id, ms, lap_ms, created_s) VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
			city, track, day, fp, id, ms, lapMs, t); err != nil {
			return out, fmt.Errorf("store: race time: %w", err)
		}
		if day < 0 {
			out.All = true
		} else {
			out.Day = true
		}
	}
	return out, tx.Commit()
}

// RaceRecords lists the track records of today and of all time of the city, tracks in order;
// track >= 0 limits it to one track. Rows of players without a profile are left out.
func (s *Store) RaceRecords(city uint32, track int64, now time.Time) ([]RaceRecord, error) {
	t := now.Unix()
	rows, err := s.db.Query(`SELECT r.track, r.day, r.id, p.adj, p.noun, p.num, r.ms, r.lap_ms
		FROM race_records r JOIN players p ON p.id = r.id
		WHERE r.city = ? AND (r.day = ? OR r.day = -1) AND (? < 0 OR r.track = ?) ORDER BY r.track`, city, t/86400, track, track)
	if err != nil {
		return nil, fmt.Errorf("store: race records: %w", err)
	}
	defer rows.Close()
	var out []RaceRecord
	for rows.Next() {
		var tr uint32
		var day int64
		b := &RaceBest{}
		if err := rows.Scan(&tr, &day, &b.ID, &b.Name.Adj, &b.Name.Noun, &b.Name.Num, &b.Ms, &b.LapMs); err != nil {
			return nil, fmt.Errorf("store: race records: %w", err)
		}
		if len(out) == 0 || out[len(out)-1].Track != tr {
			out = append(out, RaceRecord{Track: tr})
		}
		if day < 0 {
			out[len(out)-1].All = b
		} else {
			out[len(out)-1].Day = b
		}
	}
	return out, rows.Err()
}
