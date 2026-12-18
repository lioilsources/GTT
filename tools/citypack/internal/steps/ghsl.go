package steps

import (
	"bufio"
	"encoding/csv"
	"encoding/json"
	"fmt"
	"log/slog"
	"math"
	"os"
	"strconv"

	"citypack/internal/duck"
	"citypack/internal/geo"
	"citypack/internal/ghsl"
)

// GHSLStats is written to ghsl_heights.json: how many footprints without an Overture height or
// floor count got a GHSL height (docs/citypack.md "Výšky z GHSL").
type GHSLStats struct {
	Candidates int     `json:"candidates"` // footprints without height and num_floors
	Sampled    int     `json:"sampled"`    // of them with a GHSL height
	Clamped    int     `json:"clamped"`    // of them clamped to buildings.ghsl_min_m / ghsl_max_m
	MeanM      float64 `json:"mean_m"`
}

// GHSLHeights samples GHSL for every clipped footprint (building or part) that has neither
// height nor num_floors and writes ghsl_heights.csv (id, part, ghsl_h) for the buildings step.
func GHSLHeights(e *Env) (string, error) {
	out := e.W("ghsl_heights.csv")
	fp := e.W("ghsl_footprints.jsonl")
	sql := fmt.Sprintf(`
COPY (
  SELECT id, part, ST_AsGeoJSON(g)::JSON AS geom, ST_X(ST_PointOnSurface(g)) AS x, ST_Y(ST_PointOnSurface(g)) AS y
  FROM read_parquet(%s)
  WHERE height IS NULL AND num_floors IS NULL AND NOT ST_IsEmpty(g)
  ORDER BY id, part
) TO %s (FORMAT json);
`, duck.Quote(e.W("buildings_clipped.parquet")), duck.Quote(fp))
	if _, err := duck.Exec("ghsl footprints", sql); err != nil {
		return "", err
	}
	minLon, minLat, maxLon, maxLat := e.C.City.BBox()
	r, err := ghsl.Load(e.W("ghsl"), minLon, minLat, maxLon, maxLat, e.Refetch)
	if err != nil {
		return "", fmt.Errorf("ghsl: %w", err)
	}
	f, err := os.Open(fp)
	if err != nil {
		return "", err
	}
	defer f.Close()
	cf, err := os.Create(out)
	if err != nil {
		return "", err
	}
	w := csv.NewWriter(cf)
	_ = w.Write([]string{"id", "part", "ghsl_h"})
	bt := e.C.Tuning.Buildings
	var st GHSLStats
	sum := 0.0
	sc := bufio.NewScanner(f)
	sc.Buffer(make([]byte, 1<<20), 1<<26)
	for sc.Scan() {
		var row struct {
			ID   string          `json:"id"`
			Part bool            `json:"part"`
			Geom json.RawMessage `json:"geom"`
			X, Y float64
		}
		if err := json.Unmarshal(sc.Bytes(), &row); err != nil {
			return "", err
		}
		polys, err := geoJSONPolys(row.Geom)
		if err != nil {
			return "", fmt.Errorf("ghsl: footprint %s: %w", row.ID, err)
		}
		st.Candidates++
		h, ok := r.Height(ghsl.Footprint{Polys: polys, In: geo.Pt{X: row.X, Y: row.Y}}, e.Proj)
		if !ok {
			continue
		}
		if c := math.Min(math.Max(h, bt.GHSLMinM), bt.GHSLMaxM); c != h {
			st.Clamped++
			h = c
		}
		h = math.Round(h*10) / 10
		st.Sampled++
		sum += h
		_ = w.Write([]string{row.ID, strconv.FormatBool(row.Part), strconv.FormatFloat(h, 'f', 1, 64)})
	}
	if err := sc.Err(); err != nil {
		return "", err
	}
	w.Flush()
	if err := cf.Close(); err != nil {
		return "", err
	}
	if st.Sampled > 0 {
		st.MeanM = math.Round(sum/float64(st.Sampled)*10) / 10
	}
	slog.Info("ghsl heights", "candidates", st.Candidates, "sampled", st.Sampled, "clamped", st.Clamped, "mean_m", st.MeanM)
	return out, writeJSON(e.W("ghsl_heights.json"), st)
}

// geoJSONPolys reads a Polygon or MultiPolygon in local metres.
func geoJSONPolys(raw json.RawMessage) ([][][]geo.Pt, error) {
	var g struct {
		Type        string          `json:"type"`
		Coordinates json.RawMessage `json:"coordinates"`
	}
	if err := json.Unmarshal(raw, &g); err != nil {
		return nil, err
	}
	var polys [][][][2]float64
	switch g.Type {
	case "Polygon":
		var p [][][2]float64
		if err := json.Unmarshal(g.Coordinates, &p); err != nil {
			return nil, err
		}
		polys = [][][][2]float64{p}
	case "MultiPolygon":
		if err := json.Unmarshal(g.Coordinates, &polys); err != nil {
			return nil, err
		}
	default: // GeometryCollection or lines left by the clip: nothing to sample
		return nil, nil
	}
	out := make([][][]geo.Pt, 0, len(polys))
	for _, p := range polys {
		var rings [][]geo.Pt
		for _, ring := range p {
			pts := make([]geo.Pt, len(ring))
			for i, c := range ring {
				pts[i] = geo.Pt{X: c[0], Y: c[1]}
			}
			rings = append(rings, pts)
		}
		if len(rings) > 0 {
			out = append(out, rings)
		}
	}
	return out, nil
}
