package steps

import (
	"container/heap"
	"fmt"
	"log/slog"
	"math"

	"citypack/internal/geo"
	"citypack/internal/pb"
)

const (
	ringViaM           = 120.0 // an artery this near a via point serves it
	ringStreetX        = 8.0   // cost of a metre off the arteries on a lap
	ringArteryLo       = 0.9   // least share of a lap on arteries
	islandSpotM        = 350.0 // its parking, on a road reached from the start, at most this far
	arteriesSteepEdges = 2     // single short bits of a wide map over terrain.max_grade
	islandRoadM        = 150.0 // a kept road this near the island's point
)

// validateArteries checks what a city with arteries promises (specs/citypack.md "Tepny"): every ring
// closes both ways on roads a car may use, and every island is reached from the start and left again.
func (e *Env) validateArteries(g *pb.Graph, start geo.Pt, fail func(string, ...any)) {
	a := e.C.City.Arteries
	if a == nil {
		return
	}
	dg := newDirGraph(g)
	for _, r := range a.Rings {
		via := make([][]int, len(r.Via))
		for i, v := range r.Via {
			via[i] = dg.near(e.Proj.Forward(v[0], v[1]), ringViaM, func(ed *pb.Edge) bool { return ed.Artery })
			if len(via[i]) == 0 {
				fail("ring %s: no artery at via point %d", r.ID, i)
			}
		}
		for _, back := range []bool{false, true} {
			dir, pts := "clockwise", via
			if back {
				dir, pts = "anticlockwise", make([][]int, len(via))
				for i := range via {
					pts[i] = via[len(via)-1-i]
				}
			}
			m, art := dg.lap(pts)
			switch {
			case math.IsInf(m, 1):
				fail("ring %s does not close %s", r.ID, dir)
				continue
			case art < ringArteryLo:
				fail("ring %s %s: only %.0f %% on arteries", r.ID, dir, 100*art)
			}
			slog.Info("validate: ring", "id", r.ID, "dir", dir, "km", fmt.Sprintf("%.1f", m/1000), "arteries", fmt.Sprintf("%.0f %%", 100*art))
		}
	}
	from := dg.near(start, islandRoadM, nil)
	for _, i := range a.Islands {
		to := dg.near(e.Proj.Forward(i.At[0], i.At[1]), islandRoadM, nil)
		out, _ := dg.reach(from, to)
		back, _ := dg.reach(to, from)
		if math.IsInf(out, 1) || math.IsInf(back, 1) {
			fail("island %s: no way there and back from the start", i.ID)
			continue
		}
		slog.Info("validate: island", "id", i.ID, "roads", len(to), "from_start_km", fmt.Sprintf("%.1f", out/1000))
	}
}

// dirGraph routes over directed kept edges: 2i = from → to, 2i + 1 = to → from.
type dirGraph struct {
	g    *pb.Graph
	len_ []float64
	at   [][]int // node → edges
}

func newDirGraph(g *pb.Graph) *dirGraph {
	d := &dirGraph{g: g, len_: make([]float64, len(g.Edges)), at: make([][]int, len(g.Nodes))}
	for i, ed := range g.Edges {
		d.len_[i] = geo.PolylineLength(EdgePts(ed))
		if ed.Kept && !ed.Stairs && !ed.MicroOnly {
			d.at[ed.From] = append(d.at[ed.From], i)
			d.at[ed.To] = append(d.at[ed.To], i)
		}
	}
	return d
}

func (d *dirGraph) near(p geo.Pt, m float64, where func(*pb.Edge) bool) []int {
	var out []int
	for i, ed := range d.g.Edges {
		if !ed.Kept || ed.Stairs || ed.MicroOnly || where != nil && !where(ed) {
			continue
		}
		pts, hit := EdgePts(ed), false
		for k := 1; k < len(pts) && !hit; k++ {
			q, _ := geo.ClosestOnSegment(p, pts[k-1], pts[k])
			hit = q.Dist(p) <= m
		}
		if !hit {
			continue
		}
		if ed.Oneway >= 0 {
			out = append(out, 2*i)
		}
		if ed.Oneway <= 0 {
			out = append(out, 2*i+1)
		}
	}
	return out
}

// legs is Dijkstra from one directed edge: cost, metres and artery metres of the way to each target.
func (d *dirGraph) legs(src int, targets []int) map[int][3]float64 {
	want := map[int]bool{}
	for _, t := range targets {
		want[t] = true
	}
	best := map[int][3]float64{src: {}}
	done := map[int]bool{}
	out := map[int][3]float64{}
	q := &pq{{src, 0}}
	for q.Len() > 0 && len(out) < len(want) {
		it := heap.Pop(q).(pqItem)
		if done[it.node] {
			continue
		}
		done[it.node] = true
		if want[it.node] {
			out[it.node] = best[it.node]
		}
		ed := d.g.Edges[it.node/2]
		n := ed.To
		if it.node%2 == 1 {
			n = ed.From
		}
		for _, k := range d.at[n] {
			o := d.g.Edges[k]
			nd := 2 * k
			if o.From != n {
				nd++
			}
			if k == it.node/2 || o.Oneway > 0 && nd%2 == 1 || o.Oneway < 0 && nd%2 == 0 {
				continue
			}
			b, l := best[it.node], d.len_[k]
			nb := [3]float64{b[0] + l*ringStreetX, b[1] + l, b[2]}
			if o.Artery {
				nb[0], nb[2] = b[0]+l, b[2]+l
			}
			if c, ok := best[nd]; !ok || nb[0] < c[0] {
				best[nd] = nb
				heap.Push(q, pqItem{nd, nb[0]})
			}
		}
	}
	return out
}

// lap is the best closed way through the via points in order: metres and the share on arteries.
func (d *dirGraph) lap(via [][]int) (float64, float64) {
	memo := map[[2]int]map[int][3]float64{}
	best := [3]float64{math.Inf(1), math.Inf(1), 0}
	for _, s := range via[0] {
		layer := map[int][3]float64{s: {}}
		for i := 1; i <= len(via); i++ {
			targets := []int{s}
			if i < len(via) {
				targets = via[i]
			}
			next := map[int][3]float64{}
			for from, b := range layer {
				k := [2]int{from, i}
				if i == len(via) {
					k[1] = -1 - s
				}
				if memo[k] == nil {
					memo[k] = d.legs(from, targets)
				}
				for t, l := range memo[k] {
					if i == len(via) && t == from {
						continue
					}
					n := [3]float64{b[0] + l[0], b[1] + l[1], b[2] + l[2]}
					if c, ok := next[t]; !ok || n[0] < c[0] {
						next[t] = n
					}
				}
			}
			layer = next
		}
		if r, ok := layer[s]; ok && r[0] < best[0] {
			best = r
		}
	}
	return best[1], best[2] / math.Max(best[1], 1)
}

// reach is the shortest way from any of the sources to any of the targets, infinite without one.
func (d *dirGraph) reach(from, to []int) (float64, bool) {
	best := math.Inf(1)
	for _, s := range from {
		for _, l := range d.legs(s, to) {
			best = math.Min(best, l[1])
		}
		if !math.IsInf(best, 1) {
			break
		}
	}
	return best, !math.IsInf(best, 1)
}
