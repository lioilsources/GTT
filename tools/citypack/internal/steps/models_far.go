package steps

import (
	"fmt"
	"math"

	"citypack/internal/config"
	"citypack/internal/geo"
	"citypack/internal/pb"
)

// v10 scenery of models.pb (specs/models.md "Vzdálená silueta", "Lanovka"): a landmark drawn only
// as a far silhouette over its terrain massif, and cable cars as scenery.

// maxMassifN caps the massif grid side (validate: 2·(n−1)² triangles).
const maxMassifN = 41

// silhouette turns a built manual model (one part) into a Silhouette with the terrain massif
// within mc.MassifRM of the part's anchor.
func silhouette(id string, m *pb.Model, mc config.ModelConfig, mt config.ModelsTuning, tg *TerrainGrid) (*pb.Silhouette, error) {
	if len(m.Parts) != 1 {
		return nil, fmt.Errorf("models %s: a silhouette has exactly one part, got %d", id, len(m.Parts))
	}
	part := m.Parts[0]
	part.Roles, part.Surfaces = nil, nil
	s := &pb.Silhouette{LandmarkId: id, Part: part}
	step := mt.Silhouette.MassifStepM
	if tg == nil || mc.MassifRM <= 0 || step <= 0 {
		return s, nil
	}
	half := int(math.Round(mc.MassifRM / step))
	n := 2*half + 1
	if n > maxMassifN {
		return nil, fmt.Errorf("models %s: massif %d samples per side over %d (raise massif_step_m or lower massif_r_m)", id, n, maxMassifN)
	}
	s.MassifN, s.MassifStepDm = uint32(n), geo.DM(step)
	s.Massif = massifGrid(tg, float64(part.AnchorX)/10, float64(part.AnchorY)/10, step, n)
	return s, nil
}

// massifGrid samples the game terrain on an n × n grid centred on (cx, cy), rows from the south
// and west to east, in dm; the border samples drop to the lowest sample (a skirt, no hanging edge).
func massifGrid(tg *TerrainGrid, cx, cy, step float64, n int) []int32 {
	half := n / 2
	z := make([]int32, n*n)
	low := int32(math.MaxInt32)
	for j := 0; j < n; j++ {
		for i := 0; i < n; i++ {
			v := geo.DM(tg.At(geo.Pt{X: cx + float64(i-half)*step, Y: cy + float64(j-half)*step}))
			z[j*n+i] = v
			low = min(low, v)
		}
	}
	for j := 0; j < n; j++ {
		for i := 0; i < n; i++ {
			if i == 0 || j == 0 || i == n-1 || j == n-1 {
				z[j*n+i] = low
			}
		}
	}
	return z
}

// cableway projects the stations and seats each cable anchor `h` metres above the terrain.
func cableway(cw config.Cableway, proj geo.Projection, tg *TerrainGrid) (*pb.Cableway, error) {
	if len(cw.Stations) < 2 {
		return nil, fmt.Errorf("models.yaml cableway %s: needs at least two stations", cw.ID)
	}
	c := &pb.Cableway{Id: cw.ID}
	for k, st := range cw.Stations {
		if st.H <= 0 {
			return nil, fmt.Errorf("models.yaml cableway %s station %d: h must be > 0", cw.ID, k)
		}
		p := proj.Forward(st.At[0], st.At[1])
		ground := 0.0
		if tg != nil {
			ground = tg.At(p)
		}
		c.Stations = append(c.Stations, geo.DM(p.X), geo.DM(p.Y), geo.DM(ground+st.H))
	}
	return c, nil
}
