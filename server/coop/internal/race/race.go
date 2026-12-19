package race

import (
	"errors"
	"fmt"
	"sort"
)

// SpecVersion of specs/race.md.
const SpecVersion = 2

// Config is the module config of specs/race.md "Config".
type Config struct {
	Field         int64 `json:"field"`
	OfferS        int64 `json:"offerS"`
	GatherS       int64 `json:"gatherS"`
	LightsS       int64 `json:"lightsS"`
	FinishWindowS int64 `json:"finishWindowS"`
	// FinishWindowPm (v2): the window after the winner grows with the winner's time.
	FinishWindowPm int64       `json:"finishWindowPm"`
	TimeCapS       int64       `json:"timeCapS"`
	ClockTolMs     int64       `json:"clockTolMs"`
	MaxDms         int64       `json:"maxDms"`
	GraceS         int64       `json:"graceS"`
	Points         []int64     `json:"points"`
	License        []int64     `json:"license"`
	GridRowDm      int64       `json:"gridRowDm"`
	Ai             AiConfig    `json:"ai"`
	Derby          DerbyConfig `json:"derby"`
	Ncp            int64       `json:"ncp"`
	LenDm          int64       `json:"lenDm"`
	Track          *Track      `json:"track,omitempty"`
}

// Window is the time after the first finish (ms) the others have to finish (spec "tick", v2);
// it applies only with at least two people in the field.
func (r *Race) Window(first int64) int64 {
	w := r.C.FinishWindowS * 1000
	if v := first * r.C.FinishWindowPm / 1000; v > w {
		w = v
	}
	return w
}

// Entry is one racer (specs/race.md "Stav").
type Entry struct {
	ID    string `json:"id"`
	Ai    int64  `json:"ai"`
	Tier  int64  `json:"tier"`
	Grid  int64  `json:"grid"`
	Lap   int64  `json:"lap"`
	Cp    int64  `json:"cp"`
	CpMs  int64  `json:"cpMs"`
	LapMs int64  `json:"lapMs"`
	Best  int64  `json:"best"`
	Ms    int64  `json:"ms"`
	Out   string `json:"out"`
	Hp    int64  `json:"hp"`
	HpAt  int64  `json:"hpAt"`
	Td    int64  `json:"td"`
	WCps  int64  `json:"wCps"`
	WMs   int64  `json:"wMs"`
}

// State is the race of one city.
type State struct {
	Phase      string  `json:"phase"`
	T0         int64   `json:"t0"`
	Track      int64   `json:"track"`
	Laps       int64   `json:"laps"`
	Collisions bool    `json:"collisions"`
	Fp         int64   `json:"fp"`
	Seed       int64   `json:"seed"`
	Level      int64   `json:"level"`
	Slots      int64   `json:"slots"`
	First      int64   `json:"first"`
	Hits       []Hit   `json:"hits"`
	Entries    []Entry `json:"entries"`
	Last       string  `json:"last"`
}

// Race is the module: config, the measured line (nil without a track) and the state.
type Race struct {
	C    Config
	Line *Line
	S    State
}

// New is init(config, seed).
func New(c Config) (*Race, error) {
	r := &Race{C: c}
	if c.Track != nil {
		l, err := NewLine(c.Track)
		if err != nil {
			return nil, err
		}
		r.Line = l
		r.C.Ncp, r.C.LenDm = int64(len(l.Cps)), l.Len
	}
	if r.C.Ncp < 1 || r.C.LenDm < 1 {
		return nil, errors.New("race: ncp and lenDm needed")
	}
	r.reset()
	return r, nil
}

func (r *Race) reset() {
	r.S = State{Phase: "none", Track: -1, Level: 1, First: -1, Hits: []Hit{}, Entries: []Entry{}, Last: "ok"}
}

func human(id string, tier int64) Entry {
	return Entry{ID: id, Ai: -1, Tier: tier, Grid: -1, Best: -1, Ms: -1}
}

func (r *Race) find(id string) int {
	for i := range r.S.Entries {
		if r.S.Entries[i].ID == id && r.S.Entries[i].Ai < 0 {
			return i
		}
	}
	return -1
}

func (r *Race) humans() int64 {
	n := int64(0)
	for _, e := range r.S.Entries {
		if e.Ai < 0 {
			n++
		}
	}
	return n
}

func (r *Race) cps(e *Entry) int64 { return e.Lap*r.C.Ncp + e.Cp }

// driver builds the rails of computer driver k (nil without a track).
func (r *Race) driver(k int64) *Driver {
	if r.Line == nil {
		return nil
	}
	for _, e := range r.S.Entries {
		if e.Ai == k {
			l := *r.Line
			l.Laps = r.S.Laps
			return NewDriver(&l, &r.C.Ai, &r.C.Derby, r.C.GridRowDm, r.S.Level, r.S.Seed, k, e.Grid, r.S.Hits)
		}
	}
	return nil
}

func (r *Race) fill() {
	var tiers []int64
	for _, e := range r.S.Entries {
		tiers = append(tiers, e.Tier)
	}
	sort.Slice(tiers, func(i, j int) bool { return tiers[i] < tiers[j] })
	h := int64(len(tiers))
	r.S.Level = tiers[(h-1)/2] + 1
	for k := int64(0); k < r.C.Field-h; k++ {
		e := Entry{ID: fmt.Sprintf("ai%d", k), Ai: k, Tier: r.S.Level - 1, Grid: h + k, Best: -1, Ms: -1}
		r.S.Entries = append(r.S.Entries, e)
	}
}

// Tick is the time transition of specs/race.md "tick".
func (r *Race) Tick(now int64) {
	s := &r.S
	for {
		before := s.Phase
		switch s.Phase {
		case "open":
			if now >= s.T0-r.C.GatherS*1000 {
				s.Phase = "gather"
				r.fill()
			}
		case "gather":
			if now >= s.T0-r.C.LightsS*1000 {
				s.Phase = "lights"
				for i := range s.Entries {
					if e := &s.Entries[i]; e.Ai < 0 && e.Grid < 0 {
						e.Grid = s.Slots
						s.Slots++
					}
				}
			}
		case "lights":
			if now >= s.T0 {
				s.Phase = "run"
				for i := range s.Entries {
					s.Entries[i].LapMs, s.Entries[i].CpMs = 0, 0
				}
			}
		case "run":
			ms := now - s.T0
			first := int64(-1)
			settled := true
			humans := 0
			for i := range s.Entries {
				e := &s.Entries[i]
				f := e.Ms
				if e.Ai < 0 {
					humans++
				}
				if e.Ai >= 0 {
					d := r.driver(e.Ai)
					if d == nil {
						continue
					}
					p := d.At(ms)
					f = p.Finish
					if f < 0 && !p.Wrecked {
						settled = false
					}
				} else if f < 0 && e.Out == "" {
					settled = false
				}
				if f >= 0 && (first < 0 || f < first) {
					first = f
				}
			}
			s.First = first
			if now >= s.T0+r.C.TimeCapS*1000 || (humans >= 2 && first >= 0 && now >= s.T0+first+r.Window(first)) || settled {
				s.Phase = "done"
			}
		case "done":
			if now >= s.T0+(r.C.TimeCapS+r.C.FinishWindowS)*1000 {
				r.reset()
			}
		}
		if s.Phase == before {
			return
		}
	}
}

func i64(a map[string]any, k string) int64 {
	switch v := a[k].(type) {
	case float64:
		return int64(v)
	case int64:
		return v
	case int:
		return int64(v)
	}
	return 0
}

func str(a map[string]any, k string) string { s, _ := a[k].(string); return s }

// Apply runs one action (it changes the state; the answer is the state).
func (r *Race) Apply(a map[string]any) error {
	s := &r.S
	s.Last = "ok"
	now := i64(a, "now")
	switch str(a, "op") {
	case "tick":
		r.Tick(now)
	case "announce":
		r.Tick(now)
		if s.Phase != "none" {
			s.Last = "busy"
			return nil
		}
		s.Track, s.Laps, s.Fp, s.Seed = i64(a, "track"), i64(a, "laps"), i64(a, "fp"), i64(a, "seed")
		s.Collisions, _ = a["collisions"].(bool)
		s.Entries = []Entry{human(str(a, "id"), i64(a, "tier"))}
		if alone, _ := a["alone"].(bool); alone {
			s.Phase, s.T0 = "gather", now+r.C.GatherS*1000
			r.fill()
		} else {
			s.Phase, s.T0 = "open", now+(r.C.OfferS+r.C.GatherS)*1000
		}
	case "join":
		r.Tick(now)
		id := str(a, "id")
		switch {
		case s.Phase != "open":
			s.Last = "closed"
		case r.find(id) >= 0:
		case r.humans() >= r.C.Field:
			s.Last = "full"
		case i64(a, "fp") != s.Fp:
			s.Last = "pack"
		default:
			s.Entries = append(s.Entries, human(id, i64(a, "tier")))
		}
	case "ready":
		r.Tick(now)
		i := r.find(str(a, "id"))
		switch {
		case i < 0:
			s.Last = "unknown"
		case s.Phase != "open" && s.Phase != "gather" && s.Phase != "lights":
			s.Last = "phase"
		case s.Entries[i].Grid < 0:
			s.Entries[i].Grid = s.Slots
			s.Slots++
		}
	case "cp":
		r.cp(a)
		r.Tick(now)
	case "leave":
		r.Tick(now)
		i := r.find(str(a, "id"))
		if i < 0 {
			s.Last = "unknown"
			return nil
		}
		switch s.Phase {
		case "open", "gather":
			s.Entries = append(s.Entries[:i:i], s.Entries[i+1:]...)
			if r.humans() == 0 {
				r.reset()
			}
		case "lights", "run":
			if e := &s.Entries[i]; e.Ms < 0 && e.Out == "" {
				e.Out = str(a, "why")
			}
			r.Tick(now)
		}
	case "close":
		r.reset()
	case "damage", "hp":
		r.damage(a)
		r.Tick(now)
	case "hit":
		r.hit(a)
		r.Tick(now)
	default:
		return fmt.Errorf("race: unknown op %q", str(a, "op"))
	}
	return nil
}

func (r *Race) cp(a map[string]any) {
	s := &r.S
	if s.Phase != "run" {
		s.Last = "phase"
		return
	}
	i := r.find(str(a, "id"))
	if i < 0 {
		s.Last = "unknown"
		return
	}
	e := &s.Entries[i]
	if e.Ms >= 0 || e.Out != "" {
		s.Last = "order"
		return
	}
	lap, cp, ms, now := i64(a, "lap"), i64(a, "cp"), i64(a, "ms"), i64(a, "now")
	if lap < e.Lap || (lap == e.Lap && cp >= 1 && cp <= e.Cp) {
		s.Last = "order"
		return
	}
	next := e.Cp + 1
	if next >= r.C.Ncp {
		next = 0
	}
	clock := ms - (now - s.T0)
	if lap != e.Lap || cp != next || ms <= e.CpMs || clock > r.C.ClockTolMs || -clock > r.C.ClockTolMs ||
		(cp == 0 && ms-e.LapMs < r.C.LenDm*1000/r.C.MaxDms) {
		e.Out = "dnf"
		s.Last = "bounds"
		return
	}
	e.Cp, e.CpMs = cp, ms
	if cp == 0 {
		t := ms - e.LapMs
		if e.Best < 0 || t < e.Best {
			e.Best = t
		}
		e.Lap++
		e.LapMs = ms
		if e.Lap == s.Laps {
			e.Ms = ms
		}
	}
}

func (r *Race) derbyOpen(now int64) bool {
	s := &r.S
	return s.Collisions && s.Phase == "run" && now-s.T0 >= r.C.GraceS*1000
}

func (r *Race) damage(a map[string]any) {
	s := &r.S
	now := i64(a, "now")
	if !r.derbyOpen(now) {
		s.Last = "phase"
		return
	}
	i := r.find(str(a, "id"))
	if i < 0 {
		s.Last = "unknown"
		return
	}
	e := &s.Entries[i]
	if e.Ms >= 0 || e.Out != "" {
		s.Last = "order"
		return
	}
	d := &r.C.Derby
	if str(a, "op") == "hp" {
		hp := i64(a, "hp")
		if hp < e.Hp || hp > d.Hp || (hp > e.Hp && now-e.HpAt < d.DmgRateS*1000) {
			s.Last = "bounds"
			return
		}
		e.Hp, e.HpAt = hp, now
	} else {
		pm := int64(1000)
		switch str(a, "kind") {
		case "side":
			pm = d.SidePm
		case "wall":
			pm = d.WallPm
		}
		e.Hp = minI(d.Hp, e.Hp+maxI(0, i64(a, "dv")-d.DvMin)*d.DmgPerDms*pm/1000)
		e.HpAt = now
	}
	if e.Hp == d.Hp {
		e.Out, e.WCps, e.WMs = "wrecked", r.cps(e), now-s.T0
		if by := str(a, "by"); str(a, "op") == "damage" && by != e.ID {
			if j := r.find(by); j >= 0 {
				s.Entries[j].Td++
			}
		}
	}
}

func (r *Race) hit(a map[string]any) {
	s := &r.S
	ms := i64(a, "ms")
	if !s.Collisions || s.Phase != "run" || ms < r.C.GraceS*1000 {
		s.Last = "phase"
		return
	}
	k := i64(a, "k")
	found := false
	for _, e := range s.Entries {
		if e.Ai >= 0 && e.Ai == k {
			found = true
		}
	}
	if !found {
		s.Last = "unknown"
		return
	}
	n := int64(0)
	for _, h := range s.Hits {
		if h.K == k {
			n++
		}
	}
	if n >= r.C.Derby.AiHitsMax {
		s.Last = "bounds"
		return
	}
	s.Hits = append(s.Hits, Hit{K: k, Ms: ms, Dv: i64(a, "dv"), By: str(a, "by")})
}

// Row is one line of standings.
type Row struct {
	ID    string `json:"id"`
	Ai    int64  `json:"ai"`
	Place int64  `json:"place"`
	Lap   int64  `json:"lap"`
	Cps   int64  `json:"cps"`
	CpMs  int64  `json:"cpMs"`
	Ms    int64  `json:"ms"`
	Best  int64  `json:"best"`
	Out   string `json:"out"`
	Hp    int64  `json:"hp"`
	Td    int64  `json:"td"`
	grid  int64
	s     int64
	wCps  int64
	wMs   int64
}

func group(w *Row) int {
	switch {
	case w.Ms >= 0:
		return 0
	case w.Out == "":
		return 1
	case w.Out == "wrecked":
		return 2
	}
	return 3
}

// Standings is the live (after done the final) order; s maps ids to the drawn lap distance.
func (r *Race) Standings(now int64, s map[string]int64) []Row {
	st := &r.S
	ms := now - st.T0
	var rows []Row
	kills := map[string]int64{}
	for _, e := range st.Entries {
		if e.Ai >= 0 {
			d := r.driver(e.Ai)
			if d == nil {
				continue
			}
			p := d.At(ms)
			w := Row{ID: e.ID, Ai: e.Ai, Lap: p.Lap, Cps: p.Cps, CpMs: p.CpMs, Ms: p.Finish, Best: p.Best, Hp: p.Hp, grid: e.Grid, s: p.S}
			if p.Wrecked {
				w.Out, w.wCps, w.wMs = "wrecked", p.Cps, d.wreckAt
				if d.wreckBy != "" {
					kills[d.wreckBy]++
				}
			}
			rows = append(rows, w)
			continue
		}
		w := Row{ID: e.ID, Ai: -1, Lap: e.Lap, Cps: r.cps(&e), CpMs: e.CpMs, Ms: e.Ms, Best: e.Best, Out: e.Out, Hp: e.Hp, Td: e.Td,
			grid: e.Grid, wCps: e.WCps, wMs: e.WMs}
		if x, ok := s[e.ID]; ok {
			w.s = x
		}
		rows = append(rows, w)
	}
	for i := range rows {
		rows[i].Td += kills[rows[i].ID]
		if rows[i].grid < 0 {
			rows[i].grid = 99
		}
	}
	useS := s != nil
	sort.SliceStable(rows, func(i, j int) bool {
		a, b := &rows[i], &rows[j]
		ga, gb := group(a), group(b)
		if ga != gb {
			return ga < gb
		}
		switch ga {
		case 0:
			if a.Ms != b.Ms {
				return a.Ms < b.Ms
			}
		case 1:
			if a.Cps != b.Cps {
				return a.Cps > b.Cps
			}
			if useS && a.s != b.s {
				return a.s > b.s
			}
			if a.CpMs != b.CpMs {
				return a.CpMs < b.CpMs
			}
		case 2:
			if a.wCps != b.wCps {
				return a.wCps > b.wCps
			}
			if a.wMs != b.wMs {
				return a.wMs > b.wMs
			}
		}
		return a.grid < b.grid
	})
	for i := range rows {
		rows[i].Place = int64(i + 1)
	}
	return rows
}

// Award is the answer of award (chapter 8).
type Award struct {
	Points int64 `json:"points"`
	Stars  int64 `json:"stars"`
	Pts    int64 `json:"pts"`
	Tier   int64 `json:"tier"`
	Up     bool  `json:"up"`
	Level  int64 `json:"level"`
}

// Tier is the licence class of pts (0 = D … 4 = S).
func Tier(license []int64, pts int64) int64 {
	t := int64(0)
	for i, v := range license {
		if v <= pts {
			t = int64(i)
		}
	}
	return t
}

// AwardOf is award{place, finished, pts}.
func AwardOf(c *Config, place int64, finished bool, pts int64) Award {
	a := Award{}
	if finished && place >= 1 && place <= int64(len(c.Points)) {
		a.Points = c.Points[place-1]
	}
	switch {
	case !finished:
	case place == 1:
		a.Stars = 3
	case place <= 3:
		a.Stars = 2
	default:
		a.Stars = 1
	}
	a.Pts = pts + a.Points
	a.Tier = Tier(c.License, a.Pts)
	a.Up = a.Tier > Tier(c.License, pts)
	a.Level = a.Tier + 1
	return a
}
