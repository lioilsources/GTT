package terrain

import (
	"math"
	"testing"

	"citypack/internal/geo"
)

// twoRoads: two parallel streets 8 m apart (half width 9 m, so each is drawn over the other) on
// ground that steps by stepM between them.
func twoRoads(stepM float64, bridge bool) Result {
	s := scene{ground: func(p geo.Pt) float64 {
		if p.Y > 4 {
			return 10 + stepM
		}
		return 10
	}, water: dry, z0: 10}
	line(&s, -200, 200, 0, 100, "primary", flatLayer)
	n := len(s.edges)
	line(&s, -200, 200, 8, 100, "primary", flatLayer)
	for i := range s.edges {
		s.edges[i].Kept = true
		if i >= n {
			s.edges[i].Bridge = bridge
		}
	}
	p := params()
	p.CouplePasses, p.CoupleMarginM, p.CoupleMaxM = 400, 1, 6
	return Profile(Input{Nodes: s.nodes, Edges: s.edges, Ground: s.ground, Water: s.water, Z0: s.z0}, p)
}

func TestParallelRoadsShareOneHeight(t *testing.T) {
	res := twoRoads(1, false) // 2 m in game
	for k := 0; k < 5; k++ {
		a, b := res.NodeZ[k], res.NodeZ[k+5]
		if math.Abs(a-b) > 0.05 || math.Abs(a-1) > 0.1 {
			t.Errorf("node %d: %.2f and %.2f, want both about 1", k, a, b)
		}
	}
}

func TestParallelRoadsKeepRealSeparation(t *testing.T) {
	// A terrace (10 m in game) and a bridge on level 0 beside a street stay where they are.
	for name, res := range map[string]Result{"terrace": twoRoads(5, false), "bridge": twoRoads(1, true)} {
		want := 10.0
		if name == "bridge" {
			want = 2
		}
		if d := res.NodeZ[7] - res.NodeZ[2]; math.Abs(d-want) > 0.05 {
			t.Errorf("%s: %.2f m apart, want %.0f", name, d, want)
		}
	}
}

func TestCouplingNeverBreaksGrades(t *testing.T) {
	// The upper street climbs steadily away from the lower flat one: what the grades cannot close
	// stays, but no edge gets steeper than its class allows.
	s := scene{ground: func(p geo.Pt) float64 { return math.Max(0, p.X) * 0.1 * math.Min(1, math.Max(0, p.Y/8)) }, water: dry}
	line(&s, -200, 200, 0, 50, "motorway", flatLayer)
	line(&s, -200, 200, 8, 50, "motorway", flatLayer)
	p := params()
	p.GradePasses, p.FairPasses = 20000, 50
	p.CouplePasses, p.CoupleMarginM, p.CoupleMaxM = 400, 1, 6
	res := Profile(Input{Nodes: s.nodes, Edges: s.edges, Ground: s.ground, Water: s.water}, p)
	for i, st := range res.Stairs {
		if st {
			t.Errorf("edge %d became stairs", i)
		}
	}
	if res.Residual > p.GradeTolM {
		t.Errorf("grade residual %.3f", res.Residual)
	}
}
