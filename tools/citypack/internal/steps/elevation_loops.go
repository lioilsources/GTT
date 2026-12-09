package steps

import (
	"log/slog"
	"math"

	"google.golang.org/protobuf/proto"

	"citypack/internal/geo"
	"citypack/internal/pb"
	"citypack/internal/terrain"
)

// selfCrossing returns the distances along pts of the first place where the polyline crosses
// itself (s1 < s2: the same point is passed twice), or ok = false.
func selfCrossing(pts []geo.Pt) (s1, s2 float64, ok bool) {
	cum := make([]float64, len(pts))
	for k := 1; k < len(pts); k++ {
		cum[k] = cum[k-1] + pts[k].Dist(pts[k-1])
	}
	for i := 0; i+1 < len(pts); i++ {
		for j := i + 2; j+1 < len(pts); j++ {
			// A closed loop (first point = last point) touches itself at its node only.
			if i == 0 && j == len(pts)-2 && pts[0].Dist(pts[len(pts)-1]) < 0.05 {
				continue
			}
			t, hit := geo.SegmentIntersect(pts[i], pts[i+1], pts[j], pts[j+1])
			if !hit {
				continue
			}
			q := pts[i].Add(pts[i+1].Sub(pts[i]).Mul(t))
			a := cum[i] + t*(cum[i+1]-cum[i])
			b := cum[j] + q.Dist(pts[j])
			if b-a < 1 {
				continue // touching consecutive pieces of a degenerate polyline
			}
			return a, b, true
		}
	}
	return 0, 0, false
}

// splitSelfCrossing splits every edge whose axis crosses itself (a spiral ramp drawn as one
// Overture segment: the Hung Hom car park ramp, the Peak service loop, Rio's Viaduto Augusto
// Frederico Schmidt) into three edges at a third and two thirds of the loop between the two
// passes. One polyline cannot carry two heights at one point: clients project the car onto the
// edge axis (specs/terrain.md groundZ), and on a self-crossing edge the projection jumped between
// the passes (a 1.7 m step launched the car 250 m into the air on #11542). After the split the
// two passes lie on edges that share no node, so the layer tracker keeps the one the car is on.
// The middle nodes take the structure layer of the edge (a ramp keeps its climb in the first or
// last piece). The first piece keeps the edge index, the others are appended. It returns the
// number of edges split.
func splitSelfCrossing(g *pb.Graph) int {
	split := 0
	for i := 0; i < len(g.Edges); i++ {
		ed := g.Edges[i]
		pts := EdgePts(ed)
		s1, s2, ok := selfCrossing(pts)
		if !ok {
			continue
		}
		a := s1 + (s2-s1)/3
		b := s1 + 2*(s2-s1)/3
		p1, rest := cutPolyline(pts, a)
		p2, p3 := cutPolyline(rest, b-a)
		mid := ed.LayerFrom
		if mid == 0 {
			mid = ed.LayerTo
		}
		node := func(q geo.Pt) uint32 {
			g.Nodes = append(g.Nodes, &pb.Node{X: geo.DM(q.X), Y: geo.DM(q.Y)})
			return uint32(len(g.Nodes) - 1)
		}
		n1, n2 := node(p1[len(p1)-1]), node(p2[len(p2)-1])
		e2, e3 := proto.Clone(ed).(*pb.Edge), proto.Clone(ed).(*pb.Edge)
		e2.Points, e2.From, e2.To, e2.LayerFrom, e2.LayerTo = dmPoints(p2), n1, n2, mid, mid
		e3.Points, e3.From, e3.LayerFrom = dmPoints(p3), n2, mid
		ed.Points, ed.To, ed.LayerTo = dmPoints(p1), n1, mid
		g.Edges = append(g.Edges, e2, e3)
		split++
		slog.Info("elevation: self-crossing edge split in three", "edge", i, "name", g.Names[ed.Name], "loop_m", int(s2-s1))
		i-- // the first piece may cross itself again
	}
	return split
}

// deckSegments lists the structure surfaces for conform (specs/terrain.md v6): every segment of a
// bridge, ramp or viaduct edge (not a tunnel) with the gap the terrain keeps below it, gapM, or
// less near an end on the ground (a node with a ground edge): the gap rises from 0 there at
// grade, so the terrain meets a ramp at its foot.
func deckSegments(g *pb.Graph, edges []terrain.Edge, res terrain.Result, gapM, grade float64) []terrain.Deck {
	structure := func(te terrain.Edge) bool {
		return !te.Tunnel && (te.Bridge || te.LayerFrom != 0 || te.LayerTo != 0)
	}
	onGround := make([]bool, len(g.Nodes))
	for _, te := range edges {
		if !structure(te) && !te.Tunnel {
			onGround[te.From], onGround[te.To] = true, true
		}
	}
	var out []terrain.Deck
	for ei, te := range edges {
		if !structure(te) {
			continue
		}
		pts, zs := res.EdgePts[ei], res.EdgeZ[ei]
		cum := make([]float64, len(pts))
		for k := 1; k < len(pts); k++ {
			cum[k] = cum[k-1] + pts[k].Dist(pts[k-1])
		}
		total := cum[len(cum)-1]
		gap := func(s float64) float64 {
			d := math.Inf(1)
			if onGround[te.From] {
				d = s
			}
			if onGround[te.To] {
				d = math.Min(d, total-s)
			}
			return math.Min(gapM, d*grade)
		}
		for k := 1; k < len(pts); k++ {
			out = append(out, terrain.Deck{A: pts[k-1], B: pts[k], ZA: zs[k-1], ZB: zs[k], GapA: gap(cum[k-1]), GapB: gap(cum[k]), HalfWidthM: te.HalfWidthM})
		}
	}
	return out
}

// markSplitMicro gives the pieces of a split self-crossing edge (appended after the first
// `orig` edges of graph.pb, each starting where its predecessor piece ends) the micro_only flag
// of the edge they were cut from: the alleys step indexes graph.pb, before the split, and its
// bollard lines would otherwise cross the unflagged pieces. Returns the edges marked.
func markSplitMicro(g *pb.Graph, orig int) int {
	n := 0
	for j := orig; j < len(g.Edges); j++ {
		for k := 0; k < j; k++ {
			if g.Edges[k].To == g.Edges[j].From && g.Edges[k].MicroOnly && g.Edges[k].Name == g.Edges[j].Name {
				if !g.Edges[j].MicroOnly {
					g.Edges[j].MicroOnly = true
					n++
				}
				break
			}
		}
	}
	return n
}
