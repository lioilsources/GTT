package steps

import (
	"os"
	"path/filepath"
	"testing"

	"citypack/internal/geo"
	"citypack/internal/pb"
)

func TestReadFerryRoutesDedupesAndSorts(t *testing.T) {
	p := filepath.Join(t.TempDir(), "r.jsonl")
	rows := `{"name":"B","geom":{"type":"LineString","coordinates":[[0,0],[0,0],[100,0],[300,50]]}}
{"name":"A","geom":{"type":"LineString","coordinates":[[10,10],[400,10]]}}
{"name":"B","geom":{"type":"LineString","coordinates":[[0,0],[100,0],[300,50]]}}
{"name":"C","geom":{"type":"LineString","coordinates":[[5,5],[5,5]]}}
`
	if err := os.WriteFile(p, []byte(rows), 0o644); err != nil {
		t.Fatal(err)
	}
	r, err := readFerryRoutes(p)
	if err != nil {
		t.Fatal(err)
	}
	if len(r) != 2 || r[0].Name != "A" || r[1].Name != "B" {
		t.Fatalf("routes %v", r)
	}
	if got := r[1].Points; len(got) != 6 || got[2] != 1000 {
		t.Fatalf("B points (dm, repeated vertex dropped) %v", got)
	}
}

func TestWaterZAt(t *testing.T) {
	c := &pb.Chunk{Ground: []*pb.Mesh{
		{Kind: pb.GroundKind_PARK, Vertices: []int32{0, 0, 1000, 0, 0, 1000}, Indices: []uint32{0, 1, 2}},
		{Kind: pb.GroundKind_WATER, Vertices: []int32{0, 0, 1000, 0, 0, 1000}, Indices: []uint32{0, 1, 2}, ZDm: -25},
	}}
	if z, ok := waterZAt(c, 20, 20); !ok || z != -25 {
		t.Fatalf("inside: %d %v", z, ok)
	}
	if _, ok := waterZAt(c, 90, 90); ok {
		t.Fatal("outside the triangle")
	}
	if _, ok := waterZAt(nil, 0, 0); ok {
		t.Fatal("no chunk")
	}
}

// A 1 km ramp from the ground whose first half crosses a river from x = 300 is cut at the bank:
// the ramp keeps index 0 and ends on the structure, the deck (appended) is on it at both ends.
func TestSplitWaterRamps(t *testing.T) {
	river := NaturePiece{Class: int(pb.WaterClass_WATER_RIVER), Name: "R",
		Rings: [][]geo.Pt{{{X: 300, Y: -100}, {X: 700, Y: -100}, {X: 700, Y: 100}, {X: 300, Y: 100}}}}
	wi := newWaterIndex([]NaturePiece{river}, map[string]float64{waterKey(river, 0): 0})
	for _, rev := range []bool{false, true} {
		g := &pb.Graph{Names: []string{""}, Nodes: []*pb.Node{{X: 0, Y: 0}, {X: 10000, Y: 0}}}
		ed := &pb.Edge{From: 0, To: 1, Points: []int32{0, 0, 5000, 0, 10000, 0}, LayerFrom: 0, LayerTo: 1, Bridge: true, Kept: true}
		if rev {
			ed = &pb.Edge{From: 1, To: 0, Points: []int32{10000, 0, 5000, 0, 0, 0}, LayerFrom: 1, LayerTo: 0, Bridge: true, Kept: true}
		}
		g.Edges = []*pb.Edge{ed}
		if n := splitWaterRamps(g, wi, 20); n != 1 || len(g.Edges) != 2 || len(g.Nodes) != 3 {
			t.Fatalf("rev=%v: split %d, edges %d, nodes %d", rev, n, len(g.Edges), len(g.Nodes))
		}
		ramp, deck := g.Edges[0], g.Edges[1]
		bank := g.Nodes[2]
		if bank.X < 2980 || bank.X > 3000 || bank.Y != 0 {
			t.Fatalf("rev=%v: bank node at %d,%d dm", rev, bank.X, bank.Y)
		}
		if !rev && (ramp.From != 0 || ramp.To != 2 || ramp.LayerFrom != 0 || ramp.LayerTo != 1 || deck.From != 2 || deck.To != 1 || deck.LayerFrom != 1 || deck.LayerTo != 1) {
			t.Fatalf("forward: ramp %v deck %v", ramp, deck)
		}
		if rev && (ramp.From != 2 || ramp.To != 0 || ramp.LayerFrom != 1 || ramp.LayerTo != 0 || deck.From != 1 || deck.To != 2 || deck.LayerFrom != 1 || deck.LayerTo != 1) {
			t.Fatalf("reverse: ramp %v deck %v", ramp, deck)
		}
		for _, e := range g.Edges {
			p := EdgePts(e)
			a, b := g.Nodes[e.From], g.Nodes[e.To]
			if geo.DM(p[0].X) != a.X || geo.DM(p[len(p)-1].X) != b.X {
				t.Fatalf("rev=%v: edge ends %v do not match nodes %v %v", rev, p, a, b)
			}
		}
	}
	// The ground half dry (water only past the middle): no split.
	g := &pb.Graph{Names: []string{""}, Nodes: []*pb.Node{{X: 0, Y: 0}, {X: 5000, Y: 0}}}
	g.Edges = []*pb.Edge{{From: 0, To: 1, Points: []int32{0, 0, 5000, 0}, LayerFrom: 0, LayerTo: 1, Bridge: true}}
	if n := splitWaterRamps(g, wi, 20); n != 0 {
		t.Fatalf("dry ground half split %d", n)
	}
}
