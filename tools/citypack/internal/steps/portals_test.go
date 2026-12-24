package steps

import (
	"encoding/json"
	"testing"
)

// A tunnel between two connectors gets its own nodes at the portals: the approaches stay on the
// ground, the tunnel piece lies on layer -1 at both ends.
func TestTunnelPortals(t *testing.T) {
	const raw = `{"id":"s","class":"primary","connectors":[{"connector_id":"a","at":0},{"connector_id":"b","at":1}],
	"road_flags":[{"values":["is_tunnel"],"between":[0.3,0.7]}],"geom":{"coordinates":[[0,0],[1000,0]]}}`
	var s rawSegment
	if err := json.Unmarshal([]byte(raw), &s); err != nil {
		t.Fatal(err)
	}
	g := (&Env{}).buildGraph([]rawSegment{s})
	if len(g.edges) != 3 {
		t.Fatalf("%d edges, want 3", len(g.edges))
	}
	for i, want := range []struct {
		tunnel bool
		layer  int
	}{{false, 0}, {true, -1}, {false, 0}} {
		e := g.edges[i]
		if e.tunnel != want.tunnel || e.lf != want.layer || e.lt != want.layer {
			t.Errorf("edge %d: tunnel %v layers %d %d", i, e.tunnel, e.lf, e.lt)
		}
	}
	if g.edges[0].to != g.edges[1].from || g.edges[1].to != g.edges[2].from {
		t.Error("the pieces do not share their portal nodes")
	}
}

// Portals next to a connector or an end make no new node.
func TestPortalNearConnector(t *testing.T) {
	const raw = `{"id":"s","connectors":[{"connector_id":"a","at":0},{"connector_id":"c","at":0.5},{"connector_id":"b","at":1}],
	"road_flags":[{"values":["is_tunnel"],"between":[0.005,0.505]}]}`
	var s rawSegment
	if err := json.Unmarshal([]byte(raw), &s); err != nil {
		t.Fatal(err)
	}
	if p := s.portals(1000); len(p) != 0 {
		t.Errorf("portals %v, want none", p)
	}
}
