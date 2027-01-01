package steps

import (
	"log/slog"
	"math"

	"citypack/internal/geo"
)

const (
	spreadStepM   = 20.0  // vertex spacing the shift is computed at
	spreadSearchM = 60.0  // the other direction is looked for this far
	spreadSmooth  = 40    // smoothing passes along the road (one vertex each way per pass)
	spreadFadeM   = 250.0 // ramps and streets joining a shifted road follow it this far
)

// lanesOf is edgeLanes with the fast roads' own count (arteries.yaml lanes).
func (e *Env) lanesOf(ed workEdge) int {
	if a := e.C.City.Arteries; a != nil && a.Lanes > 0 && ed.artery && ed.oneway != 0 {
		return a.Lanes
	}
	return edgeLanes(ed, e.C.Tuning)
}

// spreadDirections moves the two directions of a fast road apart. The game draws lanes
// lane_width_m wide, 2.5 times the real ones, so carriageways 12 m apart would lie over each
// other and the traffic would meet the player head-on. Each direction goes to its own side by half
// of what is missing; the roads joining it follow and fade out within spreadFadeM.
func (e *Env) spreadDirections(g *workGraph) {
	if e.C.City.Arteries == nil {
		return
	}
	side := 1.0 // to the right of the travel direction
	if e.C.City.DriveSide == "left" {
		side = -1
	}
	// 1. Even vertices on the fast roads.
	for i := range g.edges {
		if g.edges[i].artery {
			g.edges[i].pts = densify(g.edges[i].pts, spreadStepM)
		}
	}
	type seg struct {
		a, b geo.Pt
		u    geo.Pt // travel direction
		half float64
		edge int
	}
	const cell = 64.0
	at := func(x float64) int { return int(math.Floor(x / cell)) }
	grid := map[[2]int][]seg{}
	half := func(ed workEdge) float64 { return float64(e.lanesOf(ed)) * e.C.Tuning.LaneWidthM / 2 }
	for i, ed := range g.edges {
		if !ed.artery || ed.oneway == 0 {
			continue
		}
		for k := 1; k < len(ed.pts); k++ {
			a, b := ed.pts[k-1], ed.pts[k]
			l := a.Dist(b)
			if l < 1e-6 {
				continue
			}
			s := seg{a: a, b: b, u: b.Sub(a).Mul(float64(ed.oneway) / l), half: half(ed), edge: i}
			for x := at(math.Min(a.X, b.X)); x <= at(math.Max(a.X, b.X)); x++ {
				for y := at(math.Min(a.Y, b.Y)); y <= at(math.Max(a.Y, b.Y)); y++ {
					grid[[2]int{x, y}] = append(grid[[2]int{x, y}], s)
				}
			}
		}
	}
	// need is how far p (heading u) has to go to its side; 0 without the other direction beside it.
	need := func(p, u geo.Pt, h float64) float64 {
		out := geo.Pt{X: u.Y, Y: -u.X}.Mul(side)
		best, found := math.Inf(1), 0.0
		for x := at(p.X - spreadSearchM); x <= at(p.X+spreadSearchM); x++ {
			for y := at(p.Y - spreadSearchM); y <= at(p.Y+spreadSearchM); y++ {
				for _, s := range grid[[2]int{x, y}] {
					if s.u.Dot(u) > -0.8 {
						continue
					}
					q, _ := geo.ClosestOnSegment(p, s.a, s.b)
					w := q.Sub(p)
					if w.Dist(geo.Pt{}) > spreadSearchM || math.Abs(w.Dot(u)) > 5 {
						continue
					}
					// Positive = the other direction lies on the inner side, where it belongs.
					gap := -w.Dot(out)
					if d := math.Abs(gap); d < best {
						best, found = d, h+s.half+e.C.City.Arteries.MedianM-gap
					}
				}
			}
		}
		if math.IsInf(best, 1) {
			return 0
		}
		return math.Max(0, math.Min(found/2, h+s0))
	}
	// 2. The shift of every vertex, smoothed along the road; a node has one value.
	shift := make([][]float64, len(g.edges))
	nodeV, nodeN := make([]float64, len(g.nodes)), make([]int, len(g.nodes))
	share := func() {
		clear(nodeV)
		clear(nodeN)
		for i, ed := range g.edges {
			if s := shift[i]; s != nil {
				nodeV[ed.from] += s[0]
				nodeV[ed.to] += s[len(s)-1]
				nodeN[ed.from]++
				nodeN[ed.to]++
			}
		}
		for i, ed := range g.edges {
			if s := shift[i]; s != nil {
				s[0], s[len(s)-1] = nodeV[ed.from]/float64(nodeN[ed.from]), nodeV[ed.to]/float64(nodeN[ed.to])
			}
		}
	}
	wide, moved := 0, 0
	for i, ed := range g.edges {
		if !ed.artery || ed.oneway == 0 {
			continue
		}
		shift[i] = make([]float64, len(ed.pts))
		if ed.tunnel && e.C.City.Arteries.TunnelsStay {
			continue
		}
		for k, p := range ed.pts {
			shift[i][k] = need(p, tangent(ed.pts, k).Mul(float64(ed.oneway)), half(ed))
			if shift[i][k] > 0 {
				moved++
			}
			wide++
		}
	}
	// Neighbours over a node: the mean of the vertices next to it.
	for pass := 0; pass < spreadSmooth; pass++ {
		share()
		next := make([]float64, len(g.nodes))
		cnt := make([]int, len(g.nodes))
		for i, ed := range g.edges {
			if s := shift[i]; s != nil {
				next[ed.from] += s[1]
				next[ed.to] += s[len(s)-2]
				cnt[ed.from]++
				cnt[ed.to]++
			}
		}
		for i, ed := range g.edges {
			s := shift[i]
			if s == nil {
				continue
			}
			o := append([]float64(nil), s...)
			for k := 1; k+1 < len(s); k++ {
				s[k] = (o[k-1] + 2*o[k] + o[k+1]) / 4
			}
			s[0] = (o[0] + next[ed.from]/float64(cnt[ed.from])) / 2
			s[len(s)-1] = (o[len(o)-1] + next[ed.to]/float64(cnt[ed.to])) / 2
		}
	}
	share()
	// 3. Vectors at the nodes; they fade over the roads that join.
	vec, n := make([]geo.Pt, len(g.nodes)), make([]int, len(g.nodes))
	offs := make([][]geo.Pt, len(g.edges))
	for i, ed := range g.edges {
		s := shift[i]
		if s == nil {
			continue
		}
		offs[i] = make([]geo.Pt, len(s))
		for k := range s {
			u := tangent(ed.pts, k).Mul(float64(ed.oneway))
			offs[i][k] = geo.Pt{X: u.Y, Y: -u.X}.Mul(side * s[k])
		}
		vec[ed.from], vec[ed.to] = vec[ed.from].Add(offs[i][0]), vec[ed.to].Add(offs[i][len(s)-1])
		n[ed.from]++
		n[ed.to]++
	}
	fixed := make([]bool, len(g.nodes))
	for i := range vec {
		if n[i] > 0 {
			vec[i], fixed[i] = vec[i].Mul(1/float64(n[i])), true
		}
	}
	e.fadeShift(g, vec, fixed)
	for i := range g.edges {
		ed := &g.edges[i]
		a, b := vec[ed.from], vec[ed.to]
		if offs[i] == nil && a == (geo.Pt{}) && b == (geo.Pt{}) {
			continue
		}
		total, s := math.Max(geo.PolylineLength(ed.pts), 1e-6), 0.0
		pts := make([]geo.Pt, len(ed.pts))
		for k, p := range ed.pts {
			if k > 0 {
				s += p.Dist(ed.pts[k-1])
			}
			t := s / total
			o := a.Mul(1 - t).Add(b.Mul(t))
			if offs[i] != nil && k > 0 && k+1 < len(ed.pts) {
				o = offs[i][k]
			}
			pts[k] = p.Add(o)
		}
		ed.pts = pts
	}
	for i := range g.nodes {
		g.nodes[i] = g.nodes[i].Add(vec[i])
	}
	slog.Info("roads: directions of fast roads moved apart", "vertices", wide, "moved", moved)
}

// s0: most a carriageway moves beyond its own half width.
const s0 = 8.0

// fadeShift carries the shift of the fast roads' nodes into the roads joining them, less with the
// distance along the network and none after spreadFadeM.
func (e *Env) fadeShift(g *workGraph, vec []geo.Pt, fixed []bool) {
	adj := make([][]int, len(g.nodes))
	for i, ed := range g.edges {
		if !ed.artery || ed.oneway == 0 {
			adj[ed.from] = append(adj[ed.from], i)
			adj[ed.to] = append(adj[ed.to], i)
		}
	}
	sum, w := make([]geo.Pt, len(g.nodes)), make([]float64, len(g.nodes))
	for src := range g.nodes {
		if !fixed[src] || len(adj[src]) == 0 || vec[src] == (geo.Pt{}) {
			continue
		}
		dist := map[int]float64{src: 0}
		queue := []int{src}
		for len(queue) > 0 {
			v := queue[0]
			queue = queue[1:]
			for _, i := range adj[v] {
				ed := g.edges[i]
				o := ed.to
				if o == v {
					o = ed.from
				}
				d := dist[v] + geo.PolylineLength(ed.pts)
				if old, ok := dist[o]; d >= spreadFadeM || fixed[o] || ok && old <= d {
					continue
				}
				dist[o] = d
				queue = append(queue, o)
			}
		}
		for v, d := range dist {
			if v != src {
				k := 1 - d/spreadFadeM
				sum[v] = sum[v].Add(vec[src].Mul(k * k))
				w[v] += k
			}
		}
	}
	for v := range vec {
		if w[v] > 0 {
			vec[v] = sum[v].Mul(1 / w[v])
		}
	}
}

// tangent is the unit direction of a polyline at vertex k.
func tangent(pts []geo.Pt, k int) geo.Pt {
	a, b := pts[max(0, k-1)], pts[min(len(pts)-1, k+1)]
	l := a.Dist(b)
	if l < 1e-6 {
		return geo.Pt{X: 1}
	}
	return b.Sub(a).Mul(1 / l)
}

// densify splits segments longer than step.
func densify(pts []geo.Pt, step float64) []geo.Pt {
	out := []geo.Pt{pts[0]}
	for k := 1; k < len(pts); k++ {
		a, b := pts[k-1], pts[k]
		n := int(math.Ceil(a.Dist(b) / step))
		for i := 1; i <= n; i++ {
			out = append(out, a.Add(b.Sub(a).Mul(float64(i)/float64(n))))
		}
	}
	return out
}
