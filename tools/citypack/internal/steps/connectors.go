package steps

import (
	"container/heap"
	"fmt"
	"log/slog"
	"math"
	"slices"
	"strings"

	"citypack/internal/config"
	"citypack/internal/geo"
	"citypack/internal/pb"
)

const (
	linkCorridorM = 150.0  // detail each side of a road that joins an artery to the centre
	linkMinM      = 3000.0 // a detached artery shorter than this is left out
)

func namedFast(a *config.Arteries, ed *workEdge) bool {
	return slices.Contains(a.FastNames, ed.name) || ed.prim != "" && slices.Contains(a.FastNames, ed.prim)
}

// connectors finds, for every group of arteries the centre does not touch (the Périphérique, the
// Third Ring), the cheapest way there and the cheapest way back over the bigger streets. Their
// polylines get a corridor of their own, so the ring is reached without naming streets by hand.
func (e *Env) connectors() ([][]geo.Pt, error) {
	a := e.C.City.Arteries
	e.C.City.DetailWKT = "" // the whole frame
	segs, err := e.loadSegments()
	if err != nil {
		return nil, err
	}
	g := e.buildGraph(segs)
	core, frame := e.coreRingM(), e.AreaRingM()
	fast := make([]bool, len(g.edges))
	for i := range g.edges {
		ed := &g.edges[i]
		cls := lower(pb.RoadClass_name[int32(ed.class)])
		named := slices.Contains(a.CorridorRoadClasses, cls) && (namedFast(a, ed) || slices.Contains(a.LinkNames, ed.name) || slices.Contains(a.LinkNames, ed.prim))
		fast[i] = (slices.Contains(a.Classes, cls) || named) && geo.PointInRing(ed.pts[len(ed.pts)/2], frame)
	}
	isFast := func(ed workEdge, i int) bool { return fast[i] }
	parent := make([]int, len(g.nodes))
	for i := range parent {
		parent[i] = i
	}
	var find func(int) int
	find = func(x int) int {
		for parent[x] != x {
			parent[x] = parent[parent[x]]
			x = parent[x]
		}
		return x
	}
	for i, ed := range g.edges {
		if isFast(ed, i) {
			parent[find(ed.from)] = find(ed.to)
		}
	}
	length := map[int]float64{}
	inCore := make([]bool, len(g.nodes))
	for i, p := range g.nodes {
		inCore[i] = geo.PointInRing(p, core)
	}
	joined := map[int]bool{}
	for i, ed := range g.edges {
		if fast[i] {
			c := find(ed.from)
			length[c] += geo.PolylineLength(ed.pts)
			joined[c] = joined[c] || inCore[ed.from] || inCore[ed.to]
		}
	}
	// Cost per metre; streets below tertiary never.
	cost := func(i int) float64 {
		ed := g.edges[i]
		if !geo.PointInRing(ed.pts[len(ed.pts)/2], frame) {
			return math.Inf(1)
		}
		switch {
		case fast[i]:
			return 0.1
		case ed.link:
			return 1
		}
		switch ed.class {
		case pb.RoadClass_MOTORWAY, pb.RoadClass_TRUNK, pb.RoadClass_PRIMARY:
			return 1
		case pb.RoadClass_SECONDARY:
			return 1.3
		case pb.RoadClass_TERTIARY:
			return 2.5
		}
		return math.Inf(1)
	}
	adj := make([][]int, len(g.nodes))
	for i, ed := range g.edges {
		adj[ed.from] = append(adj[ed.from], i)
		adj[ed.to] = append(adj[ed.to], i)
	}
	// walk: from the centre outwards along the traffic, or (back) against it.
	walk := func(back bool) (dist []float64, via []int) {
		dist, via = make([]float64, len(g.nodes)), make([]int, len(g.nodes))
		q := &pq{}
		for i := range g.nodes {
			dist[i], via[i] = math.Inf(1), -1
			if inCore[i] {
				dist[i] = 0
				heap.Push(q, pqItem{i, 0})
			}
		}
		for q.Len() > 0 {
			it := heap.Pop(q).(pqItem)
			if it.d > dist[it.node] {
				continue
			}
			for _, i := range adj[it.node] {
				ed := g.edges[i]
				o, dir := ed.to, 1
				if ed.from != it.node {
					o, dir = ed.from, -1
				}
				if back {
					dir = -dir
				}
				if ed.oneway != 0 && ed.oneway != dir {
					continue
				}
				if d := it.d + geo.PolylineLength(ed.pts)*cost(i); d < dist[o] {
					dist[o], via[o] = d, i
					heap.Push(q, pqItem{o, d})
				}
			}
		}
		return dist, via
	}
	used := map[int]bool{}
	var out [][]geo.Pt
	n := 0
	for _, back := range []bool{false, true} {
		dist, via := walk(back)
		best := map[int]int{}
		for i, ed := range g.edges {
			if !fast[i] {
				continue
			}
			c := find(ed.from)
			if joined[c] || length[c] < linkMinM {
				continue
			}
			for _, v := range []int{ed.from, ed.to} {
				if b, ok := best[c]; !math.IsInf(dist[v], 1) && (!ok || dist[v] < dist[b]) {
					best[c] = v
				}
			}
		}
		for _, v := range best {
			n++
			for via[v] >= 0 {
				i := via[v]
				if !fast[i] && !used[i] {
					used[i] = true
					out = append(out, g.edges[i].pts)
				}
				if g.edges[i].from == v {
					v = g.edges[i].to
				} else {
					v = g.edges[i].from
				}
			}
		}
	}
	slices.SortFunc(out, func(x, y []geo.Pt) int {
		if c := cmpF(x[0].X, y[0].X); c != 0 {
			return c
		}
		return cmpF(x[0].Y, y[0].Y)
	})
	slog.Info("detail: detached arteries joined to the centre", "ways", n, "edges", len(out))
	return out, nil
}

// onLink reports whether a road is one of the connectors.
func (e *Env) onLink(pts []geo.Pt) bool {
	m := pts[len(pts)/2]
	for _, l := range e.links {
		for k := 1; k < len(l); k++ {
			if q, _ := geo.ClosestOnSegment(m, l[k-1], l[k]); q.Dist(m) < 1 {
				return true
			}
		}
	}
	return false
}

func lineWKT(pts []geo.Pt) string {
	s := make([]string, len(pts))
	for i, p := range pts {
		s[i] = fmt.Sprintf("%.2f %.2f", p.X, p.Y)
	}
	return "LINESTRING(" + strings.Join(s, ",") + ")"
}
