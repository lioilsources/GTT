package steps

import (
	"log/slog"
	"math"

	"google.golang.org/protobuf/proto"

	"citypack/internal/geo"
	"citypack/internal/pb"
	"citypack/internal/terrain"
)

// flagElevated marks a ground edge as a bridge when it continues a bridge deck in the air: from
// its node shared with a bridge-flagged edge its profile runs more than aboveM over the terrain
// (the conformed grid: what the car would ride) for at least runM without touching down (NYC
// West 38th Street after deck 5535, whose nodes went to the Lincoln Tunnel approach below). Conform
// then leaves the terrain below alone and clients ride its surface. A chain of such edges is
// caught over a few rounds. It returns the number of edges flagged (in g and in the profile
// input); the caller reruns the profile so the bridge grade applies to them.
func flagElevated(g *pb.Graph, edges []terrain.Edge, res terrain.Result, natural func(geo.Pt) float64, aboveM, runM float64) int {
	if aboveM <= 0 || runM <= 0 {
		return 0
	}
	deg := make([]int, len(g.Nodes))
	for _, ed := range g.Edges {
		deg[ed.From]++
		deg[ed.To]++
	}
	n := 0
	for round := 0; round < 5; round++ {
		atDeck := make([]bool, len(g.Nodes))
		for _, ed := range g.Edges {
			if ed.Bridge && !ed.Tunnel {
				atDeck[ed.From], atDeck[ed.To] = true, true
			}
		}
		changed := 0
		for i, ed := range g.Edges {
			// A dead end stays a road: validate wants every bridge joined at both ends.
			if ed.Bridge || ed.Tunnel || ed.LayerFrom != 0 || ed.LayerTo != 0 || deg[ed.From] < 2 || deg[ed.To] < 2 {
				continue
			}
			pts, zs := res.EdgePts[i], res.EdgeZ[i]
			if len(pts) < 2 {
				continue
			}
			// airborne: how far the profile stays above the terrain from one end.
			airborne := func(rev bool) float64 {
				run := 0.0
				for k := 1; k < len(pts); k++ {
					a, b, za, zb := pts[k-1], pts[k], zs[k-1], zs[k]
					if rev {
						j := len(pts) - k
						a, b, za, zb = pts[j], pts[j-1], zs[j], zs[j-1]
					}
					l := a.Dist(b)
					for s := 0.0; s < l; s += 1 {
						q := a.Add(b.Sub(a).Mul(s / l))
						if za+(zb-za)*s/l-natural(q) <= aboveM {
							return run
						}
						run += math.Min(1, l-s)
					}
				}
				return run
			}
			best := 0.0
			if atDeck[ed.From] {
				best = airborne(false)
			}
			if atDeck[ed.To] {
				best = math.Max(best, airborne(true))
			}
			if best < runM {
				continue
			}
			ed.Bridge = true
			edges[i].Bridge = true
			changed++
			slog.Info("elevation: deck continues on an unflagged edge, flagged as bridge", "edge", i, "name", g.Names[ed.Name], "airborne_m", int(best))
		}
		n += changed
		if changed == 0 {
			break
		}
	}
	return n
}

// carriageway is the half width a car drives on: kept roads have a sidewalk on each side,
// alleys none (validate_m5.go groundSegments uses the same rule).
func carriageway(ed *pb.Edge, sidewalkM float64) float64 {
	hw := float64(ed.WidthM) / 2
	if ed.Kept && hw-sidewalkM > 0 {
		return hw - sidewalkM
	}
	return hw
}

// flagWaterBridges marks a ground edge that runs over water for at least minRunM in one stretch
// as a bridge (layer unchanged): clients then ride its own surface (specs/terrain.md groundZ) and
// conform keeps the water below it flat. Shorter crossings (a lane over a mill race) stay ground.
// The flag goes into graph_z.pb and so into the pack.
func flagWaterBridges(g *pb.Graph, wi *waterIndex, minRunM float64) int {
	if minRunM <= 0 {
		return 0
	}
	const step = 2.0
	deg := make([]int, len(g.Nodes))
	for _, ed := range g.Edges {
		deg[ed.From]++
		deg[ed.To]++
	}
	n := 0
	for i, ed := range g.Edges {
		if ed.Bridge || ed.Tunnel || ed.LayerFrom != 0 || ed.LayerTo != 0 {
			continue
		}
		// A dead end over water is a pier road: it stays ground (validate wants bridges joined
		// at both ends), its strip keeps the nodes it needs.
		if deg[ed.From] < 2 || deg[ed.To] < 2 {
			continue
		}
		// A service lane over water (a driveway winding under Tokyo's Shuto along the Nihonbashi
		// River) is no bridge to cross bank to bank: it stays ground.
		if ed.Class == pb.RoadClass_SERVICE {
			continue
		}
		pts := EdgePts(ed)
		run, best := 0.0, 0.0
		for k := 1; k < len(pts); k++ {
			l := pts[k].Dist(pts[k-1])
			for s := 0.0; s < l; s += step {
				q := pts[k-1].Add(pts[k].Sub(pts[k-1]).Mul(s / l))
				if _, ok := wi.level(q); ok {
					run += math.Min(step, l-s)
					best = math.Max(best, run)
				} else {
					run = 0
				}
			}
		}
		if best < minRunM {
			continue
		}
		ed.Bridge = true
		n++
		slog.Info("elevation: unflagged bridge over water", "edge", i, "name", g.Names[ed.Name], "over_water_m", int(best))
	}
	return n
}

// splitWaterRamps splits a bridge edge that climbs from the ground (layer 0) onto a structure
// (layer ±1) when the ground half of it crosses water: clients put the first half of such an edge
// on layer 0 (specs/citypack.md, layer at t), where the deck has no railing and the water under
// it catches the car (the Bosphorus Bridge: one 2.4 km edge from the Asian bank, its Asian half
// over the strait). A node at the bank (the first water sample, at least minRampM from the ground
// node) cuts it into a ramp (0→±1) and a deck on the structure at both ends. The ramp keeps the
// edge's index; the deck is appended, so earlier edge indices stay valid. It returns the number
// of edges split.
func splitWaterRamps(g *pb.Graph, wi *waterIndex, minRampM float64) int {
	const step = 2.0
	n := len(g.Edges)
	split := 0
	for i := 0; i < n; i++ {
		ed := g.Edges[i]
		if !ed.Bridge || ed.Tunnel || (ed.LayerFrom == 0) == (ed.LayerTo == 0) {
			continue
		}
		pts := EdgePts(ed)
		rev := ed.LayerFrom != 0 // walk from the ground end
		if rev {
			pts = reversed(pts)
		}
		total := geo.PolylineLength(pts)
		// First water sample from the ground end.
		wet, s := -1.0, 0.0
		for k := 1; k < len(pts) && wet < 0; k++ {
			l := pts[k].Dist(pts[k-1])
			for t := 0.0; t < l; t += step {
				q := pts[k-1].Add(pts[k].Sub(pts[k-1]).Mul(t / l))
				if _, ok := wi.level(q); ok {
					wet = s + t
					break
				}
			}
			s += l
		}
		if wet < 0 || wet >= total/2 {
			continue
		}
		at := math.Max(wet, minRampM)
		if at > total-minRampM {
			continue
		}
		ramp, deck := cutPolyline(pts, at) // both from the ground end
		q := ramp[len(ramp)-1]
		g.Nodes = append(g.Nodes, &pb.Node{X: geo.DM(q.X), Y: geo.DM(q.Y)})
		nn := uint32(len(g.Nodes) - 1)
		d := proto.Clone(ed).(*pb.Edge) // the deck, appended
		if !rev {
			// ground From → nn (ramp, index i); nn → structure To (deck).
			structure := ed.LayerTo
			ed.Points, ed.To, ed.LayerTo = dmPoints(ramp), nn, structure
			d.Points, d.From, d.LayerFrom = dmPoints(deck), nn, structure
		} else {
			// structure From → nn (deck); nn → ground To (ramp, index i).
			structure := ed.LayerFrom
			d.Points, d.To, d.LayerTo = dmPoints(reversed(deck)), nn, structure
			ed.Points, ed.From, ed.LayerFrom = dmPoints(reversed(ramp)), nn, structure
		}
		g.Edges = append(g.Edges, d)
		split++
		slog.Info("elevation: bridge ramp split at the bank", "edge", i, "name", g.Names[ed.Name], "ramp_m", int(at), "edge_m", int(total))
	}
	return split
}

// cutPolyline cuts pts at distance at from its start; both halves include the cut point.
func cutPolyline(pts []geo.Pt, at float64) ([]geo.Pt, []geo.Pt) {
	s := 0.0
	for k := 1; k < len(pts); k++ {
		l := pts[k].Dist(pts[k-1])
		if s+l >= at {
			q := pts[k-1].Add(pts[k].Sub(pts[k-1]).Mul((at - s) / l))
			a := append(append([]geo.Pt{}, pts[:k]...), q)
			b := append([]geo.Pt{q}, pts[k:]...)
			return a, b
		}
		s += l
	}
	return pts, []geo.Pt{pts[len(pts)-1], pts[len(pts)-1]}
}

func dmPoints(pts []geo.Pt) []int32 {
	out := make([]int32, 0, 2*len(pts))
	for _, p := range pts {
		out = append(out, geo.DM(p.X), geo.DM(p.Y))
	}
	return out
}

// structureFeet are the nodes where a ground road meets a structure (bridge, ramp, viaduct or
// tunnel, also an Overture bridge on layer 0) on layer 0: conform anchors the terrain there to the
// node height (terrain.ConformParams.Anchors).
func structureFeet(in terrain.Input, res terrain.Result) []terrain.Anchor {
	ground := make([]bool, len(in.Nodes))
	structure := make([]bool, len(in.Nodes))
	for _, te := range in.Edges {
		if te.Bridge || te.Tunnel || te.LayerFrom != 0 || te.LayerTo != 0 {
			if te.LayerFrom == 0 {
				structure[te.From] = true
			}
			if te.LayerTo == 0 {
				structure[te.To] = true
			}
			continue
		}
		ground[te.From], ground[te.To] = true, true
	}
	var out []terrain.Anchor
	for i := range in.Nodes {
		if ground[i] && structure[i] {
			out = append(out, terrain.Anchor{P: in.Nodes[i], Z: res.NodeZ[i]})
		}
	}
	return out
}
