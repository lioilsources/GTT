package carmesh

import (
	"path/filepath"
	"strings"
	"testing"
)

func repoPack(t *testing.T) Pack {
	t.Helper()
	p, err := Load(filepath.Join("..", "..", "..", ".."))
	if err != nil {
		t.Fatal(err)
	}
	return p
}

func TestEveryCarHasAShape(t *testing.T) {
	p := repoPack(t)
	files, _ := filepath.Glob(filepath.Join("..", "..", "..", "..", "content", "cars", "*.json"))
	if len(files) == 0 || len(p.Cars) != len(files) {
		t.Fatalf("%d meshes for %d cars", len(p.Cars), len(files))
	}
	for id, m := range p.Cars {
		if m.Far == 0 || m.Far >= len(m.Q)/Stride || len(m.Q)%Stride != 0 || m.H < 1000 {
			t.Errorf("%s: far %d of %d, height %d", id, m.Far, len(m.Q)/Stride, m.H)
		}
	}
	// What makes them different: the double-decker towers over the cab, the cab over a sports car.
	if p.Cars["bus_marchmont"].H < 2*p.Cars["taxi_wexcombe"].H || p.Cars["taxi_wexcombe"].H < p.Cars["super_arrow"].H*5/4 {
		t.Error("heights of the double-decker, the cab and the sports car")
	}
}

// The faces of one solid and of a wheel point outwards (the light depends on it).
func TestNormalsPointOutwards(t *testing.T) {
	f := File{HeightScale: 2, WheelScale: 2, Near: 99, Far: 99, Traffic: []string{"w"}, Police: Use{Shape: "w"},
		Classes: map[string]string{"x": "w"},
		Shapes: map[string]Shape{"w": {
			Parts:  []Part{{C: "tyre", B: []float64{0.4, 0.8, 0.2, 0.9}, Z: [2]float64{1, 2}, Mirror: true}},
			Wheels: []Wheel{{X: 0.1, R: 0.3, Y: [2]float64{0.5, 0.9}}, {X: -0.5, R: 0.3, Y: [2]float64{-0.1, 0.1}, One: true, Slim: true}},
		}}}
	p, err := Compile(f, []carSpec{{"a", "x", 4, 2}}, map[string]bool{"tyre": true, "hub": true}, 2.5, 4, 2)
	if err != nil {
		t.Fatal(err)
	}
	q := p.Cars["a"].Q
	for i := 0; i < len(q); i += Stride {
		var c [3]float64
		for k := 0; k < 12; k++ {
			c[k%3] += float64(q[i+k]) / 4000
		}
		// Centre of the solid the face belongs to.
		var o [3]float64
		switch {
		case c[2] >= 2:
			o = [3]float64{0.6, 0.55, 3}
		case c[0] < -0.2:
			o = [3]float64{-0.5, 0, 0.6}
		default:
			o = [3]float64{0.1, 0.7, 0.6}
		}
		if c[1] < 0 && o[1] > 0 {
			o[1] = -o[1]
		}
		d := (c[0]-o[0])*5*float64(q[i+12]) + (c[1]-o[1])*2.5*float64(q[i+13]) + (c[2]-o[2])*float64(q[i+14])
		if d <= 0 {
			t.Errorf("quad %d at %v: normal %v points inwards", i/Stride, c, q[i+12:i+15])
		}
	}
}

func TestErrors(t *testing.T) {
	base := func() File {
		return File{HeightScale: 1, WheelScale: 1, Near: 9, Far: 9, Traffic: []string{"w"}, Police: Use{Shape: "w"},
			Classes: map[string]string{"x": "w"},
			Shapes:  map[string]Shape{"w": {Parts: []Part{{C: "paint", B: []float64{-1, 1, 1}, Z: [2]float64{0, 1}}}}}}
	}
	for want, change := range map[string]func(*File){
		"no shape":       func(f *File) { f.Classes = nil },
		"unknown car":    func(f *File) { f.Cars = map[string]Use{"b": {}} },
		"unknown shape":  func(f *File) { f.Police.Shape = "q" },
		"not in color":   func(f *File) { f.Police.Parts = []Part{{C: "nope", B: []float64{0, 1, 1}, Z: [2]float64{0, 1}}} },
		"collision box":  func(f *File) { f.Police.Parts = []Part{{C: "paint", B: []float64{0, 2, 1}, Z: [2]float64{0, 1}}} },
		"the budget is":  func(f *File) { f.Near = 3 },
		"inside out":     func(f *File) { f.Police.Parts = []Part{{C: "paint", B: []float64{1, 0, 1}, Z: [2]float64{0, 1}}} },
		"3 or 4 numbers": func(f *File) { f.Police.Parts = []Part{{C: "paint", B: []float64{1}, Z: [2]float64{0, 1}}} },
	} {
		f := base()
		change(&f)
		if _, err := Compile(f, []carSpec{{"a", "x", 4, 2}}, nil, 1, 4, 2); err == nil || !strings.Contains(err.Error(), want) {
			t.Errorf("want %q, got %v", want, err)
		}
	}
}
