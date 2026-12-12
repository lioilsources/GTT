package steps

import (
	"fmt"
	"math"

	"citypack/internal/geo"
	"citypack/internal/pb"
)

// RoadOverlap counts samples of ground road centre lines that lie under another ground road: the
// corridor of the other edge covers the sample and its surface is higher (specs/terrain.md v7).
type RoadOverlap struct {
	Samples int
	Over    int // more than overM higher
	WorstM  float64
	WorstAt string
}

// Share of samples over the limit.
func (o RoadOverlap) Share() float64 { return float64(o.Over) / math.Max(1, float64(o.Samples)) }

const overlapStepM = 10.0 // sample spacing along an edge

// roadOverlap samples every ground edge (no bridge, tunnel, structure or stairs) of a graph with heights.
func roadOverlap(g *pb.Graph, overM float64) RoadOverlap {
	ground := func(e *pb.Edge) bool {
		return !e.Bridge && !e.Tunnel && e.LayerFrom == 0 && e.LayerTo == 0 && len(e.ZDm) > 1
	}
	type seg struct {
		a, b   geo.Pt
		za, zb float64
		hw     float64
		edge   int
	}
	const cell = 32.0
	at := func(x float64) int { return int(math.Floor(x / cell)) }
	var segs []seg
	grid := map[[2]int][]int{}
	for i, e := range g.Edges {
		if !ground(e) {
			continue
		}
		pts, hw := EdgePts(e), float64(e.WidthM)/2
		for k := 1; k < len(pts); k++ {
			s := seg{pts[k-1], pts[k], float64(e.ZDm[k-1]) / 10, float64(e.ZDm[k]) / 10, hw, i}
			segs = append(segs, s)
			for x := at(math.Min(s.a.X, s.b.X) - hw); x <= at(math.Max(s.a.X, s.b.X)+hw); x++ {
				for y := at(math.Min(s.a.Y, s.b.Y) - hw); y <= at(math.Max(s.a.Y, s.b.Y)+hw); y++ {
					grid[[2]int{x, y}] = append(grid[[2]int{x, y}], len(segs)-1)
				}
			}
		}
	}
	var out RoadOverlap
	for i, e := range g.Edges {
		if !ground(e) || e.Stairs {
			continue
		}
		pts := EdgePts(e)
		next, s := overlapStepM/2, 0.0
		for k := 1; k < len(pts); k++ {
			l := pts[k].Dist(pts[k-1])
			for ; next < s+l; next += overlapStepM {
				t := (next - s) / l
				q := pts[k-1].Add(pts[k].Sub(pts[k-1]).Mul(t))
				z := (float64(e.ZDm[k-1])*(1-t) + float64(e.ZDm[k])*t) / 10
				out.Samples++
				// The nearest point of each covering edge gives its height there.
				type near struct{ d, z float64 }
				best := map[int]near{}
				for _, si := range grid[[2]int{at(q.X), at(q.Y)}] {
					sg := segs[si]
					if sg.edge == i {
						continue
					}
					c, u := geo.ClosestOnSegment(q, sg.a, sg.b)
					if d := c.Dist(q); d <= sg.hw {
						if b, ok := best[sg.edge]; !ok || d < b.d {
							best[sg.edge] = near{d, sg.za + (sg.zb-sg.za)*u}
						}
					}
				}
				top, te := 0.0, -1
				for ei, b := range best {
					if d := b.z - z; d > top || (d == top && ei < te) {
						top, te = d, ei
					}
				}
				if top > overM {
					out.Over++
				}
				if top > out.WorstM {
					out.WorstM = top
					out.WorstAt = fmt.Sprintf("%s under %s at (%.0f, %.0f)", g.Names[e.Name], g.Names[g.Edges[te].Name], q.X, q.Y)
				}
			}
			s += l
		}
	}
	return out
}
