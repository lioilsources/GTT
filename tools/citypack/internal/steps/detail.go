package steps

import (
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"math"
	"os"
	"slices"
	"strings"

	"citypack/internal/config"
	"citypack/internal/duck"
	"citypack/internal/geo"
	"citypack/internal/pb"
)

// detailFile is detail.json: the full-detail area of a city with arteries.
type detailFile struct {
	WKT   string         `json:"wkt"`   // WGS84
	Rings [][][2]float64 `json:"rings"` // every ring (outer and holes) in local metres
	Links [][]geo.Pt     `json:"links"` // roads that join a detached artery to the centre
}

// Detail computes the full-detail area of a city with arteries (Prompts/12 ch. 6): the centre plus
// a corridor around every artery inside the frame. Without -arteries it does nothing.
func Detail(e *Env) error {
	a := e.C.City.Arteries
	if a == nil {
		return nil
	}
	out := e.W("detail.json")
	if e.fresh(out) {
		skip("detail", out)
		return e.loadDetail()
	}
	list := func(vs ...string) string {
		quoted := []string{"''"}
		for _, v := range vs {
			quoted = append(quoted, duck.Quote(v))
		}
		return strings.Join(quoted, ",")
	}
	proj := func(ring [][2]float64) string {
		return e.projSQL("ST_GeomFromText(" + duck.Quote(config.RingWKT(ring)) + ")")
	}
	islands := "SELECT NULL::GEOMETRY AS g WHERE false"
	for _, i := range a.Islands {
		islands += fmt.Sprintf(" UNION ALL SELECT ST_Buffer(%s, %f, 8)", e.projSQL(fmt.Sprintf("ST_Point(%f, %f)", i.At[0], i.At[1])), i.RadiusM)
	}
	links, err := e.connectors()
	if err != nil {
		return err
	}
	for _, l := range links {
		islands += fmt.Sprintf(" UNION ALL SELECT ST_Buffer(ST_GeomFromText('%s'), %f, 4)", lineWKT(l), linkCorridorM)
	}
	rows, err := duck.Query("detail", fmt.Sprintf(`
CREATE TABLE frame AS SELECT %[1]s AS g;
CREATE TABLE core AS SELECT %[2]s AS g;
CREATE TABLE art AS SELECT ST_Buffer(%[3]s, %[4]f, 4) AS g FROM read_parquet(%[5]s)
  WHERE subtype = 'road' AND (class IN (%[6]s) OR (%[11]s IN (%[8]s) OR names.primary IN (%[8]s)) AND class IN (%[9]s)) AND ST_Intersects(%[3]s, (SELECT g FROM frame));
INSERT INTO art SELECT g FROM (%[10]s) WHERE g IS NOT NULL;
CREATE TABLE u AS SELECT ST_Union(ST_Intersection((SELECT ST_Union_Agg(g) FROM art), (SELECT g FROM frame)), (SELECT g FROM core)) AS g;
CREATE TABLE polys AS SELECT d.geom AS g FROM (SELECT unnest(ST_Dump(g)) AS d FROM u);
-- Only the piece with the centre is reachable.
CREATE TABLE main AS SELECT p.g FROM polys p ORDER BY ST_Area(ST_Intersection(p.g, (SELECT g FROM core))) DESC LIMIT 1;
CREATE TABLE full_ AS SELECT ST_MakePolygon(ST_ExteriorRing(g)) AS g FROM main;
CREATE TABLE holes AS SELECT d.geom AS g FROM
  (SELECT unnest(ST_Dump(ST_Difference((SELECT g FROM full_), (SELECT g FROM main)))) AS d) WHERE ST_Area(d.geom) >= %[7]f;
CREATE TABLE res AS SELECT ST_SimplifyPreserveTopology(
  ST_Difference(f.g, COALESCE((SELECT ST_Union_Agg(g) FROM holes), ST_GeomFromText('POLYGON EMPTY'))), 2) AS g FROM full_ f;`,
		proj(e.C.City.AreaRing), proj(e.C.City.CoreRing), e.projSQL("geometry"), a.CorridorM,
		duck.Quote(e.Raw("segment")), list(a.Classes...), a.MinHoleKm2*1e6,
		list(append(slices.Clone(a.FastNames), a.LinkNames...)...), list(a.CorridorRoadClasses...), islands, e.C.City.NameSQL()),
		fmt.Sprintf(`SELECT ST_AsText(ST_Transform(g, '%s', 'OGC:CRS84')), ST_AsGeoJSON(g), ST_Area(g) / 1e6,
  (SELECT ST_Area(g) / 1e6 FROM frame), (SELECT ST_Area(g) / 1e6 FROM core), (SELECT count(*) FROM polys) FROM res`, e.C.City.ProjString()))
	if err != nil {
		return err
	}
	if len(rows) != 1 {
		return fmt.Errorf("detail: %d rows", len(rows))
	}
	var g struct {
		Type        string         `json:"type"`
		Coordinates [][][2]float64 `json:"coordinates"`
	}
	if err := json.Unmarshal([]byte(rows[0][1]), &g); err != nil || g.Type != "Polygon" {
		return fmt.Errorf("detail: expected one polygon, got %s (%v)", g.Type, err)
	}
	slog.Info("detail", "detail_km2", rows[0][2], "frame_km2", rows[0][3], "core_km2", rows[0][4], "pieces", rows[0][5], "holes", len(g.Coordinates)-1)
	if err := writeJSON(out, detailFile{WKT: rows[0][0], Rings: g.Coordinates, Links: links}); err != nil {
		return err
	}
	return e.loadDetail()
}

// loadDetail reads detail.json (if built) and makes it the city's area.
func (e *Env) loadDetail() error {
	var d detailFile
	if err := readJSON(e.W("detail.json"), &d); err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return nil
		}
		return err
	}
	e.C.City.DetailWKT = d.WKT
	e.links = d.Links
	e.detail = nil
	for _, r := range d.Rings {
		ring := make([]geo.Pt, len(r))
		for i, p := range r {
			ring[i] = geo.Pt{X: p[0], Y: p[1]}
		}
		e.detail = append(e.detail, geo.OpenRing(ring))
	}
	return nil
}

// DetailRings are the rings of the full-detail area in local metres; a point is inside when it
// lies in an odd number of them.
func (e *Env) DetailRings() [][]geo.Pt {
	if e.detail != nil {
		return e.detail
	}
	return [][]geo.Pt{e.AreaRingM()}
}

func inRings(p geo.Pt, rings [][]geo.Pt) bool {
	in := false
	for _, r := range rings {
		if geo.PointInRing(p, r) {
			in = !in
		}
	}
	return in
}

// thinCorridors drops the minor roads of the corridors: outside the centre only the classes of
// arteries.yaml corridor_road_classes and ramps stay (Prompts/12 A5).
func (e *Env) thinCorridors(g *workGraph) *workGraph {
	a := e.C.City.Arteries
	if a == nil {
		return g
	}
	core := e.coreRingM()
	out := &workGraph{nodes: g.nodes, border: g.border}
	for _, ed := range g.edges {
		if ed.link || slices.Contains(a.CorridorRoadClasses, lower(pb.RoadClass_name[int32(ed.class)])) ||
			geo.PointInRing(ed.pts[0], core) || geo.PointInRing(ed.pts[len(ed.pts)-1], core) ||
			e.onIsland(ed.pts[0]) || e.onIsland(ed.pts[len(ed.pts)-1]) || e.onLink(ed.pts) {
			out.edges = append(out.edges, ed)
		}
	}
	slog.Info("roads: minor corridor roads left out", "edges", len(g.edges)-len(out.edges))
	return out
}

func (e *Env) onIsland(p geo.Pt) bool {
	for _, i := range e.C.City.Arteries.Islands {
		if e.Proj.Forward(i.At[0], i.At[1]).Dist(p) <= i.RadiusM {
			return true
		}
	}
	return false
}

func (e *Env) coreRingM() []geo.Pt {
	core := make([]geo.Pt, 0, len(e.C.City.CoreRing))
	for _, p := range e.C.City.CoreRing {
		core = append(core, e.Proj.Forward(p[0], p[1]))
	}
	return geo.OpenRing(core)
}

// markArteries flags the fast roads (Edge.artery): the artery classes without their ramps. In the
// centre only motorways and tunnels count, so its streets keep today's pace (Prompts/12 A6).
func (e *Env) markArteries(g *workGraph) {
	a := e.C.City.Arteries
	if a == nil {
		return
	}
	core := e.coreRingM()
	n, km := 0, 0.0
	for i := range g.edges {
		ed := &g.edges[i]
		cls := lower(pb.RoadClass_name[int32(ed.class)])
		fast := slices.Contains(a.Classes, cls) || namedFast(a, ed) && slices.Contains(a.CorridorRoadClasses, cls)
		// An undivided trunk road is a street with oncoming traffic: a corridor, but no fast road.
		if ed.class == pb.RoadClass_TRUNK && ed.oneway == 0 && !namedFast(a, ed) {
			fast = false
		}
		if ed.link || !ed.kept || !fast {
			continue
		}
		// A road named in fast_names is fast in the centre too (the Périphérique bounds the Paris centre).
		if ed.class != pb.RoadClass_MOTORWAY && !ed.tunnel && !namedFast(a, ed) && geo.PointInRing(ed.pts[len(ed.pts)/2], core) {
			continue
		}
		ed.artery = true
		n++
		km += geo.PolylineLength(ed.pts) / 1000
	}
	slog.Info("roads: arteries", "edges", n, "km", int(km))
}

// farMinAreaM2: smaller houses beyond the full-detail area are left out of the far ring.
const farMinAreaM2 = 80.0

func (e *Env) farTablesSQL() string {
	return fmt.Sprintf("CREATE TABLE IF NOT EXISTS frame AS SELECT %s AS g;\nCREATE TABLE IF NOT EXISTS detail AS SELECT %s AS g;\n",
		e.projSQL("ST_GeomFromText("+duck.Quote(config.RingWKT(e.C.City.AreaRing))+")"),
		e.projSQL("ST_GeomFromText("+duck.Quote(e.C.City.AreaWKT())+")"))
}

// farBuildingsSQL adds the buildings of the frame outside the full-detail area to the far ring's
// table b (g, h); empty without arteries.
func (e *Env) farBuildingsSQL() string {
	if e.C.City.Arteries == nil {
		return ""
	}
	return e.farTablesSQL() + fmt.Sprintf(`INSERT INTO b SELECT g, h FROM (
  SELECT ST_MakeValid(%s) AS g, coalesce(height, num_floors * %f, %f) AS h
  FROM read_parquet(%s) WHERE NOT coalesce(is_underground, false))
  WHERE ST_Area(g) >= %f AND ST_Within(ST_Centroid(g), (SELECT g FROM frame)) AND NOT ST_Within(ST_Centroid(g), (SELECT g FROM detail));
`, e.projSQL("geometry"), e.C.Tuning.Buildings.FloorHeightM, e.C.City.DefaultHeightM, duck.Quote(e.Raw("building")), farMinAreaM2)
}

// farNatureSQL are the selects of the wood and parks (kind, g) and the water (g) of the frame
// outside the full-detail area; empty without arteries.
func (e *Env) farNatureSQL() (green, water string) {
	if e.C.City.Arteries == nil {
		return "", ""
	}
	clip := fmt.Sprintf("ST_Difference(ST_Intersection(ST_MakeValid(%s), (SELECT g FROM frame)), (SELECT g FROM detail))", e.projSQL("geometry"))
	poly := "ST_GeometryType(geometry) IN ('POLYGON', 'MULTIPOLYGON')"
	in := fmt.Sprintf("ST_Intersects(ST_MakeValid(%s), (SELECT g FROM frame))", e.projSQL("geometry"))
	green = fmt.Sprintf(`SELECT %d, %s FROM read_parquet(%s) WHERE subtype = 'forest' AND %s AND %s
  UNION ALL SELECT %d, %s FROM read_parquet(%s) WHERE subtype IN ('park', 'cemetery') AND %s AND %s`,
		pb.LodKind_LOD_WOOD, clip, duck.Quote(e.Raw("land")), poly, in,
		pb.LodKind_LOD_PARKLAND, clip, duck.Quote(e.Raw("land_use")), poly, in)
	water = fmt.Sprintf(`SELECT %s FROM read_parquet(%s) WHERE %s AND subtype NOT IN ('physical') AND class NOT IN ('swimming_pool')
    AND coalesce(level, 0) >= 0 AND %s`, clip, duck.Quote(e.Raw("water")), poly, in)
	return green, water
}

const (
	steepArteryM, steepArteryRise = 30.0, 6.0
	steepArteryGrade              = steepArteryRise / steepArteryM // 20 %, as a primary street
)

// spreadSteps drops the points of an edge closer than spreadM to the one before: a height step the clamp
// left between two of them becomes a slope to the next profile sample.
func spreadSteps(ed *pb.Edge) {
	const spreadM = 10.0
	pts, z := EdgePts(ed), ed.ZDm
	op, oz := ed.Points[:2:2], z[:1:1]
	last := pts[0]
	for k := 1; k < len(pts); k++ {
		end := k == len(pts)-1
		if !end && (pts[k].Dist(last) < spreadM || pts[k].Dist(pts[len(pts)-1]) < spreadM) {
			continue
		}
		last = pts[k]
		op = append(op, ed.Points[2*k], ed.Points[2*k+1])
		oz = append(oz, z[k])
	}
	ed.Points, ed.ZDm = op, oz
}

// steepArtery: a motorway, trunk or primary road (its ramps too) whose pins a stacked junction does
// not let settle, but which climbs at most steepArteryRise over any steepArteryM, is a steep road and
// not stairs (a wall for cars would cut the ring: C1 at Kitanomaru, C2 at Nishi-Shinjuku).
func (e *Env) steepArtery(ed *pb.Edge, pts []geo.Pt, z []float64) bool {
	if e.C.City.Arteries == nil || (ed.Class != pb.RoadClass_MOTORWAY && ed.Class != pb.RoadClass_TRUNK && ed.Class != pb.RoadClass_PRIMARY) {
		return false
	}
	for i := range pts {
		d := 0.0
		for j := i + 1; j < len(pts); j++ {
			if d += pts[j].Dist(pts[j-1]); d > steepArteryM {
				break
			}
			if math.Abs(z[j]-z[i]) > steepArteryRise {
				return false
			}
		}
	}
	return true
}

// riverReachM: a river across a whole frame falls by metres (the Vltava by six, over its weirs), so
// one level would drown the bridges downstream. Each piece takes the bank samples of its river
// within this distance.
const riverReachM = 1200.0

// riverReaches are the bank samples of every river piece (NaturePiece.Reach) and its neighbourhood.
func riverReaches(water []NaturePiece, samples map[string][]float64, cm float64) map[string][]float64 {
	type piece struct {
		key  string
		x, y float64
	}
	rivers := map[string][]piece{}
	seen := map[string]bool{}
	for i, w := range water {
		k := waterKey(w, i)
		if !w.Reach || seen[k] {
			continue
		}
		seen[k] = true
		rivers[w.Name] = append(rivers[w.Name], piece{k, (float64(w.CX) + 0.5) * cm, (float64(w.CY) + 0.5) * cm})
	}
	out := map[string][]float64{}
	for _, ps := range rivers {
		for _, a := range ps {
			for _, b := range ps {
				if math.Hypot(a.x-b.x, a.y-b.y) <= riverReachM {
					out[a.key] = append(out[a.key], samples[b.key]...)
				}
			}
		}
	}
	return out
}
