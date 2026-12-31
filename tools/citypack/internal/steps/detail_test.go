package steps

import (
	"math"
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

// A square of one-way arteries closes one way round only.
func TestRingLap(t *testing.T) {
	c := []geo.Pt{{X: 0, Y: 0}, {X: 1000, Y: 0}, {X: 1000, Y: 1000}, {X: 0, Y: 1000}}
	g := &pb.Graph{}
	for i, p := range c {
		q := c[(i+1)%4]
		g.Nodes = append(g.Nodes, &pb.Node{X: geo.DM(p.X), Y: geo.DM(p.Y)})
		g.Edges = append(g.Edges, &pb.Edge{From: uint32(i), To: uint32((i + 1) % 4), Oneway: 1, Kept: true, Artery: true,
			Points: []int32{geo.DM(p.X), geo.DM(p.Y), geo.DM(q.X), geo.DM(q.Y)}})
	}
	d := newDirGraph(g)
	via := [][]int{{0}, {2}, {4}}
	if m, art := d.lap(via); math.Abs(m-4000) > 1 || art != 1 {
		t.Errorf("lap %.0f m, share %.2f, want 4000 and 1", m, art)
	}
	g.Edges[3].Stairs = true
	if m, _ := newDirGraph(g).lap(via); !math.IsInf(m, 1) {
		t.Errorf("a wall on the ring: lap %.0f m, want none", m)
	}
}

func TestSpreadSteps(t *testing.T) {
	ed := &pb.Edge{Points: []int32{0, 0, 160, 0, 162, 0, 320, 0}, ZDm: []int32{0, 5, 20, 25}}
	spreadSteps(ed)
	if len(ed.Points) != 6 || len(ed.ZDm) != 3 || ed.ZDm[2] != 25 {
		t.Errorf("points %v heights %v", ed.Points, ed.ZDm)
	}
}
