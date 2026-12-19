// Package race is the P0 module of specs/race.md: one race per city as a pure state machine
// (phases, entries, grid, checkpoints, laps, bounds, standings), the computer drivers on rails
// (aiPos) and the derby damage. The server uses it without a track (phases, field, bounds, order of
// people); vectors/race.json is recorded from this package (cmd/coopvectors).
package race

import (
	"errors"
	"math"
)

// Track is the track input of specs/race.md "Trať" (from races.pb).
type Track struct {
	Pts    []int64 `json:"pts"`
	Layers []int64 `json:"layers"`
	Cps    []int64 `json:"cps"`
	Laps   int64   `json:"laps"`
}

// Line is a track with its integer geometry.
type Line struct {
	X, Y, L []int64 // points and layers (closing duplicate dropped)
	Seg     []int64 // seg[i]: point i → (i+1) mod n
	Cum     []int64 // n+1 entries, Cum[n] = Len
	Len     int64
	Cps     []int64 // clipped checkpoint distances, Cps[0] = 0
	Laps    int64
}

// Isqrt is floor(sqrt(n)) in IEEE double (specs/route.md).
func Isqrt(n int64) int64 {
	if n <= 0 {
		return 0
	}
	return int64(math.Floor(math.Sqrt(float64(n))))
}

// Mod is the non-negative remainder.
func Mod(a, n int64) int64 { return ((a % n) + n) % n }

func abs(a int64) int64 {
	if a < 0 {
		return -a
	}
	return a
}

// NewLine checks and measures a track.
func NewLine(t *Track) (*Line, error) {
	if len(t.Pts)%2 != 0 || len(t.Pts) < 6 {
		return nil, errors.New("race: track needs at least 3 points")
	}
	n := len(t.Pts) / 2
	if len(t.Layers) != n {
		return nil, errors.New("race: one layer per point")
	}
	if t.Pts[0] == t.Pts[2*n-2] && t.Pts[1] == t.Pts[2*n-1] {
		n--
	}
	l := &Line{Laps: t.Laps}
	for i := 0; i < n; i++ {
		l.X = append(l.X, t.Pts[2*i])
		l.Y = append(l.Y, t.Pts[2*i+1])
		l.L = append(l.L, t.Layers[i])
	}
	l.Cum = append(l.Cum, 0)
	for i := 0; i < n; i++ {
		j := (i + 1) % n
		dx, dy := l.X[j]-l.X[i], l.Y[j]-l.Y[i]
		s := Isqrt(dx*dx + dy*dy)
		if s < 1 {
			return nil, errors.New("race: zero-length segment")
		}
		l.Seg = append(l.Seg, s)
		l.Cum = append(l.Cum, l.Cum[i]+s)
	}
	l.Len = l.Cum[n]
	if len(t.Cps) == 0 || t.Cps[0] != 0 {
		return nil, errors.New("race: cps[0] must be 0")
	}
	for c, s := range t.Cps {
		if c > 0 && s >= l.Len {
			s = l.Len - 1
		}
		l.Cps = append(l.Cps, s)
	}
	if l.Laps < 1 {
		return nil, errors.New("race: laps ≥ 1")
	}
	return l, nil
}

// N is the number of points.
func (l *Line) N() int { return len(l.X) }

// segAt finds the segment i with Cum[i] ≤ s < Cum[i+1] for 0 ≤ s < Len.
func (l *Line) segAt(s int64) int {
	lo, hi := 0, l.N()-1
	for lo < hi {
		mid := (lo + hi + 1) / 2
		if l.Cum[mid] <= s {
			lo = mid
		} else {
			hi = mid - 1
		}
	}
	return lo
}

// Pos is a point on the line.
type Pos struct {
	X, Y, Dx, Dy, Layer, Seg int64
}

// PointAt is pointAt(s) of the spec (s taken mod Len).
func (l *Line) PointAt(s int64) Pos {
	s = Mod(s, l.Len)
	i := l.segAt(s)
	j := (i + 1) % l.N()
	t := s - l.Cum[i]
	dx, dy := l.X[j]-l.X[i], l.Y[j]-l.Y[i]
	return Pos{X: l.X[i] + dx*t/l.Seg[i], Y: l.Y[i] + dy*t/l.Seg[i], Dx: dx, Dy: dy, Layer: l.L[i], Seg: l.Seg[i]}
}
