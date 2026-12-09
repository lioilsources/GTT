package steps

import (
	"testing"

	"citypack/internal/config"
	"citypack/internal/geo"
	"citypack/internal/pb"
)

// cone is a test terrain: a peak of `top` metres at the origin falling 1 m per metre (dm grid).
func cone(top float64) *TerrainGrid {
	t := &TerrainGrid{CX0: -2, CY0: -2, W: 129, H: 129, Step: 8, ChunkM: 256, Z: make([]int16, 129*129)}
	for j := 0; j < t.H; j++ {
		for i := 0; i < t.W; i++ {
			p := geo.Pt{X: float64(i)*t.Step - 512, Y: float64(j)*t.Step - 512}
			t.Z[j*t.W+i] = int16(geo.DM(max(0, top-p.Dist(geo.Pt{}))))
		}
	}
	return t
}

func TestSilhouetteMassif(t *testing.T) {
	tg := cone(300)
	m := &pb.Model{Parts: []*pb.ModelPart{{AnchorX: 0, AnchorY: 0, BaseZDm: 3000, Positions: []int32{0, 0, 0}, Triangles: []uint32{0, 0, 0}, Roles: []byte{0}}}}
	mt := config.ModelsTuning{}
	mt.Silhouette.MassifStepM = 80
	s, err := silhouette("peak", m, config.ModelConfig{Silhouette: true, MassifRM: 240}, mt, tg)
	if err != nil {
		t.Fatal(err)
	}
	if s.MassifN != 7 || len(s.Massif) != 49 || s.MassifStepDm != 800 {
		t.Fatalf("massif n %d, %d samples, step %d dm", s.MassifN, len(s.Massif), s.MassifStepDm)
	}
	if s.Part.Roles != nil {
		t.Fatal("silhouette part keeps roles")
	}
	// Centre sample = the peak; the border is the skirt at the lowest sample (corner: 300 − 339 → 0).
	if c := s.Massif[3*7+3]; c != 3000 {
		t.Fatalf("centre %d dm, want 3000", c)
	}
	low := s.Massif[0]
	for j := 0; j < 7; j++ {
		for i := 0; i < 7; i++ {
			v := s.Massif[j*7+i]
			if (i == 0 || j == 0 || i == 6 || j == 6) && v != low {
				t.Fatalf("border sample %d,%d = %d, want the lowest %d", i, j, v, low)
			}
			if v < low {
				t.Fatalf("sample %d,%d = %d below the skirt %d", i, j, v, low)
			}
		}
	}
	// Inner ring one step east: 300 − 80 = 220 m.
	if v := s.Massif[3*7+4]; v != 2200 {
		t.Fatalf("east sample %d dm, want 2200", v)
	}
	// Two parts or a grid over the cap fail.
	two := &pb.Model{Parts: []*pb.ModelPart{m.Parts[0], m.Parts[0]}}
	if _, err := silhouette("peak", two, config.ModelConfig{Silhouette: true}, mt, tg); err == nil {
		t.Fatal("two parts accepted")
	}
	mt.Silhouette.MassifStepM = 10
	if _, err := silhouette("peak", m, config.ModelConfig{Silhouette: true, MassifRM: 240}, mt, tg); err == nil {
		t.Fatal("49-sample massif accepted")
	}
}

func TestCablewayStations(t *testing.T) {
	tg := cone(300)
	proj := geo.NewProjection(0, 0)
	cw := config.Cableway{ID: "test"}
	cw.Stations = []config.CablewayStation{{At: [2]float64{0, 0}, H: 10}, {At: [2]float64{0.002, 0}, H: 12}}
	c, err := cableway(cw, proj, tg)
	if err != nil {
		t.Fatal(err)
	}
	if len(c.Stations) != 6 {
		t.Fatalf("%d coordinates", len(c.Stations))
	}
	// Station 0 on the peak: 300 + 10 m; station 1 ~222.6 m east: 300 − 222.6 + 12.
	if c.Stations[2] != 3100 {
		t.Fatalf("station 0 anchor %d dm, want 3100", c.Stations[2])
	}
	x1 := float64(c.Stations[3]) / 10
	if want := 300 - x1 + 12; abs(float64(c.Stations[5])/10-want) > 0.5 {
		t.Fatalf("station 1 anchor %.1f m, want %.1f", float64(c.Stations[5])/10, want)
	}
	cw.Stations = cw.Stations[:1]
	if _, err := cableway(cw, proj, tg); err == nil {
		t.Fatal("one station accepted")
	}
}

func abs(v float64) float64 {
	if v < 0 {
		return -v
	}
	return v
}
