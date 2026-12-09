package steps

import (
	"bytes"
	"compress/gzip"
	"fmt"
	"io"
	"log/slog"
	"math"
	"os"
	"path/filepath"
	"slices"

	"citypack/internal/geo"
	"citypack/internal/pb"

	"google.golang.org/protobuf/proto"
)

// validateModels checks models.pb (specs/models.md, plan ch. 6 "Validate" and ch. 8 budgets).
// A pack without models.pb passes.
func (e *Env) validateModels(p *PackData, fail func(string, ...any)) {
	path := filepath.Join(e.Out, "models.pb")
	raw, err := os.ReadFile(path)
	if os.IsNotExist(err) {
		if p.Manifest.ModelsVersion != 0 {
			fail("manifest models_version %d without models.pb", p.Manifest.ModelsVersion)
		}
		return
	}
	if err != nil {
		fail("models.pb: %v", err)
		return
	}
	ms, err := decodeModels(raw)
	if err != nil {
		fail("models.pb: %v", err)
		return
	}
	// v10: a pack built before silhouettes and cableways (models_version 2) stays valid.
	if v := p.Manifest.ModelsVersion; v != ModelsVersion && (v != 2 || len(ms.Silhouettes) > 0 || len(ms.Cableways) > 0) {
		fail("manifest models_version %d, want %d", p.Manifest.ModelsVersion, ModelsVersion)
	}
	mt := e.C.Tuning.Models
	if len(raw) > mt.CityMaxBytes {
		fail("models.pb %d B over models.city_max_bytes %d", len(raw), mt.CityMaxBytes)
	}
	exag := float64(p.Manifest.Exaggeration)
	if exag <= 0 {
		exag = 1
	}
	pt := newPackTerrain(p)
	chunks := map[[2]int]*pb.Chunk{}
	for _, c := range p.Chunks {
		chunks[[2]int{int(c.X), int(c.Y)}] = c
	}
	total := 0
	for _, m := range ms.Models {
		total += int(m.Tris)
		budget, maxOff := mt.MaxTris, mt.MaxOffsetM
		if e.C.Models != nil {
			if mc, ok := e.C.Models.Models[m.LandmarkId]; ok && mc.MaxTris > 0 {
				budget = min(mc.MaxTris, mt.MaxTrisException)
			}
			// v5: a temple compound spread along its axis (Sensō-ji: gate to main hall 330 m)
			// may widen the offset, never beyond near_m (the model must show at its landmark).
			if mc, ok := e.C.Models.Models[m.LandmarkId]; ok && mc.MaxOffsetM > 0 {
				maxOff = min(mc.MaxOffsetM, mt.NearM)
			}
		}
		lm := -1
		for i, l := range p.Landmarks.Items {
			if l.Id == m.LandmarkId {
				lm = i
			}
		}
		if lm < 0 {
			fail("model %s: no such landmark", m.LandmarkId)
			continue
		}
		if a := ModelAttribution(m.Source); a == "" || !slices.Contains(p.Manifest.Attribution, a) {
			fail("model %s: source %v has no attribution in the manifest", m.LandmarkId, m.Source)
		}
		tris, deep, maxBuried := 0, 0, 0.0
		var cx, cy, cw float64
		nearest := math.Inf(1) // v3: a model with a bridge is measured by its nearest part
		hasBridge := false
		l := p.Landmarks.Items[lm]
		lp := geo.Pt{X: float64(l.X) / 10, Y: float64(l.Y) / 10}
		for pi, part := range m.Parts {
			nv := uint32(len(part.Positions) / 3)
			nt := len(part.Triangles) / 3
			tris += nt
			if len(part.Triangles)%3 != 0 || len(part.Roles) != nt || len(part.Positions)%3 != 0 {
				fail("model %s part %d: %d indices, %d roles, %d coordinates", m.LandmarkId, pi, len(part.Triangles), len(part.Roles), len(part.Positions))
				continue
			}
			for _, i := range part.Triangles {
				if i >= nv {
					fail("model %s part %d: index %d over %d vertices", m.LandmarkId, pi, i, nv)
					break
				}
			}
			for _, r := range part.Roles {
				if r > byte(pb.ModelRole_ROLE_SLATE) {
					fail("model %s part %d: unknown role %d", m.LandmarkId, pi, r)
					break
				}
			}
			// v2: one surface class per triangle (specs/models.md).
			if len(part.Surfaces) != nt {
				fail("model %s part %d: %d surfaces for %d triangles", m.LandmarkId, pi, len(part.Surfaces), nt)
			}
			for _, s := range part.Surfaces {
				if s > byte(pb.ModelSurface_SURFACE_ROOF) {
					fail("model %s part %d: unknown surface %d", m.LandmarkId, pi, s)
					break
				}
			}
			anchor := geo.Pt{X: float64(part.AnchorX) / 10, Y: float64(part.AnchorY) / 10}
			nearest = math.Min(nearest, anchor.Dist(lp))
			if isBridgePart(part) {
				// v3 "Mosty": the bridge must not cover a road nor fight it in depth.
				hasBridge = true
				if h := bridgeRoadClash(part, p.Graph, mt.BridgeClearM, mt.BridgeBelowM, nil); h.n > 0 {
					fail("model %s part %s: %d road samples under a face from %.1f m below to %.1f m above the road (worst %.2f m at %.0f, %.0f, %q)",
						m.LandmarkId, part.SourceId, h.n, mt.BridgeBelowM, mt.BridgeClearM, h.dz, h.at.X, h.at.Y, h.road)
				}
				continue
			}
			w := float64(nt)
			cx, cy, cw = cx+anchor.X*w, cy+anchor.Y*w, cw+w
			if pt != nil {
				// The foot stands on the terrain: wall bottoms (lowest vertex of every column with
				// a vertical edge) vs the terrain under them, median in real metres.
				// No foot vertex may hover; burial (uphill side, coarse DEM) is only reported.
				if float, buried, ok := footGap(part, pt, exag); ok {
					if float > mt.FootTolM {
						fail("model %s part %s: foot %.1f m above the terrain (> %.1f)", m.LandmarkId, part.SourceId, float, mt.FootTolM)
					}
					if buried > mt.FootTolM {
						deep++
					}
					maxBuried = math.Max(maxBuried, buried)
				}
			}
		}
		if tris != int(m.Tris) {
			fail("model %s: tris %d, counted %d", m.LandmarkId, m.Tris, tris)
		}
		if tris > budget {
			fail("model %s: %d triangles over the budget %d", m.LandmarkId, tris, budget)
		}
		if len(m.RoofPlan) > mt.RoofPlanMaxPolys {
			fail("model %s: roof plan %d polygons over %d", m.LandmarkId, len(m.RoofPlan), mt.RoofPlanMaxPolys)
		}
		for _, pp := range m.RoofPlan {
			n := uint32(len(pp.Points) / 2)
			if len(pp.RingEnds) == 0 || pp.RingEnds[len(pp.RingEnds)-1] != n || pp.Shade > 3 || len(pp.Triangles)%3 != 0 {
				fail("model %s: malformed roof plan polygon", m.LandmarkId)
				break
			}
		}
		if hasBridge {
			if nearest > maxOff {
				fail("model %s: nearest part %.0f m from the landmark point (> %.0f)", m.LandmarkId, nearest, maxOff)
			}
		} else if cw > 0 {
			c := geo.Pt{X: cx / cw, Y: cy / cw}
			if d := c.Dist(lp); d > maxOff {
				fail("model %s: centre %.0f m from the landmark point (> %.0f)", m.LandmarkId, d, maxOff)
			}
		}
		for _, r := range m.Replaces {
			c, ok := chunks[[2]int{int(r.ChunkX), int(r.ChunkY)}]
			if !ok || int(r.Index) >= len(c.Buildings) {
				fail("model %s: replaces a missing building %d_%d #%d", m.LandmarkId, r.ChunkX, r.ChunkY, r.Index)
			}
		}
		if deep > 0 {
			slog.Warn("validate: model parts buried deeper than foot_tolerance_m (median; DEM vs source ground, warning only)",
				"id", m.LandmarkId, "parts", deep, "max_m", fmt.Sprintf("%.1f", maxBuried))
		}
		slog.Info("validate: model", "id", m.LandmarkId, "tris", tris, "budget", budget, "parts", len(m.Parts),
			"plan_polys", len(m.RoofPlan), "replaces", len(m.Replaces))
	}
	if total > mt.CityMaxTris {
		fail("models: %d triangles over models.city_max_tris %d", total, mt.CityMaxTris)
	}
	slog.Info("validate: models", "count", len(ms.Models), "tris", total, "bytes", len(raw))
	e.validateFar(p, ms, pt, exag, fail)
}

// validateFar checks the v10 silhouettes and cableways (specs/models.md "Vzdálená silueta", "Lanovka").
func (e *Env) validateFar(p *PackData, ms *pb.Models, pt *packTerrain, exag float64, fail func(string, ...any)) {
	mt := e.C.Tuning.Models
	for _, s := range ms.Silhouettes {
		lm := -1
		for i, l := range p.Landmarks.Items {
			if l.Id == s.LandmarkId {
				lm = i
			}
		}
		part := s.Part
		if lm < 0 || part == nil {
			fail("silhouette %s: no such landmark or no part", s.LandmarkId)
			continue
		}
		nv := uint32(len(part.Positions) / 3)
		nt := len(part.Triangles) / 3
		if len(part.Triangles)%3 != 0 || len(part.Positions)%3 != 0 || nt == 0 {
			fail("silhouette %s: %d indices, %d coordinates", s.LandmarkId, len(part.Triangles), len(part.Positions))
			continue
		}
		for _, i := range part.Triangles {
			if i >= nv {
				fail("silhouette %s: index %d over %d vertices", s.LandmarkId, i, nv)
				break
			}
		}
		if mt.Silhouette.MaxTris > 0 && nt > mt.Silhouette.MaxTris {
			fail("silhouette %s: %d triangles over models.silhouette.max_tris %d", s.LandmarkId, nt, mt.Silhouette.MaxTris)
		}
		l := p.Landmarks.Items[lm]
		anchor := geo.Pt{X: float64(part.AnchorX) / 10, Y: float64(part.AnchorY) / 10}
		maxOff := mt.MaxOffsetM
		if e.C.Models != nil {
			// A far-only silhouette may sit on the summit above its landmark (Sugarloaf: postcard
			// at the lower station), so models.yaml max_offset_m is not capped at near_m here.
			if mc, ok := e.C.Models.Models[s.LandmarkId]; ok && mc.MaxOffsetM > 0 {
				maxOff = mc.MaxOffsetM
			}
		}
		if d := anchor.Dist(geo.Pt{X: float64(l.X) / 10, Y: float64(l.Y) / 10}); d > maxOff {
			fail("silhouette %s: anchor %.0f m from the landmark point (> %.0f)", s.LandmarkId, d, maxOff)
		}
		n := int(s.MassifN)
		if n != 0 && (n < 3 || n > maxMassifN || n%2 == 0 || len(s.Massif) != n*n || s.MassifStepDm <= 0) {
			fail("silhouette %s: massif %d × %d with %d samples, step %d dm", s.LandmarkId, n, n, len(s.Massif), s.MassifStepDm)
		}
		if pt != nil {
			if float, _, ok := footGap(part, pt, exag); ok && float > mt.FootTolM {
				fail("silhouette %s: foot %.1f m above the terrain (> %.1f)", s.LandmarkId, float, mt.FootTolM)
			}
		}
		slog.Info("validate: silhouette", "id", s.LandmarkId, "tris", nt, "massif_n", n)
	}
	cw := mt.Cableway
	for _, c := range ms.Cableways {
		ns := len(c.Stations) / 3
		if len(c.Stations)%3 != 0 || ns < 2 {
			fail("cableway %s: %d coordinates, needs at least two stations", c.Id, len(c.Stations))
			continue
		}
		st := func(k int) (geo.Pt, float64) {
			return geo.Pt{X: float64(c.Stations[3*k]) / 10, Y: float64(c.Stations[3*k+1]) / 10}, float64(c.Stations[3*k+2]) / 10
		}
		for k := 0; k < ns; k++ {
			a, za := st(k)
			if pt != nil {
				if g, ok := pt.at(a); !ok {
					fail("cableway %s station %d: no terrain under it", c.Id, k)
				} else if za <= g {
					fail("cableway %s station %d: anchor %.1f m not above the terrain %.1f m", c.Id, k, za, g)
				}
			}
			if k+1 == ns {
				break
			}
			b, zb := st(k + 1)
			L := a.Dist(b)
			if L < 50 {
				fail("cableway %s span %d: %.0f m long (< 50)", c.Id, k, L)
				continue
			}
			if pt == nil {
				continue
			}
			// The cable with its sag and a hanging cabin stays above the terrain over the whole span
			// (the first and last 5 % run into the stations).
			worst, at := math.Inf(1), 0.0
			for i := 1; i < 100; i++ {
				u := float64(i) / 100
				if u < 0.05 || u > 0.95 {
					continue
				}
				q := geo.Pt{X: a.X + (b.X-a.X)*u, Y: a.Y + (b.Y-a.Y)*u}
				g, ok := pt.at(q)
				if !ok {
					continue
				}
				z := za + (zb-za)*u - cw.SagFrac*L*4*u*(1-u) - cw.HangerM - cw.CabinHeightM
				if z-g < worst {
					worst, at = z-g, u
				}
			}
			if worst < 0 {
				fail("cableway %s span %d: cabin %.1f m into the terrain at u = %.2f", c.Id, k, -worst, at)
			}
			slog.Info("validate: cableway span", "id", c.Id, "span", k, "length_m", fmt.Sprintf("%.0f", L), "min_clearance_m", fmt.Sprintf("%.1f", worst))
		}
	}
}

func decodeModels(gz []byte) (*pb.Models, error) {
	zr, err := gzip.NewReader(bytes.NewReader(gz))
	if err != nil {
		return nil, err
	}
	b, err := io.ReadAll(zr)
	if err != nil {
		return nil, err
	}
	ms := &pb.Models{}
	return ms, proto.Unmarshal(b, ms)
}

// footGap returns how far the part's foot vertices hover above the terrain at most and how deep
// they are buried in the median, in real metres.
func footGap(part *pb.ModelPart, pt *packTerrain, exag float64) (float64, float64, bool) {
	var buried []float64
	hover := 0.0
	for _, i := range part.Foot {
		if int(3*i+2) >= len(part.Positions) {
			continue
		}
		q := geo.Pt{X: float64(part.AnchorX+part.Positions[3*i]) / 10, Y: float64(part.AnchorY+part.Positions[3*i+1]) / 10}
		z, ok := pt.at(q)
		if !ok {
			continue
		}
		d := (z - float64(part.BaseZDm+part.Positions[3*i+2])/10) / exag
		hover = math.Max(hover, -d)
		buried = append(buried, math.Max(0, d))
	}
	if len(buried) == 0 {
		return 0, 0, false
	}
	slices.Sort(buried)
	return hover, buried[len(buried)/2], true
}
