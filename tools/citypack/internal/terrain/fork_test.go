package terrain

import (
	"math"
	"testing"

	"citypack/internal/geo"
)

// fork: a deck climbs away at 6 % from a node while a ramp leaves it at a small angle down to the ground.
func fork(withinM float64, places ...geo.Pt) (Result, []Edge) {
	nodes := []geo.Pt{{X: -100}, {X: 0}, {X: 300}, {X: 300, Y: -45}, {X: 500, Y: -75}}
	e := func(a, b, la, lb int, bridge bool) Edge {
		return Edge{From: a, To: b, Pts: []geo.Pt{nodes[a], nodes[b]}, Class: "motorway", LayerFrom: la, LayerTo: lb, HalfWidthM: 13, Bridge: bridge, Kept: true}
	}
	edges := []Edge{e(0, 1, 1, 1, true), e(1, 2, 1, 1, true), e(1, 3, 1, 0, true), e(3, 4, 0, 0, false)}
	ground := func(p geo.Pt) float64 {
		if p.Y < -20 {
			return 0
		}
		return 5 + math.Max(0, p.X)*0.03
	}
	p := params()
	p.ForkM, p.ForkTolM = withinM, 1
	return Profile(Input{Nodes: nodes, Edges: edges, Ground: ground, Water: dry, Forks: places}, p), edges
}

func gapAt(res Result, x float64) float64 {
	z := func(e int) float64 {
		pts := res.EdgePts[e]
		for k := 1; k < len(pts); k++ {
			if pts[k].X >= x {
				t := (x - pts[k-1].X) / (pts[k].X - pts[k-1].X)
				return res.EdgeZ[e][k-1] + (res.EdgeZ[e][k]-res.EdgeZ[e][k-1])*t
			}
		}
		return math.NaN()
	}
	return z(1) - z(2)
}

func TestForkKeepsBranchesTogetherWhileTheyOverlap(t *testing.T) {
	off, _ := fork(0)
	if g := gapAt(off, 70); g < 2 {
		t.Fatalf("without the rule the branches are only %.2f m apart, the scene tests nothing", g)
	}
	far, _ := fork(200, geo.Pt{X: 2000})
	if g := gapAt(far, 70); g != gapAt(off, 70) {
		t.Errorf("a fork that is not listed moved by %.2f m", g-gapAt(off, 70))
	}
	on, edges := fork(200, geo.Pt{X: 60})
	for x := 10.0; x <= 80; x += 10 { // 0.15 · 80 m = 12 m aside, still on the deck's carriageway
		if g := gapAt(on, x); g > 1.5 {
			t.Errorf("%.0f m after the fork the ramp is %.2f m under the deck", x, g)
		}
	}
	for i := range edges {
		if on.Stairs[i] {
			t.Errorf("edge %d got steeper than its class allows", i)
		}
	}
}
