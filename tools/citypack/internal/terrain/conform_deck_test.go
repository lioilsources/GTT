package terrain

import (
	"math"
	"testing"

	"citypack/internal/geo"
)

// Terrain under a deck stays its gap below it (specs/terrain.md v6); a ground road keeps its nodes.
func TestConformCapsTerrainUnderDeck(t *testing.T) {
	out := NewRaster(-80, -80, 8, 21, 21)
	road := Road{A: geo.Pt{X: -80, Y: 40}, B: geo.Pt{X: 80, Y: 40}, ZA: 30, ZB: 30, HalfWidthM: 7, Kept: true, Edge: 0}
	deck := Deck{A: geo.Pt{X: 0, Y: -80}, B: geo.Pt{X: 0, Y: 80}, ZA: 20, ZB: 20, GapA: 3, GapB: 3, HalfWidthM: 6}
	Conform(out, func(geo.Pt) float64 { return 25 }, func(geo.Pt) (float64, bool) { return 0, false }, []Road{road},
		ConformParams{SupportM: 8 * math.Sqrt2, MarginM: 2, BlendM: 24, Decks: []Deck{deck}})
	for y := -70.0; y <= 10; y += 3 {
		if z := out.Bilinear(geo.Pt{X: 0, Y: y}); z > 17+1e-9 {
			t.Fatalf("terrain at (0, %.0f) = %.2f under a deck at 20 (gap 3)", y, z)
		}
	}
	if z := out.Bilinear(geo.Pt{X: 0, Y: 40}); math.Abs(z-30) > 0.1 {
		t.Fatalf("the ground road over the deck reads %.2f, want 30", z)
	}
	if z := out.Bilinear(geo.Pt{X: -60, Y: -60}); z != 25 {
		t.Fatalf("terrain away from the deck = %.2f, want 25", z)
	}
}

// Two legs of a hairpin 16 m apart and 8 m apart in height: the fit leaves the nodes between
// them alone instead of pulling them far from both legs.
func TestConformFitHairpinStaysNearRoads(t *testing.T) {
	out := NewRaster(-80, -80, 8, 21, 21)
	legA := Road{A: geo.Pt{X: -60, Y: -8}, B: geo.Pt{X: 40, Y: -8}, ZA: 10, ZB: 14, HalfWidthM: 7, StripM: 4, Kept: true, Edge: 0, SA: 0}
	legB := Road{A: geo.Pt{X: 40, Y: 8}, B: geo.Pt{X: -60, Y: 8}, ZA: 22, ZB: 26, HalfWidthM: 7, StripM: 4, Kept: true, Edge: 0, SA: 116}
	Conform(out, func(geo.Pt) float64 { return 60 }, func(geo.Pt) (float64, bool) { return 0, false }, []Road{legA, legB},
		ConformParams{SupportM: 8 * math.Sqrt2, MarginM: 2, BlendM: 24, FitStepM: 2, FitPasses: 20})
	for x := -50.0; x <= 30; x += 2 {
		for y := -12.0; y <= 12; y += 2 {
			if z := out.Bilinear(geo.Pt{X: x, Y: y}); z < 9 || z > 27 {
				t.Fatalf("terrain between the hairpin legs at (%.0f, %.0f) = %.2f, want within the road heights", x, y, z)
			}
		}
	}
}
