package steps

import (
	"testing"

	"citypack/internal/config"
	"citypack/internal/geo"
	"citypack/internal/pb"
)

func square(r float64) []geo.Pt {
	return []geo.Pt{{X: -r, Y: -r}, {X: r, Y: -r}, {X: r, Y: r}, {X: -r, Y: r}}
}

func TestInRingsHole(t *testing.T) {
	area := [][]geo.Pt{square(100), square(50)}
	for _, c := range []struct {
		x  float64
		in bool
	}{{0, false}, {75, true}, {150, false}} {
		if got := inRings(geo.Pt{X: c.x}, area); got != c.in {
			t.Errorf("x %.0f: inside %v, want %v", c.x, got, c.in)
		}
	}
}

// A road across the ring is cut at the hole too: its end becomes a border node.
func TestClipToAreaHole(t *testing.T) {
	g := &workGraph{nodes: []geo.Pt{{X: 75}, {X: 0}}, border: make([]bool, 2),
		edges: []workEdge{{from: 0, to: 1, pts: []geo.Pt{{X: 75}, {X: 0}}}}}
	out := clipToArea(g, [][]geo.Pt{square(100), square(50)})
	if len(out.edges) != 1 {
		t.Fatalf("edges %d, want 1", len(out.edges))
	}
	n := out.edges[0].to
	if !out.border[n] || out.nodes[n].Dist(geo.Pt{X: 50}) > 0.01 {
		t.Errorf("cut end %v border %v, want (50, 0) true", out.nodes[n], out.border[n])
	}
}

func TestSteepArtery(t *testing.T) {
	e := &Env{C: &config.Content{City: config.City{Arteries: &config.Arteries{}}}}
	pts := []geo.Pt{{X: 0}, {X: 0.2}, {X: 16}, {X: 32}}
	deck := &pb.Edge{Class: pb.RoadClass_MOTORWAY, Bridge: true, LayerFrom: 1, LayerTo: 1}
	if !e.steepArtery(deck, pts, []float64{0, 1, 2, 3}) {
		t.Error("a 1 m kink on a motorway deck must stay drivable")
	}
	if e.steepArtery(deck, pts, []float64{0, 1, 9, 12}) {
		t.Error("9 m over 16 m is a wall")
	}
	if e.steepArtery(&pb.Edge{Class: pb.RoadClass_TERTIARY, Bridge: true, LayerFrom: 1, LayerTo: 1}, pts, []float64{0, 1, 2, 3}) {
		t.Error("only motorways and trunk roads")
	}
	e.C.City.Arteries = nil
	if e.steepArtery(deck, pts, []float64{0, 1, 2, 3}) {
		t.Error("a pack without arteries keeps its rule")
	}
}
