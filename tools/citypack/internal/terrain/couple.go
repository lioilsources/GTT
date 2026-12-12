package terrain

import (
	"math"

	"citypack/internal/geo"
)

// coupling ties a ground sample to the surface of another ground edge whose drawn corridor covers
// it (specs/terrain.md v7): both roads are drawn one over the other, so they need one height.
type coupling struct {
	v    int     // the covered sample
	a, b int     // ends of the covering link
	t    float64 // position on it
	wv   float64 // share of the correction the sample takes; the covering link takes the rest
}

// minorShare is how much of a correction the kept road takes against a minor one.
const minorShare = 0.15

// While fairing, the pull works against the smoothing with coupleFairPull of the difference, and the
// last coupleRelease passes only smooth: a road leaves a covered stretch in a curve the 8 m
// terrain grid can follow, not in a kink.
const (
	coupleFairPull = 0.3
	coupleRelease  = 4
)

// couplings finds, for every ground sample, the ground edges (no bridge, tunnel or structure) whose
// corridor plus marginM covers it, one nearest link per edge. Pairs further apart than maxM in
// height are left alone: a quay under an embankment or a terraced hillside is real.
func couplings(vs []vtx, links []link, edges []Edge, marginM, maxM float64) []coupling {
	ground := func(e int) bool {
		x := edges[e]
		return !x.Bridge && !x.Tunnel && x.LayerFrom == 0 && x.LayerTo == 0
	}
	const cell = 32.0
	at := func(x float64) int { return int(math.Floor(x / cell)) }
	grid := map[[2]int][]int{}
	incident := make([][]int, len(vs))
	for k, l := range links {
		incident[l.a] = append(incident[l.a], l.edge)
		incident[l.b] = append(incident[l.b], l.edge)
		if !ground(l.edge) {
			continue
		}
		a, b, r := vs[l.a].p, vs[l.b].p, edges[l.edge].HalfWidthM+marginM
		for x := at(math.Min(a.X, b.X) - r); x <= at(math.Max(a.X, b.X)+r); x++ {
			for y := at(math.Min(a.Y, b.Y) - r); y <= at(math.Max(a.Y, b.Y)+r); y++ {
				grid[[2]int{x, y}] = append(grid[[2]int{x, y}], k)
			}
		}
	}
	type hit struct {
		k    int
		d, t float64
	}
	var out []coupling
	for i := range vs {
		kept, ok := false, len(incident[i]) > 0
		for _, e := range incident[i] {
			ok = ok && ground(e)
			kept = kept || edges[e].Kept
		}
		if !ok {
			continue
		}
		best := map[int]hit{}
		var order []int
		for _, k := range grid[[2]int{at(vs[i].p.X), at(vs[i].p.Y)}] {
			l := links[k]
			own := false
			for _, e := range incident[i] {
				own = own || e == l.edge
			}
			if own {
				continue
			}
			q, t := geo.ClosestOnSegment(vs[i].p, vs[l.a].p, vs[l.b].p)
			d := q.Dist(vs[i].p)
			if d > edges[l.edge].HalfWidthM+marginM {
				continue
			}
			h, seen := best[l.edge]
			if !seen {
				order = append(order, l.edge)
			}
			if !seen || d < h.d {
				best[l.edge] = hit{k, d, t}
			}
		}
		for _, e := range order {
			h := best[e]
			l := links[h.k]
			if math.Abs(vs[l.a].z+(vs[l.b].z-vs[l.a].z)*h.t-vs[i].z) > maxM {
				continue
			}
			w := 0.5
			if kept != edges[e].Kept {
				w = 1 - minorShare
				if kept {
					w = minorShare
				}
			}
			out = append(out, coupling{v: i, a: l.a, b: l.b, t: h.t, wv: w})
		}
	}
	return out
}

// bridgeFeet marks the ground samples within footM along the road of a structure's end. The pull
// leaves them where they are: raising the street at a ramp foot turns the foot into a jump (Viaduto
// San Tiago Dantas, Rio). The road drawn over them comes to their height instead.
func bridgeFeet(vs []vtx, links []link, adj [][]int, edges []Edge, footM float64) []bool {
	out := make([]bool, len(vs))
	var starts []int
	seen := map[int]bool{}
	for _, e := range edges {
		if !e.Bridge && !e.Tunnel && e.LayerFrom == 0 && e.LayerTo == 0 {
			continue
		}
		for _, n := range [2]int{e.From, e.To} {
			if !seen[n] {
				seen[n] = true
				starts = append(starts, n)
			}
		}
	}
	for _, v := range within(links, adj, starts, footM) {
		out[v] = true
	}
	return out
}

// pull moves every coupled pair together by the fraction k of what it differs more than tol, within
// the bounds. The slack keeps crossings, which fit anyway, free of kinks the terrain grid cannot follow.
func pull(vs []vtx, cs []coupling, hold []bool, k, tol float64) {
	move := func(i int, d float64) {
		v := &vs[i]
		if !v.fixed && !hold[i] {
			v.z = math.Min(math.Max(v.z+d, v.lo), v.hi)
		}
	}
	for _, c := range cs {
		d := vs[c.a].z + (vs[c.b].z-vs[c.a].z)*c.t - vs[c.v].z
		if math.Abs(d) <= tol {
			continue
		}
		d = k * (d - math.Copysign(tol, d))
		move(c.v, c.wv*d)
		// Least-norm split over the link ends, so the point at t moves by the whole share.
		n := (1-c.t)*(1-c.t) + c.t*c.t
		move(c.a, -(1-c.wv)*d*(1-c.t)/n)
		move(c.b, -(1-c.wv)*d*c.t/n)
	}
}
