package race

import "coop/internal/rules"

// AiConfig is race.ai of the tuning in dm, dm/s and ms.
type AiConfig struct {
	SampleDm     int64    `json:"sampleDm"`
	LaneDm       int64    `json:"laneDm"`
	TopDms       [5]int64 `json:"topDms"`
	LatDms2      [5]int64 `json:"latDms2"`
	AccDms2      [5]int64 `json:"accDms2"`
	BrakeDms2    [5]int64 `json:"brakeDms2"`
	PaceSpreadPm int64    `json:"paceSpreadPm"`
	ReactMs      [2]int64 `json:"reactMs"`
	Slips        int64    `json:"slips"`
	SlipMs       [2]int64 `json:"slipMs"`
	SlipDm       int64    `json:"slipDm"`
}

// DerbyConfig is race.derby of the tuning.
type DerbyConfig struct {
	Hp            int64 `json:"hp"`
	DvMin         int64 `json:"dvMin"`
	DmgPerDms     int64 `json:"dmgPerDms"`
	SidePm        int64 `json:"sidePm"`
	WallPm        int64 `json:"wallPm"`
	DmgRateS      int64 `json:"dmgRateS"`
	AiHitsMax     int64 `json:"aiHitsMax"`
	AiHitMsPerDms int64 `json:"aiHitMsPerDms"`
	AiHitMaxMs    int64 `json:"aiHitMaxMs"`
}

// Hit is a hit on a computer driver (RaceHit).
type Hit struct {
	K  int64  `json:"k"`
	Ms int64  `json:"ms"`
	Dv int64  `json:"dv"`
	By string `json:"by"`
}

type window struct{ start, delta int64 }

// Driver is a computer driver on rails (specs/race.md "aiPos").
type Driver struct {
	line         *Line
	k, back, end int64
	ncp, laps    int64
	d, t         []int64 // node distances D_m and times T_m
	react        int64
	wins         []window
	wrecked      bool
	wreckAt, hp  int64
	wreckBy      string
	laneDm       int64
	maxT         int64
}

func minI(a, b int64) int64 {
	if a < b {
		return a
	}
	return b
}

func maxI(a, b int64) int64 {
	if a > b {
		return a
	}
	return b
}

// NewDriver builds the rails of driver k standing on grid slot grid.
func NewDriver(l *Line, ai *AiConfig, dc *DerbyConfig, gridRowDm, level, seed, k, grid int64, hits []Hit) *Driver {
	lv := level - 1
	if lv < 0 {
		lv = 0
	}
	if lv > 4 {
		lv = 4
	}
	top, lat, acc, brake := ai.TopDms[lv], ai.LatDms2[lv], ai.AccDms2[lv], ai.BrakeDms2[lv]
	dr := &Driver{line: l, k: k, laps: l.Laps, ncp: int64(len(l.Cps)), laneDm: ai.LaneDm}
	dr.back = (grid/2 + 1) * gridRowDm
	dr.end = dr.back + l.Laps*l.Len
	sd := ai.SampleDm
	m := (dr.end + sd - 1) / sd
	dr.d = make([]int64, m+1)
	for i := int64(0); i <= m; i++ {
		dr.d[i] = minI(i*sd, dr.end)
	}
	sOf := func(D int64) int64 { return Mod(D-dr.back, l.Len) }
	lim := make([]int64, m+1)
	for i := int64(0); i <= m; i++ {
		s := sOf(dr.d[i])
		a, b, c := l.PointAt(s-sd), l.PointAt(s), l.PointAt(s+sd)
		ab := Isqrt((b.X-a.X)*(b.X-a.X) + (b.Y-a.Y)*(b.Y-a.Y))
		bc := Isqrt((c.X-b.X)*(c.X-b.X) + (c.Y-b.Y)*(c.Y-b.Y))
		ca := Isqrt((a.X-c.X)*(a.X-c.X) + (a.Y-c.Y)*(a.Y-c.Y))
		cross := (b.X-a.X)*(c.Y-b.Y) - (b.Y-a.Y)*(c.X-b.X)
		v := top
		if cross != 0 {
			v = minI(top, Isqrt(lat*ab*bc*ca/(2*abs(cross))))
		}
		lim[i] = maxI(v, 1)
	}
	v := make([]int64, m+1)
	v[0] = 0
	for i := int64(0); i < m; i++ {
		v[i+1] = minI(lim[i+1], Isqrt(v[i]*v[i]+2*acc*(dr.d[i+1]-dr.d[i])))
	}
	for i := m - 1; i >= 1; i-- {
		v[i] = minI(v[i], Isqrt(v[i+1]*v[i+1]+2*brake*(dr.d[i+1]-dr.d[i])))
	}
	r := rules.NewPrng(uint64(uint32(seed) ^ uint32(k)))
	pace := 1000 - ai.PaceSpreadPm + int64(r.NextInt(int(2*ai.PaceSpreadPm+1)))
	dr.react = ai.ReactMs[0] + int64(r.NextInt(int(ai.ReactMs[1]-ai.ReactMs[0]+1)))
	slip := make([]int64, m)
	w := maxI(1, ai.SlipDm/sd)
	for lap := int64(0); lap < l.Laps; lap++ {
		for j := int64(0); j < ai.Slips; j++ {
			p := int64(r.NextInt(int(l.Len / sd)))
			delta := ai.SlipMs[0] + int64(r.NextInt(int(ai.SlipMs[1]-ai.SlipMs[0]+1)))
			m0 := (dr.back+lap*l.Len)/sd + p
			for q := int64(0); q < w; q++ {
				if m0+q < m {
					add := delta / w
					if q == 0 {
						add += delta - w*(delta/w)
					}
					slip[m0+q] += add
				}
			}
		}
	}
	dr.t = make([]int64, m+1)
	for i := int64(0); i < m; i++ {
		dt := 2 * (dr.d[i+1] - dr.d[i]) * 1000 / maxI(1, v[i]+v[i+1])
		dr.t[i+1] = dr.t[i] + dt*1000/pace + slip[i]
	}
	dr.maxT = dr.t[m]
	// Hits in time order (stable), at most AiHitsMax.
	var mine []Hit
	for _, h := range hits {
		if h.K == k {
			mine = append(mine, h)
		}
	}
	for i := 1; i < len(mine); i++ { // insertion sort keeps equal times in list order
		for j := i; j > 0 && mine[j].Ms < mine[j-1].Ms; j-- {
			mine[j], mine[j-1] = mine[j-1], mine[j]
		}
	}
	if int64(len(mine)) > dc.AiHitsMax {
		mine = mine[:dc.AiHitsMax]
	}
	var lastEnd int64 = -1 << 62
	for _, h := range mine {
		if dr.e(h.Ms) >= dr.maxT { // already finished
			continue
		}
		dr.hp += maxI(0, h.Dv-dc.DvMin) * dc.DmgPerDms
		if dr.hp >= dc.Hp {
			dr.hp = dc.Hp
			dr.wrecked, dr.wreckAt, dr.wreckBy = true, h.Ms, h.By
			break
		}
		delta := minI(dc.AiHitMaxMs, h.Dv*dc.AiHitMsPerDms)
		start := maxI(h.Ms, lastEnd)
		dr.wins = append(dr.wins, window{start, delta})
		lastEnd = start + 2*delta
	}
	return dr
}

// e is the driver's own clock at race time t.
func (dr *Driver) e(t int64) int64 {
	x := t - dr.react
	for _, w := range dr.wins {
		x -= minI(w.delta, maxI(0, t-w.start)/2)
	}
	return x
}

// eInv is the smallest t ≥ 0 with e(t) ≥ tau.
func (dr *Driver) eInv(tau int64) int64 {
	hi := maxI(0, tau) + dr.react
	for _, w := range dr.wins {
		hi += 2 * w.delta
	}
	lo := int64(0)
	for lo < hi {
		mid := (lo + hi) / 2
		if dr.e(mid) >= tau {
			hi = mid
		} else {
			lo = mid + 1
		}
	}
	return lo
}

// tauAt is the own time at distance D (linear between nodes).
func (dr *Driver) tauAt(D int64) int64 {
	m := int64(len(dr.d) - 1)
	if D >= dr.end {
		return dr.t[m]
	}
	lo, hi := int64(0), m-1
	for lo < hi {
		mid := (lo + hi + 1) / 2
		if dr.d[mid] <= D {
			lo = mid
		} else {
			hi = mid - 1
		}
	}
	return dr.t[lo] + (D-dr.d[lo])*(dr.t[lo+1]-dr.t[lo])/(dr.d[lo+1]-dr.d[lo])
}

// AiPos is the answer of aiPos.
type AiPos struct {
	Lap     int64 `json:"lap"`
	S       int64 `json:"s"`
	X       int64 `json:"x"`
	Y       int64 `json:"y"`
	Dx      int64 `json:"dx"`
	Dy      int64 `json:"dy"`
	Layer   int64 `json:"layer"`
	Cps     int64 `json:"cps"`
	CpMs    int64 `json:"cpMs"`
	D       int64 `json:"d"`
	Finish  int64 `json:"finish"`
	Wrecked bool  `json:"wrecked"`
	Hp      int64 `json:"hp"`
	Best    int64 `json:"best"`
}

// Finish is the race time the driver crosses the line the last time (−1 when wrecked).
func (dr *Driver) Finish() int64 {
	if dr.wrecked {
		return -1
	}
	return dr.eInv(dr.maxT)
}

// At is aiPos at race time ms.
func (dr *Driver) At(ms int64) AiPos {
	l := dr.line
	t := ms
	if dr.wrecked && dr.wreckAt < t {
		t = dr.wreckAt
	}
	tau := dr.e(t)
	m := int64(len(dr.d) - 1)
	var D int64
	done := false
	switch {
	case tau <= 0:
		D = 0
	case tau >= dr.maxT:
		D, done = dr.end, true
	default:
		lo, hi := int64(0), m-1
		for lo < hi {
			mid := (lo + hi + 1) / 2
			if dr.t[mid] <= tau {
				lo = mid
			} else {
				hi = mid - 1
			}
		}
		D = dr.d[lo] + (tau-dr.t[lo])*(dr.d[lo+1]-dr.d[lo])/(dr.t[lo+1]-dr.t[lo])
	}
	out := AiPos{D: D, Finish: -1, Wrecked: dr.wrecked && dr.wreckAt <= ms, Hp: dr.hp, Best: -1}
	if done {
		out.Finish = dr.eInv(dr.maxT)
	}
	x0 := D - dr.back
	out.S = Mod(x0, l.Len)
	if x0 >= 0 {
		out.Lap = minI(l.Laps, x0/l.Len)
		if done {
			out.Cps = l.Laps * dr.ncp
		} else {
			n := int64(0)
			for c := 1; c < len(l.Cps); c++ {
				if l.Cps[c] <= out.S {
					n++
				}
			}
			out.Cps = out.Lap*dr.ncp + n
		}
	}
	if out.Cps > 0 {
		lap, c := (out.Cps-1)/dr.ncp, (out.Cps-1)%dr.ncp
		var dc int64
		if c == dr.ncp-1 { // closing cp 0 of lap `lap`
			dc = dr.back + (lap+1)*l.Len
		} else {
			dc = dr.back + lap*l.Len + l.Cps[c+1]
		}
		out.CpMs = dr.eInv(dr.tauAt(dc))
	}
	for lap := int64(0); lap < out.Lap; lap++ {
		a := dr.eInv(dr.tauAt(dr.back + lap*l.Len))
		b := dr.eInv(dr.tauAt(dr.back + (lap+1)*l.Len))
		if out.Best < 0 || b-a < out.Best {
			out.Best = b - a
		}
	}
	p := l.PointAt(out.S)
	off := (Mod(dr.k, 3) - 1) * dr.laneDm
	out.X = p.X + (-p.Dy)*off/p.Seg
	out.Y = p.Y + p.Dx*off/p.Seg
	out.Dx, out.Dy, out.Layer = p.Dx, p.Dy, p.Layer
	return out
}
