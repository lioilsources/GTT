package steps

import (
	"math"
	"testing"

	"citypack/internal/config"
	"citypack/internal/geo"
	"citypack/internal/pb"
)

// outward reports whether every triangle of the part faces away from the vertical axis through
// (cx, cy) or up (closed convex shapes around that axis).
func outward(t *testing.T, part *pb.ModelPart, cx, cy float64) {
	t.Helper()
	pos := func(i uint32) v3 {
		return v3{float64(part.AnchorX+part.Positions[3*i]) / 10, float64(part.AnchorY+part.Positions[3*i+1]) / 10, float64(part.Positions[3*i+2]) / 10}
	}
	for k := 0; k+2 < len(part.Triangles); k += 3 {
		a, b, c := pos(part.Triangles[k]), pos(part.Triangles[k+1]), pos(part.Triangles[k+2])
		n := b.sub(a).cross(c.sub(a))
		m := v3{(a.x+b.x+c.x)/3 - cx, (a.y+b.y+c.y)/3 - cy, 0}
		if n.x*m.x+n.y*m.y+n.z*math.Abs(n.z) < -1e-6 {
			t.Fatalf("triangle %d faces inwards: n %+v at %+v", k/3, n, m)
		}
	}
}

// TestManualShapes: a prism with a striped onion on top becomes one part with
// walls, roof surfaces, the shape roles and the foot from the prism's ground (specs/models.md v7).
func TestManualShapes(t *testing.T) {
	proj := geo.NewProjection(55.75, 37.62)
	mm := &config.ManualModel{Origin: [2]float64{37.62, 55.75}, Parts: []config.ManualPart{{ID: "church", Shapes: []config.ManualShape{
		{Kind: "prism", Sides: 8, R: 6, H: 20, Walls: "wall", Roof: "slate"},
		{Kind: "lathe", Profile: "onion", Sides: 8, R: 4, Z: 20, H: 10, Stripes: []string{"gold", "copper"}},
	}}, {ID: "tent", Shapes: []config.ManualShape{
		{Kind: "pyramid", Size: [2]float64{4, 4}, At: [2]float64{10, 0}, H: 8, Roof: "copper"},
	}}}}
	bs, err := manualBuildings("x", mm, proj, nil)
	if err != nil || len(bs) != 2 {
		t.Fatalf("buildings %d, err %v", len(bs), err)
	}
	if len(bs[0].Roles) != len(bs[0].Polys) {
		t.Fatalf("roles %d for %d polygons", len(bs[0].Roles), len(bs[0].Polys))
	}
	part, plan := buildPart(bs[0], config.ModelConfig{}, copperRule{30, 0.4, 20, 0.5}, 1.5, 0.1, flatTerrain(30), 2)
	if part == nil || len(plan) == 0 {
		t.Fatal("no part or roof plan")
	}
	if part.BaseZDm != 300 || part.AnchorX != 0 || part.AnchorY != 0 {
		t.Fatalf("anchor %d,%d base %d, want 0,0 and 300 (prism ground)", part.AnchorX, part.AnchorY, part.BaseZDm)
	}
	count := map[pb.ModelRole]int{}
	for _, r := range part.Roles {
		count[pb.ModelRole(r)]++
	}
	// Prism: 8 quads (16) + octagon top (6) slate; onion 7 bands of 8 sides, the top band
	// triangles (8 × 6 quads × 2 + 8 = 104), half gold half copper.
	if count[pb.ModelRole_ROLE_WALL] != 16 || count[pb.ModelRole_ROLE_SLATE] != 6 ||
		count[pb.ModelRole_ROLE_GOLD] != 52 || count[pb.ModelRole_ROLE_COPPER] != 52 {
		t.Fatalf("roles %v", count)
	}
	top := int32(0)
	for i := 2; i < len(part.Positions); i += 3 {
		top = max(top, part.Positions[i])
	}
	if top != 300 {
		t.Fatalf("top %d dm, want 300 (z 20 + h 10, real heights)", top)
	}
	for i, s := range part.Surfaces {
		if pb.ModelRole(part.Roles[i]) == pb.ModelRole_ROLE_WALL && s != byte(pb.ModelSurface_SURFACE_WALL) {
			t.Fatalf("wall triangle %d on a roof surface", i)
		}
	}
	outward(t, part, 0, 0)
	tent, _ := buildPart(bs[1], config.ModelConfig{}, copperRule{30, 0.4, 20, 0.5}, 1.5, 0.1, flatTerrain(30), 2)
	if tent == nil || len(tent.Roles) != 4 || tent.AnchorX != 100 {
		t.Fatalf("tent part %+v", tent)
	}
	outward(t, tent, 10, 0)
}

// TestManualGableHip: both roofs close the box (no gaps: 2 slopes + 2 gable walls, 4 hips) and
// face outwards; the ridge follows the long side whatever the rotation.
func TestManualGableHip(t *testing.T) {
	proj := geo.NewProjection(55.75, 37.62)
	for _, kind := range []string{"gable", "hip"} {
		for _, rot := range []float64{0, 90, 33} {
			mm := &config.ManualModel{Origin: [2]float64{37.62, 55.75}, Rot: rot, Parts: []config.ManualPart{{Shapes: []config.ManualShape{
				{Kind: kind, Size: [2]float64{30, 12}, H: 10, Ridge: 5, Roof: "slate"},
			}}}}
			bs, err := manualBuildings("x", mm, proj, nil)
			if err != nil {
				t.Fatal(err)
			}
			part, _ := buildPart(bs[0], config.ModelConfig{}, copperRule{}, 1.5, 0.1, flatTerrain(0), 1)
			roofs, walls := 0, 0
			for _, r := range part.Roles {
				if pb.ModelRole(r) == pb.ModelRole_ROLE_SLATE {
					roofs++
				} else {
					walls++
				}
			}
			want := map[string][2]int{"gable": {4, 4*2 + 2}, "hip": {6, 8}}[kind]
			if roofs != want[0] || walls != want[1] {
				t.Fatalf("%s rot %.0f: roof %d wall %d triangles, want %v", kind, rot, roofs, walls, want)
			}
			outward(t, part, 0, 0)
		}
	}
}

func TestManualErrors(t *testing.T) {
	proj := geo.NewProjection(55.75, 37.62)
	for _, s := range []config.ManualShape{
		{Kind: "prism", H: 10},                                 // no footprint
		{Kind: "prism", Sides: 6, R: 3},                        // no height
		{Kind: "lathe", Sides: 6, R: 3, H: 4, Profile: "bulb"}, // unknown profile
		{Kind: "gable", Sides: 6, R: 3, H: 4},                  // gable needs a rectangle
		{Kind: "prism", Sides: 6, R: 3, H: 4, Roof: "marble"},  // unknown role
		{Kind: "prism", From: "missing", H: 4},                 // unknown Overture id
	} {
		mm := &config.ManualModel{Parts: []config.ManualPart{{Shapes: []config.ManualShape{s}}}}
		if _, err := manualBuildings("x", mm, proj, map[string][][]geo.Pt{}); err == nil {
			t.Fatalf("shape %+v: no error", s)
		}
	}
}

// TestRoofPlanOverlapEdge: a gable roof standing on a flat roof with its ends on the facade
// shares edges with it in the same direction; the plan keeps both whole (v7) instead of tracing
// one broken ring.
func TestRoofPlanOverlapEdge(t *testing.T) {
	proj := geo.NewProjection(55.75, 37.62)
	mm := &config.ManualModel{Origin: [2]float64{37.62, 55.75}, Parts: []config.ManualPart{{Shapes: []config.ManualShape{
		{Kind: "prism", Size: [2]float64{30, 12}, H: 10},
		{Kind: "gable", At: [2]float64{0, 3}, Size: [2]float64{30, 6}, Z: 10, H: 0.4, Ridge: 2},
	}}}}
	bs, _ := manualBuildings("x", mm, proj, nil)
	_, plan := buildPart(bs[0], config.ModelConfig{}, copperRule{}, 1.5, 0.1, flatTerrain(0), 1)
	area := 0.0
	for _, pp := range roofPlan(plan, 0, 0.3, 2) {
		area += planArea(pp)
	}
	if math.Abs(area-(360+180)) > 2 {
		t.Fatalf("plan area %.1f, want 540 (flat roof 360 + gable 180)", area)
	}
}

// TestManualHoles: a `from` prism with `holes` keeps its courtyard: walls face into it, the
// roof plan leaves it open, and without `holes` the courtyard is filled.
func TestManualHoles(t *testing.T) {
	proj := geo.NewProjection(55.75, 37.62)
	sq := func(c, w float64) []geo.Pt {
		return []geo.Pt{{X: c - w, Y: c - w}, {X: c + w, Y: c - w}, {X: c + w, Y: c + w}, {X: c - w, Y: c + w}}
	}
	from := map[string][][]geo.Pt{"b": {sq(0, 20), geo.Orient(sq(0, 10), false)}}
	for _, holes := range []bool{true, false} {
		mm := &config.ManualModel{Origin: [2]float64{37.62, 55.75}, Parts: []config.ManualPart{{Shapes: []config.ManualShape{
			{Kind: "prism", From: "b", Holes: holes, H: 10, Roof: "slate"},
		}}}}
		bs, err := manualBuildings("x", mm, proj, from)
		if err != nil {
			t.Fatal(err)
		}
		part, plan := buildPart(bs[0], config.ModelConfig{}, copperRule{}, 1.5, 0.1, flatTerrain(0), 1)
		area := 0.0
		for _, pp := range roofPlan(plan, 0, 0.3, 2) {
			area += planArea(pp)
			for k := 1; k < len(pp.RingEnds); k++ {
				area -= 400 // planArea counts the outer ring only
			}
		}
		want := map[bool]float64{true: 1600 - 400, false: 1600}[holes]
		if math.Abs(area-want) > 1 {
			t.Fatalf("holes %v: plan area %.0f, want %.0f", holes, area, want)
		}
		walls := 0
		for _, r := range part.Roles {
			if pb.ModelRole(r) == pb.ModelRole_ROLE_WALL {
				walls++
			}
		}
		if want := map[bool]int{true: 16, false: 8}[holes]; walls != want {
			t.Fatalf("holes %v: %d wall triangles, want %d", holes, walls, want)
		}
	}
}
