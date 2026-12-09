package steps

import (
	"encoding/json"
	"fmt"
	"math"
	"sort"
	"strings"

	"citypack/internal/citygml"
	"citypack/internal/config"
	"citypack/internal/duck"
	"citypack/internal/geo"
)

// Hand-built landmark models (specs/models.md v7 "Ruční modely", source `manual`): parametric
// low-poly shapes from models.yaml become the same polygons a CityGML reader yields (Ground,
// Wall, Roof per shape), so buildPart welds, triangulates, seats them on the terrain and draws
// the roof plan exactly as for IPR, PLATEAU or NYC. One models.yaml part = one source building.

// lathe profiles: [scale of the footprint, height fraction] from the bottom up.
var latheProfiles = map[string][][2]float64{
	// Russian onion: a neck on the drum, the bulge wider than the drum, an ogee point.
	"onion": {{0.62, 0}, {0.9, 0.1}, {1, 0.25}, {0.93, 0.42}, {0.68, 0.6}, {0.36, 0.78}, {0.14, 0.92}, {0, 1}},
	// Hemisphere.
	"dome": {{1, 0}, {0.87, 0.5}, {0.64, 0.77}, {0.34, 0.94}, {0, 1}},
	// Helmet dome (Cathedral of Christ the Saviour): steep sides, a short point.
	"helmet": {{1, 0}, {0.97, 0.3}, {0.82, 0.6}, {0.5, 0.84}, {0.16, 0.96}, {0, 1}},
}

// manualBuildings turns one models.yaml `manual` block into source buildings in local metres.
// from holds the Overture footprints (local metres, CCW, open) by id.
func manualBuildings(id string, mm *config.ManualModel, proj geo.Projection, from map[string][][]geo.Pt) ([]*srcBuilding, error) {
	o := proj.Forward(mm.Origin[0], mm.Origin[1])
	cr, sr := math.Cos(mm.Rot*math.Pi/180), math.Sin(mm.Rot*math.Pi/180)
	frame := func(p [2]float64) geo.Pt {
		return geo.Pt{X: o.X + p[0]*cr - p[1]*sr, Y: o.Y + p[0]*sr + p[1]*cr}
	}
	var out []*srcBuilding
	for pi, mp := range mm.Parts {
		name := mp.ID
		if name == "" {
			name = fmt.Sprint(pi)
		}
		b := &srcBuilding{ID: "manual:" + id + ":" + name}
		for si, s := range mp.Shapes {
			ring, holes, err := shapeRing(s, frame, mm.Rot, from)
			if err != nil {
				return nil, fmt.Errorf("models %s part %s shape %d: %w", id, name, si, err)
			}
			g := len(b.Groups)
			b.Groups = append(b.Groups, citygml.Group{ID: fmt.Sprintf("%s/%d", name, si)})
			polys, roles, err := shapePolys(s, ring, holes, g)
			if err != nil {
				return nil, fmt.Errorf("models %s part %s shape %d: %w", id, name, si, err)
			}
			b.Polys, b.Roles = append(b.Polys, polys...), append(b.Roles, roles...)
		}
		if len(b.Polys) == 0 {
			return nil, fmt.Errorf("models %s part %s: no shapes", id, name)
		}
		var sx, sy float64
		n := 0
		for pass := 0; pass < 2 && n == 0; pass++ {
			for _, p := range b.Polys {
				if pass == 0 && p.Kind != citygml.Ground {
					continue
				}
				for _, v := range p.Rings[0] {
					sx, sy, n = sx+v.X, sy+v.Y, n+1
				}
			}
		}
		b.C = geo.Pt{X: sx / float64(n), Y: sy / float64(n)}
		out = append(out, b)
	}
	return out, nil
}

// shapeRing is the footprint of a shape in local metres, counter-clockwise, open, and with
// `holes` (a `from` prism only) the holes of the Overture ring, clockwise.
func shapeRing(s config.ManualShape, frame func([2]float64) geo.Pt, frameRot float64, from map[string][][]geo.Pt) ([]geo.Pt, [][]geo.Pt, error) {
	var r []geo.Pt
	var holes [][]geo.Pt
	rot := (frameRot + s.Rot) * math.Pi / 180
	c := frame(s.At)
	switch {
	case s.From != "":
		fr, ok := from[s.From]
		if !ok || len(fr) == 0 {
			return nil, nil, fmt.Errorf("no Overture building or part %q", s.From)
		}
		r = append(r, fr[0]...)
		if s.Simplify > 0 {
			r = simplifyRing(geo.OpenRing(r), s.Simplify)
		}
		if s.Holes && (s.Kind == "prism" || s.Kind == "") {
			for _, h := range fr[1:] {
				h = append([]geo.Pt(nil), h...)
				if s.Simplify > 0 {
					h = simplifyRing(geo.OpenRing(h), s.Simplify)
				}
				if h = geo.OpenRing(h); len(h) >= 3 && math.Abs(geo.SignedArea(h)) >= 1 {
					holes = append(holes, geo.Orient(h, false))
				}
			}
		}
	case len(s.Ring) > 0:
		for _, p := range s.Ring {
			r = append(r, frame(p))
		}
	case s.Size[0] > 0 && s.Size[1] > 0:
		w, d := s.Size[0]/2, s.Size[1]/2
		for _, q := range [][2]float64{{-w, -d}, {w, -d}, {w, d}, {-w, d}} {
			r = append(r, geo.Pt{X: c.X + q[0]*math.Cos(rot) - q[1]*math.Sin(rot), Y: c.Y + q[0]*math.Sin(rot) + q[1]*math.Cos(rot)})
		}
	case s.Sides >= 3 && s.R > 0:
		for i := 0; i < s.Sides; i++ {
			a := rot + 2*math.Pi*float64(i)/float64(s.Sides)
			r = append(r, geo.Pt{X: c.X + s.R*math.Cos(a), Y: c.Y + s.R*math.Sin(a)})
		}
	default:
		return nil, nil, fmt.Errorf("no footprint (from, ring, size or sides + r)")
	}
	r = geo.OpenRing(r)
	if len(r) < 3 || math.Abs(geo.SignedArea(r)) < 1e-6 {
		return nil, nil, fmt.Errorf("degenerate footprint")
	}
	if s.Scale > 0 && s.Scale != 1 {
		k := ringCentroid(r)
		for _, rr := range append([][]geo.Pt{r}, holes...) {
			for i := range rr {
				rr[i] = k.Add(rr[i].Sub(k).Mul(s.Scale))
			}
		}
	}
	return geo.Orient(r, true), holes, nil
}

func ringCentroid(r []geo.Pt) geo.Pt {
	var a, cx, cy float64
	for i := range r {
		p, q := r[i], r[(i+1)%len(r)]
		k := p.X*q.Y - q.X*p.Y
		a, cx, cy = a+k, cx+(p.X+q.X)*k, cy+(p.Y+q.Y)*k
	}
	return geo.Pt{X: cx / (3 * a), Y: cy / (3 * a)}
}

func roleOf(name, def string) (int8, error) {
	if name == "" {
		name = def
	}
	r, ok := roleNames[name]
	if !ok {
		return 0, fmt.Errorf("unknown role %q", name)
	}
	return int8(r), nil
}

// shapePolys emits the shape's polygons (exterior rings, CCW seen from outside) and their roles.
// A shape standing on the foot (z = 0) also gives its bottom as a Ground polygon.
func shapePolys(s config.ManualShape, ring []geo.Pt, holes [][]geo.Pt, group int) ([]citygml.Poly, []int8, error) {
	if s.H <= 0 {
		return nil, nil, fmt.Errorf("h must be > 0")
	}
	wall, err := roleOf(s.Walls, "wall")
	if err != nil {
		return nil, nil, err
	}
	roof, err := roleOf(s.Roof, "roof")
	if err != nil {
		return nil, nil, err
	}
	stripes := []int8{roof}
	if len(s.Stripes) > 0 {
		stripes = stripes[:0]
		for _, n := range s.Stripes {
			r, err := roleOf(n, "")
			if err != nil {
				return nil, nil, err
			}
			stripes = append(stripes, r)
		}
	}
	var polys []citygml.Poly
	var roles []int8
	add := func(k citygml.Kind, role int8, vs ...citygml.V3) {
		polys = append(polys, citygml.Poly{Kind: k, Group: group, Rings: [][]citygml.V3{vs}})
		roles = append(roles, role)
	}
	at := func(p geo.Pt, z float64) citygml.V3 { return citygml.V3{X: p.X, Y: p.Y, Z: z} }
	// lift is a ring at height z, reversed for a face seen from below.
	lift := func(r []geo.Pt, z float64, rev bool) []citygml.V3 {
		vs := make([]citygml.V3, len(r))
		for i, p := range r {
			if rev {
				p = r[len(r)-1-i]
			}
			vs[i] = at(p, z)
		}
		return vs
	}
	scaled := func(c geo.Pt, k float64) []geo.Pt {
		out := make([]geo.Pt, len(ring))
		for i, p := range ring {
			out[i] = c.Add(p.Sub(c).Mul(k))
		}
		return out
	}
	z0, z1 := s.Z, s.Z+s.H
	n := len(ring)
	if z0 <= 0 {
		g := citygml.Poly{Kind: citygml.Ground, Group: group, Rings: [][]citygml.V3{lift(ring, z0, true)}}
		for _, h := range holes {
			g.Rings = append(g.Rings, lift(h, z0, true))
		}
		polys, roles = append(polys, g), append(roles, -1)
	} else if s.Bottom {
		// v10: the underside of a shape above the foot (a statue's arms seen from below).
		add(citygml.Roof, roof, lift(ring, z0, true)...)
	}
	c := ringCentroid(ring)
	// band joins two scaled copies of the ring (frustum or lathe step); kind and roles per side.
	band := func(lo, hi []geo.Pt, zl, zh float64, kind citygml.Kind, role func(i int) int8) {
		for i := 0; i < n; i++ {
			j := (i + 1) % n
			a, b := at(lo[i], zl), at(lo[j], zl)
			cc, d := at(hi[j], zh), at(hi[i], zh)
			if hi[i].Dist(hi[j]) < 1e-6 {
				add(kind, role(i), a, b, d)
			} else {
				add(kind, role(i), a, b, cc, d)
			}
		}
	}
	flat := func(r []geo.Pt, z float64, role int8) {
		vs := make([]citygml.V3, len(r))
		for i, p := range r {
			vs[i] = at(p, z)
		}
		add(citygml.Roof, role, vs...)
	}
	stripe := func(i int) int8 { return stripes[i%len(stripes)] }
	switch s.Kind {
	case "prism", "":
		top := 1.0
		if s.Top > 0 {
			top = s.Top
		}
		if len(holes) > 0 {
			// Courtyards: walls facing into them, the roof with its holes (no frustum).
			band(ring, ring, z0, z1, citygml.Wall, func(int) int8 { return wall })
			top := citygml.Poly{Kind: citygml.Roof, Group: group, Rings: [][]citygml.V3{lift(ring, z1, false)}}
			for _, h := range holes {
				for i := range h {
					j := (i + 1) % len(h)
					add(citygml.Wall, wall, at(h[i], z0), at(h[j], z0), at(h[j], z1), at(h[i], z1))
				}
				top.Rings = append(top.Rings, lift(h, z1, false))
			}
			polys, roles = append(polys, top), append(roles, roof)
			break
		}
		hi := scaled(c, top)
		band(ring, hi, z0, z1, citygml.Wall, func(int) int8 { return wall })
		flat(hi, z1, roof)
	case "pyramid":
		if s.Top > 0 && s.Top < 1 {
			hi := scaled(c, s.Top)
			band(ring, hi, z0, z1, citygml.Roof, stripe)
			flat(hi, z1, roof)
		} else {
			band(ring, scaled(c, 0), z0, z1, citygml.Roof, stripe)
		}
	case "lathe":
		prof := s.Prof
		if len(prof) == 0 {
			var ok bool
			if prof, ok = latheProfiles[s.Profile]; !ok {
				return nil, nil, fmt.Errorf("unknown lathe profile %q", s.Profile)
			}
		}
		if len(prof) < 2 {
			return nil, nil, fmt.Errorf("lathe profile needs two steps")
		}
		for k := 0; k+1 < len(prof); k++ {
			lo, hi := scaled(c, prof[k][0]), scaled(c, prof[k+1][0])
			band(lo, hi, z0+prof[k][1]*s.H, z0+prof[k+1][1]*s.H, citygml.Roof, stripe)
		}
		if last := prof[len(prof)-1]; last[0] > 0 {
			flat(scaled(c, last[0]), z0+last[1]*s.H, stripes[0])
		}
	case "gable", "hip":
		if n != 4 {
			return nil, nil, fmt.Errorf("%s needs a rectangle (size)", s.Kind)
		}
		// The ridge runs along the longer side pair (the shorter with `across`): ring[0]→ring[1]
		// and ring[3]→ring[2].
		a0, a1, b1, b0 := ring[0], ring[1], ring[2], ring[3]
		if (a0.Dist(a1) < a0.Dist(b0)) != s.Across {
			a0, a1, b1, b0 = ring[1], ring[2], ring[3], ring[0]
		}
		zr := z1 + s.Ridge
		m0, m1 := a0.Add(b0).Mul(0.5), a1.Add(b1).Mul(0.5) // ridge ends over the short sides
		if s.Kind == "hip" {
			l, d := m0.Dist(m1), a0.Dist(b0)
			inset := math.Min(d/2, l/2)
			u := m1.Sub(m0).Mul(1 / l)
			m0, m1 = m0.Add(u.Mul(inset)), m1.Sub(u.Mul(inset))
		}
		// Walls: the long ones are rectangles; the short ones carry the gable triangle.
		add(citygml.Wall, wall, at(a0, z0), at(a1, z0), at(a1, z1), at(a0, z1))
		add(citygml.Wall, wall, at(b1, z0), at(b0, z0), at(b0, z1), at(b1, z1))
		if s.Kind == "gable" {
			add(citygml.Wall, wall, at(a1, z0), at(b1, z0), at(b1, z1), at(m1, zr), at(a1, z1))
			add(citygml.Wall, wall, at(b0, z0), at(a0, z0), at(a0, z1), at(m0, zr), at(b0, z1))
			add(citygml.Roof, roof, at(a0, z1), at(a1, z1), at(m1, zr), at(m0, zr))
			add(citygml.Roof, roof, at(b1, z1), at(b0, z1), at(m0, zr), at(m1, zr))
		} else {
			add(citygml.Wall, wall, at(a1, z0), at(b1, z0), at(b1, z1), at(a1, z1))
			add(citygml.Wall, wall, at(b0, z0), at(a0, z0), at(a0, z1), at(b0, z1))
			if m0.Dist(m1) > 1e-6 {
				add(citygml.Roof, roof, at(a0, z1), at(a1, z1), at(m1, zr), at(m0, zr))
				add(citygml.Roof, roof, at(b1, z1), at(b0, z1), at(m0, zr), at(m1, zr))
			} else {
				add(citygml.Roof, roof, at(a0, z1), at(a1, z1), at(m0, zr))
				add(citygml.Roof, roof, at(b1, z1), at(b0, z1), at(m0, zr))
			}
			add(citygml.Roof, roof, at(a1, z1), at(b1, z1), at(m1, zr))
			add(citygml.Roof, roof, at(b0, z1), at(a0, z1), at(m0, zr))
		}
	default:
		return nil, nil, fmt.Errorf("unknown kind %q", s.Kind)
	}
	return polys, roles, nil
}

// manualFootprints reads the outer ring of every Overture building or building_part named by a
// `from` (the largest polygon of a multipolygon), projected to local metres.
func (e *Env) manualFootprints(mf *config.ModelsFile) (map[string][][]geo.Pt, error) {
	var ids []string
	seen := map[string]bool{}
	for _, mc := range mf.Models {
		if mc.Manual == nil {
			continue
		}
		for _, p := range mc.Manual.Parts {
			for _, s := range p.Shapes {
				if s.From != "" && !seen[s.From] {
					seen[s.From] = true
					ids = append(ids, duck.Quote(s.From))
				}
			}
		}
	}
	out := map[string][][]geo.Pt{}
	if len(ids) == 0 {
		return out, nil
	}
	sort.Strings(ids)
	in := strings.Join(ids, ", ")
	rows, err := duck.Query("models manual footprints", "", fmt.Sprintf(
		"SELECT id, ST_AsGeoJSON(geometry) FROM read_parquet(%s) WHERE id IN (%s) UNION ALL SELECT id, ST_AsGeoJSON(geometry) FROM read_parquet(%s) WHERE id IN (%s)",
		duck.Quote(e.Raw("building")), in, duck.Quote(e.Raw("building_part")), in))
	if err != nil {
		return nil, err
	}
	for _, r := range rows {
		var g struct {
			Type        string          `json:"type"`
			Coordinates json.RawMessage `json:"coordinates"`
		}
		if err := json.Unmarshal([]byte(r[1]), &g); err != nil {
			return nil, fmt.Errorf("models manual %s: %w", r[0], err)
		}
		var polys [][][][2]float64
		switch g.Type {
		case "Polygon":
			var p [][][2]float64
			err = json.Unmarshal(g.Coordinates, &p)
			polys = append(polys, p)
		case "MultiPolygon":
			err = json.Unmarshal(g.Coordinates, &polys)
		default:
			err = fmt.Errorf("geometry %s", g.Type)
		}
		if err != nil {
			return nil, fmt.Errorf("models manual %s: %w", r[0], err)
		}
		var best [][]geo.Pt
		bestA := 0.0
		for _, p := range polys {
			var rings [][]geo.Pt
			for k, pr := range p {
				ring := make([]geo.Pt, len(pr))
				for i, ll := range pr {
					ring[i] = e.Proj.Forward(ll[0], ll[1])
				}
				rings = append(rings, geo.Orient(geo.OpenRing(ring), k == 0))
			}
			if len(rings) == 0 {
				continue
			}
			if a := math.Abs(geo.SignedArea(rings[0])); a > bestA {
				best, bestA = rings, a
			}
		}
		if best != nil {
			out[r[0]] = best
		}
	}
	for id := range seen {
		if out[id] == nil {
			return nil, fmt.Errorf("models manual: Overture building or part %s not in the raw layers", id)
		}
	}
	return out, nil
}
