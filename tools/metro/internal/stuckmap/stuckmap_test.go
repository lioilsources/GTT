package stuckmap

import (
	"bytes"
	"compress/gzip"
	"encoding/binary"
	"math"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

// --- a tiny protobuf encoder for test graphs (citypack.proto field numbers)

func tag(num, typ int) []byte { return binary.AppendUvarint(nil, uint64(num<<3|typ)) }

func lenField(num int, b []byte) []byte {
	out := tag(num, wireLen)
	out = binary.AppendUvarint(out, uint64(len(b)))
	return append(out, b...)
}

func varField(num int, v uint64) []byte { return binary.AppendUvarint(tag(num, wireVarint), v) }

func zz(v int64) uint64 { return uint64((v << 1) ^ (v >> 63)) }

// edgeBytes encodes an edge; points in metres, written as packed sint32 decimetres.
func edgeBytes(pts [][2]float64, name uint64, kept bool, width float32) []byte {
	var packed []byte
	for _, p := range pts {
		packed = binary.AppendUvarint(packed, zz(int64(math.Round(p[0]*10))))
		packed = binary.AppendUvarint(packed, zz(int64(math.Round(p[1]*10))))
	}
	var b []byte
	b = append(b, varField(1, 0)...) // from
	b = append(b, varField(2, 1)...) // to
	b = append(b, lenField(edgePoints, packed)...)
	b = append(b, varField(4, 3)...) // class
	b = append(b, varField(edgeName, name)...)
	if kept {
		b = append(b, varField(edgeKept, 1)...)
	}
	b = append(b, tag(edgeWidthM, wireFixed32)...)
	b = binary.LittleEndian.AppendUint32(b, math.Float32bits(width))
	return b
}

func testGraph() []byte {
	var g []byte
	g = append(g, lenField(1, append(varField(1, zz(0)), varField(2, zz(0))...))...) // a node, skipped
	g = append(g, lenField(graphEdges, edgeBytes([][2]float64{{-200, 0}, {0, 0}, {200, 0}}, 1, true, 12))...)
	g = append(g, lenField(graphEdges, edgeBytes([][2]float64{{0, -200}, {0, 200}}, 2, false, 4.5))...)
	for _, n := range []string{"", "Main Street", "Back Alley"} {
		g = append(g, lenField(graphNames, []byte(n))...)
	}
	return g
}

func TestDecodeGraph(t *testing.T) {
	g, err := DecodeGraph(testGraph())
	if err != nil {
		t.Fatal(err)
	}
	if len(g.Edges) != 2 || len(g.Names) != 3 {
		t.Fatalf("edges %d names %d", len(g.Edges), len(g.Names))
	}
	e := g.Edges[0]
	if e.Name != "Main Street" || !e.Kept || e.WidthM != 12 || len(e.Points) != 3 || e.Points[0] != [2]float64{-200, 0} {
		t.Fatalf("edge 0 %+v", e)
	}
	if g.Edges[1].Kept || g.Edges[1].Name != "Back Alley" || g.Edges[1].Points[1] != [2]float64{0, 200} {
		t.Fatalf("edge 1 %+v", g.Edges[1])
	}
	var z bytes.Buffer
	zw := gzip.NewWriter(&z)
	_, _ = zw.Write(testGraph())
	_ = zw.Close()
	if gz, err := DecodeGraph(z.Bytes()); err != nil || len(gz.Edges) != 2 || gz.Edges[1].Name != "Back Alley" {
		t.Fatalf("gzip graph: %v", err)
	}
	if _, err := DecodeGraph(testGraph()[:7]); err == nil {
		t.Fatal("truncated graph decoded")
	}
}

func TestNearestStreet(t *testing.T) {
	g, _ := DecodeGraph(testGraph())
	if n, d := g.NearestStreet(100, 8); n != "Main Street" || math.Abs(d-8) > 1e-9 {
		t.Fatalf("got %q %.2f", n, d)
	}
	if n, d := g.NearestStreet(3, 150); n != "Back Alley" || math.Abs(d-3) > 1e-9 {
		t.Fatalf("got %q %.2f", n, d)
	}
	if n, _ := (&Graph{}).NearestStreet(0, 0); n != "" {
		t.Fatal("empty graph has a street")
	}
}

const log = `{"t":100,"city":"tokyo","x":10,"y":10,"kind":"auto1"}
{"t":101,"city":"nyc","x":10,"y":10,"kind":"auto1"}

{"t":102,"city":"tokyo","x":20,"y":10,"kind":"auto2"}
{"t":103,"city":"tokyo","x":500,"y":-40,"kind":"button"}
{"t":104,"city":"tokyo","x":14,"y":16,"kind":"road"}
{"t":105,"city":"tokyo","x":60,"y":10,"kind":"auto1"}
{"t":99,"city":"tokyo","x":505,"y":-35,"kind":"auto1"}
`

func TestParseLogFiltersCity(t *testing.T) {
	ev, err := ParseLog(strings.NewReader(log), "tokyo")
	if err != nil {
		t.Fatal(err)
	}
	if len(ev) != 6 {
		t.Fatalf("got %d events", len(ev))
	}
	if _, err := ParseLog(strings.NewReader("{\"t\":1,\"city\":\"tokyo\"}\nnot json\n"), "tokyo"); err == nil ||
		!strings.Contains(err.Error(), "line 1") {
		t.Fatalf("missing kind not reported on line 1: %v", err)
	}
	if _, err := ParseLog(strings.NewReader("not json\n"), "tokyo"); err == nil || !strings.Contains(err.Error(), "line 1") {
		t.Fatalf("bad line not reported: %v", err)
	}
}

func TestClusters25m(t *testing.T) {
	ev, _ := ParseLog(strings.NewReader(log), "tokyo")
	cs := Clusters(ev, ClusterRadiusM)
	if len(cs) != 3 {
		t.Fatalf("got %d clusters", len(cs))
	}
	// worst first: 3 events round (14.7, 12); then 2 at (502.5, -37.5) (earliest t 99); then (60, 10)
	if cs[0].Count() != 3 || math.Abs(cs[0].X-44.0/3) > 1e-9 || math.Abs(cs[0].Y-12) > 1e-9 {
		t.Fatalf("cluster 0 %+v", cs[0])
	}
	if cs[0].Kinds["auto1"] != 1 || cs[0].Kinds["auto2"] != 1 || cs[0].Kinds["road"] != 1 || cs[0].First != 100 {
		t.Fatalf("cluster 0 kinds %+v first %d", cs[0].Kinds, cs[0].First)
	}
	if cs[1].Count() != 2 || cs[1].First != 99 || cs[2].Count() != 1 || cs[2].X != 60 {
		t.Fatalf("order %+v %+v", cs[1], cs[2])
	}
}

func TestLatLonInvertsTheCitypackProjection(t *testing.T) {
	o := Origin{Lat: 35.6812, Lon: 139.7671}
	lat, lon := o.LatLon(0, 0)
	if lat != o.Lat || lon != o.Lon {
		t.Fatal("origin moved")
	}
	lat, _ = o.LatLon(0, 1000)
	if d := (lat - o.Lat) * math.Pi / 180 * earthR; math.Abs(d-1000) > 1e-6 {
		t.Fatalf("1 km north = %.3f m", d)
	}
	_, lon = o.LatLon(1000, 0)
	if d := (lon - o.Lon) * math.Pi / 180 * math.Cos(o.Lat*math.Pi/180) * earthR; math.Abs(d-1000) > 1e-6 {
		t.Fatalf("1 km east = %.3f m", d)
	}
}

func testRoot(t *testing.T) string {
	root := t.TempDir()
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	write := func(rel, s string) {
		p := filepath.Join(root, rel)
		must(os.MkdirAll(filepath.Dir(p), 0o755))
		must(os.WriteFile(p, []byte(s), 0o644))
	}
	write("content/cities/tokyo/city.yaml", "id: tokyo\norigin: {lat: 35.6812, lon: 139.7671}   # comment\n")
	write("run/stuck.log", log)
	write("plans/progress.yaml", "items: []\ncounters:\n  tests: {total: 1, passing: 1, measured: null}\n  stuck: {per_10min: null, target: 1, measured: null}   # keep me\n")
	write("build/packs/tokyo/graph.pb", string(testGraph()))
	return root
}

func TestRunWritesMapTopListAndCounter(t *testing.T) {
	root := testRoot(t)
	now := time.Date(2026, 12, 4, 15, 30, 0, 0, time.Local)
	r, err := Run(root, "tokyo", Options{DriveMin: 20, Now: now})
	if err != nil {
		t.Fatal(err)
	}
	if r.Events != 6 || r.Clusters != 3 || len(r.Top) != 3 || !r.Counted || r.Per10 != 3 {
		t.Fatalf("result %+v", r)
	}
	if r.Top[0].Street != "Main Street" || r.Top[0].Rank != 1 || r.Top[0].Count != 3 {
		t.Fatalf("top %+v", r.Top[0])
	}
	svg, err := os.ReadFile(filepath.Join(root, "run", "stuckmap", "tokyo.svg"))
	if err != nil {
		t.Fatal(err)
	}
	s := string(svg)
	if !strings.HasPrefix(s, "<svg") || strings.Count(s, "<polyline") != 2 || strings.Count(s, `r="3"/>`) != 6 ||
		!strings.Contains(s, "<text") || !strings.HasSuffix(s, "</svg>\n") {
		t.Fatalf("svg:\n%s", s)
	}
	p, _ := os.ReadFile(filepath.Join(root, "plans", "progress.yaml"))
	if !strings.Contains(string(p), "  stuck: {per_10min: 3, target: 1, measured: 2026-12-04T15:30}   # keep me\n") {
		t.Fatalf("progress.yaml:\n%s", p)
	}
	rep := Report("tokyo", r)
	for _, want := range []string{"6 events in 3 spots", " 1.   3×", "Main Street", "auto1 1, auto2 1, road 1", "openstreetmap.org", "per 10 min of driving: 3.0"} {
		if !strings.Contains(rep, want) {
			t.Fatalf("report misses %q:\n%s", want, rep)
		}
	}
}

func TestRunWithoutGraphOrCounter(t *testing.T) {
	root := testRoot(t)
	if err := os.Remove(filepath.Join(root, "build", "packs", "tokyo", "graph.pb")); err != nil {
		t.Fatal(err)
	}
	out := filepath.Join(root, "map.svg")
	r, err := Run(root, "tokyo", Options{Out: out})
	if err != nil {
		t.Fatal(err)
	}
	if r.Counted || r.Top[0].Street != "" || r.SVG != out {
		t.Fatalf("result %+v", r)
	}
	if strings.Contains(Report("tokyo", r), "per 10 min") {
		t.Fatal("counter reported without --drive-min")
	}
	p, _ := os.ReadFile(filepath.Join(root, "plans", "progress.yaml"))
	if !strings.Contains(string(p), "per_10min: null") {
		t.Fatal("counter written without --drive-min")
	}
	if _, err := Run(root, "atlantis", Options{}); err == nil {
		t.Fatal("unknown city accepted")
	}
}

func TestSetCounterKeepsTarget(t *testing.T) {
	root := testRoot(t)
	p := filepath.Join(root, "plans", "progress.yaml")
	b, _ := os.ReadFile(p)
	_ = os.WriteFile(p, []byte(strings.Replace(string(b), "target: 1,", "target: 2,", 1)), 0o644)
	if err := SetCounter(root, 0.5, time.Date(2026, 1, 2, 3, 4, 0, 0, time.Local)); err != nil {
		t.Fatal(err)
	}
	b, _ = os.ReadFile(p)
	if !strings.Contains(string(b), "  stuck: {per_10min: 0.5, target: 2, measured: 2026-01-02T03:04}") {
		t.Fatalf("progress.yaml:\n%s", b)
	}
	_ = os.WriteFile(p, []byte("counters:\n"), 0o644)
	if err := SetCounter(root, 1, time.Now()); err == nil {
		t.Fatal("missing line accepted")
	}
}
