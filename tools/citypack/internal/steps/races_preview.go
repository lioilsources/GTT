package steps

import (
	"fmt"
	"log/slog"
	"math"
	"path/filepath"

	"citypack/internal/pb"

	"github.com/fogleman/gg"
)

// previewRaces draws every track of races.pb to preview/race_<id>.png for Ol1n's approval
// (Prompts/10 4.4): map around the track, the lap line with arrows, start line and grid,
// checkpoints and the landmark names near the track.
func previewRaces(p *PackData, dir string) error {
	if p.Races == nil {
		return nil
	}
	for _, r := range p.Races.Items {
		if err := previewRace(p, r, filepath.Join(dir, "race_"+r.Id+".png")); err != nil {
			return err
		}
	}
	return nil
}

func previewRace(p *PackData, r *pb.Race, out string) error {
	const margin, maxPx = 220.0, 1600.0
	minX, minY, maxX, maxY := math.Inf(1), math.Inf(1), math.Inf(-1), math.Inf(-1)
	for i := 0; i+1 < len(r.Points); i += 2 {
		x, y := float64(r.Points[i])/10, float64(r.Points[i+1])/10
		minX, maxX = math.Min(minX, x), math.Max(maxX, x)
		minY, maxY = math.Min(minY, y), math.Max(maxY, y)
	}
	minX, minY, maxX, maxY = minX-margin, minY-margin, maxX+margin, maxY+margin
	ppm := math.Min(1.0, maxPx/math.Max(maxX-minX, maxY-minY))
	w, h := int(math.Ceil((maxX-minX)*ppm)), int(math.Ceil((maxY-minY)*ppm))
	tx := func(x, y float64) (float64, float64) { return (x - minX) * ppm, (maxY - y) * ppm }
	in := func(x, y float64) bool { return x >= minX && x <= maxX && y >= minY && y <= maxY }
	dc := gg.NewContext(w, h)
	dc.SetHexColor("#efeae0")
	dc.Clear()
	for _, kind := range []pb.GroundKind{pb.GroundKind_PARK, pb.GroundKind_WATER} {
		dc.SetHexColor(groundColor[kind])
		for _, c := range p.Chunks {
			for _, m := range c.Ground {
				if m.Kind != kind {
					continue
				}
				for k := 0; k+2 < len(m.Indices); k += 3 {
					for v := 0; v < 3; v++ {
						i := int(m.Indices[k+v])
						dc.LineTo(tx(float64(m.Vertices[2*i])/10, float64(m.Vertices[2*i+1])/10))
					}
					dc.ClosePath()
					dc.Fill()
				}
			}
		}
	}
	for _, ed := range p.Graph.Edges {
		x0, y0 := float64(ed.Points[0])/10, float64(ed.Points[1])/10
		if !in(x0, y0) {
			continue
		}
		if ed.Kept {
			dc.SetHexColor("#a8a29a")
		} else {
			dc.SetHexColor("#d6d0c6")
		}
		dc.SetLineWidth(math.Max(1, float64(ed.WidthM)*ppm*0.5))
		for i := 0; i+1 < len(ed.Points); i += 2 {
			dc.LineTo(tx(float64(ed.Points[i])/10, float64(ed.Points[i+1])/10))
		}
		dc.Stroke()
	}
	// The lap: thick line, bridges darker, tunnels dashed, arrows every 250 m.
	dc.SetLineCapRound()
	dc.SetLineJoinRound()
	n := len(r.Points) / 2
	for i := 1; i < n; i++ {
		col, wd := "#e8401c", 5.0
		switch l := r.Layers[i]; {
		case l > 0:
			col = "#8a1d05"
		case l < 0:
			col, wd = "#e8a01c", 3.0
		}
		dc.SetHexColor(col)
		dc.SetLineWidth(wd)
		dc.MoveTo(tx(float64(r.Points[2*i-2])/10, float64(r.Points[2*i-1])/10))
		dc.LineTo(tx(float64(r.Points[2*i])/10, float64(r.Points[2*i+1])/10))
		dc.Stroke()
	}
	pts := make([][2]float64, n)
	for i := range pts {
		pts[i] = [2]float64{float64(r.Points[2*i]) / 10, float64(r.Points[2*i+1]) / 10}
	}
	s, next := 0.0, 125.0
	for i := 1; i < n; i++ {
		seg := math.Hypot(pts[i][0]-pts[i-1][0], pts[i][1]-pts[i-1][1])
		for seg > 0 && s+seg >= next {
			f := (next - s) / seg
			x, y := pts[i-1][0]+(pts[i][0]-pts[i-1][0])*f, pts[i-1][1]+(pts[i][1]-pts[i-1][1])*f
			a := math.Atan2(pts[i][1]-pts[i-1][1], pts[i][0]-pts[i-1][0])
			px, py := tx(x, y)
			dc.Push()
			dc.Translate(px, py)
			dc.Rotate(-a)
			dc.MoveTo(9, 0)
			dc.LineTo(-6, 6)
			dc.LineTo(-6, -6)
			dc.ClosePath()
			dc.SetHexColor("#ffffff")
			dc.Fill()
			dc.Pop()
			next += 250
		}
		s += seg
	}
	// Checkpoints (numbered every fifth), grid slots, staging point, start line.
	dc.SetFontFace(previewFont(11))
	for i, c := range r.Checkpoints {
		x, y := tx(float64(c.X)/10, float64(c.Y)/10)
		dc.SetHexColor("#1d4fd0")
		dc.DrawCircle(x, y, 4)
		dc.Fill()
		if i%5 == 0 {
			dc.SetHexColor("#1d4fd0")
			dc.DrawStringAnchored(fmt.Sprint(i), x+6, y-6, 0, 0)
		}
	}
	for _, g := range r.Grid {
		x, y := tx(float64(g.X)/10, float64(g.Y)/10)
		dc.SetHexColor("#000000")
		dc.DrawCircle(x, y, 3)
		dc.Fill()
	}
	if r.Staging != nil {
		x, y := tx(float64(r.Staging.X)/10, float64(r.Staging.Y)/10)
		dc.SetHexColor("#7b1fa2")
		dc.DrawRectangle(x-5, y-5, 10, 10)
		dc.Fill()
	}
	if len(r.Checkpoints) > 0 {
		c := r.Checkpoints[0]
		x, y := tx(float64(c.X)/10, float64(c.Y)/10)
		a := -float64(c.HeadingRad)
		dx, dy := -math.Sin(a)*14, math.Cos(a)*14
		dc.SetHexColor("#000000")
		dc.SetLineWidth(5)
		dc.DrawLine(x-dx, y-dy, x+dx, y+dy)
		dc.Stroke()
		dc.SetHexColor("#ffffff")
		dc.SetLineWidth(2)
		dc.DrawLine(x-dx, y-dy, x+dx, y+dy)
		dc.Stroke()
	}
	dc.SetFontFace(previewFont(14))
	for _, l := range p.Landmarks.Items {
		x, y := float64(l.X)/10, float64(l.Y)/10
		if !in(x, y) {
			continue
		}
		px, py := tx(x, y)
		dc.SetHexColor("#000000")
		dc.DrawCircle(px, py, 3.5)
		dc.Fill()
		dc.SetRGBA(1, 1, 1, 0.75)
		tw, th := dc.MeasureString(l.Name)
		dc.DrawRectangle(px+5, py-th/2-3, tw+4, th+6)
		dc.Fill()
		dc.SetHexColor("#111111")
		dc.DrawStringAnchored(l.Name, px+7, py, 0, 0.35)
	}
	legend(dc, fmt.Sprintf("%s · %s · %.2f km × %d laps · %d checkpoints · fp %08x", r.Id, r.Kind,
		float64(r.LengthDm)/1e4, r.Laps, len(r.Checkpoints), r.Fp),
		[]string{"track (dark: bridge, orange: tunnel)", "checkpoint", "grid slot", "staging point"},
		[]string{"#e8401c", "#1d4fd0", "#000000", "#7b1fa2"})
	slog.Info("preview race", "png", out)
	return dc.SavePNG(out)
}
