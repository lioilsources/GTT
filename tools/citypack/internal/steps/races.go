package steps

import (
	"container/heap"
	"encoding/binary"
	"fmt"
	"hash/fnv"
	"log/slog"
	"math"
	"os"
	"path/filepath"
	"strings"

	"citypack/internal/config"
	"citypack/internal/geo"
	"citypack/internal/pb"
)

// Races builds races.pb from races.yaml over the packed graph (specs/citypack.md v8 "Tratě",
// Prompts/10 4.3): it reads build/packs/<city>/graph.pb and landmarks.pb, so it runs after `pack`
// and can be rerun alone on a pulled pack. A track that breaks a rule of 4.4 is an error.
func Races(e *Env) error {
	g, lms := &pb.Graph{}, &pb.Landmarks{}
	if err := ReadPB(filepath.Join(e.Out, "graph.pb"), g); err != nil {
		return err
	}
	if err := ReadPB(filepath.Join(e.Out, "landmarks.pb"), lms); err != nil {
		return err
	}
	rg := newRaceGraph(g, e.C.Tuning.Route.ClassCost)
	out := &pb.Races{}
	var problems []string
	for _, r := range e.C.Races {
		race, err := BuildRace(rg, lms, r, e.C.Tuning.Race, e.C.Tuning.LaneWidthM)
		if err != nil {
			problems = append(problems, fmt.Sprintf("%s: %v", r.ID, err))
			continue
		}
		for _, p := range CheckRace(g, race, e.C.Tuning.Race) {
			problems = append(problems, r.ID+": "+p)
		}
		slog.Info("race", "id", race.Id, "kind", race.Kind, "m", race.LengthDm/10, "laps", race.Laps,
			"edges", len(race.Edges), "checkpoints", len(race.Checkpoints), "fp", fmt.Sprintf("%08x", race.Fp))
		if os.Getenv("CITYPACK_RACE_STREETS") != "" {
			slog.Info("race streets", "id", race.Id, "streets", raceStreets(g, race))
		}
		out.Items = append(out.Items, race)
	}
	// Previews first: they show a broken track too.
	if len(out.Items) > 0 {
		dir := e.W("preview")
		if err := os.MkdirAll(dir, 0o755); err != nil {
			return err
		}
		p, err := ReadPack(e.Out)
		if err != nil {
			return err
		}
		p.Races = out
		if err := previewRaces(p, dir); err != nil {
			return err
		}
	}
	if len(problems) > 0 {
		return fmt.Errorf("races break the rules (Prompts/10 4.4):\n  %s", strings.Join(problems, "\n  "))
	}
	_, err := writePBSize(filepath.Join(e.Out, "races.pb"), out)
	return err
}

// raceGraph is the graph as directed edges: d = 2·edge (from→to) or 2·edge+1 (to→from).
type raceGraph struct {
	g     *pb.Graph
	pts   [][]geo.Pt
	cost  []int64   // route cost of an edge (specs/route.md)
	out   [][]int32 // node → directed edges leaving it, in edge index order
	names []string
}

func newRaceGraph(g *pb.Graph, classCost []int) *raceGraph {
	rg := &raceGraph{g: g, pts: make([][]geo.Pt, len(g.Edges)), cost: make([]int64, len(g.Edges)),
		out: make([][]int32, len(g.Nodes)), names: g.Names}
	for i, ed := range g.Edges {
		rg.pts[i] = EdgePts(ed)
		var l int64
		for j := 2; j+1 < len(ed.Points); j += 2 {
			dx, dy := int64(ed.Points[j]-ed.Points[j-2]), int64(ed.Points[j+1]-ed.Points[j-1])
			l += int64(math.Floor(math.Sqrt(float64(dx*dx + dy*dy))))
		}
		cc := int64(1)
		if int(ed.Class) < len(classCost) {
			cc = int64(classCost[ed.Class])
		}
		rg.cost[i] = l * cc
		if !raceEdgeOK(ed) {
			continue
		}
		if ed.Oneway >= 0 {
			rg.out[ed.From] = append(rg.out[ed.From], int32(2*i))
		}
		if ed.Oneway <= 0 {
			rg.out[ed.To] = append(rg.out[ed.To], int32(2*i+1))
		}
	}
	return rg
}

// raceEdgeOK: kept roads only (no alleys, which also covers pedestrian zones), no stairs, no
// bollard-closed micro alleys. Ferries and rails are not in graph.pb.
func raceEdgeOK(ed *pb.Edge) bool { return ed.Kept && !ed.Stairs && !ed.MicroOnly }

func (rg *raceGraph) tail(d int32) uint32 {
	ed := rg.g.Edges[d/2]
	if d%2 == 0 {
		return ed.From
	}
	return ed.To
}

func (rg *raceGraph) head(d int32) uint32 {
	ed := rg.g.Edges[d/2]
	if d%2 == 0 {
		return ed.To
	}
	return ed.From
}

// dirPts returns the polyline of d in driving order.
func (rg *raceGraph) dirPts(d int32) []geo.Pt {
	p := rg.pts[d/2]
	if d%2 == 0 {
		return p
	}
	r := make([]geo.Pt, len(p))
	for i := range p {
		r[i] = p[len(p)-1-i]
	}
	return r
}

// endDir and startDir are the directions of the last and first non-zero segment of d.
func (rg *raceGraph) endDir(d int32) float64 {
	p := rg.dirPts(d)
	for i := len(p) - 1; i > 0; i-- {
		if v := p[i].Sub(p[i-1]); v.Len() > 0 {
			return math.Atan2(v.Y, v.X)
		}
	}
	return 0
}

func (rg *raceGraph) startDir(d int32) float64 {
	p := rg.dirPts(d)
	for i := 1; i < len(p); i++ {
		if v := p[i].Sub(p[i-1]); v.Len() > 0 {
			return math.Atan2(v.Y, v.X)
		}
	}
	return 0
}

// turnAt is the absolute change of direction from d1 into d2 at their shared node.
func (rg *raceGraph) turnAt(d1, d2 int32) float64 {
	return math.Abs(angleDiff(rg.startDir(d2), rg.endDir(d1)))
}

func angleDiff(a, b float64) float64 {
	d := math.Mod(a-b, 2*math.Pi)
	if d > math.Pi {
		d -= 2 * math.Pi
	} else if d < -math.Pi {
		d += 2 * math.Pi
	}
	return d
}

// crossing returns the smallest node index where race edges named a and b meet (either direction).
func (rg *raceGraph) crossing(c config.Crossing) (uint32, error) {
	ns, err := rg.crossings(c)
	if err != nil {
		return 0, err
	}
	return ns[0], nil
}

// crossings returns every node where race edges named a and b meet, in index order.
func (rg *raceGraph) crossings(c config.Crossing) ([]uint32, error) {
	hasA, hasB := make([]bool, len(rg.g.Nodes)), make([]bool, len(rg.g.Nodes))
	for _, ed := range rg.g.Edges {
		if !raceEdgeOK(ed) {
			continue
		}
		switch rg.names[ed.Name] {
		case c.A:
			hasA[ed.From], hasA[ed.To] = true, true
		case c.B:
			hasB[ed.From], hasB[ed.To] = true, true
		}
	}
	var out []uint32
	for n := range hasA {
		if hasA[n] && hasB[n] {
			out = append(out, uint32(n))
		}
	}
	if len(out) == 0 {
		return nil, fmt.Errorf("no crossing of %q and %q on kept roads", c.A, c.B)
	}
	return out, nil
}

// nearestRaceEdge is the race edge nearest to p within maxM.
func (rg *raceGraph) nearestRaceEdge(p geo.Pt, maxM float64) (int, error) {
	best, bestD := -1, math.Inf(1)
	for i, ed := range rg.g.Edges {
		if !raceEdgeOK(ed) {
			continue
		}
		pts := rg.pts[i]
		for j := 1; j < len(pts); j++ {
			q, _ := geo.ClosestOnSegment(p, pts[j-1], pts[j])
			if d := q.Dist(p); d < bestD {
				best, bestD = i, d
			}
		}
	}
	if best < 0 || bestD > maxM {
		return -1, fmt.Errorf("no kept road within %.0f m (nearest %.0f m)", maxM, bestD)
	}
	return best, nil
}

type dItem struct {
	cost int64
	d    int32
}
type dHeap []dItem

func (h dHeap) Len() int { return len(h) }
func (h dHeap) Less(i, j int) bool {
	if h[i].cost != h[j].cost {
		return h[i].cost < h[j].cost
	}
	return h[i].d < h[j].d
}
func (h dHeap) Swap(i, j int) { h[i], h[j] = h[j], h[i] }
func (h *dHeap) Push(x any)   { *h = append(*h, x.(dItem)) }
func (h *dHeap) Pop() any {
	old := *h
	x := old[len(old)-1]
	*h = old[:len(old)-1]
	return x
}

// leg finds the cheapest run of directed edges from node `from` (arriving over prev, −1 at the
// start) that ends at one of the nodes toNodes (toEdge < 0) or ends by driving edge toEdge in
// either allowed direction. Dijkstra over directed edges ordered by (cost, d); a cost improves only when
// strictly smaller. Never a directed edge in used, never a turn sharper than turnMax.
//
// closeInto ≥ 0 (the last leg back to the start) also requires the arrival to turn into the first
// edge of the lap within turnMax.
func (rg *raceGraph) leg(from uint32, prev int32, toNodes map[uint32]bool, toEdge int, used map[int32]bool, turnMax float64, closeInto int32) ([]int32, error) {
	dist := map[int32]int64{}
	back := map[int32]int32{}
	done := map[int32]bool{}
	h := &dHeap{}
	for _, d := range rg.out[from] {
		if used[d] || (prev >= 0 && rg.turnAt(prev, d) > turnMax) {
			continue
		}
		c := rg.cost[d/2]
		if old, ok := dist[d]; !ok || c < old {
			dist[d], back[d] = c, -1
			heap.Push(h, dItem{c, d})
		}
	}
	for h.Len() > 0 {
		it := heap.Pop(h).(dItem)
		if done[it.d] || it.cost != dist[it.d] {
			continue
		}
		done[it.d] = true
		arrived := (toEdge < 0 && toNodes[rg.head(it.d)]) || (toEdge >= 0 && int(it.d/2) == toEdge)
		if arrived && closeInto >= 0 && rg.turnAt(it.d, closeInto) > turnMax {
			arrived = false
		}
		if arrived {
			var path []int32
			for d := it.d; d >= 0; d = back[d] {
				path = append(path, d)
			}
			for i, j := 0, len(path)-1; i < j; i, j = i+1, j-1 {
				path[i], path[j] = path[j], path[i]
			}
			return path, nil
		}
		for _, d2 := range rg.out[rg.head(it.d)] {
			if used[d2] || done[d2] || rg.turnAt(it.d, d2) > turnMax {
				continue
			}
			c := it.cost + rg.cost[d2/2]
			if old, ok := dist[d2]; !ok || c < old {
				dist[d2], back[d2] = c, it.d
				heap.Push(h, dItem{c, d2})
			}
		}
	}
	return nil, fmt.Errorf("no path")
}

// BuildRace joins the points of r in order and back to the start (specs/citypack.md v8 "Tratě").
func BuildRace(rg *raceGraph, lms *pb.Landmarks, r config.Race, t config.RaceTuning, laneWidthM float64) (*pb.Race, error) {
	start, err := rg.crossing(r.Start)
	if err != nil {
		return nil, fmt.Errorf("start: %w", err)
	}
	lmPos := map[string]geo.Pt{}
	for _, l := range lms.Items {
		lmPos[l.Id] = geo.Pt{X: float64(l.X) / 10, Y: float64(l.Y) / 10}
	}
	type target struct {
		nodes map[uint32]bool
		edge  int
		name  string
	}
	var targets []target
	for _, v := range r.Via {
		if v.Crossing != nil {
			ns, err := rg.crossings(*v.Crossing)
			if err != nil {
				return nil, err
			}
			set := map[uint32]bool{}
			for _, n := range ns {
				set[n] = true
			}
			targets = append(targets, target{nodes: set, edge: -1, name: v.Crossing.A + " × " + v.Crossing.B})
			continue
		}
		p, ok := lmPos[v.Landmark]
		if !ok {
			return nil, fmt.Errorf("unknown landmark %s", v.Landmark)
		}
		ei, err := rg.nearestRaceEdge(p, t.ViaSearchM)
		if err != nil {
			return nil, fmt.Errorf("landmark %s: %w", v.Landmark, err)
		}
		targets = append(targets, target{edge: ei, name: v.Landmark})
	}
	targets = append(targets, target{nodes: map[uint32]bool{start: true}, edge: -1, name: "start"})
	used := map[int32]bool{}
	var ds []int32
	node, prev := start, int32(-1)
	for i, tg := range targets {
		closeInto := int32(-1)
		if i == len(targets)-1 {
			closeInto = ds[0]
		}
		path, err := rg.leg(node, prev, tg.nodes, tg.edge, used, t.TurnMaxRad, closeInto)
		if err != nil {
			return nil, fmt.Errorf("leg to %s: %w", tg.name, err)
		}
		for _, d := range path {
			used[d] = true
		}
		ds = append(ds, path...)
		prev = path[len(path)-1]
		node = rg.head(prev)
	}
	return raceFromEdges(rg, r, ds, t, laneWidthM), nil
}

// raceFromEdges fills a Race from its directed edges: polyline, layers, length, laps,
// checkpoints, grid, staging point and fingerprint.
func raceFromEdges(rg *raceGraph, r config.Race, ds []int32, t config.RaceTuning, laneWidthM float64) *pb.Race {
	race := &pb.Race{Id: r.ID, Kind: r.Kind}
	var pts []geo.Pt
	var layers []int32
	for k, d := range ds {
		ed := rg.g.Edges[d/2]
		p := rg.pts[d/2]
		cum := make([]float64, len(p))
		for i := 1; i < len(p); i++ {
			cum[i] = cum[i-1] + p[i].Dist(p[i-1])
		}
		total := cum[len(cum)-1]
		layerAt := func(i int) int32 { // specs/citypack.md: layer_from below t = 0.5, layer_to from it
			if total > 0 && cum[i]/total >= 0.5 {
				return ed.LayerTo
			}
			return ed.LayerFrom
		}
		for j := 0; j < len(p); j++ {
			if k > 0 && j == 0 {
				continue
			}
			i := j
			if d%2 == 1 {
				i = len(p) - 1 - j
			}
			pts = append(pts, p[i])
			layers = append(layers, layerAt(i))
		}
		v := int32(d / 2)
		if d%2 == 1 {
			v = -v - 1
		}
		race.Edges = append(race.Edges, v)
	}
	for i, p := range pts {
		race.Points = append(race.Points, geo.DM(p.X), geo.DM(p.Y))
		race.Layers = append(race.Layers, layers[i])
	}
	line := newTrackLine(pts, layers)
	L := line.length()
	race.LengthDm = uint32(math.Round(L * 10))
	race.Laps = uint32(r.Laps)
	if race.Laps == 0 {
		race.Laps = uint32(max(1, min(t.LapsMax, int(math.Round(t.TargetM/L)))))
	}
	race.Fp = raceFingerprint(race.Edges)

	// Checkpoints: the start line, every joint where the track turns more than cp_turn_rad
	// (direction over cp_radius_m on both sides), then evenly filled so no gap exceeds cp_every_m.
	cps := []float64{0}
	s := 0.0
	for k := 0; k+1 < len(ds); k++ {
		s += geo.PolylineLength(rg.pts[ds[k]/2])
		if s-cps[len(cps)-1] < t.CpRadiusM || L-s < t.CpRadiusM {
			continue
		}
		a, b, c := line.at(s-t.CpRadiusM), line.at(s), line.at(s+t.CpRadiusM)
		turn := math.Abs(angleDiff(math.Atan2(c.p.Y-b.p.Y, c.p.X-b.p.X), math.Atan2(b.p.Y-a.p.Y, b.p.X-a.p.X)))
		if turn > t.CpTurnRad {
			cps = append(cps, s)
		}
	}
	cps = append(cps, L)
	var filled []float64
	for i := 0; i+1 < len(cps); i++ {
		filled = append(filled, cps[i])
		gap := cps[i+1] - cps[i]
		if n := int(math.Ceil(gap/t.CpEveryM)) - 1; n > 0 {
			for j := 1; j <= n; j++ {
				filled = append(filled, cps[i]+gap*float64(j)/float64(n+1))
			}
		}
	}
	for _, s := range filled {
		a := line.at(s)
		race.Checkpoints = append(race.Checkpoints, &pb.Checkpoint{
			SDm: uint32(math.Round(s * 10)), X: geo.DM(a.p.X), Y: geo.DM(a.p.Y), HeadingRad: float32(a.dir), Layer: a.layer,
		})
	}
	// Grid: 2 columns × 4 rows behind the start line; staging point race.stage_m before it.
	for i := 0; i < 8; i++ {
		row, col := i/2, i%2
		a := line.at(L - float64(row+1)*t.GridRowM)
		side := laneWidthM / 2
		if col == 1 {
			side = -side
		}
		q := a.p.Add(geo.Pt{X: -math.Sin(a.dir), Y: math.Cos(a.dir)}.Mul(side))
		race.Grid = append(race.Grid, &pb.Spawn{X: geo.DM(q.X), Y: geo.DM(q.Y), HeadingRad: float32(a.dir)})
	}
	st := line.at(L - t.StageM)
	race.Staging = &pb.Spawn{X: geo.DM(st.p.X), Y: geo.DM(st.p.Y), HeadingRad: float32(st.dir)}
	return race
}

// raceFingerprint is fnv1a32 over the signed edge values, 4 bytes little-endian each.
func raceFingerprint(edges []int32) uint32 {
	h := fnv.New32a()
	var b [4]byte
	for _, v := range edges {
		binary.LittleEndian.PutUint32(b[:], uint32(v))
		h.Write(b[:])
	}
	return h.Sum32()
}

// trackLine is a closed lap polyline with cumulative distances.
type trackLine struct {
	pts    []geo.Pt
	layers []int32
	cum    []float64
}

type trackPos struct {
	p     geo.Pt
	dir   float64
	layer int32
}

func newTrackLine(pts []geo.Pt, layers []int32) *trackLine {
	l := &trackLine{pts: pts, layers: layers, cum: make([]float64, len(pts))}
	for i := 1; i < len(pts); i++ {
		l.cum[i] = l.cum[i-1] + pts[i].Dist(pts[i-1])
	}
	return l
}

func (l *trackLine) length() float64 { return l.cum[len(l.cum)-1] }

// at is the point at distance s, wrapped around the lap.
func (l *trackLine) at(s float64) trackPos {
	L := l.length()
	s = math.Mod(s, L)
	if s < 0 {
		s += L
	}
	lo, hi := 0, len(l.cum)-1
	for hi-lo > 1 {
		mid := (lo + hi) / 2
		if l.cum[mid] <= s {
			lo = mid
		} else {
			hi = mid
		}
	}
	// Skip zero-length segments for the direction.
	i := lo
	for i+1 < len(l.pts)-1 && l.pts[i+1].Dist(l.pts[i]) == 0 {
		i++
	}
	a, b := l.pts[i], l.pts[i+1]
	seg := l.cum[lo+1] - l.cum[lo]
	f := 0.0
	if seg > 0 {
		f = (s - l.cum[lo]) / seg
	}
	p := l.pts[lo].Add(l.pts[lo+1].Sub(l.pts[lo]).Mul(f))
	layer := l.layers[lo]
	if f >= 0.5 {
		layer = l.layers[lo+1]
	}
	return trackPos{p: p, dir: math.Atan2(b.Y-a.Y, b.X-a.X), layer: layer}
}

// CheckRace applies the rules of Prompts/10 4.4 that need only the graph; the autopilot lap is
// web/test/raceTracks.test.ts. It returns one line per broken rule.
func CheckRace(g *pb.Graph, r *pb.Race, t config.RaceTuning) []string {
	var bad []string
	if len(r.Edges) == 0 {
		return []string{"no edges"}
	}
	ds := make([]int32, len(r.Edges))
	for i, v := range r.Edges {
		if v >= 0 {
			ds[i] = 2 * v
		} else {
			ds[i] = 2*(-v-1) + 1
		}
		if int(ds[i]/2) >= len(g.Edges) {
			return []string{fmt.Sprintf("edge %d is not in graph.pb", ds[i]/2)}
		}
	}
	rg := &raceGraph{g: g, pts: make([][]geo.Pt, len(g.Edges))}
	for _, d := range ds {
		rg.pts[d/2] = EdgePts(g.Edges[d/2])
	}
	name := func(d int32) string { return g.Names[g.Edges[d/2].Name] }
	// Closed, every directed edge once, kept drivable roads in their allowed direction.
	seen := map[int32]bool{}
	for i, d := range ds {
		ed := g.Edges[d/2]
		if seen[d] {
			bad = append(bad, fmt.Sprintf("edge %d (%s) driven twice in the same direction", d/2, name(d)))
		}
		seen[d] = true
		if !raceEdgeOK(ed) {
			bad = append(bad, fmt.Sprintf("edge %d (%s) is not a kept road", d/2, name(d)))
		}
		if (d%2 == 0 && ed.Oneway < 0) || (d%2 == 1 && ed.Oneway > 0) {
			bad = append(bad, fmt.Sprintf("edge %d (%s) against its one-way", d/2, name(d)))
		}
		next := ds[(i+1)%len(ds)]
		if rg.head(d) != rg.tail(next) {
			bad = append(bad, fmt.Sprintf("edge %d does not continue into edge %d", d/2, next/2))
			continue
		}
		if tr := rg.turnAt(d, next); tr > t.TurnMaxRad {
			bad = append(bad, fmt.Sprintf("turn of %.2f rad from %s into %s (most %.2f)", tr, name(d), name(next), t.TurnMaxRad))
		}
	}
	// Length band of the kind.
	L := float64(r.LengthDm) / 10
	band, ok := t.LenM[r.Kind]
	if !ok {
		bad = append(bad, "unknown kind "+r.Kind)
	} else if L < band[0] || L > band[1] {
		bad = append(bad, fmt.Sprintf("%s is %.0f m, outside %.0f–%.0f m", r.Kind, L, band[0], band[1]))
	}
	// Crossings: nodes the lap passes more than once, joined along shared track edges.
	visits := map[uint32]int{}
	for _, d := range ds {
		visits[rg.tail(d)]++
	}
	parent := map[uint32]uint32{}
	var find func(uint32) uint32
	find = func(x uint32) uint32 {
		for parent[x] != x {
			x = parent[x]
		}
		return x
	}
	for n, c := range visits {
		if c > 1 {
			parent[n] = n
		}
	}
	for _, d := range ds {
		a, b := rg.tail(d), rg.head(d)
		if visits[a] > 1 && visits[b] > 1 {
			parent[find(a)] = find(b)
		}
	}
	crossings := 0
	for n := range parent {
		if find(n) == n {
			crossings++
		}
	}
	want := 0
	if r.Kind == "eight" {
		want = 1
	}
	if crossings != want {
		bad = append(bad, fmt.Sprintf("%s has %d crossings, wants %d", r.Kind, crossings, want))
	}
	// Grid: a straight of grid_len_m before the line on a wide enough road.
	pts := make([]geo.Pt, len(r.Points)/2)
	layers := make([]int32, len(pts))
	for i := range pts {
		pts[i] = geo.Pt{X: float64(r.Points[2*i]) / 10, Y: float64(r.Points[2*i+1]) / 10}
		layers[i] = r.Layers[i]
	}
	line := newTrackLine(pts, layers)
	// length_dm is rounded: past the real length the line wraps to the first street after the start.
	L = math.Min(L, line.length())
	ref := line.at(L - 0.01).dir
	for s := L - t.GridLenM; s < L; s += 1 {
		if dt := math.Abs(angleDiff(line.at(s).dir, ref)); dt >= t.GridTurnRad {
			bad = append(bad, fmt.Sprintf("grid: turns %.2f rad %.0f m before the start line (most %.2f within %.0f m)", dt, L-s, t.GridTurnRad, t.GridLenM))
			break
		}
	}
	gs := L
	for k := len(ds) - 1; k >= 0 && gs > L-t.GridLenM; k-- {
		ed := g.Edges[ds[k]/2]
		gs -= geo.PolylineLength(rg.pts[ds[k]/2])
		wide := (ed.Oneway != 0 && ed.Lanes >= 2) || (ed.Oneway == 0 && ed.Lanes >= 4) || float64(ed.WidthM) >= t.GridWidthM
		if !wide {
			bad = append(bad, fmt.Sprintf("grid: %s is too narrow (%d lanes, %.1f m)", name(ds[k]), ed.Lanes, ed.WidthM))
		}
	}
	if len(r.Grid) != 8 || r.Staging == nil || len(r.Checkpoints) == 0 || r.Checkpoints[0].SDm != 0 {
		bad = append(bad, "grid, staging point or checkpoint 0 missing")
	}
	if raceFingerprint(r.Edges) != r.Fp {
		bad = append(bad, "fingerprint does not match the edges")
	}
	return bad
}

// raceStreets lists the street names of a track in driving order with metres on each run
// (CITYPACK_RACE_STREETS=1, an authoring aid).
func raceStreets(g *pb.Graph, r *pb.Race) string {
	var b strings.Builder
	cur, m := "", 0.0
	flush := func() {
		if m > 0 {
			fmt.Fprintf(&b, "%s %.0f m → ", cur, m)
		}
	}
	for _, v := range r.Edges {
		i := v
		if i < 0 {
			i = -i - 1
		}
		ed := g.Edges[i]
		n := g.Names[ed.Name]
		if n == "" {
			n = "(unnamed)"
		}
		if n != cur {
			flush()
			cur, m = n, 0
		}
		m += geo.PolylineLength(EdgePts(ed))
	}
	flush()
	return strings.TrimSuffix(b.String(), " → ")
}
