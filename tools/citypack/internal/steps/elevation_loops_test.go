package steps

import (
	"testing"

	"citypack/internal/geo"
	"citypack/internal/pb"
)

// A loop ramp drawn as one edge that crosses itself is split in three; the passes over the
// crossing lie on the first and the last piece, which share no node.
func TestSplitSelfCrossing(t *testing.T) {
	pts := []geo.Pt{{X: 0, Y: 0}, {X: 100, Y: 0}, {X: 100, Y: 50}, {X: 50, Y: 50}, {X: 50, Y: -50}}
	g := &pb.Graph{Nodes: []*pb.Node{{X: 0, Y: 0}, {X: 500, Y: -500}}, Names: []string{""}}
	g.Edges = []*pb.Edge{{From: 0, To: 1, Points: dmPoints(pts), Bridge: true, LayerFrom: 1, LayerTo: 0}}
	if n := splitSelfCrossing(g); n != 1 {
		t.Fatalf("split %d edges, want 1", n)
	}
	if len(g.Edges) != 3 || len(g.Nodes) != 4 {
		t.Fatalf("%d edges, %d nodes, want 3 and 4", len(g.Edges), len(g.Nodes))
	}
	a, b, c := g.Edges[0], g.Edges[1], g.Edges[2]
	if a.From != 0 || a.To != b.From || b.To != c.From || c.To != 1 {
		t.Fatalf("pieces not chained: %d→%d, %d→%d, %d→%d", a.From, a.To, b.From, b.To, c.From, c.To)
	}
	if a.LayerFrom != 1 || a.LayerTo != 1 || b.LayerFrom != 1 || b.LayerTo != 1 || c.LayerFrom != 1 || c.LayerTo != 0 {
		t.Fatalf("layers %d%d %d%d %d%d, want 11 11 10", a.LayerFrom, a.LayerTo, b.LayerFrom, b.LayerTo, c.LayerFrom, c.LayerTo)
	}
	for i, ed := range g.Edges {
		if _, _, ok := selfCrossing(EdgePts(ed)); ok {
			t.Fatalf("piece %d still crosses itself", i)
		}
	}
	if sharesNode(a, c) {
		t.Fatal("the two passes share a node")
	}
}

// A micro_only alley (flagged by index into graph.pb, before the split) keeps the flag on all
// three pieces; other edges stay as they are.
func TestMarkSplitMicro(t *testing.T) {
	pts := []geo.Pt{{X: 0, Y: 0}, {X: 100, Y: 0}, {X: 100, Y: 50}, {X: 50, Y: 50}, {X: 50, Y: -50}}
	g := &pb.Graph{Nodes: []*pb.Node{{X: 0, Y: 0}, {X: 500, Y: -500}, {X: 900, Y: 0}}, Names: []string{""}}
	g.Edges = []*pb.Edge{{From: 0, To: 1, Points: dmPoints(pts)}, {From: 1, To: 2, Points: dmPoints([]geo.Pt{{X: 50, Y: -50}, {X: 90, Y: 0}})}}
	splitSelfCrossing(g)
	g.Edges[0].MicroOnly = true
	if n := markSplitMicro(g, 2); n != 2 {
		t.Fatalf("marked %d pieces, want 2", n)
	}
	if !g.Edges[2].MicroOnly || !g.Edges[3].MicroOnly || g.Edges[1].MicroOnly {
		t.Fatalf("micro flags %v %v %v %v", g.Edges[0].MicroOnly, g.Edges[1].MicroOnly, g.Edges[2].MicroOnly, g.Edges[3].MicroOnly)
	}
}
