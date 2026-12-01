// Package rules holds the P0 parts of specs/coop.md that every client computes the same way:
// city of the day, meetup landmark, duo result and the state fingerprint. Message encoding is the
// fifth P0 part and lives in internal/pb. vectors/coop.json is recorded from this package.
package rules

import (
	"bytes"
	"encoding/base32"
	"fmt"
	"sort"
	"strconv"
	"strings"
	"unicode/utf8"
)

// Prng is the xorshift32 of specs/prng.md.
type Prng struct{ x uint32 }

// NewPrng seeds with seed mod 2^32; 0 becomes 0x9E3779B9.
func NewPrng(seed uint64) *Prng {
	x := uint32(seed)
	if x == 0 {
		x = 0x9E3779B9
	}
	return &Prng{x: x}
}

func (p *Prng) NextU32() uint32 {
	p.x ^= p.x << 13
	p.x ^= p.x >> 17
	p.x ^= p.x << 5
	return p.x
}

// NextInt draws uniformly from 0..n-1 by rejection (specs/prng.md).
func (p *Prng) NextInt(n int) int {
	if n < 1 {
		panic("NextInt: n < 1")
	}
	limit := uint64(1<<32) / uint64(n) * uint64(n)
	for {
		r := uint64(p.NextU32())
		if r < limit {
			return int(r % uint64(n))
		}
	}
}

// Shuffle is Fisher–Yates from the end (specs/prng.md).
func (p *Prng) Shuffle(a []int) []int {
	for i := len(a) - 1; i >= 1; i-- {
		j := p.NextInt(i + 1)
		a[i], a[j] = a[j], a[i]
	}
	return a
}

// Fnv1a32 is 32-bit FNV-1a over bytes (offset 2166136261, prime 16777619).
func Fnv1a32(b []byte) uint32 {
	h := uint32(2166136261)
	for _, c := range b {
		h ^= uint32(c)
		h *= 16777619
	}
	return h
}

// Unwrap16 extends a 16-bit clock reading t (Pose.t_ms, 0..65535) next to the last unwrapped value
// prev (specs/coop.md v2 "Hodiny odesílatele"): the nearest value congruent to t mod 65536, a tie
// (exactly half the range) going backwards. Readings out of order stay out of order.
func Unwrap16(prev int64, t uint32) int64 {
	d := (int64(t)-prev%65536+65536+32768)%65536 - 32768
	return prev + d
}

// Day is the UTC day number of unix seconds t (floor division).
func Day(t int64) int64 { return floorDiv(t, 86400) }

func floorDiv(a, b int64) int64 {
	q := a / b
	if (a%b != 0) && ((a < 0) != (b < 0)) {
		q--
	}
	return q
}

// CityOfDay returns the index into cities of the city of the day: day mod len(cities).
func CityOfDay(t int64, n int) int {
	d := Day(t) % int64(n)
	if d < 0 {
		d += int64(n)
	}
	return int(d)
}

// MeetOrder is the order of meetup candidates in block b of one city (specs/coop.md "Sraz"):
// a shuffle of 0..n-1 seeded by b XOR fnv1a32(city); when n ≥ 3 and its first item equals the
// last item of block b-1, the first two items swap, so no landmark repeats across a block edge.
func MeetOrder(city string, b int64, n int) []int {
	order := shuffled(city, b, n)
	if n >= 3 && order[0] == shuffled(city, b-1, n)[n-1] {
		order[0], order[1] = order[1], order[0]
	}
	return order
}

func shuffled(city string, b int64, n int) []int {
	a := make([]int, n)
	for i := range a {
		a[i] = i
	}
	return NewPrng(uint64(uint32(b)) ^ uint64(Fnv1a32([]byte(city)))).Shuffle(a)
}

// MeetPick returns the candidate index for hour h (unix seconds / 3600).
func MeetPick(city string, h int64, n int) int {
	b := floorDiv(h, int64(n))
	return MeetOrder(city, b, n)[int(h-b*int64(n))]
}

// Meet is the meetup state at unix seconds t.
type Meet struct {
	Phase  string // "on" (running), "soon" (notice before the hour), "off"
	Hour   int64  // the hour index of the meetup this state is about
	Pick   int    // candidate index
	StartS int64  // Hour * 3600
}

// MeetAt: minutes 0..meetMin-1 of an hour are "on" for that hour; minutes from 60-noticeMin are
// "soon" for the next hour; the rest is "off" with the next hour.
func MeetAt(city string, t int64, n, meetMin, noticeMin int) Meet {
	h := floorDiv(t, 3600)
	m := (t - h*3600) / 60
	var ph string
	hh := h + 1
	switch {
	case m < int64(meetMin):
		ph, hh = "on", h
	case m >= int64(60-noticeMin):
		ph = "soon"
	default:
		ph = "off"
	}
	return Meet{Phase: ph, Hour: hh, Pick: MeetPick(city, hh, n), StartS: hh * 3600}
}

// Week is the UTC week of the crew goal (specs/coop.md v7 "Cíl party na týden"): week =
// floor((day + 3) / 7), so a week starts on Monday 00:00 UTC (day 0 = Thursday 1970-01-01).
// StartS and EndS are its bounds in unix seconds.
func Week(t int64) (week, startS, endS int64) {
	week = floorDiv(Day(t)+3, 7)
	startS = (7*week - 3) * 86400
	return week, startS, startS + 7*86400
}

// Score is one side of a duo on the same assignment (specs/coop.md "Stejné zadání").
type Score struct {
	Stars, Score, Ms int
	Aborted          bool
}

// Versus: an aborted game loses to a finished one (both aborted = draw); then more stars, then
// higher score, then shorter time; all equal = draw. Returns "a", "b" or "draw".
func Versus(a, b Score) string {
	switch {
	case a.Aborted && b.Aborted:
		return "draw"
	case a.Aborted:
		return "b"
	case b.Aborted:
		return "a"
	}
	for _, d := range []int{a.Stars - b.Stars, a.Score - b.Score, b.Ms - a.Ms} {
		if d > 0 {
			return "a"
		}
		if d < 0 {
			return "b"
		}
	}
	return "draw"
}

// Team: stars add up (an aborted side counts 0); the bonus needs goal stars and no abort.
func Team(a, b Score, goal int) (stars int, bonus bool) {
	sa, sb := a.Stars, b.Stars
	if a.Aborted {
		sa = 0
	}
	if b.Aborted {
		sb = 0
	}
	stars = sa + sb
	return stars, stars >= goal && !a.Aborted && !b.Aborted
}

// Canonical writes v (from encoding/json with UseNumber, or Go maps, slices, strings, bools,
// ints, nil) as canonical JSON: keys sorted by bytes, no whitespace, integers only, strings
// escaped like JSON.stringify (\" \\ \b \f \n \r \t, other controls as \u00xx, the rest raw).
func Canonical(v any) ([]byte, error) {
	var b bytes.Buffer
	if err := canon(&b, v); err != nil {
		return nil, err
	}
	return b.Bytes(), nil
}

func canon(b *bytes.Buffer, v any) error {
	switch x := v.(type) {
	case nil:
		b.WriteString("null")
	case bool:
		b.WriteString(strconv.FormatBool(x))
	case int:
		b.WriteString(strconv.Itoa(x))
	case int64:
		b.WriteString(strconv.FormatInt(x, 10))
	case interface{ Int64() (int64, error) }:
		n, err := x.Int64()
		if err != nil {
			return fmt.Errorf("canonical: not an integer: %v", x)
		}
		b.WriteString(strconv.FormatInt(n, 10))
	case float64:
		if x != float64(int64(x)) {
			return fmt.Errorf("canonical: not an integer: %v", x)
		}
		b.WriteString(strconv.FormatInt(int64(x), 10))
	case string:
		quote(b, x)
	case []any:
		b.WriteByte('[')
		for i, e := range x {
			if i > 0 {
				b.WriteByte(',')
			}
			if err := canon(b, e); err != nil {
				return err
			}
		}
		b.WriteByte(']')
	case map[string]any:
		keys := make([]string, 0, len(x))
		for k := range x {
			keys = append(keys, k)
		}
		sort.Strings(keys)
		b.WriteByte('{')
		for i, k := range keys {
			if i > 0 {
				b.WriteByte(',')
			}
			quote(b, k)
			b.WriteByte(':')
			if err := canon(b, x[k]); err != nil {
				return err
			}
		}
		b.WriteByte('}')
	default:
		return fmt.Errorf("canonical: unsupported %T", v)
	}
	return nil
}

func quote(b *bytes.Buffer, s string) {
	b.WriteByte('"')
	for _, r := range s {
		switch r {
		case '"':
			b.WriteString(`\"`)
		case '\\':
			b.WriteString(`\\`)
		case '\b':
			b.WriteString(`\b`)
		case '\f':
			b.WriteString(`\f`)
		case '\n':
			b.WriteString(`\n`)
		case '\r':
			b.WriteString(`\r`)
		case '\t':
			b.WriteString(`\t`)
		default:
			if r < 0x20 {
				fmt.Fprintf(b, `\u%04x`, r)
			} else {
				var buf [4]byte
				b.Write(buf[:utf8.EncodeRune(buf[:], r)])
			}
		}
	}
	b.WriteByte('"')
}

// Fingerprint is fnv1a32 of the canonical JSON of a minigame state (specs/coop.md "Otisk stavu").
func Fingerprint(state any) (uint32, error) {
	c, err := Canonical(state)
	if err != nil {
		return 0, err
	}
	return Fnv1a32(c), nil
}

// PartyCode is the link form of a party code (specs/coop.md v4): base32 RFC 4648, upper case,
// without padding (6 bytes → 10 characters).
func PartyCode(b []byte) string {
	return base32.StdEncoding.WithPadding(base32.NoPadding).EncodeToString(b)
}

// PartyBytes reads a link code back; lower case and trailing padding are tolerated. ok is false
// for anything that is not exactly shared.PartyCodeBytes bytes.
func PartyBytes(code string, n int) ([]byte, bool) {
	c := strings.TrimRight(strings.ToUpper(strings.TrimSpace(code)), "=")
	b, err := base32.StdEncoding.WithPadding(base32.NoPadding).DecodeString(c)
	if err != nil || len(b) != n || PartyCode(b) != c {
		return nil, false
	}
	return b, true
}

// Badges of the People page (specs/coop.md v4): how many thresholds met reaches and the next one
// (0 when all are reached). thresholds ascend.
func Badges(met int, thresholds []int) (badges, next int) {
	for _, t := range thresholds {
		if met >= t {
			badges++
		} else if next == 0 {
			next = t
		}
	}
	return badges, next
}

// Beats: a result beats a record (specs/coop.md v5 "Rekordy a výzvy"): more stars, then higher
// score, then shorter time; equal is not better (the older record stays).
func Beats(a, b Score) bool {
	a.Aborted, b.Aborted = false, false
	return Versus(a, b) == "a"
}

// TraceSample is one decoded sample of a trace: t in tenths of a second from the first sample.
type TraceSample struct {
	T       int64
	X, Y    int32
	Heading uint32
	Layer   int32
}

// TraceStride is the count of numbers per sample after the first in TracePart.d / Trace.d.
const TraceStride = 5

// DecodeTrace turns the first sample and the deltas d (dt_ds, dx_dm, dy_dm, dheading, layer per
// sample) into absolute samples; the heading wraps mod 1024. false when len(d) is not a multiple
// of TraceStride.
func DecodeTrace(x, y int32, heading uint32, layer int32, d []int32) ([]TraceSample, bool) {
	if len(d)%TraceStride != 0 {
		return nil, false
	}
	out := make([]TraceSample, 0, 1+len(d)/TraceStride)
	s := TraceSample{X: x, Y: y, Heading: heading % 1024, Layer: layer}
	out = append(out, s)
	for i := 0; i < len(d); i += TraceStride {
		s.T += int64(d[i])
		s.X += d[i+1]
		s.Y += d[i+2]
		s.Heading = uint32(((int64(s.Heading)+int64(d[i+3]))%1024 + 1024) % 1024)
		s.Layer = d[i+4]
		out = append(out, s)
	}
	return out, true
}

// EncodeTrace is the inverse of DecodeTrace: the first sample and the deltas, dheading the
// shortest way (-512..511).
func EncodeTrace(s []TraceSample) (x, y int32, heading uint32, layer int32, d []int32) {
	if len(s) == 0 {
		return 0, 0, 0, 0, nil
	}
	x, y, heading, layer = s[0].X, s[0].Y, s[0].Heading, s[0].Layer
	d = make([]int32, 0, (len(s)-1)*TraceStride)
	for i := 1; i < len(s); i++ {
		p, q := s[i-1], s[i]
		dh := ((int32(q.Heading)-int32(p.Heading))%1024 + 1024 + 512) % 1024
		d = append(d, int32(q.T-p.T), q.X-p.X, q.Y-p.Y, dh-512, q.Layer)
	}
	return
}

// ---------- S4: one table (specs/coop.md v6 "Tah jako čísla", "Výsledek u stolu")

// moveFields are the integer fields of a table game's action in Move.a order; "path" is the whole
// draughts path (two squares or more).
var moveFields = map[string][]string{
	"piskvorky": {"cell"},
	"ctyri":     {"col"},
	"reversi":   {"cell"},
	"dama":      {"path"},
	"mlyn":      {"from", "to", "remove"},
	"sachy":     {"from", "to"},
}

// SeatSide is the rules side of a seat: 1 (host) plays "player", 2 (guest) "ai".
func SeatSide(seat int) string {
	if seat == 2 {
		return "ai"
	}
	return "player"
}

// MoveNumbers turns an action of a table game into the numbers of Move.a; ok false for an action
// that is not a move (timeout, missing field, unknown game).
func MoveNumbers(game string, action map[string]any) ([]int64, bool) {
	fs, known := moveFields[game]
	if !known {
		return nil, false
	}
	var out []int64
	for _, f := range fs {
		v, has := action[f]
		if !has {
			return nil, false
		}
		if f == "path" {
			p, isArr := v.([]any)
			if !isArr || len(p) < 2 {
				return nil, false
			}
			for _, x := range p {
				n, isNum := intOf(x)
				if !isNum {
					return nil, false
				}
				out = append(out, n)
			}
			continue
		}
		n, isNum := intOf(v)
		if !isNum {
			return nil, false
		}
		out = append(out, n)
	}
	return out, true
}

// MoveAction is the action of Move.a played from a seat; ok false for a wrong count.
func MoveAction(game string, a []int64, seat int) (map[string]any, bool) {
	fs, known := moveFields[game]
	if !known || (seat != 1 && seat != 2) {
		return nil, false
	}
	act := map[string]any{"by": SeatSide(seat)}
	if fs[0] == "path" {
		if len(a) < 2 {
			return nil, false
		}
		p := make([]any, len(a))
		for i, x := range a {
			p[i] = x
		}
		act["path"] = p
		return act, true
	}
	if len(a) != len(fs) {
		return nil, false
	}
	for i, f := range fs {
		act[f] = a[i]
	}
	return act, true
}

func intOf(v any) (int64, bool) {
	switch x := v.(type) {
	case interface{ Int64() (int64, error) }:
		n, err := x.Int64()
		return n, err == nil
	case int:
		return int64(x), true
	case int64:
		return x, true
	case float64:
		return int64(x), x == float64(int64(x))
	}
	return 0, false
}

// TableOutcome is the end of a table game for one seat: end "done" takes the rules winner
// ("player", "ai", "draw"); "left", "timeout", "forfeit" take the losing seat (0 = nobody: void);
// "mismatch", "expired", "replaced" are void. Stars: win 3, draw 1, lose and void 0.
func TableOutcome(seat int, end, winner string, loser int) (string, int) {
	out := "void"
	switch end {
	case "done":
		switch winner {
		case "draw":
			out = "draw"
		case SeatSide(seat):
			out = "win"
		case "player", "ai":
			out = "lose"
		}
	case "left", "timeout", "forfeit":
		switch loser {
		case seat:
			out = "lose"
		case 3 - seat:
			out = "win"
		}
	}
	return out, map[string]int{"win": 3, "draw": 1}[out]
}
