package steps

import (
	"fmt"
	"log/slog"
	"math"
)

// validateDeckTerrain checks that the terrain never stands above a deck (specs/terrain.md v6):
// along the axis of every bridge, ramp and viaduct (not tunnels) the terrain is at most
// trench.max_m above the deck, except where a ground road can own the grid (within its corridor
// + trench.margin_m + two grid diagonals: a street beside or over the deck keeps its height).
// Terrain above the deck takes the car off it: the layer tracker keeps a car on the deck only
// within bridge_min_clear_m of its surface.
func (e *Env) validateDeckTerrain(p *PackData, t *packTerrain, ground *groundSegs, fail func(string, ...any)) {
	g := p.Graph
	tp := e.C.Tuning.Terrain.Pipeline
	diag := t.step * math.Sqrt2
	n, over, skipped, worst := 0, 0, 0, 0.0
	worstAt := ""
	for i, ed := range g.Edges {
		if ed.Tunnel || groundEdge(ed) {
			continue
		}
		pts, zs := EdgePts(ed), edgeZ(ed)
		if len(zs) != len(pts) {
			continue
		}
		for k := 1; k < len(pts); k++ {
			a, b := pts[k-1], pts[k]
			l := a.Dist(b)
			for s := 0.0; s < l; s += 4 {
				q := a.Add(b.Sub(a).Mul(s / l))
				z := zs[k-1] + (zs[k]-zs[k-1])*s/l
				tz, ok := t.at(q)
				if !ok {
					continue
				}
				if ground.ownedByOther(q, i, z, tp.Trench.MarginM+2*diag, -1) {
					skipped++
					continue
				}
				n++
				if d := tz - z; d > tp.Trench.MaxM {
					over++
					if d > worst {
						worst, worstAt = d, fmt.Sprintf("edge %d %q at (%.0f, %.0f)", i, g.Names[ed.Name], q.X, q.Y)
					}
				}
			}
		}
	}
	slog.Info("validate: terrain under decks", "samples", n, "beside_a_ground_road", skipped, "over_m", tp.Trench.MaxM, "count", over, "worst_m", fmt.Sprintf("%.2f", worst))
	if over > 0 {
		fail("%d deck samples have terrain more than %.1f m above the deck (worst %.1f m, %s)", over, tp.Trench.MaxM, worst, worstAt)
	}
}
