package steps

import (
	"testing"

	"citypack/internal/pb"
)

func TestRoadOverlap(t *testing.T) {
	road := func(y, z int32, bridge bool) *pb.Edge {
		return &pb.Edge{Points: []int32{0, y, 1000, y}, ZDm: []int32{z, z}, WidthM: 18, Bridge: bridge}
	}
	for _, c := range []struct {
		name  string
		other *pb.Edge
		over  int
	}{
		{"2 m higher over the centre line", road(80, 20, false), 10},
		{"1 m higher", road(80, 10, false), 0},
		{"beside it", road(100, 20, false), 0},
		{"a bridge above", road(80, 60, true), 0},
	} {
		g := &pb.Graph{Names: []string{""}, Edges: []*pb.Edge{road(0, 0, false), c.other}}
		if o := roadOverlap(g, 1.2); o.Over != c.over {
			t.Errorf("%s: %d samples under, want %d of %d", c.name, o.Over, c.over, o.Samples)
		}
	}
}
