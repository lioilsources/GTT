package ghsl

import (
	"bytes"
	"compress/zlib"
	"encoding/binary"
	"errors"
	"fmt"
	"io"
	"math"
	"strconv"
	"strings"

	"golang.org/x/image/tiff/lzw"
)

// TIFF tags the reader needs.
const (
	tagImageWidth      = 256
	tagImageLength     = 257
	tagBitsPerSample   = 258
	tagCompression     = 259
	tagStripOffsets    = 273
	tagSamplesPerPixel = 277
	tagRowsPerStrip    = 278
	tagStripByteCounts = 279
	tagPlanarConfig    = 284
	tagPredictor       = 317
	tagTileWidth       = 322
	tagTileLength      = 323
	tagTileOffsets     = 324
	tagTileByteCounts  = 325
	tagSampleFormat    = 339
	tagPixelScale      = 33550
	tagTiepoint        = 33922
	tagGDALNoData      = 42113
)

// GeoTIFF is a single-band GeoTIFF (classic or BigTIFF) in a geographic CRS, read lazily by
// window. Only what GHSL rasters use is supported: strips or tiles, no compression, LZW or Deflate, horizontal or
// floating-point predictor, 8/16/32-bit integers and 32-bit floats.
type GeoTIFF struct {
	r                io.ReaderAt
	bo               binary.ByteOrder
	big              bool // BigTIFF: 8-byte offsets and counts, 20-byte IFD entries
	W, H             int
	bits, format     int // bits per sample; sample format 1 uint, 2 int, 3 float
	compression      int
	predictor        int
	blockW, blockH   int // tile size, or image width × rows per strip
	offsets, lengths []uint64
	// Lon0, Lat0: top-left corner of pixel (0, 0); DLon, DLat: pixel size in degrees (DLat > 0,
	// rows run south).
	Lon0, Lat0, DLon, DLat float64
	NoData                 float64
	HasNoData              bool
}

// OpenGeoTIFF reads the header and the first IFD.
func OpenGeoTIFF(r io.ReaderAt) (*GeoTIFF, error) {
	hdr := make([]byte, 16)
	if _, err := r.ReadAt(hdr, 0); err != nil {
		return nil, err
	}
	g := &GeoTIFF{r: r, compression: 1, predictor: 1, format: 1}
	switch string(hdr[:2]) {
	case "II":
		g.bo = binary.LittleEndian
	case "MM":
		g.bo = binary.BigEndian
	default:
		return nil, errors.New("not a TIFF")
	}
	var ifd int64
	switch g.bo.Uint16(hdr[2:]) {
	case 42:
		ifd = int64(g.bo.Uint32(hdr[4:]))
	case 43:
		g.big = true
		ifd = int64(g.bo.Uint64(hdr[8:]))
	default:
		return nil, errors.New("not a TIFF")
	}
	cntSize, entSize := 2, 12
	if g.big {
		cntSize, entSize = 8, 20
	}
	nb := make([]byte, cntSize)
	if _, err := r.ReadAt(nb, ifd); err != nil {
		return nil, err
	}
	var n int
	if g.big {
		n = int(g.bo.Uint64(nb))
	} else {
		n = int(g.bo.Uint16(nb))
	}
	ents := make([]byte, entSize*n)
	if _, err := r.ReadAt(ents, ifd+int64(cntSize)); err != nil {
		return nil, err
	}
	samples, planar, rowsPerStrip := 1, 1, 0
	var scale, tie []float64
	for i := 0; i < n; i++ {
		e := ents[entSize*i : entSize*(i+1)]
		tag := int(g.bo.Uint16(e))
		vals, err := g.values(e)
		if err != nil {
			return nil, fmt.Errorf("tag %d: %w", tag, err)
		}
		first := 0.0
		if len(vals) > 0 {
			first = vals[0]
		}
		switch tag {
		case tagImageWidth:
			g.W = int(first)
		case tagImageLength:
			g.H = int(first)
		case tagBitsPerSample:
			g.bits = int(first)
		case tagCompression:
			g.compression = int(first)
		case tagSamplesPerPixel:
			samples = int(first)
		case tagRowsPerStrip:
			rowsPerStrip = int(first)
		case tagPlanarConfig:
			planar = int(first)
		case tagPredictor:
			g.predictor = int(first)
		case tagTileWidth:
			g.blockW = int(first)
		case tagTileLength:
			g.blockH = int(first)
		case tagStripOffsets, tagTileOffsets:
			g.offsets = toU64(vals)
		case tagStripByteCounts, tagTileByteCounts:
			g.lengths = toU64(vals)
		case tagSampleFormat:
			g.format = int(first)
		case tagPixelScale:
			scale = vals
		case tagTiepoint:
			tie = vals
		case tagGDALNoData:
			s, err := g.ascii(e)
			if err != nil {
				return nil, err
			}
			if v, err := strconv.ParseFloat(strings.TrimSpace(strings.TrimRight(s, "\x00")), 64); err == nil {
				g.NoData, g.HasNoData = v, true
			}
		}
	}
	if samples != 1 && planar != 2 {
		return nil, fmt.Errorf("%d samples per pixel, want 1", samples)
	}
	if g.blockW == 0 {
		if rowsPerStrip == 0 || rowsPerStrip > g.H {
			rowsPerStrip = g.H
		}
		g.blockW, g.blockH = g.W, rowsPerStrip
	}
	if len(scale) < 2 || len(tie) < 6 {
		return nil, errors.New("no GeoTIFF pixel scale or tie point")
	}
	g.DLon, g.DLat = scale[0], scale[1]
	g.Lon0 = tie[3] - tie[0]*g.DLon
	g.Lat0 = tie[4] + tie[1]*g.DLat
	switch {
	case g.format == 3 && g.bits == 32, g.format != 3 && (g.bits == 8 || g.bits == 16 || g.bits == 32):
	default:
		return nil, fmt.Errorf("sample format %d with %d bits not supported", g.format, g.bits)
	}
	switch g.compression {
	case 1, 5, 8, 32946:
	default:
		return nil, fmt.Errorf("compression %d not supported", g.compression)
	}
	bx := (g.W + g.blockW - 1) / g.blockW
	by := (g.H + g.blockH - 1) / g.blockH
	if len(g.offsets) < bx*by || len(g.lengths) < bx*by {
		return nil, errors.New("block offsets missing")
	}
	return g, nil
}

var typeSize = map[uint16]int{1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 6: 1, 7: 1, 8: 2, 9: 4, 10: 8, 11: 4, 12: 8, 16: 8}

func (g *GeoTIFF) raw(e []byte) ([]byte, uint16, int, error) {
	typ := g.bo.Uint16(e[2:])
	var cnt, inline int
	var off int64
	if g.big {
		cnt, inline, off = int(g.bo.Uint64(e[4:])), 8, int64(g.bo.Uint64(e[12:]))
	} else {
		cnt, inline, off = int(g.bo.Uint32(e[4:])), 4, int64(g.bo.Uint32(e[8:]))
	}
	sz, ok := typeSize[typ]
	if !ok {
		return nil, typ, 0, fmt.Errorf("field type %d", typ)
	}
	n := sz * cnt
	if n <= inline {
		return e[len(e)-inline : len(e)-inline+n], typ, cnt, nil
	}
	b := make([]byte, n)
	if _, err := g.r.ReadAt(b, off); err != nil {
		return nil, typ, 0, err
	}
	return b, typ, cnt, nil
}

func (g *GeoTIFF) ascii(e []byte) (string, error) {
	b, _, _, err := g.raw(e)
	return string(b), err
}

func (g *GeoTIFF) values(e []byte) ([]float64, error) {
	b, typ, cnt, err := g.raw(e)
	if err != nil {
		return nil, err
	}
	out := make([]float64, 0, cnt)
	for i := 0; i < cnt; i++ {
		switch typ {
		case 1, 7:
			out = append(out, float64(b[i]))
		case 6:
			out = append(out, float64(int8(b[i])))
		case 3:
			out = append(out, float64(g.bo.Uint16(b[2*i:])))
		case 8:
			out = append(out, float64(int16(g.bo.Uint16(b[2*i:]))))
		case 4:
			out = append(out, float64(g.bo.Uint32(b[4*i:])))
		case 9:
			out = append(out, float64(int32(g.bo.Uint32(b[4*i:]))))
		case 11:
			out = append(out, float64(math.Float32frombits(g.bo.Uint32(b[4*i:]))))
		case 12:
			out = append(out, math.Float64frombits(g.bo.Uint64(b[8*i:])))
		case 16:
			out = append(out, float64(g.bo.Uint64(b[8*i:])))
		default: // ASCII and others: no numeric values
			return nil, nil
		}
	}
	return out, nil
}

func toU64(v []float64) []uint64 {
	o := make([]uint64, len(v))
	for i, x := range v {
		o[i] = uint64(x)
	}
	return o
}

// Window decodes pixels [x0, x0+w) × [y0, y0+h) into a row-major slice; pixels outside the
// image or equal to the nodata value are NaN.
func (g *GeoTIFF) Window(x0, y0, w, h int) ([]float32, error) {
	out := make([]float32, w*h)
	for i := range out {
		out[i] = float32(math.NaN())
	}
	bx := (g.W + g.blockW - 1) / g.blockW
	for by := max(0, y0/g.blockH); by*g.blockH < min(g.H, y0+h); by++ {
		for bxi := max(0, x0/g.blockW); bxi*g.blockW < min(g.W, x0+w); bxi++ {
			blk, err := g.block(by*bx + bxi)
			if err != nil {
				return nil, fmt.Errorf("block %d,%d: %w", bxi, by, err)
			}
			for r := 0; r < g.blockH; r++ {
				y := by*g.blockH + r
				if y < y0 || y >= y0+h || y >= g.H {
					continue
				}
				for c := 0; c < g.blockW; c++ {
					x := bxi*g.blockW + c
					if x < x0 || x >= x0+w || x >= g.W {
						continue
					}
					v := blk[r*g.blockW+c]
					if g.HasNoData && float64(v) == g.NoData {
						continue
					}
					out[(y-y0)*w+(x-x0)] = v
				}
			}
		}
	}
	return out, nil
}

// block decodes one strip or tile into blockW × blockH samples.
func (g *GeoTIFF) block(i int) ([]float32, error) {
	comp := make([]byte, g.lengths[i])
	if _, err := g.r.ReadAt(comp, int64(g.offsets[i])); err != nil && !errors.Is(err, io.EOF) {
		return nil, err
	}
	bps := g.bits / 8
	need := g.blockW * g.blockH * bps
	var data []byte
	switch g.compression {
	case 1:
		data = comp
	case 5:
		rd := lzw.NewReader(bytes.NewReader(comp), lzw.MSB, 8)
		var err error
		data, err = io.ReadAll(io.LimitReader(rd, int64(need)))
		rd.Close()
		if err != nil && len(data) < need {
			return nil, err
		}
	case 8, 32946:
		zr, err := zlib.NewReader(bytes.NewReader(comp))
		if err != nil {
			return nil, err
		}
		data, err = io.ReadAll(io.LimitReader(zr, int64(need)))
		if err != nil && len(data) < need {
			return nil, err
		}
	}
	if len(data) < need {
		// A last strip may be short: pad it.
		data = append(data, make([]byte, need-len(data))...)
	}
	rowBytes := g.blockW * bps
	switch g.predictor {
	case 2: // horizontal differencing per sample
		for r := 0; r < g.blockH; r++ {
			row := data[r*rowBytes : (r+1)*rowBytes]
			switch bps {
			case 1:
				for c := 1; c < len(row); c++ {
					row[c] += row[c-1]
				}
			case 2:
				for c := 2; c < len(row); c += 2 {
					g.bo.PutUint16(row[c:], g.bo.Uint16(row[c:])+g.bo.Uint16(row[c-2:]))
				}
			case 4:
				for c := 4; c < len(row); c += 4 {
					g.bo.PutUint32(row[c:], g.bo.Uint32(row[c:])+g.bo.Uint32(row[c-4:]))
				}
			}
		}
	case 3: // floating point: byte differencing, then bytes regrouped most significant first
		tmp := make([]byte, rowBytes)
		for r := 0; r < g.blockH; r++ {
			row := data[r*rowBytes : (r+1)*rowBytes]
			for c := 1; c < len(row); c++ {
				row[c] += row[c-1]
			}
			for c := 0; c < g.blockW; c++ {
				for k := 0; k < bps; k++ {
					// Byte k of the big-endian float sits in plane k.
					tmp[c*bps+k] = row[k*g.blockW+c]
				}
			}
			for c := 0; c < g.blockW; c++ {
				u := binary.BigEndian.Uint32(tmp[c*bps:])
				g.bo.PutUint32(row[c*bps:], u)
			}
		}
	}
	out := make([]float32, g.blockW*g.blockH)
	for k := range out {
		b := data[k*bps:]
		switch {
		case g.format == 3:
			out[k] = math.Float32frombits(g.bo.Uint32(b))
		case bps == 1 && g.format == 2:
			out[k] = float32(int8(b[0]))
		case bps == 1:
			out[k] = float32(b[0])
		case bps == 2 && g.format == 2:
			out[k] = float32(int16(g.bo.Uint16(b)))
		case bps == 2:
			out[k] = float32(g.bo.Uint16(b))
		case g.format == 2:
			out[k] = float32(int32(g.bo.Uint32(b)))
		default:
			out[k] = float32(g.bo.Uint32(b))
		}
	}
	return out, nil
}
