// Command racemap helps to write races.yaml (docs/citypack.md "Tratě závodů"). It reads the built
// pack in build/packs/<city> (run it from the repository root):
//
//	racemap <city> <landmark id | x,y> <radius m>   kept streets near a landmark or a point (m)
//	racemap <city> name:<street> 0                  every edge of a street: kept, one-way, lanes, ends
//	racemap <city> nodes:<street> 0                 crossings of a street with other kept streets
//	racemap <city> map:x0,y0,x1,y1 <px per m> <out.png>
//	                                                kept roads (blue two-way, orange one-way with
//	                                                arrows, violet bridge or tunnel), names, landmarks
package main

import (
	"fmt"
	"math"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"

	"citypack/internal/geo"
	"citypack/internal/pb"
	"citypack/internal/steps"

	"github.com/fogleman/gg"
)

func main() {
	city, lm := os.Args[1], os.Args[2]
	rad, _ := strconv.ParseFloat(os.Args[3], 64)
	dir := filepath.Join("build", "packs", city)
	g, ls := &pb.Graph{}, &pb.Landmarks{}
	must(steps.ReadPB(filepath.Join(dir, "graph.pb"), g))
	must(steps.ReadPB(filepath.Join(dir, "landmarks.pb"), ls))
	if strings.HasPrefix(lm, "map:") {
		var x0, y0, x1, y1 float64
		fmt.Sscanf(lm[4:], "%f,%f,%f,%f", &x0, &y0, &x1, &y1)
		ppm := rad
		w, h := int((x1-x0)*ppm), int((y1-y0)*ppm)
		dc := gg.NewContext(w, h)
		dc.SetHexColor("#ffffff")
		dc.Clear()
		tx := func(p geo.Pt) (float64, float64) { return (p.X - x0) * ppm, (y1 - p.Y) * ppm }
		for _, ed := range g.Edges {
			pts := steps.EdgePts(ed)
			switch {
			case !ed.Kept || ed.Stairs || ed.MicroOnly:
				dc.SetHexColor("#dddddd")
			case ed.LayerFrom != 0 || ed.LayerTo != 0:
				dc.SetHexColor("#aa00aa")
			case ed.Oneway != 0:
				dc.SetHexColor("#d04000")
			default:
				dc.SetHexColor("#2050c0")
			}
			dc.SetLineWidth(2)
			for _, p := range pts {
				dc.LineTo(tx(p))
			}
			dc.Stroke()
			if ed.Kept && ed.Oneway != 0 && len(pts) >= 2 {
				a, b := pts[0], pts[len(pts)-1]
				if ed.Oneway < 0 {
					a, b = b, a
				}
				m := a.Add(b.Sub(a).Mul(0.5))
				ang := math.Atan2(b.Y-a.Y, b.X-a.X)
				mx, my := tx(m)
				dc.Push()
				dc.Translate(mx, my)
				dc.Rotate(-ang)
				dc.MoveTo(5, 0)
				dc.LineTo(-3, 3)
				dc.LineTo(-3, -3)
				dc.ClosePath()
				dc.SetHexColor("#000000")
				dc.Fill()
				dc.Pop()
			}
		}
		seen := map[string]int{}
		for _, ed := range g.Edges {
			n := g.Names[ed.Name]
			pts := steps.EdgePts(ed)
			if !ed.Kept || n == "" || geo.PolylineLength(pts) < 60 || seen[n] > 2 {
				continue
			}
			m := pts[len(pts)/2]
			if m.X < x0 || m.X > x1 || m.Y < y0 || m.Y > y1 {
				continue
			}
			seen[n]++
			x, y := tx(m)
			dc.SetHexColor("#000000")
			dc.DrawString(n, x+2, y-2)
		}
		for _, l := range ls.Items {
			x, y := tx(geo.Pt{X: float64(l.X) / 10, Y: float64(l.Y) / 10})
			dc.SetHexColor("#00a000")
			dc.DrawCircle(x, y, 5)
			dc.Fill()
			dc.DrawString(l.Id, x+6, y+12)
		}
		must(dc.SavePNG(os.Args[4]))
		return
	}
	if strings.HasPrefix(lm, "nodes:") {
		want := lm[6:]
		names := map[uint32]map[string]bool{}
		for _, ed := range g.Edges {
			if !ed.Kept || ed.Stairs || ed.MicroOnly {
				continue
			}
			for _, n := range []uint32{ed.From, ed.To} {
				if names[n] == nil {
					names[n] = map[string]bool{}
				}
				names[n][g.Names[ed.Name]] = true
			}
		}
		var ns []int
		for n, m := range names {
			if m[want] && len(m) > 1 {
				ns = append(ns, int(n))
			}
		}
		sort.Ints(ns)
		for _, n := range ns {
			var o []string
			for k := range names[uint32(n)] {
				if k != want {
					o = append(o, k)
				}
			}
			sort.Strings(o)
			fmt.Printf("node %d at %d,%d: %s\n", n, g.Nodes[n].X/10, g.Nodes[n].Y/10, strings.Join(o, " | "))
		}
		return
	}
	if strings.HasPrefix(lm, "name:") {
		for i, ed := range g.Edges {
			if g.Names[ed.Name] == lm[5:] {
				pts := steps.EdgePts(ed)
				fmt.Printf("edge %d kept=%v ow=%d lanes=%d L=%d/%d %.0f,%.0f -> %.0f,%.0f\n", i, ed.Kept, ed.Oneway, ed.Lanes, ed.LayerFrom, ed.LayerTo, pts[0].X, pts[0].Y, pts[len(pts)-1].X, pts[len(pts)-1].Y)
			}
		}
		return
	}
	var p geo.Pt
	found := false
	for _, l := range ls.Items {
		if l.Id == lm {
			p, found = geo.Pt{X: float64(l.X) / 10, Y: float64(l.Y) / 10}, true
		}
	}
	if !found {
		fmt.Sscanf(lm, "%f,%f", &p.X, &p.Y)
	}
	type hit struct {
		name string
		d    float64
		info string
	}
	best := map[string]hit{}
	for _, ed := range g.Edges {
		if !ed.Kept || ed.Stairs || ed.MicroOnly {
			continue
		}
		pts := steps.EdgePts(ed)
		for j := 1; j < len(pts); j++ {
			q, _ := geo.ClosestOnSegment(p, pts[j-1], pts[j])
			d := q.Dist(p)
			n := g.Names[ed.Name]
			if h, ok := best[n]; d <= rad && (!ok || d < h.d) {
				_ = h
				dir := math.Atan2(pts[len(pts)-1].Y-pts[0].Y, pts[len(pts)-1].X-pts[0].X) * 180 / math.Pi
				best[n] = hit{n, d, fmt.Sprintf("ow=%d lanes=%d w=%.0f cls=%v L=%d/%d dir=%.0f", ed.Oneway, ed.Lanes, ed.WidthM, ed.Class, ed.LayerFrom, ed.LayerTo, dir)}
			}
		}
	}
	var hs []hit
	for _, h := range best {
		hs = append(hs, h)
	}
	sort.Slice(hs, func(i, j int) bool { return hs[i].d < hs[j].d })
	fmt.Printf("at %.0f,%.0f\n", p.X, p.Y)
	for _, h := range hs {
		fmt.Printf("%5.0f  %-40s %s\n", h.d, h.name, h.info)
	}
}

func must(err error) {
	if err != nil {
		panic(err)
	}
}
