package store

import (
	"database/sql"
	"errors"
	"fmt"
)

// AddPartyWeek adds dm decimetres to the crew's week (specs/coop.md v7 "Cíl party na týden") and
// returns the new total. startS is the week start in unix seconds (retention keep_party_week_days).
func (s *Store) AddPartyWeek(code []byte, week, startS, dm int64) (int64, error) {
	var total int64
	err := s.db.QueryRow(`INSERT INTO party_weeks (code, week, dm, start_s) VALUES (?, ?, ?, ?)
		ON CONFLICT (code, week) DO UPDATE SET dm = dm + excluded.dm RETURNING dm`, code, week, dm, startS).Scan(&total)
	if err != nil {
		return 0, fmt.Errorf("store: party week: %w", err)
	}
	return total, nil
}

// PartyWeek returns the crew's decimetres in a convoy this week (0 when nothing is stored).
func (s *Store) PartyWeek(code []byte, week int64) (int64, error) {
	var dm int64
	err := s.db.QueryRow(`SELECT dm FROM party_weeks WHERE code = ? AND week = ?`, code, week).Scan(&dm)
	if errors.Is(err, sql.ErrNoRows) {
		return 0, nil
	}
	if err != nil {
		return 0, fmt.Errorf("store: party week: %w", err)
	}
	return dm, nil
}
