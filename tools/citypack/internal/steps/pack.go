package steps

import (
	"bytes"
	"compress/gzip"
	"fmt"
	"hash/fnv"
	"log/slog"
	"math"
	"os"
	"path/filepath"
	"sort"
	"strings"

	"citypack/internal/dem"
	"citypack/internal/geo"
	"citypack/internal/ghsl"
	"citypack/internal/pb"

	"google.golang.org/protobuf/proto"
	"gopkg.in/yaml.v3"
)

const FormatVersion = 1

var attribution = []string{
	"© OpenStreetMap contributors (ODbL)",
	"Overture Maps Foundation",
}

// Landmarks resolves landmarks.yaml against the building masses into landmarks.pb data.
func Landmarks(e *Env) error {
	masses, err := e.LoadMasses()
	if err != nil {
		return err
	}
	maxH := map[int]float64{}
	for _, m := range masses {
		if m.Landmark > 0 {
			maxH[m.Landmark] = math.Max(maxH[m.Landmark], m.HeightM)
		}
	}
	lms := &pb.Landmarks{}
	for i, l := range e.C.Landmarks {
		p := e.Proj.Forward(l.Lon, l.Lat)
		h := l.HeightM
		if h == 0 {
			h = maxH[i+1]
		}
		lms.Items = append(lms.Items, &pb.Landmark{
			Id: l.ID, Name: l.Name, X: geo.DM(p.X), Y: geo.DM(p.Y), HeightM: float32(h), Hero: l.Hero, Blurb: l.Blurb,
		})
	}
	return writePB(e.W("landmarks.pb"), lms, false)
}

// Spots snaps curated points and the start onto the nearest kept edge (METROPOLE_PLAN 5.3 step 7).
func Spots(e *Env) error {
	// The graph the pack ships (elevation may split bridge edges): Spot.edge indexes it.
	g, err := e.LoadPackGraph()
	if err != nil {
		return err
	}
	var names []NatureName
	if _, err := os.Stat(e.W("nature_names.jsonl")); err == nil {
		if names, err = e.LoadNatureNames(); err != nil {
			return err
		}
	}
	np := e.C.Tuning.Nature.Pipeline
	sp := &pb.Spots{}
	for _, s := range e.C.Spots {
		p := e.Proj.Forward(s.Lon, s.Lat)
		ei, q, dir := nearestKept(g, p)
		if ei < 0 {
			return fmt.Errorf("spot %s: no kept road", s.ID)
		}
		if d := q.Dist(p); d > 250 {
			slog.Warn("spot far from kept road", "id", s.ID, "m", int(d))
		}
		item := &pb.Spot{
			Id: s.ID, Kind: s.Kind, Name: s.Name, Minigame: s.Minigame, X: geo.DM(p.X), Y: geo.DM(p.Y),
			Edge: uint32(ei), ParkX: geo.DM(q.X), ParkY: geo.DM(q.Y), ParkHeading: float32(math.Atan2(dir.Y, dir.X)),
		}
		if s.Kind == "photo" {
			// specs/photo.md: the view to frame and its radius.
			if s.Look == nil || s.SubjectM <= 0 {
				return fmt.Errorf("photo spot %s: look and subject_m are required", s.ID)
			}
			l := e.Proj.Forward(s.Look.Lon, s.Look.Lat)
			item.LookX, item.LookY = geo.DM(l.X), geo.DM(l.Y)
			item.SubjectDm = uint32(math.Round(s.SubjectM * 10))
		}
		item.AreaName, item.AreaWater = areaName(names, p, np.AreaNameParkM, np.AreaNameWaterM)
		sp.Items = append(sp.Items, item)
	}
	// Islands of a city with arteries go last: Spolu and saves use the index (only append).
	if a := e.C.City.Arteries; a != nil {
		// The start as Pack puts it; an island's parking has to be on a road reached from there.
		st := e.C.City.Start
		si, _, _ := nearestKeptNamed(g, e.Proj.Forward(st.Lon, st.Lat), st.Street)
		if si < 0 {
			return fmt.Errorf("start: no kept road named %q", st.Street)
		}
		seen := reachable(g, si)
		rg := &pb.Graph{Names: g.Names, Edges: make([]*pb.Edge, len(g.Edges))}
		for i, ed := range g.Edges {
			if rg.Edges[i] = ed; !seen[ed.From] || !seen[ed.To] {
				rg.Edges[i] = &pb.Edge{}
			}
		}
		for _, i := range a.Islands {
			p := e.Proj.Forward(i.At[0], i.At[1])
			ei, q, dir := nearestKept(rg, p)
			if ei < 0 || q.Dist(p) > islandSpotM {
				return fmt.Errorf("island %s: no road reached from the start within %.0f m", i.ID, islandSpotM)
			}
			item := &pb.Spot{Id: "island_" + i.ID, Kind: "island", Name: i.Name, X: geo.DM(p.X), Y: geo.DM(p.Y),
				Edge: uint32(ei), ParkX: geo.DM(q.X), ParkY: geo.DM(q.Y), ParkHeading: float32(math.Atan2(dir.Y, dir.X))}
			item.AreaName, item.AreaWater = areaName(names, p, np.AreaNameParkM, np.AreaNameWaterM)
			sp.Items = append(sp.Items, item)
		}
	}
	return writePB(e.W("spots.pb"), sp, false)
}

// nearestKept returns the nearest kept edge, the closest point on it and its direction there.
func nearestKept(g *pb.Graph, p geo.Pt) (int, geo.Pt, geo.Pt) {
	return nearestKeptNamed(g, p, "")
}

// nearestKeptNamed is nearestKept restricted to edges called name (any name when empty).
func nearestKeptNamed(g *pb.Graph, p geo.Pt, name string) (int, geo.Pt, geo.Pt) {
	best, bestD := -1, math.Inf(1)
	var bq, bdir geo.Pt
	for i, ed := range g.Edges {
		if !ed.Kept || ed.Tunnel || ed.LayerFrom != 0 || ed.LayerTo != 0 {
			continue
		}
		if name != "" && g.Names[ed.Name] != name {
			continue
		}
		pts := EdgePts(ed)
		for j := 1; j < len(pts); j++ {
			q, _ := geo.ClosestOnSegment(p, pts[j-1], pts[j])
			if d := q.Dist(p); d < bestD {
				best, bestD, bq, bdir = i, d, q, pts[j].Sub(pts[j-1])
			}
		}
	}
	return best, bq, bdir
}

type districtFile struct {
	Grid struct {
		Anchor       struct{ Lat, Lon float64 } `yaml:"anchor"`
		AnchorStreet float64                    `yaml:"anchor_street"`
		BearingDeg   float64                    `yaml:"bearing_deg"`
		StreetM      float64                    `yaml:"street_m"`
		AvenuesM     map[string]float64         `yaml:"avenues_m"`
	} `yaml:"grid"`
	Districts []struct {
		Name    string       `yaml:"name"`
		Streets [2]float64   `yaml:"streets"`
		Avenues [2]string    `yaml:"avenues"`
		Ring    [][2]float64 `yaml:"ring"` // lon, lat; alternative to grid rectangles
	} `yaml:"districts"`
}

func (e *Env) loadDistricts() ([]*pb.District, error) {
	if e.C.City.DistrictsFile == "" {
		return nil, nil
	}
	b, err := os.ReadFile(filepath.Join(e.C.City.Dir, e.C.City.DistrictsFile))
	if err != nil {
		return nil, err
	}
	var df districtFile
	if err := yaml.Unmarshal(b, &df); err != nil {
		return nil, fmt.Errorf("districts: %w", err)
	}
	gr := df.Grid
	anchor := e.Proj.Forward(gr.Anchor.Lon, gr.Anchor.Lat)
	br := gr.BearingDeg * math.Pi / 180
	up := geo.Pt{X: math.Sin(br), Y: math.Cos(br)}    // along avenues, uptown
	east := geo.Pt{X: math.Cos(br), Y: -math.Sin(br)} // along streets, east
	at := func(street float64, ave string) (geo.Pt, error) {
		off, ok := gr.AvenuesM[ave]
		if !ok {
			return geo.Pt{}, fmt.Errorf("districts: unknown avenue %q", ave)
		}
		return anchor.Add(up.Mul((street - gr.AnchorStreet) * gr.StreetM)).Add(east.Mul(off)), nil
	}
	var out []*pb.District
	for _, d := range df.Districts {
		var ring []geo.Pt
		if len(d.Ring) > 0 {
			for _, c := range d.Ring {
				ring = append(ring, e.Proj.Forward(c[0], c[1]))
			}
		} else {
			for _, c := range [][2]int{{0, 0}, {0, 1}, {1, 1}, {1, 0}} {
				p, err := at(d.Streets[c[0]], d.Avenues[c[1]])
				if err != nil {
					return nil, err
				}
				ring = append(ring, p)
			}
		}
		pd := &pb.District{Name: d.Name}
		for _, p := range geo.Orient(geo.OpenRing(ring), true) {
			pd.Ring = append(pd.Ring, geo.DM(p.X), geo.DM(p.Y))
		}
		out = append(out, pd)
	}
	return out, nil
}

// Pack writes the final citypack: manifest, graph, chunks, landmarks, spots (all gzip protobuf),
// with terrain (elevation step), nature (nature and trees steps) and micro_only alleys when built.
func Pack(e *Env) error {
	g, err := e.LoadPackGraph()
	if err != nil {
		return err
	}
	tg, elev, err := e.LoadTerrain()
	if err != nil {
		return err
	}
	alleys, err := e.LoadAlleys()
	if err != nil {
		return err
	}
	for _, ei := range alleys.Micro {
		g.Edges[ei].MicroOnly = true
	}
	if raw, err := e.LoadGraph(); err == nil {
		markSplitMicro(g, len(raw.Edges))
	}
	masses, err := e.LoadMasses()
	if err != nil {
		return err
	}
	ground, err := e.LoadGround()
	if err != nil {
		return err
	}
	// DuckDB returns rows in no fixed order; sort so the same input packs to the same bytes.
	for i := range masses {
		holes := masses[i].Rings[1:]
		sort.Slice(holes, func(a, b int) bool { return ptLess(holes[a][0], holes[b][0]) })
	}
	sort.Slice(masses, func(i, j int) bool { return massLess(masses[i], masses[j]) })
	sort.Slice(ground, func(i, j int) bool { return groundLess(ground[i], ground[j]) })
	// Exact duplicates (a building listed twice in the source) would z-fight; keep one.
	uniq := masses[:0]
	for i, m := range masses {
		if i > 0 && !massLess(masses[i-1], m) && !massLess(m, masses[i-1]) {
			continue
		}
		uniq = append(uniq, m)
	}
	if d := len(masses) - len(uniq); d > 0 {
		slog.Info("pack: dropped duplicate masses", "count", d)
	}
	masses = uniq
	cm := float64(e.C.Tuning.ChunkM)
	chunks := map[[2]int]*pb.Chunk{}
	chunk := func(x, y int) *pb.Chunk {
		k := [2]int{x, y}
		if c, ok := chunks[k]; ok {
			return c
		}
		c := &pb.Chunk{X: int32(x), Y: int32(y)}
		chunks[k] = c
		return c
	}
	// A road across an empty field still needs its chunk: the car rides the chunk's terrain.
	if e.C.City.Arteries != nil {
		for _, ed := range g.Edges {
			pts := EdgePts(ed)
			for k := 1; k < len(pts); k++ {
				for _, p := range densify(pts[k-1:k+1], cm/4) {
					chunk(int(math.Floor(p.X/cm)), int(math.Floor(p.Y/cm)))
				}
			}
		}
	}
	failed := 0
	for _, m := range masses {
		b, err := buildingPB(m)
		if err != nil {
			failed++
			continue
		}
		if tg != nil {
			b.BaseZDm = baseZ(tg, m.Rings[0])
		}
		c := centroid(m.Rings[0])
		ch := chunk(int(math.Floor(c.X/cm)), int(math.Floor(c.Y/cm)))
		ch.Buildings = append(ch.Buildings, b)
	}
	nat, err := e.loadNatureForPack(elev)
	if err != nil {
		return err
	}
	if nat != nil {
		// The terrain step can flag more decks (deck ends in the air) after the trees step:
		// no tree stays in any final deck footprint.
		ob := &obstacles{deckGrid: map[[2]int][]int{}}
		for _, ed := range g.Edges {
			if !ed.Tunnel && !groundEdge(ed) {
				ob.addDeck(ed)
			}
		}
		keep, dropped := nat.trees[:0], 0
		for _, t := range nat.trees {
			crown := e.C.Tuning.Nature.TreeSizes[[]string{"S", "M", "L"}[t.Size&3]].CrownR
			if ob.underDeck(geo.Pt{X: t.X, Y: t.Y}, crown+e.C.Tuning.Nature.Pipeline.DeckTreeMarginM) {
				dropped++
				continue
			}
			keep = append(keep, t)
		}
		nat.trees = keep
		if dropped > 0 {
			slog.Info("pack: trees under decks flagged by the terrain step dropped", "count", dropped)
		}
	}
	if nat != nil {
		// Classified water and green replace the ground step's plain WATER and PARK meshes.
		kept := ground[:0]
		for _, gr := range ground {
			if gr.Kind != pb.GroundKind_WATER && gr.Kind != pb.GroundKind_PARK {
				kept = append(kept, gr)
			}
		}
		ground = kept
	}
	for _, gr := range ground {
		idx, err := geo.Triangulate(gr.Rings)
		if err != nil || len(idx) == 0 {
			failed++
			continue
		}
		mesh := &pb.Mesh{Kind: gr.Kind}
		for _, r := range gr.Rings {
			for _, p := range r {
				mesh.Vertices = append(mesh.Vertices, geo.DM(p.X), geo.DM(p.Y))
			}
		}
		for _, i := range idx {
			mesh.Indices = append(mesh.Indices, uint32(i))
		}
		ch := chunk(gr.CX, gr.CY)
		ch.Ground = append(ch.Ground, mesh)
	}
	if failed > 0 {
		slog.Warn("pack: polygons failed to triangulate", "count", failed)
	}
	if nat != nil {
		failed += nat.addTo(chunk)
	}
	barriers, err := e.LoadZoneBarriers()
	if err != nil {
		return err
	}
	barriers = append(barriers, alleys.Barriers...)
	barriers = clipBarriers(barriers, newDriveSurfaces(g, e.C.Tuning.SidewalkWidthM), e.C.Tuning.Zones.MinBarrierM)
	for i := range barriers {
		// Canonical direction so the same input packs to the same bytes.
		b := barriers[i].Pts
		if ptLess(b[len(b)-1], b[0]) {
			for l, r := 0, len(b)-1; l < r; l, r = l+1, r-1 {
				b[l], b[r] = b[r], b[l]
			}
		}
	}
	sort.Slice(barriers, func(i, j int) bool { return barrierLess(barriers[i], barriers[j]) })
	for _, br := range barriers {
		bar := &pb.Barrier{}
		for _, p := range br.Pts {
			bar.Points = append(bar.Points, geo.DM(p.X), geo.DM(p.Y))
		}
		ch := chunk(br.CX, br.CY)
		ch.Barriers = append(ch.Barriers, bar)
	}
	if err := os.MkdirAll(filepath.Join(e.Out, "chunks"), 0o755); err != nil {
		return err
	}
	// Remove stale chunks from an earlier build.
	old, _ := filepath.Glob(filepath.Join(e.Out, "chunks", "*.pb"))
	for _, f := range old {
		_ = os.Remove(f)
	}
	keys := make([][2]int, 0, len(chunks))
	for k := range chunks {
		keys = append(keys, k)
	}
	sort.Slice(keys, func(i, j int) bool {
		if keys[i][1] != keys[j][1] {
			return keys[i][1] < keys[j][1]
		}
		return keys[i][0] < keys[j][0]
	})
	man := &pb.Manifest{
		FormatVersion: FormatVersion, CityId: e.C.City.ID, Name: e.C.City.Name,
		OriginLat: e.C.City.Origin.Lat, OriginLon: e.C.City.Origin.Lon,
		DriveSide: e.C.City.DriveSide, Units: e.C.City.Units, OvertureRelease: e.C.City.OvertureRelease,
		ChunkM: uint32(e.C.Tuning.ChunkM), Attribution: append([]string{}, attribution...),
	}
	if e.C.City.UsesGHSL() {
		man.Attribution = append(man.Attribution, ghsl.Attribution)
	}
	if tg != nil {
		man.TerrainVersion = TerrainVersion
		man.Z0M = float32(elev.Z0)
		man.Exaggeration = float32(elev.Exaggeration)
		man.TerrainGridM = uint32(math.Round(tg.Step))
		if strings.HasPrefix(elev.Source, "terrain_tiles") {
			man.Attribution = append(man.Attribution, dem.Attribution)
		}
		if strings.HasPrefix(elev.Source, "gsi_tiles") {
			man.Attribution = append(man.Attribution, dem.AttributionGSI)
		}
		for _, k := range keys {
			c := chunks[k]
			c.Terrain, c.Shade = chunkTerrain(tg, k[0], k[1])
		}
	}
	if nat != nil {
		man.NatureVersion = NatureVersion
		if inv := e.C.City.TreeInventory; inv != nil && inv.Attribution != "" {
			man.Attribution = append(man.Attribution, inv.Attribution)
		}
	}
	area := e.AreaRingM()
	minX, minY, maxX, maxY := math.Inf(1), math.Inf(1), math.Inf(-1), math.Inf(-1)
	for _, p := range area {
		man.Area = append(man.Area, geo.DM(p.X), geo.DM(p.Y))
		minX, maxX = math.Min(minX, p.X), math.Max(maxX, p.X)
		minY, maxY = math.Min(minY, p.Y), math.Max(maxY, p.Y)
	}
	man.Bounds = &pb.Rect{MinX: geo.DM(minX), MinY: geo.DM(minY), MaxX: geo.DM(maxX), MaxY: geo.DM(maxY)}
	totalBytes := 0
	for _, k := range keys {
		c := chunks[k]
		n, err := writePBSize(filepath.Join(e.Out, "chunks", fmt.Sprintf("%d_%d.pb", k[0], k[1])), c)
		if err != nil {
			return err
		}
		totalBytes += n
		man.Chunks = append(man.Chunks, &pb.ChunkRef{X: int32(k[0]), Y: int32(k[1]), Bytes: uint32(n), Buildings: uint32(len(c.Buildings))})
	}
	// Start: snap onto the nearest kept road, heading along it closest to the configured bearing.
	st := e.C.City.Start
	sp := e.Proj.Forward(st.Lon, st.Lat)
	ei, q, dir := nearestKeptNamed(g, sp, st.Street)
	if ei < 0 {
		return fmt.Errorf("start: no kept road named %q", st.Street)
	}
	hd := (90 - st.HeadingDeg) * math.Pi / 180
	want := geo.Pt{X: math.Cos(hd), Y: math.Sin(hd)}
	if dir.Dot(want) < 0 {
		dir = dir.Mul(-1)
	}
	man.Start = &pb.Spawn{X: geo.DM(q.X), Y: geo.DM(q.Y), HeadingRad: float32(math.Atan2(dir.Y, dir.X))}
	if man.Districts, err = e.loadDistricts(); err != nil {
		return err
	}
	n, err := e.packModels(chunks, man, g)
	if err != nil {
		return err
	}
	totalBytes += n
	for _, f := range []struct {
		name string
		msg  proto.Message
	}{{"graph.pb", g}, {"manifest.pb", man}} {
		n, err := writePBSize(filepath.Join(e.Out, f.name), f.msg)
		if err != nil {
			return err
		}
		totalBytes += n
	}
	n, err = e.packFerries(chunks, cm)
	if err != nil {
		return err
	}
	totalBytes += n
	for _, name := range []string{"landmarks.pb", "spots.pb", "trams.pb"} {
		b, err := os.ReadFile(e.W(name))
		if err != nil {
			return err
		}
		n, err := writeGz(filepath.Join(e.Out, name), b)
		if err != nil {
			return err
		}
		totalBytes += n
	}
	slog.Info("pack", "chunks", len(keys), "buildings", len(masses), "MB", fmt.Sprintf("%.1f", float64(totalBytes)/1e6), "out", e.Out)
	return nil
}

func ptLess(a, b geo.Pt) bool {
	if a.X != b.X {
		return a.X < b.X
	}
	return a.Y < b.Y
}

// massLess is a total order (heights, then every vertex), so ties never depend on input order.
func massLess(a, b MassRow) bool {
	if a.MinH != b.MinH {
		return a.MinH < b.MinH
	}
	if a.HeightM != b.HeightM {
		return a.HeightM < b.HeightM
	}
	return ringsLess(a.Rings, b.Rings)
}

func ringsLess(a, b [][]geo.Pt) bool {
	for i := 0; i < len(a) && i < len(b); i++ {
		for j := 0; j < len(a[i]) && j < len(b[i]); j++ {
			if a[i][j] != b[i][j] {
				return ptLess(a[i][j], b[i][j])
			}
		}
		if len(a[i]) != len(b[i]) {
			return len(a[i]) < len(b[i])
		}
	}
	return len(a) < len(b)
}

func barrierLess(a, b BarrierRow) bool {
	if a.CX != b.CX {
		return a.CX < b.CX
	}
	if a.CY != b.CY {
		return a.CY < b.CY
	}
	for i := 0; i < len(a.Pts) && i < len(b.Pts); i++ {
		if a.Pts[i] != b.Pts[i] {
			return ptLess(a.Pts[i], b.Pts[i])
		}
	}
	return len(a.Pts) < len(b.Pts)
}

func groundLess(a, b GroundRow) bool {
	if a.CX != b.CX {
		return a.CX < b.CX
	}
	if a.CY != b.CY {
		return a.CY < b.CY
	}
	if a.Kind != b.Kind {
		return a.Kind < b.Kind
	}
	return ringsLess(a.Rings, b.Rings)
}

func buildingPB(m MassRow) (*pb.Building, error) {
	idx, err := geo.Triangulate(m.Rings)
	if err != nil {
		return nil, err
	}
	if len(idx) == 0 {
		return nil, fmt.Errorf("empty triangulation")
	}
	b := &pb.Building{
		HeightM: float32(m.HeightM), MinHeightM: float32(m.MinH),
		Landmark: uint32(m.Landmark), Collide: m.MinH < 0.5,
	}
	// Seed from the geometry, not the source id: merged masses get new ids on every run.
	h := fnv.New32a()
	fmt.Fprintf(h, "%d %d %.1f", geo.DM(m.Rings[0][0].X), geo.DM(m.Rings[0][0].Y), m.HeightM)
	b.WallSeed = h.Sum32()
	n := 0
	for _, r := range m.Rings {
		for _, p := range r {
			b.Rings = append(b.Rings, geo.DM(p.X), geo.DM(p.Y))
		}
		n += len(r)
		b.RingEnds = append(b.RingEnds, uint32(n))
	}
	for _, i := range idx {
		b.Roof = append(b.Roof, uint32(i))
	}
	return b, nil
}

func centroid(r []geo.Pt) geo.Pt {
	var c geo.Pt
	for _, p := range r {
		c = c.Add(p)
	}
	return c.Mul(1 / float64(len(r)))
}

func writePB(path string, m proto.Message, gz bool) error {
	b, err := proto.Marshal(m)
	if err != nil {
		return err
	}
	if gz {
		_, err = writeGz(path, b)
		return err
	}
	return os.WriteFile(path, b, 0o644)
}

func writePBSize(path string, m proto.Message) (int, error) {
	b, err := proto.Marshal(m)
	if err != nil {
		return 0, err
	}
	return writeGz(path, b)
}

func writeGz(path string, b []byte) (int, error) {
	var buf bytes.Buffer
	zw, _ := gzip.NewWriterLevel(&buf, gzip.BestCompression)
	if _, err := zw.Write(b); err != nil {
		return 0, err
	}
	if err := zw.Close(); err != nil {
		return 0, err
	}
	return buf.Len(), os.WriteFile(path, buf.Bytes(), 0o644)
}

// ReadPB reads a gzip protobuf file from a citypack directory.
func ReadPB(path string, m proto.Message) error {
	f, err := os.Open(path)
	if err != nil {
		return err
	}
	defer f.Close()
	zr, err := gzip.NewReader(f)
	if err != nil {
		return fmt.Errorf("%s: %w", path, err)
	}
	var buf bytes.Buffer
	if _, err := buf.ReadFrom(zr); err != nil {
		return err
	}
	return proto.Unmarshal(buf.Bytes(), m)
}

// packModels resolves `replaces` against the final chunk layout and writes models.pb
// (specs/models.md); without models it removes a stale file. Returns the gzip size.
func (e *Env) packModels(chunks map[[2]int]*pb.Chunk, man *pb.Manifest, g *pb.Graph) (int, error) {
	out := filepath.Join(e.Out, "models.pb")
	b, err := os.ReadFile(e.W("models.pb"))
	if err != nil || e.C.Models == nil || !e.C.Tuning.Models.Enabled {
		_ = os.Remove(out)
		return 0, nil
	}
	ms := &pb.Models{}
	if err := proto.Unmarshal(b, ms); err != nil {
		return 0, fmt.Errorf("models.pb: %w", err)
	}
	seen := map[string]bool{}
	for _, m := range ms.Models {
		lm := uint32(0)
		for i, l := range e.C.Landmarks {
			if l.ID == m.LandmarkId {
				lm = uint32(i + 1)
			}
		}
		// v3 "Mosty": the final road graph wins over a bridge model (ends, arches over lanes).
		mt := e.C.Tuning.Models
		for _, part := range m.Parts {
			if !isBridgePart(part) {
				continue
			}
			if n := clipBridgeRoads(part, g, mt.BridgeClearM, mt.BridgeBelowM); n > 0 {
				m.Tris -= uint32(n)
				slog.Info("pack: bridge clipped by roads", "id", m.LandmarkId, "part", part.SourceId, "tris_dropped", n)
			}
		}
		m.Replaces = modelReplaces(m, chunks, mt.ReplaceShare, lm)
		if a := ModelAttribution(m.Source); a != "" && !seen[a] {
			seen[a] = true
			man.Attribution = append(man.Attribution, a)
		}
		slog.Info("pack: model", "id", m.LandmarkId, "tris", m.Tris, "replaces", len(m.Replaces))
	}
	man.ModelsVersion = ModelsVersion
	return writePBSize(out, ms)
}

// packFerries writes ferries.pb (specs/nature.md v2): the routes of the ferries step with the water
// level under each route (the water mesh under its middle vertex, else the lowest water level of
// the pack, else 0).
func (e *Env) packFerries(chunks map[[2]int]*pb.Chunk, cm float64) (int, error) {
	b, err := os.ReadFile(e.W("ferries.pb"))
	if err != nil {
		return 0, err
	}
	fr := &pb.FerryRoutes{}
	if err := proto.Unmarshal(b, fr); err != nil {
		return 0, err
	}
	lowest, any := int32(0), false
	for _, c := range chunks {
		for _, m := range c.Ground {
			if m.Kind == pb.GroundKind_WATER && (!any || m.ZDm < lowest) {
				lowest, any = m.ZDm, true
			}
		}
	}
	for _, r := range fr.Routes {
		r.ZDm = lowest
		k := len(r.Points) / 4 * 2
		x, y := float64(r.Points[k])/10, float64(r.Points[k+1])/10
		if z, ok := waterZAt(chunks[[2]int{int(math.Floor(x / cm)), int(math.Floor(y / cm))}], x, y); ok {
			r.ZDm = z
		}
	}
	b, err = proto.Marshal(fr)
	if err != nil {
		return 0, err
	}
	slog.Info("pack: ferries", "routes", len(fr.Routes))
	return writeGz(filepath.Join(e.Out, "ferries.pb"), b)
}

// waterZAt is the level of the water mesh of chunk c that contains (x, y) in metres.
func waterZAt(c *pb.Chunk, x, y float64) (int32, bool) {
	if c == nil {
		return 0, false
	}
	for _, m := range c.Ground {
		if m.Kind != pb.GroundKind_WATER {
			continue
		}
		v := m.Vertices
		for t := 0; t+2 < len(m.Indices); t += 3 {
			a, b, d := m.Indices[t], m.Indices[t+1], m.Indices[t+2]
			ax, ay := float64(v[2*a])/10, float64(v[2*a+1])/10
			bx, by := float64(v[2*b])/10, float64(v[2*b+1])/10
			dx, dy := float64(v[2*d])/10, float64(v[2*d+1])/10
			s1 := (bx-ax)*(y-ay) - (by-ay)*(x-ax)
			s2 := (dx-bx)*(y-by) - (dy-by)*(x-bx)
			s3 := (ax-dx)*(y-dy) - (ay-dy)*(x-dx)
			if (s1 >= 0 && s2 >= 0 && s3 >= 0) || (s1 <= 0 && s2 <= 0 && s3 <= 0) {
				return m.ZDm, true
			}
		}
	}
	return 0, false
}
