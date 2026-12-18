package ghsl

import (
	"bytes"
	"encoding/binary"
	"math"
	"testing"

	"citypack/internal/geo"
)

func TestTilesForMumbai(t *testing.T) {
	got := TilesFor(72.79, 18.88, 72.84, 18.99)
	if len(got) != 1 || got[0] != (Tile{8, 26}) {
		t.Fatalf("tiles %v, want [R8_C26]", got)
	}
	if n := got[0].Name(); n != "GHS_BUILT_H_ANBH_E2018_GLOBE_R2023A_4326_3ss_V1_0_R8_C26" {
		t.Fatalf("name %s", n)
	}
	// A box across the tile edge at 19.0996° N needs the tile to the north too.
	if got := TilesFor(72.8, 19.05, 72.9, 19.15); len(got) != 2 || got[0] != (Tile{7, 26}) {
		t.Fatalf("tiles %v, want R7_C26 and R8_C26", got)
	}
}

type entry struct {
	tag, typ uint16
	vals     []uint32 // SHORT/LONG
	dbl      []float64
	ascii    string
}

// writeTIFF builds a little-endian classic TIFF; data is placed after the IFD.
func writeTIFF(ents []entry, blocks [][]byte, offTag, cntTag uint16) []byte {
	var out bytes.Buffer
	le := binary.LittleEndian
	out.Write([]byte("II"))
	_ = binary.Write(&out, le, uint16(42))
	_ = binary.Write(&out, le, uint32(8))
	n := len(ents) + 2
	ifdLen := 2 + 12*n + 4
	extra := bytes.Buffer{}
	extraBase := 8 + ifdLen
	// Blocks first in the extra area.
	var offs, cnts []uint32
	for _, b := range blocks {
		offs = append(offs, uint32(extraBase+extra.Len()))
		cnts = append(cnts, uint32(len(b)))
		extra.Write(b)
	}
	ents = append(ents, entry{tag: offTag, typ: 4, vals: offs}, entry{tag: cntTag, typ: 4, vals: cnts})
	// Tags sorted as the spec wants.
	for i := range ents {
		for j := i + 1; j < len(ents); j++ {
			if ents[j].tag < ents[i].tag {
				ents[i], ents[j] = ents[j], ents[i]
			}
		}
	}
	_ = binary.Write(&out, le, uint16(n))
	for _, e := range ents {
		_ = binary.Write(&out, le, e.tag)
		_ = binary.Write(&out, le, e.typ)
		var payload []byte
		switch {
		case e.dbl != nil:
			for _, v := range e.dbl {
				payload = le.AppendUint64(payload, math.Float64bits(v))
			}
			_ = binary.Write(&out, le, uint32(len(e.dbl)))
		case e.ascii != "":
			payload = append([]byte(e.ascii), 0)
			_ = binary.Write(&out, le, uint32(len(payload)))
		case e.typ == 3:
			for _, v := range e.vals {
				payload = le.AppendUint16(payload, uint16(v))
			}
			_ = binary.Write(&out, le, uint32(len(e.vals)))
		default:
			for _, v := range e.vals {
				payload = le.AppendUint32(payload, v)
			}
			_ = binary.Write(&out, le, uint32(len(e.vals)))
		}
		if len(payload) <= 4 {
			p := make([]byte, 4)
			copy(p, payload)
			out.Write(p)
		} else {
			_ = binary.Write(&out, le, uint32(extraBase+extra.Len()))
			extra.Write(payload)
		}
	}
	_ = binary.Write(&out, le, uint32(0))
	out.Write(extra.Bytes())
	return out.Bytes()
}

func geoTags(lon0, lat0, d float64) []entry {
	return []entry{
		{tag: tagPixelScale, typ: 12, dbl: []float64{d, d, 0}},
		{tag: tagTiepoint, typ: 12, dbl: []float64{0, 0, 0, lon0, lat0, 0}},
	}
}

// Float32 tiles of 2 × 2 over a 3 × 3 image (edge tiles padded), no compression, nodata −1.
func TestGeoTIFFFloatTiles(t *testing.T) {
	img := [][]float32{{1, 2, 3}, {4, -1, 6}, {7, 8, 9}}
	var blocks [][]byte
	for ty := 0; ty < 2; ty++ {
		for tx := 0; tx < 2; tx++ {
			var b []byte
			for r := 0; r < 2; r++ {
				for c := 0; c < 2; c++ {
					y, x := ty*2+r, tx*2+c
					v := float32(0)
					if y < 3 && x < 3 {
						v = img[y][x]
					}
					b = binary.LittleEndian.AppendUint32(b, math.Float32bits(v))
				}
			}
			blocks = append(blocks, b)
		}
	}
	ents := append([]entry{
		{tag: tagImageWidth, typ: 3, vals: []uint32{3}}, {tag: tagImageLength, typ: 3, vals: []uint32{3}},
		{tag: tagBitsPerSample, typ: 3, vals: []uint32{32}}, {tag: tagCompression, typ: 3, vals: []uint32{1}},
		{tag: tagTileWidth, typ: 3, vals: []uint32{2}}, {tag: tagTileLength, typ: 3, vals: []uint32{2}},
		{tag: tagSampleFormat, typ: 3, vals: []uint32{3}}, {tag: tagGDALNoData, typ: 2, ascii: "-1"},
	}, geoTags(70, 20, 0.5)...)
	data := writeTIFF(ents, blocks, tagTileOffsets, tagTileByteCounts)
	g, err := OpenGeoTIFF(bytes.NewReader(data))
	if err != nil {
		t.Fatal(err)
	}
	if g.W != 3 || g.H != 3 || g.Lon0 != 70 || g.Lat0 != 20 || g.DLon != 0.5 || !g.HasNoData {
		t.Fatalf("header %+v", g)
	}
	v, err := g.Window(1, 0, 3, 2) // last column is outside the image
	if err != nil {
		t.Fatal(err)
	}
	want := []float64{2, 3, math.NaN(), math.NaN(), 6, math.NaN()}
	for i, w := range want {
		if math.IsNaN(w) != math.IsNaN(float64(v[i])) || (!math.IsNaN(w) && float64(v[i]) != w) {
			t.Fatalf("window %v, want %v", v, want)
		}
	}
	r, err := cropTIFF(g, 70.6, 19.1, 70.9, 19.4) // cell (1, 1) plus a 2-cell margin = whole image
	if err != nil {
		t.Fatal(err)
	}
	if r.W != 3 || r.H != 3 || r.At(71.25, 18.75) != 9 {
		t.Fatalf("crop %+v", r)
	}
}

// Uint16 strips with the horizontal predictor (2 rows per strip).
func TestGeoTIFFStripsPredictor(t *testing.T) {
	img := [][]uint16{{10, 12, 15}, {5, 5, 9}, {100, 90, 80}}
	var blocks [][]byte
	for s := 0; s < 2; s++ {
		var b []byte
		for r := s * 2; r < min(3, s*2+2); r++ {
			prev := uint16(0)
			for c := 0; c < 3; c++ {
				b = binary.LittleEndian.AppendUint16(b, img[r][c]-prev)
				prev = img[r][c]
			}
		}
		blocks = append(blocks, b)
	}
	ents := append([]entry{
		{tag: tagImageWidth, typ: 3, vals: []uint32{3}}, {tag: tagImageLength, typ: 3, vals: []uint32{3}},
		{tag: tagBitsPerSample, typ: 3, vals: []uint32{16}}, {tag: tagCompression, typ: 3, vals: []uint32{1}},
		{tag: tagRowsPerStrip, typ: 3, vals: []uint32{2}}, {tag: tagPredictor, typ: 3, vals: []uint32{2}},
	}, geoTags(0, 0, 1)...)
	g, err := OpenGeoTIFF(bytes.NewReader(writeTIFF(ents, blocks, tagStripOffsets, tagStripByteCounts)))
	if err != nil {
		t.Fatal(err)
	}
	v, err := g.Window(0, 0, 3, 3)
	if err != nil {
		t.Fatal(err)
	}
	for r := 0; r < 3; r++ {
		for c := 0; c < 3; c++ {
			if v[r*3+c] != float32(img[r][c]) {
				t.Fatalf("pixel %d,%d = %v, want %d", c, r, v[r*3+c], img[r][c])
			}
		}
	}
}

func sq(x0, y0, x1, y1 float64) [][]geo.Pt {
	return [][]geo.Pt{{{X: x0, Y: y0}, {X: x1, Y: y0}, {X: x1, Y: y1}, {X: x0, Y: y1}}}
}

func TestFootprintHeight(t *testing.T) {
	// Raster of 100 m cells around the origin: 4 × 4, NaN at (3, 3), zero (no buildings) in row 3.
	p := geo.NewProjection(0, 0)
	d := 100 / (geo.EarthR * math.Pi / 180)
	r := &Raster{Lon0: -2 * d, Lat0: 2 * d, DLon: d, DLat: d, W: 4, H: 4, V: []float32{
		10, 20, 30, 40,
		11, 21, 31, 41,
		12, 22, 32, 42,
		0, 0, 0, float32(math.NaN()),
	}}
	// Big footprint covering the centres of cells (1,1), (2,1), (1,2), (2,2): mean 26.5.
	big := Footprint{Polys: [][][]geo.Pt{sq(-120, -120, 120, 120)}, In: geo.Pt{}}
	if h, ok := r.Height(big, p); !ok || math.Abs(h-26.5) > 1e-6 {
		t.Fatalf("big footprint %v %v, want 26.5", h, ok)
	}
	// A hole over cell (1,1)'s centre (−50, 50) drops it.
	holed := Footprint{Polys: [][][]geo.Pt{append(sq(-120, -120, 120, 120), sq(-60, 40, -40, 60)[0])}}
	if h, _ := r.Height(holed, p); math.Abs(h-(31+22+32)/3.0) > 1e-6 {
		t.Fatalf("holed footprint %v", h)
	}
	// Small footprint without a cell centre: the cell under the inner point.
	small := Footprint{Polys: [][][]geo.Pt{sq(10, 10, 20, 20)}, In: geo.Pt{X: 15, Y: 15}}
	if h, ok := r.Height(small, p); !ok || h != 31 {
		t.Fatalf("small footprint %v %v, want 31", h, ok)
	}
	// In an unbuilt cell (row 3): mean of the built neighbours.
	edge := Footprint{Polys: [][][]geo.Pt{sq(-5, -160, 5, -150)}, In: geo.Pt{X: 0, Y: -155}}
	// Cell (2, 3) is unbuilt; built neighbours are only row 2: 22, 32, 42.
	if h, ok := r.Height(edge, p); !ok || math.Abs(h-32) > 1e-6 {
		t.Fatalf("edge footprint %v %v, want 32", h, ok)
	}
	// Outside the raster: no height.
	far := Footprint{Polys: [][][]geo.Pt{sq(1000, 1000, 1010, 1010)}, In: geo.Pt{X: 1005, Y: 1005}}
	if _, ok := r.Height(far, p); ok {
		t.Fatal("footprint outside the raster got a height")
	}
}

func TestMosaic(t *testing.T) {
	a := &Raster{Lon0: 0, Lat0: 2, DLon: 1, DLat: 1, W: 2, H: 1, V: []float32{1, 2}}
	b := &Raster{Lon0: 0, Lat0: 1, DLon: 1, DLat: 1, W: 2, H: 1, V: []float32{3, 4}}
	m := mosaic(a, b)
	if m.W != 2 || m.H != 2 || m.At(0.5, 1.5) != 1 || m.At(1.5, 0.5) != 4 {
		t.Fatalf("mosaic %+v", m)
	}
}
