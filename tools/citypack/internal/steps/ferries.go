package steps

import (
	"bufio"
	"encoding/json"
	"fmt"
	"log/slog"
	"os"
	"sort"

	"google.golang.org/protobuf/proto"

	"citypack/internal/duck"
	"citypack/internal/geo"
	"citypack/internal/pb"
)

// Ferries builds ferries.pb (uncompressed, in the work dir; specs/nature.md v2 "Lodě"): Overture
// water segments (ferry lines) clipped to the area, one route per piece of at least
// nature.pipeline.ferry_min_m. The water level under each route is filled in by `pack` (it knows
// the water meshes). A city without ferry lines gets an empty list.
func Ferries(e *Env) error {
	out := e.W("ferries.pb")
	if e.fresh(out) {
		skip("ferries", out)
		return nil
	}
	tmp := e.W("ferry_routes.jsonl")
	area := e.projSQL("ST_GeomFromText(" + duck.Quote(e.C.City.AreaWKT()) + ")")
	sql := fmt.Sprintf(`
CREATE TABLE area AS SELECT %[1]s AS g;
COPY (
  SELECT coalesce(name, '') AS name, ST_AsGeoJSON(d.geom)::JSON AS geom FROM (
    SELECT name, unnest(ST_Dump(ST_Intersection(g, (SELECT g FROM area)))) AS d FROM (
      SELECT %[2]s AS name, %[3]s AS g FROM read_parquet(%[4]s)
      WHERE subtype = 'water' AND ST_Intersects(geometry, ST_GeomFromText(%[5]s))
    )
  ) WHERE ST_GeometryType(d.geom) = 'LINESTRING' AND ST_Length(d.geom) >= %[6]f
  ORDER BY name, ST_XMin(d.geom), ST_YMin(d.geom), ST_Length(d.geom)
) TO %[7]s (FORMAT json);`, area, e.C.City.NameSQL(), e.projSQL("geometry"), duck.Quote(e.Raw("segment")),
		duck.Quote(e.C.City.AreaWKT()), e.C.Tuning.Nature.Pipeline.FerryMinM, duck.Quote(tmp))
	if _, err := duck.Exec("ferries", sql); err != nil {
		return err
	}
	routes, err := readFerryRoutes(tmp)
	if err != nil {
		return err
	}
	fr := &pb.FerryRoutes{Routes: routes}
	slog.Info("ferries: routes", "routes", len(fr.Routes))
	b, err := proto.Marshal(fr)
	if err != nil {
		return err
	}
	return os.WriteFile(out, b, 0o644)
}

func readFerryRoutes(path string) ([]*pb.FerryRoute, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	var routes []*pb.FerryRoute
	seen := map[string]bool{}
	sc := bufio.NewScanner(f)
	sc.Buffer(make([]byte, 1<<20), 1<<26)
	for sc.Scan() {
		var row struct {
			Name string `json:"name"`
			Geom struct {
				Coordinates [][2]float64 `json:"coordinates"`
			} `json:"geom"`
		}
		if err := json.Unmarshal(sc.Bytes(), &row); err != nil {
			return nil, fmt.Errorf("%s: %w", path, err)
		}
		r := &pb.FerryRoute{Name: row.Name}
		for _, c := range row.Geom.Coordinates {
			x, y := geo.DM(c[0]), geo.DM(c[1])
			if n := len(r.Points); n >= 2 && r.Points[n-2] == x && r.Points[n-1] == y {
				continue
			}
			r.Points = append(r.Points, x, y)
		}
		if len(r.Points) < 4 {
			continue
		}
		// The same line mapped twice (both directions as separate ways) runs one ship.
		key := fmt.Sprint(r.Points)
		if seen[key] {
			continue
		}
		seen[key] = true
		routes = append(routes, r)
	}
	if err := sc.Err(); err != nil {
		return nil, err
	}
	sort.SliceStable(routes, func(i, j int) bool { return routes[i].Name < routes[j].Name })
	return routes, nil
}
