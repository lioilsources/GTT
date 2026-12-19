package steps

import (
	"fmt"
	"math"
	"strings"
	"testing"

	"citypack/internal/config"
	"citypack/internal/pb"
)

func raceTuning() config.RaceTuning {
	return config.RaceTuning{
		StageM: 250, TargetM: 7000, LapsMax: 5,
		LenM:       map[string][]float64{"short": {2000, 3500}, "eight": {3500, 6000}, "grand": {7000, 12000}},
		ViaSearchM: 150, CpEveryM: 150, CpTurnRad: 0.5, CpRadiusM: 15,
		GridLenM: 45, GridRowM: 8, GridWidthM: 6, GridTurnRad: 0.15, TurnMaxRad: 2.4,
	}
}

// gridGraph is a 3 × 3 grid of two-way streets "Row j" (west–east) and "Col i" (south–north),
// step metres apart; node (i, j) has index 3j + i.
func gridGraph(step float64) *pb.Graph {
	g := &pb.Graph{Names: []string{""}}
	name := func(n string) uint32 {
		for i, x := range g.Names {
			if x == n {
				return uint32(i)
			}
		}
		g.Names = append(g.Names, n)
		return uint32(len(g.Names) - 1)
	}
	for j := 0; j < 3; j++ {
		for i := 0; i < 3; i++ {
			g.Nodes = append(g.Nodes, &pb.Node{X: int32(float64(i) * step * 10), Y: int32(float64(j) * step * 10)})
		}
	}
	edge := func(a, b int, n string) {
		na, nb := g.Nodes[a], g.Nodes[b]
		g.Edges = append(g.Edges, &pb.Edge{From: uint32(a), To: uint32(b), Points: []int32{na.X, na.Y, nb.X, nb.Y},
			Class: pb.RoadClass_PRIMARY, Name: name(n), Lanes: 4, Kept: true, WidthM: 42})
	}
	for j := 0; j < 3; j++ {
		for i := 0; i < 2; i++ {
			edge(3*j+i, 3*j+i+1, fmt.Sprintf("Row %d", j))
		}
	}
	for i := 0; i < 3; i++ {
		for j := 0; j < 2; j++ {
			edge(3*j+i, 3*(j+1)+i, fmt.Sprintf("Col %d", i))
		}
	}
	return g
}

var classCost = []int{12, 8, 8, 9, 10, 10, 12, 14}

func TestBuildRaceSquare(t *testing.T) {
	g := gridGraph(400)
	rg := newRaceGraph(g, classCost)
	r := config.Race{ID: "square", Kind: "short", Start: config.Crossing{A: "Row 0", B: "Col 1"}, Via: []config.RacePoint{
		{Crossing: &config.Crossing{A: "Row 0", B: "Col 2"}}, {Crossing: &config.Crossing{A: "Row 2", B: "Col 2"}},
		{Crossing: &config.Crossing{A: "Row 2", B: "Col 0"}}, {Crossing: &config.Crossing{A: "Row 0", B: "Col 0"}},
	}}
	race, err := BuildRace(rg, &pb.Landmarks{}, r, raceTuning(), 8)
	if err != nil {
		t.Fatal(err)
	}
	if bad := CheckRace(g, race, raceTuning()); len(bad) > 0 {
		t.Fatalf("rules: %v", bad)
	}
	if race.LengthDm != 32000 || race.Laps != 2 || len(race.Edges) != 8 {
		t.Fatalf("length %d laps %d edges %d", race.LengthDm, race.Laps, len(race.Edges))
	}
	n := len(race.Points)
	if race.Points[0] != race.Points[n-2] || race.Points[1] != race.Points[n-1] {
		t.Fatal("lap is not closed")
	}
	// Checkpoint 0 at the line, one on every corner, no gap over cp_every_m.
	corners := map[uint32]bool{4000: false, 12000: false, 20000: false, 28000: false}
	prev := uint32(0)
	for i, c := range race.Checkpoints {
		if i == 0 && c.SDm != 0 {
			t.Fatal("checkpoint 0 is not the start line")
		}
		if _, ok := corners[c.SDm]; ok {
			corners[c.SDm] = true
		}
		if c.SDm-prev > 1500 {
			t.Fatalf("gap %d dm before checkpoint %d", c.SDm-prev, i)
		}
		prev = c.SDm
	}
	if race.LengthDm-prev > 1500 {
		t.Fatal("gap before the finish")
	}
	for s, ok := range corners {
		if !ok {
			t.Errorf("no checkpoint on the corner at %d dm", s)
		}
	}
	// Grid: row 0 is grid_row_m behind the line, columns lane_width / 2 to either side.
	if len(race.Grid) != 8 {
		t.Fatalf("grid %d", len(race.Grid))
	}
	g0, g1, g7 := race.Grid[0], race.Grid[1], race.Grid[7]
	if g0.X != 4000-80 || g0.Y != 40 || g1.Y != -40 || g7.X != 4000-320 {
		t.Fatalf("grid slots %v %v %v", g0, g1, g7)
	}
	if race.Staging.X != 4000-2500 || race.Staging.Y != 0 {
		t.Fatalf("staging %v", race.Staging)
	}
	if race.Fp != raceFingerprint(race.Edges) || race.Fp == 0 {
		t.Fatal("fingerprint")
	}
}

func TestRaceFingerprintFNV1a(t *testing.T) {
	// fnv1a32 of no bytes is the offset basis; of the edge 0 it is fnv1a32(00 00 00 00).
	if raceFingerprint(nil) != 0x811c9dc5 {
		t.Fatal("offset basis")
	}
	h := uint32(0x811c9dc5)
	for i := 0; i < 4; i++ {
		h = (h ^ 0) * 16777619
	}
	if raceFingerprint([]int32{0}) != h {
		t.Fatal("fnv1a32 over little-endian edge values")
	}
	if raceFingerprint([]int32{1, -2}) == raceFingerprint([]int32{-2, 1}) {
		t.Fatal("order must matter")
	}
}

// edgeBetween returns the directed edge value from node a to node b.
func edgeBetween(g *pb.Graph, a, b int) int32 {
	for i, ed := range g.Edges {
		if int(ed.From) == a && int(ed.To) == b {
			return int32(i)
		}
		if int(ed.From) == b && int(ed.To) == a {
			return int32(-i - 1)
		}
	}
	panic("no edge")
}

func raceThrough(g *pb.Graph, kind string, nodes ...int) *pb.Race {
	rg := newRaceGraph(g, classCost)
	var ds []int32
	for i := 1; i < len(nodes); i++ {
		v := edgeBetween(g, nodes[i-1], nodes[i])
		if v >= 0 {
			ds = append(ds, 2*v)
		} else {
			ds = append(ds, 2*(-v-1)+1)
		}
	}
	return raceFromEdges(rg, config.Race{ID: "t", Kind: kind}, ds, raceTuning(), 8)
}

func TestCheckRaceCrossings(t *testing.T) {
	g := gridGraph(500)
	// Figure eight through the centre (4): east loop, then west loop.
	eight := raceThrough(g, "eight", 1, 4, 5, 8, 7, 4, 3, 0, 1)
	if bad := CheckRace(g, eight, raceTuning()); len(bad) > 0 {
		t.Fatalf("eight: %v", bad)
	}
	// The same lap as a grand: wrong length and one crossing too many.
	eight.Kind = "grand"
	bad := strings.Join(CheckRace(g, eight, raceTuning()), "; ")
	if !strings.Contains(bad, "1 crossings, wants 0") || !strings.Contains(bad, "outside 7000") {
		t.Fatalf("grand: %s", bad)
	}
	// A U-turn on a node breaks turn_max_rad; a one-way driven backwards is refused.
	g.Edges[0].Oneway = -1
	back := raceThrough(g, "short", 0, 1, 4, 3, 0)
	bad = strings.Join(CheckRace(g, back, raceTuning()), "; ")
	if !strings.Contains(bad, "against its one-way") {
		t.Fatalf("one-way: %s", bad)
	}
	g.Edges[0].Oneway = 0
	uturn := raceThrough(g, "short", 0, 1, 2, 1, 4, 3, 0)
	if bad := strings.Join(CheckRace(g, uturn, raceTuning()), "; "); !strings.Contains(bad, "turn of 3.14") {
		t.Fatalf("u-turn: %s", bad)
	}
}

func TestLegAvoidsUsedEdgesAndSharpTurns(t *testing.T) {
	g := gridGraph(400)
	rg := newRaceGraph(g, classCost)
	// From node 1 arriving westwards from 2, the way back east is a U-turn: refused.
	prev := 2*edgeBetween(g, 1, 2) + 1 // 2 → 1
	path, err := rg.leg(1, prev, map[uint32]bool{2: true}, -1, map[int32]bool{}, 2.4, -1)
	if err != nil {
		t.Fatal(err)
	}
	for _, d := range path {
		if d == 2*edgeBetween(g, 1, 2) {
			t.Fatal("U-turn taken")
		}
	}
	if math.Abs(float64(len(path))) < 3 {
		t.Fatalf("path %v", path)
	}
}
