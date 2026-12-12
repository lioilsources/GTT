// Package carmesh compiles the 3D car shapes (content/car_shapes.yaml, specs/cars3d.md)
// into one ready quad list per car, so both clients only place, colour and light the same faces.
package carmesh

import (
	"encoding/json"
	"fmt"
	"math"
	"os"
	"path/filepath"
	"sort"
	"strings"

	"gopkg.in/yaml.v3"

	"metro/internal/repo"
)

// Stride is the number of integers per quad: four corners (x, y, z), the normal and the colour index.
const Stride = 16

// Part is one solid with a bottom and a top rectangle. Rectangles are [x0, x1, y] (both sides of the
// axis) or [x0, x1, y0, y1]; x in half lengths (front = 1), y in half widths (left = 1), z in metres.
type Part struct {
	C      string     `yaml:"c"`
	B      []float64  `yaml:"b"`
	T      []float64  `yaml:"t"`
	Z      [2]float64 `yaml:"z"`
	Mirror bool       `yaml:"mirror"`
	Near   bool       `yaml:"near"`
}

// Wheel is a wheel (pair) with its axis across the car.
type Wheel struct {
	X    float64    `yaml:"x"`
	R    float64    `yaml:"r"`
	Y    [2]float64 `yaml:"y"`
	One  bool       `yaml:"one"` // a single wheel, y as given
	Slim bool       `yaml:"slim"`
}

// Shape is a body: the parts of its base, then its own.
type Shape struct {
	Base   string  `yaml:"base"`
	Parts  []Part  `yaml:"parts"`
	Wheels []Wheel `yaml:"wheels"`
}

// Use picks the shape of a car with its own colours of named parts and extra parts.
type Use struct {
	Shape  string            `yaml:"shape"`
	Colors map[string]string `yaml:"colors"`
	Parts  []Part            `yaml:"parts"`
}

// File is content/car_shapes.yaml.
type File struct {
	HeightScale float64           `yaml:"height_scale"`
	WheelScale  float64           `yaml:"wheel_scale"`
	Near        int               `yaml:"max_quads"`
	Far         int               `yaml:"max_far_quads"`
	Colors      map[string]string `yaml:"colors"` // default colour of named parts
	Shapes      map[string]Shape  `yaml:"shapes"`
	Classes     map[string]string `yaml:"classes"`
	Cars        map[string]Use    `yaml:"cars"`
	Traffic     []string          `yaml:"traffic"`
	Police      Use               `yaml:"police"`
}

// Mesh is one compiled car: Far quads are drawn always, the rest only near the camera.
type Mesh struct {
	Far int     `json:"far"`
	H   int     `json:"h"` // height, 1/1000 m
	Q   []int32 `json:"q"`
}

// Pack is content/car_meshes.json. Corners: x, y in 1/1000 of the half length and width, z in
// 1/1000 game metres; normals in 1/100. Colour 0 is the paint of the car.
type Pack struct {
	Colors  []string        `json:"colors"`
	Cars    map[string]Mesh `json:"cars"`
	Traffic []Mesh          `json:"traffic"`
	Police  Mesh            `json:"police"`
}

type carSpec struct {
	ID     string  `json:"id"`
	Class  string  `json:"class"`
	Length float64 `json:"length_m"`
	Width  float64 `json:"width_m"`
}

// Load compiles the shapes of the repo for every car of content/cars, traffic and the patrol.
func Load(root string) (Pack, error) {
	var f File
	if err := readYAML(filepath.Join(root, repo.CarShapes), &f); err != nil {
		return Pack{}, err
	}
	var tn struct {
		CarScale float64 `yaml:"car_scale"`
		Traffic  struct {
			Length float64 `yaml:"car_length_m"`
			Width  float64 `yaml:"car_width_m"`
		} `yaml:"traffic"`
	}
	if err := readYAML(filepath.Join(root, repo.Tuning), &tn); err != nil {
		return Pack{}, err
	}
	var tokens struct {
		Color struct {
			CarShape map[string]any `json:"carShape"`
		} `json:"color"`
	}
	b, err := os.ReadFile(filepath.Join(root, repo.Tokens))
	if err != nil {
		return Pack{}, err
	}
	if err := json.Unmarshal(b, &tokens); err != nil {
		return Pack{}, err
	}
	files, _ := filepath.Glob(filepath.Join(root, repo.Cars, "*.json"))
	sort.Strings(files)
	var cars []carSpec
	for _, p := range files {
		b, err := os.ReadFile(p)
		if err != nil {
			return Pack{}, err
		}
		var c carSpec
		if err := json.Unmarshal(b, &c); err != nil {
			return Pack{}, fmt.Errorf("%s: %w", p, err)
		}
		cars = append(cars, c)
	}
	known := map[string]bool{}
	for k := range tokens.Color.CarShape {
		if !strings.HasPrefix(k, "$") {
			known[k] = true
		}
	}
	pk, err := Compile(f, cars, known, tn.CarScale, tn.Traffic.Length, tn.Traffic.Width)
	if err != nil {
		return Pack{}, fmt.Errorf("%s: %w", repo.CarShapes, err)
	}
	return pk, nil
}

// Check reports the problems of the shapes for `metro validate`.
func Check(root string) []error {
	if _, err := Load(root); err != nil {
		return []error{err}
	}
	return nil
}

// Compile turns the shapes into meshes; tokens are the keys of color.carShape.
func Compile(f File, cars []carSpec, tokens map[string]bool, scale, trafficL, trafficW float64) (Pack, error) {
	c := compiler{f: f, scale: scale, tokens: tokens, index: map[string]int{"paint": 0}, colors: []string{"paint"}}
	out := Pack{Cars: map[string]Mesh{}}
	ids := map[string]bool{}
	for _, s := range cars {
		ids[s.ID] = true
		use, ok := f.Cars[s.ID]
		if use.Shape == "" {
			use.Shape = f.Classes[s.Class]
		}
		if use.Shape == "" {
			return out, fmt.Errorf("car %s: no shape (class %s, own entry %v)", s.ID, s.Class, ok)
		}
		m, err := c.mesh(use, s.Length, s.Width)
		if err != nil {
			return out, fmt.Errorf("car %s: %w", s.ID, err)
		}
		out.Cars[s.ID] = m
	}
	for id := range f.Cars {
		if !ids[id] {
			return out, fmt.Errorf("cars: unknown car %s", id)
		}
	}
	if len(f.Traffic) == 0 {
		return out, fmt.Errorf("traffic: no shapes")
	}
	for _, s := range f.Traffic {
		m, err := c.mesh(Use{Shape: s}, trafficL, trafficW)
		if err != nil {
			return out, fmt.Errorf("traffic %s: %w", s, err)
		}
		out.Traffic = append(out.Traffic, m)
	}
	m, err := c.mesh(f.Police, trafficL, trafficW)
	if err != nil {
		return out, fmt.Errorf("police: %w", err)
	}
	out.Police = m
	out.Colors = c.colors
	return out, nil
}

type compiler struct {
	f      File
	scale  float64
	tokens map[string]bool
	index  map[string]int
	colors []string
}

func (c *compiler) colour(name string, own map[string]string) (int, error) {
	if v, ok := own[name]; ok {
		name = v
	} else if v, ok := c.f.Colors[name]; ok {
		name = v
	}
	if i, ok := c.index[name]; ok {
		return i, nil
	}
	if !c.tokens[name] {
		return 0, fmt.Errorf("colour %q is not in color.carShape of %s", name, repo.Tokens)
	}
	c.index[name] = len(c.colors)
	c.colors = append(c.colors, name)
	return c.index[name], nil
}

func (c *compiler) shape(name string, depth int) (Shape, error) {
	s, ok := c.f.Shapes[name]
	if !ok {
		return s, fmt.Errorf("unknown shape %q", name)
	}
	if s.Base == "" {
		return s, nil
	}
	if depth > 4 {
		return s, fmt.Errorf("shape %s: base chain too long", name)
	}
	b, err := c.shape(s.Base, depth+1)
	if err != nil {
		return s, err
	}
	out := Shape{Parts: append(append([]Part{}, b.Parts...), s.Parts...), Wheels: s.Wheels}
	if len(s.Wheels) == 0 {
		out.Wheels = b.Wheels
	}
	return out, nil
}

type vec [3]float64

type face struct {
	p    [4]vec
	col  int
	near bool
}

func rect(r []float64) (x0, x1, y0, y1 float64, err error) {
	switch len(r) {
	case 3:
		return r[0], r[1], -r[2], r[2], nil
	case 4:
		return r[0], r[1], r[2], r[3], nil
	}
	return 0, 0, 0, 0, fmt.Errorf("rectangle %v needs 3 or 4 numbers", r)
}

func (c *compiler) mesh(u Use, length, width float64) (Mesh, error) {
	sh, err := c.shape(u.Shape, 0)
	if err != nil {
		return Mesh{}, err
	}
	hl, hw, hs := length*c.scale/2, width*c.scale/2, c.f.HeightScale
	var faces []face
	for i, p := range append(append([]Part{}, sh.Parts...), u.Parts...) {
		col, err := c.colour(p.C, u.Colors)
		if err != nil {
			return Mesh{}, fmt.Errorf("part %d: %w", i, err)
		}
		if p.T == nil {
			p.T = p.B
		}
		x0, x1, y0, y1, err := rect(p.B)
		if err != nil {
			return Mesh{}, fmt.Errorf("part %d (%s): %w", i, p.C, err)
		}
		u0, u1, v0, v1, err := rect(p.T)
		if err != nil {
			return Mesh{}, fmt.Errorf("part %d (%s): %w", i, p.C, err)
		}
		if x0 >= x1 || y0 >= y1 || u0 > u1 || v0 > v1 || p.Z[0] >= p.Z[1] || p.Z[0] < 0 {
			return Mesh{}, fmt.Errorf("part %d (%s): empty or turned inside out", i, p.C)
		}
		for _, v := range []float64{x0, x1, y0, y1, u0, u1, v0, v1} {
			if math.Abs(v) > 1.06 {
				return Mesh{}, fmt.Errorf("part %d (%s): %g reaches out of the collision box", i, p.C, v)
			}
		}
		for s := 0; s < 2; s++ {
			if s == 1 {
				if !p.Mirror {
					break
				}
				y0, y1, v0, v1 = -y1, -y0, -v1, -v0
			}
			z0, z1 := p.Z[0]*hs, p.Z[1]*hs
			bt := [4]vec{{x0, y0, z0}, {x1, y0, z0}, {x1, y1, z0}, {x0, y1, z0}}
			tp := [4]vec{{u0, v0, z1}, {u1, v0, z1}, {u1, v1, z1}, {u0, v1, z1}}
			for k := 0; k < 4; k++ {
				j := (k + 1) & 3
				faces = append(faces, face{[4]vec{bt[k], bt[j], tp[j], tp[k]}, col, p.Near})
			}
			if u0 < u1 && v0 < v1 {
				faces = append(faces, face{tp, col, p.Near})
			}
			// The floor of the car: seen when the tank throws it over.
			if i == 0 {
				faces = append(faces, face{[4]vec{bt[0], bt[3], bt[2], bt[1]}, col, false})
			}
		}
	}
	for i, w := range sh.Wheels {
		tyre, err := c.colour("tyre", u.Colors)
		if err != nil {
			return Mesh{}, err
		}
		hub, err := c.colour("hub", u.Colors)
		if err != nil {
			return Mesh{}, err
		}
		if w.R <= 0 || w.Y[0] >= w.Y[1] {
			return Mesh{}, fmt.Errorf("wheel %d: empty", i)
		}
		faces = append(faces, c.wheel(w, hl, hs, tyre, hub, 1)...)
		if !w.One {
			faces = append(faces, c.wheel(w, hl, hs, tyre, hub, -1)...)
		}
	}
	sort.SliceStable(faces, func(a, b int) bool { return !faces[a].near && faces[b].near })
	m := Mesh{}
	top := 0.0
	for _, f := range faces {
		n, ok := normal(f.p, hl, hw)
		if !ok {
			continue
		}
		if !f.near {
			m.Far++
		}
		for _, p := range f.p {
			m.Q = append(m.Q, round(p[0]*1000), round(p[1]*1000), round(p[2]*1000))
			top = math.Max(top, p[2])
		}
		m.Q = append(m.Q, round(n[0]*100), round(n[1]*100), round(n[2]*100), int32(f.col))
	}
	m.H = int(round(top * 1000))
	if n := len(m.Q) / Stride; n > c.f.Near || m.Far > c.f.Far {
		return m, fmt.Errorf("%d quads (%d far), the budget is %d (%d far)", n, m.Far, c.f.Near, c.f.Far)
	}
	return m, nil
}

// wheel is an octagon drum: the treads below the arch, the outer face and the hub on it.
func (c *compiler) wheel(w Wheel, hl, hs float64, tyre, hub int, side float64) []face {
	r := w.R * c.f.WheelScale
	cz := w.R * c.f.WheelScale
	in, out := w.Y[0], w.Y[1]
	if side < 0 {
		in, out = -w.Y[0], -w.Y[1]
	}
	var ring [8]vec
	at := func(k int, rr, y float64) vec {
		a := (float64(k) + 0.5) * math.Pi / 4
		return vec{w.X + rr*math.Sin(a)/hl, y, cz - rr*math.Cos(a)}
	}
	for k := range ring {
		ring[k] = at(k, r, out)
	}
	var fs []face
	add := func(a, b, c, d vec, col int) {
		if side < 0 { // keep the outward winding on the mirrored side
			a, b, c, d = d, c, b, a
		}
		fs = append(fs, face{[4]vec{a, b, c, d}, col, true})
	}
	for k := 0; k < 8; k++ {
		if !w.Slim && k >= 2 && k <= 4 { // inside the arch
			continue
		}
		j := (k + 1) & 7
		add(ring[k], ring[j], at(j, r, in), at(k, r, in), tyre)
	}
	disc := func(y float64, s float64) {
		a, b := s, side
		q := func(i, j, k, l int) {
			p := [4]vec{at(i, r, y), at(j, r, y), at(k, r, y), at(l, r, y)}
			if a*b < 0 {
				p[0], p[1], p[2], p[3] = p[3], p[2], p[1], p[0]
			}
			fs = append(fs, face{p, tyre, true})
		}
		q(3, 2, 1, 0)
		q(7, 4, 3, 0)
		q(7, 6, 5, 4)
	}
	disc(out, 1)
	if w.One {
		disc(in, -1)
	}
	if !w.Slim {
		y := out + 0.012*side
		h := func(k int) vec { return at(2*k, r*0.55, y) }
		add(h(3), h(2), h(1), h(0), hub)
	}
	return fs
}

// normal of the quad in game metres, false for a degenerate one.
func normal(p [4]vec, hl, hw float64) (vec, bool) {
	d := func(a, b vec) vec { return vec{(b[0] - a[0]) * hl, (b[1] - a[1]) * hw, b[2] - a[2]} }
	a, b := d(p[0], p[2]), d(p[1], p[3])
	n := vec{a[1]*b[2] - a[2]*b[1], a[2]*b[0] - a[0]*b[2], a[0]*b[1] - a[1]*b[0]}
	l := math.Sqrt(n[0]*n[0] + n[1]*n[1] + n[2]*n[2])
	if l < 1e-6 {
		return n, false
	}
	return vec{n[0] / l, n[1] / l, n[2] / l}, true
}

func round(v float64) int32 { return int32(math.Round(v)) }

func readYAML(path string, v any) error {
	b, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	if err := yaml.Unmarshal(b, v); err != nil {
		return fmt.Errorf("%s: %w", path, err)
	}
	return nil
}
