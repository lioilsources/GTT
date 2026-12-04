// Package stuckmap reads the debug stuck.log (specs/flow.md "Měření zaseknutí"), clusters the stuck
// events of one city into 25 m spots, lists the ten worst and draws them over the city's road graph
// (build/packs/<city>/graph.pb) as an SVG map. With the driving time of the session it also fills
// counters.stuck in plans/progress.yaml.
package stuckmap

import (
	"bufio"
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"math"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"

	"gopkg.in/yaml.v3"
)

// ClusterRadiusM is the spot size of the top list (specs/flow.md: clusters of 25 m).
const ClusterRadiusM = 25.0

// TopN is how many worst spots the command lists.
const TopN = 10

// Kinds of a stuck event in the order the report lists them.
var Kinds = []string{"auto1", "auto2", "road", "button"}

// Event is one stuck.log line: {"t": unix_s, "city", "x", "y", "kind"}; x, y in metres of the
// city's local projection (y to the north).
type Event struct {
	T    int64   `json:"t"`
	City string  `json:"city"`
	X    float64 `json:"x"`
	Y    float64 `json:"y"`
	Kind string  `json:"kind"`
}

// ParseLog reads stuck.log lines and keeps the events of [city]. Empty lines are skipped; a line
// that is not a stuck event is an error with its line number.
func ParseLog(r io.Reader, city string) ([]Event, error) {
	var out []Event
	sc := bufio.NewScanner(r)
	n := 0
	for sc.Scan() {
		n++
		line := strings.TrimSpace(sc.Text())
		if line == "" {
			continue
		}
		var e Event
		if err := json.Unmarshal([]byte(line), &e); err != nil {
			return nil, fmt.Errorf("stuck.log line %d: %w", n, err)
		}
		if e.City == "" || e.Kind == "" {
			return nil, fmt.Errorf("stuck.log line %d: missing city or kind", n)
		}
		if e.City == city {
			out = append(out, e)
		}
	}
	return out, sc.Err()
}

// Cluster is one stuck spot: the events within ClusterRadiusM of its first event's running centre.
type Cluster struct {
	X, Y   float64 // centre (mean of the events), metres
	Events []Event
	Kinds  map[string]int
	First  int64 // earliest t
}

// Count is the number of stuck events at the spot.
func (c *Cluster) Count() int { return len(c.Events) }

// Clusters groups events greedily in log order: an event joins the nearest cluster whose centre is
// within [radius], else it starts a new one. The result is sorted worst first (count, then the
// earlier first event, then position) so the order is deterministic.
func Clusters(events []Event, radius float64) []*Cluster {
	var cs []*Cluster
	for _, e := range events {
		var best *Cluster
		bd := radius
		for _, c := range cs {
			if d := math.Hypot(e.X-c.X, e.Y-c.Y); d <= bd {
				best, bd = c, d
			}
		}
		if best == nil {
			best = &Cluster{Kinds: map[string]int{}, First: e.T}
			cs = append(cs, best)
		}
		n := float64(len(best.Events))
		best.X = (best.X*n + e.X) / (n + 1)
		best.Y = (best.Y*n + e.Y) / (n + 1)
		best.Events = append(best.Events, e)
		best.Kinds[e.Kind]++
		if e.T < best.First {
			best.First = e.T
		}
	}
	sort.SliceStable(cs, func(i, j int) bool {
		a, b := cs[i], cs[j]
		if a.Count() != b.Count() {
			return a.Count() > b.Count()
		}
		if a.First != b.First {
			return a.First < b.First
		}
		if a.X != b.X {
			return a.X < b.X
		}
		return a.Y < b.Y
	})
	return cs
}

// Origin is the city's projection origin (content/cities/<city>/city.yaml).
type Origin struct {
	Lat float64 `yaml:"lat"`
	Lon float64 `yaml:"lon"`
}

const earthR = 6371008.8 // same as tools/citypack/internal/geo

// LatLon converts local metres back to degrees (the local equirectangular projection of citypack).
func (o Origin) LatLon(x, y float64) (lat, lon float64) {
	cos0 := math.Cos(o.Lat * math.Pi / 180)
	return o.Lat + y/earthR*180/math.Pi, o.Lon + x/(cos0*earthR)*180/math.Pi
}

func loadOrigin(root, city string) (Origin, error) {
	b, err := os.ReadFile(filepath.Join(root, "content", "cities", city, "city.yaml"))
	if err != nil {
		return Origin{}, fmt.Errorf("unknown city %q: %w", city, err)
	}
	var c struct {
		Origin Origin `yaml:"origin"`
	}
	if err := yaml.Unmarshal(b, &c); err != nil {
		return Origin{}, err
	}
	return c.Origin, nil
}

// Spot is one line of the top list.
type Spot struct {
	Rank     int
	Count    int
	X, Y     float64
	Lat, Lon float64
	Street   string  // nearest named street, "" without a graph or a name
	StreetM  float64 // distance to that street's centre line
	Kinds    map[string]int
}

// Options of Run.
type Options struct {
	Log      string  // stuck.log path; default run/stuck.log
	Out      string  // SVG path; default run/stuckmap/<city>.svg
	DriveMin float64 // > 0: driving minutes of the logged session, fills counters.stuck
	Now      time.Time
}

// Result of Run.
type Result struct {
	Events   int
	Clusters int
	Top      []Spot
	SVG      string  // written map ("" when no graph was found)
	Per10    float64 // stuck events per 10 minutes of driving (only with DriveMin)
	Counted  bool    // Per10 was measured and written to counters.stuck
}

// Run reads the log, clusters the city's events, writes the SVG map and, with DriveMin, the
// counter. The road graph is optional: without build/packs/<city>/graph.pb the map shows only
// the points.
func Run(root, city string, o Options) (*Result, error) {
	if o.Log == "" {
		o.Log = filepath.Join(root, "run", "stuck.log")
	}
	if o.Out == "" {
		o.Out = filepath.Join(root, "run", "stuckmap", city+".svg")
	}
	origin, err := loadOrigin(root, city)
	if err != nil {
		return nil, err
	}
	f, err := os.Open(o.Log)
	if err != nil {
		return nil, err
	}
	events, err := ParseLog(f, city)
	f.Close()
	if err != nil {
		return nil, err
	}
	var g *Graph
	if b, err := os.ReadFile(filepath.Join(root, "build", "packs", city, "graph.pb")); err == nil {
		if g, err = DecodeGraph(b); err != nil {
			return nil, fmt.Errorf("graph.pb: %w", err)
		}
	}
	cs := Clusters(events, ClusterRadiusM)
	res := &Result{Events: len(events), Clusters: len(cs)}
	for i, c := range cs {
		if i == TopN {
			break
		}
		lat, lon := origin.LatLon(c.X, c.Y)
		s := Spot{Rank: i + 1, Count: c.Count(), X: c.X, Y: c.Y, Lat: lat, Lon: lon, Kinds: c.Kinds}
		if g != nil {
			s.Street, s.StreetM = g.NearestStreet(c.X, c.Y)
		}
		res.Top = append(res.Top, s)
	}
	if err := os.MkdirAll(filepath.Dir(o.Out), 0o755); err != nil {
		return nil, err
	}
	if err := os.WriteFile(o.Out, SVG(city, g, cs), 0o644); err != nil {
		return nil, err
	}
	res.SVG = o.Out
	if o.DriveMin > 0 {
		res.Per10 = math.Round(float64(len(events))*10/o.DriveMin*10) / 10
		if err := SetCounter(root, res.Per10, o.Now); err != nil {
			return nil, err
		}
		res.Counted = true
	}
	return res, nil
}

// Report formats the top list for the terminal.
func Report(city string, r *Result) string {
	var b strings.Builder
	fmt.Fprintf(&b, "stuckmap %s: %d events in %d spots (%.0f m)\n", city, r.Events, r.Clusters, ClusterRadiusM)
	for _, s := range r.Top {
		var kinds []string
		for _, k := range Kinds {
			if n := s.Kinds[k]; n > 0 {
				kinds = append(kinds, fmt.Sprintf("%s %d", k, n))
			}
		}
		street := "-"
		if s.Street != "" {
			street = fmt.Sprintf("%s (%.0f m)", s.Street, s.StreetM)
		}
		fmt.Fprintf(&b, "%2d. %3d×  x %.0f, y %.0f  %.5f, %.5f  %s  [%s]  https://www.openstreetmap.org/?mlat=%.5f&mlon=%.5f#map=19/%.5f/%.5f\n",
			s.Rank, s.Count, s.X, s.Y, s.Lat, s.Lon, street, strings.Join(kinds, ", "), s.Lat, s.Lon, s.Lat, s.Lon)
	}
	if r.SVG != "" {
		fmt.Fprintf(&b, "map: %s\n", r.SVG)
	}
	if r.Counted {
		fmt.Fprintf(&b, "per 10 min of driving: %.1f (counters.stuck in plans/progress.yaml)\n", r.Per10)
	}
	return b.String()
}

// CounterLine matches counters.stuck in plans/progress.yaml.
var counterLine = regexp.MustCompile(`(?m)^  stuck: \{[^}]*\}`)

// SetCounter writes counters.stuck {per_10min, target, measured} into plans/progress.yaml, keeping
// the target, comments and layout.
func SetCounter(root string, per10 float64, now time.Time) error {
	p := filepath.Join(root, "plans", "progress.yaml")
	b, err := os.ReadFile(p)
	if err != nil {
		return err
	}
	m := counterLine.Find(b)
	if m == nil {
		return fmt.Errorf("plans/progress.yaml: counters.stuck line not found")
	}
	target := "1"
	if t := regexp.MustCompile(`target: ([0-9.]+)`).FindSubmatch(m); t != nil {
		target = string(t[1])
	}
	line := fmt.Sprintf("  stuck: {per_10min: %s, target: %s, measured: %s}",
		strings.TrimSuffix(strings.TrimSuffix(fmt.Sprintf("%.1f", per10), "0"), "."), target, now.Format("2006-01-02T15:04"))
	return os.WriteFile(p, counterLine.ReplaceAll(b, []byte(line)), 0o644)
}

// SVG draws the road graph (kept roads dark, alleys light) and the stuck spots: every event a dot,
// every cluster a circle by its count, the top ten numbered. y is flipped (north up).
func SVG(city string, g *Graph, cs []*Cluster) []byte {
	minX, minY, maxX, maxY := math.Inf(1), math.Inf(1), math.Inf(-1), math.Inf(-1)
	grow := func(x, y float64) {
		minX, minY, maxX, maxY = math.Min(minX, x), math.Min(minY, y), math.Max(maxX, x), math.Max(maxY, y)
	}
	if g != nil {
		for _, e := range g.Edges {
			for _, p := range e.Points {
				grow(p[0], p[1])
			}
		}
	}
	for _, c := range cs {
		for _, e := range c.Events {
			grow(e.X, e.Y)
		}
	}
	if math.IsInf(minX, 1) {
		minX, minY, maxX, maxY = -100, -100, 100, 100
	}
	const pad = 50.0
	minX, minY, maxX, maxY = minX-pad, minY-pad, maxX+pad, maxY+pad
	w, h := maxX-minX, maxY-minY
	scale := 2000 / math.Max(w, h) // longer side 2000 px
	px := func(x, y float64) (float64, float64) { return (x - minX) * scale, (maxY - y) * scale }
	var b bytes.Buffer
	fmt.Fprintf(&b, `<svg xmlns="http://www.w3.org/2000/svg" width="%.0f" height="%.0f" viewBox="0 0 %.0f %.0f">`+"\n",
		w*scale, h*scale, w*scale, h*scale)
	fmt.Fprintf(&b, "<title>stuckmap %s</title>\n", city)
	b.WriteString(`<rect width="100%" height="100%" fill="#ece6da"/>` + "\n")
	if g != nil {
		for _, kept := range []bool{false, true} {
			col := "#c9c1b3"
			if kept {
				col = "#5a5a63"
			}
			fmt.Fprintf(&b, `<g fill="none" stroke="%s" stroke-linecap="round" stroke-linejoin="round">`+"\n", col)
			for _, e := range g.Edges {
				if e.Kept != kept || e.Tunnel || len(e.Points) < 2 {
					continue
				}
				b.WriteString(`<polyline stroke-width="`)
				fmt.Fprintf(&b, "%.1f", math.Max(1, float64(e.WidthM)*scale))
				b.WriteString(`" points="`)
				for i, p := range e.Points {
					x, y := px(p[0], p[1])
					if i > 0 {
						b.WriteByte(' ')
					}
					fmt.Fprintf(&b, "%.1f,%.1f", x, y)
				}
				b.WriteString("\"/>\n")
			}
			b.WriteString("</g>\n")
		}
	}
	b.WriteString(`<g fill="#d7263d" fill-opacity="0.8">` + "\n")
	for _, c := range cs {
		for _, e := range c.Events {
			x, y := px(e.X, e.Y)
			fmt.Fprintf(&b, `<circle cx="%.1f" cy="%.1f" r="3"/>`+"\n", x, y)
		}
	}
	b.WriteString("</g>\n")
	b.WriteString(`<g fill="#d7263d" fill-opacity="0.18" stroke="#d7263d" stroke-width="2">` + "\n")
	for _, c := range cs {
		x, y := px(c.X, c.Y)
		r := math.Max(ClusterRadiusM*scale, 10) * math.Sqrt(float64(c.Count()))
		fmt.Fprintf(&b, `<circle cx="%.1f" cy="%.1f" r="%.1f"><title>%d× (%.0f, %.0f)</title></circle>`+"\n", x, y, r, c.Count(), c.X, c.Y)
	}
	b.WriteString("</g>\n")
	b.WriteString(`<g font-family="sans-serif" font-size="22" font-weight="bold" fill="#1c1c22" stroke="#ffffff" stroke-width="4" paint-order="stroke">` + "\n")
	for i, c := range cs {
		if i == TopN {
			break
		}
		x, y := px(c.X, c.Y)
		fmt.Fprintf(&b, `<text x="%.1f" y="%.1f">%d</text>`+"\n", x+8, y-8, i+1)
	}
	b.WriteString("</g>\n</svg>\n")
	return b.Bytes()
}
