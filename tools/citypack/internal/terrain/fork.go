package terrain

import (
	"container/heap"
	"math"

	"citypack/internal/geo"
)

// Forks (specs/terrain.md v9): a ramp leaves a deck at a small angle, so for the first tens of metres a
// car on the ramp's axis is still on the deck's carriageway. If the two heights part there, the car stays
// on the deck's surface and its railing holds it (the layer tracker takes an edge at the car's height
// only). The lower of the two therefore stays at most ForkTolM under the other while they overlap, when
// they part within ForkM. Most forks are fine as they are and a change reaches other decks around, so this
// is done only at the places where the drive over every street got stuck (arteries.yaml `forks`).

const (
	forkAngle  = math.Pi / 4 // branches closer than this at their node are a fork
	forkTurn   = math.Pi / 3 // a branch goes on over a node while it turns less
	forkSlackM = 15.0        // two samples are side by side when as far from the fork
	forkNearM  = 350.0       // a listed place belongs to the forks this near
	forkRounds = 3           // the raised ramp may meet its next fork
)

// branchLink is a link of one branch with the distance of its nearer end from the fork.
type branchLink struct {
	from, to int
	link     int
	d        float64
}

func angleBetween(a, b geo.Pt) float64 {
	return math.Abs(math.Atan2(a.X*b.Y-a.Y*b.X, a.X*b.X+a.Y*b.Y))
}

// branch follows the roads that leave node n by link k, straight on, up to r metres.
func branch(vs []vtx, links []link, adj [][]int, edges []Edge, n, k int, r float64) []branchLink {
	other := func(k, v int) int {
		if links[k].a == v {
			return links[k].b
		}
		return links[k].a
	}
	var out []branchLink
	seen := map[int]bool{n: true}
	q := &pq{}
	in := map[int]branchLink{}
	first := other(k, n)
	in[first] = branchLink{from: n, to: first, link: k}
	heap.Push(q, pqItem{v: first, d: links[k].l})
	for q.Len() > 0 {
		it := heap.Pop(q).(pqItem)
		if seen[it.v] {
			continue
		}
		seen[it.v] = true
		b := in[it.v]
		out = append(out, b)
		if it.d > r {
			continue
		}
		dir := vs[b.to].p.Sub(vs[b.from].p)
		for _, nk := range adj[it.v] {
			o := other(nk, it.v)
			e := edges[links[nk].edge]
			if seen[o] || !e.Kept || e.Tunnel || angleBetween(dir, vs[o].p.Sub(vs[it.v].p)) > forkTurn {
				continue
			}
			if _, ok := in[o]; ok {
				continue
			}
			in[o] = branchLink{from: it.v, to: o, link: nk, d: it.d}
			heap.Push(q, pqItem{v: o, d: it.d + links[nk].l})
		}
	}
	return out
}

// forkLifts raises the floor of samples that run on under the other branch of a fork. lift keeps the
// floors of earlier rounds; the result is the number of floors set or raised.
func forkLifts(vs []vtx, links []link, adj [][]int, edges []Edge, nodes int, places []geo.Pt, r, tol, landM float64, lift map[int]float64) int {
	structure := func(k int) bool {
		e := edges[links[k].edge]
		return e.Bridge || e.LayerFrom > 0 || e.LayerTo > 0
	}
	// On the ground only a fast road rises, and only near a landing, where a road under a deck may meet it
	// at grade (the same distance as in validate): a street would take the clearance of the decks over it.
	// A ramp that comes down to such a street while still under the deck keeps its slope to the end.
	onDeck, onGround := make([]bool, nodes), make([]bool, nodes)
	street, slow := make([]bool, len(vs)), make([]bool, len(vs))
	for i := range street {
		street[i] = true
	}
	for k, l := range links {
		for _, i := range [2]int{l.a, l.b} {
			if structure(k) {
				street[i] = false
			}
			if c := edges[l.edge].Class; c != "motorway" && c != "trunk" {
				slow[i] = true
			}
			if i < nodes && structure(k) {
				onDeck[i] = true
			} else if i < nodes && !edges[l.edge].Tunnel {
				onGround[i] = true
			}
		}
	}
	var landings []geo.Pt
	for i := range onDeck {
		if onDeck[i] && onGround[i] {
			landings = append(landings, vs[i].p)
		}
	}
	nearLanding := func(p geo.Pt) bool {
		for _, l := range landings {
			if l.Dist(p) < landM {
				return true
			}
		}
		return false
	}
	listed := func(p geo.Pt) bool {
		for _, q := range places {
			if q.Dist(p) < forkNearM {
				return true
			}
		}
		return false
	}
	n := 0
	type floor struct {
		i    int
		want float64
	}
	under := func(a, b []branchLink) {
		// b comes in order of distance, so a sample's predecessor is done before it. Only the stretch
		// that overlaps without a break from the fork counts, and only when it ends within r: a street
		// that runs on under a viaduct keeps its height.
		over, along := map[int]bool{b[0].from: true}, map[int]bool{}
		prev := map[int]int{}
		var found []floor
		for _, s := range b {
			i := s.to
			prev[i] = s.from
			if !over[s.from] {
				continue
			}
			ds := s.d + links[s.link].l
			top, near := 0.0, math.Inf(1)
			for _, l := range a {
				if l.to == i || l.from == i || math.Abs(l.d-ds) > forkSlackM+links[l.link].l {
					continue
				}
				p, q := vs[l.from], vs[l.to]
				c, t := geo.ClosestOnSegment(vs[i].p, p.p, q.p)
				if d := c.Dist(vs[i].p); d <= edges[links[l.link].edge].HalfWidthM && d < near {
					near, top = d, p.z+(q.z-p.z)*t
				}
			}
			if math.IsInf(near, 1) {
				continue
			}
			over[i] = true
			if ds >= r || street[i] && (slow[i] || !nearLanding(vs[i].p)) {
				for v, ok := i, true; ok; v, ok = prev[v] {
					along[v] = true
				}
				continue
			}
			found = append(found, floor{i, top - tol})
		}
		for _, f := range found {
			if along[f.i] || vs[f.i].z >= f.want-tol/10 {
				continue
			}
			if old, ok := lift[f.i]; !ok || f.want > old+tol/10 {
				lift[f.i] = f.want
				n++
			}
		}
	}
	for v := 0; v < nodes; v++ {
		if len(adj[v]) < 3 || !listed(vs[v].p) {
			continue
		}
		for x, ka := range adj[v] {
			for _, kb := range adj[v][x+1:] {
				ea, eb := edges[links[ka].edge], edges[links[kb].edge]
				if !ea.Kept || !eb.Kept || ea.Tunnel || eb.Tunnel || !structure(ka) && !structure(kb) {
					continue
				}
				a, b := branch(vs, links, adj, edges, v, ka, 0), branch(vs, links, adj, edges, v, kb, 0)
				if angleBetween(vs[a[0].to].p.Sub(vs[v].p), vs[b[0].to].p.Sub(vs[v].p)) > forkAngle {
					continue
				}
				a, b = branch(vs, links, adj, edges, v, ka, r), branch(vs, links, adj, edges, v, kb, r)
				under(a, b)
				under(b, a)
			}
		}
	}
	return n
}
