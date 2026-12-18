// Package ghsl samples building heights from the JRC Global Human Settlement Layer
// (GHS-BUILT-H R2023A, average net building height ANBH, epoch 2018, WGS84 grid of 3 arc seconds)
// for the citypack `buildings` step (docs/citypack.md "Výšky z GHSL").
//
// Data: © European Union, 1995–2026, Joint Research Centre. Licence CC BY 4.0 (Commission reuse
// policy, copyright.txt next to the data); reuse needs credit and a note of changes. Citation:
// Pesaresi M., Politis P. (2023): GHS-BUILT-H R2023A – GHS building height, derived from AW3D30,
// SRTM30, and Sentinel2 composite (2018). European Commission, JRC, doi:10.2905/85005901-3A49-48DD-9D19-6261354F56FE.
package ghsl

import (
	"archive/zip"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"math"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"

	"citypack/internal/geo"
)

// Attribution is the credit line for packs whose building heights use GHSL.
const Attribution = "Building heights: GHS-BUILT-H R2023A (ANBH 2018), © European Union, JRC, CC BY 4.0 – averaged per building footprint where Overture has no height"

// Product is the file name stem of one tile; TileURL the directory of the tiled download.
const (
	Product = "GHS_BUILT_H_ANBH_E2018_GLOBE_R2023A_4326_3ss_V1_0"
	TileURL = "https://jeodpp.jrc.ec.europa.eu/ftp/jrc-opendata/GHSL/GHS_BUILT_H_GLOBE_R2023A/GHS_BUILT_H_ANBH_E2018_GLOBE_R2023A_4326_3ss/V1-0/tiles/"
)

// Tile grid of the WGS84 product: 12 000 × 12 000 cells of 3″ (10°), rows from the north (R1),
// columns from the west (C1). The grid is not aligned to whole degrees: R8_C26 (Mumbai) starts
// at 69.99208° E, 19.09958° N, so R1 starts at 89.09958° N and C1 at 180.00792° W.
const (
	tileDeg  = 12000 * 3.0 / 3600
	gridLat0 = 19.099583459380355 + 7*tileDeg
	gridLon0 = 69.99208307846044 - 25*tileDeg
)

// Tile is one row/column of the tile grid (1-based, as in the file names).
type Tile struct{ Row, Col int }

func (t Tile) Name() string { return fmt.Sprintf("%s_R%d_C%d", Product, t.Row, t.Col) }

// TilesFor lists the tiles that cover a lon/lat box.
func TilesFor(minLon, minLat, maxLon, maxLat float64) []Tile {
	r0 := int(math.Floor((gridLat0-maxLat)/tileDeg)) + 1
	r1 := int(math.Floor((gridLat0-minLat)/tileDeg)) + 1
	c0 := int(math.Floor((minLon-gridLon0)/tileDeg)) + 1
	c1 := int(math.Floor((maxLon-gridLon0)/tileDeg)) + 1
	var out []Tile
	for r := r0; r <= r1; r++ {
		for c := c0; c <= c1; c++ {
			out = append(out, Tile{r, c})
		}
	}
	return out
}

// Raster is a lon/lat grid cropped to a city: V[row*W+col], row 0 at Lat0 (north edge), NaN =
// no data.
type Raster struct {
	Lon0, Lat0, DLon, DLat float64
	W, H                   int
	V                      []float32
}

// At returns the cell containing lon/lat, NaN outside.
func (r *Raster) At(lon, lat float64) float32 {
	c, w := r.cell(lon, lat)
	if c < 0 || w < 0 {
		return float32(math.NaN())
	}
	return r.V[w*r.W+c]
}

func (r *Raster) cell(lon, lat float64) (col, row int) {
	col = int(math.Floor((lon - r.Lon0) / r.DLon))
	row = int(math.Floor((r.Lat0 - lat) / r.DLat))
	if col < 0 || row < 0 || col >= r.W || row >= r.H {
		return -1, -1
	}
	return col, row
}

// Footprint is one building footprint in local metres with a point inside it.
type Footprint struct {
	Polys [][][]geo.Pt // polygons; ring 0 outer, the rest holes
	In    geo.Pt
}

// Height is the footprint's GHSL height: the mean of the built cells (value > 0) whose centres
// fall inside the footprint, else the cell under the inner point, else the mean of the built
// cells around it (3 × 3). ok is false when GHSL has no built cell there.
func (r *Raster) Height(f Footprint, p geo.Projection) (h float64, ok bool) {
	sum, n := 0.0, 0
	for _, rings := range f.Polys {
		if len(rings) == 0 {
			continue
		}
		s, k := r.cellsInside(rings, p)
		sum += s
		n += k
	}
	if n > 0 {
		return sum / float64(n), true
	}
	lon, lat := p.Inverse(f.In)
	c, w := r.cell(lon, lat)
	if c < 0 {
		return 0, false
	}
	if v := r.V[w*r.W+c]; v > 0 {
		return float64(v), true
	}
	for dw := -1; dw <= 1; dw++ {
		for dc := -1; dc <= 1; dc++ {
			cc, ww := c+dc, w+dw
			if cc < 0 || ww < 0 || cc >= r.W || ww >= r.H {
				continue
			}
			if v := r.V[ww*r.W+cc]; v > 0 {
				sum += float64(v)
				n++
			}
		}
	}
	if n > 0 {
		return sum / float64(n), true
	}
	return 0, false
}

// cellsInside sums the built cells whose centres fall inside one polygon.
func (r *Raster) cellsInside(rings [][]geo.Pt, p geo.Projection) (sum float64, n int) {
	minX, minY, maxX, maxY := math.Inf(1), math.Inf(1), math.Inf(-1), math.Inf(-1)
	for _, q := range rings[0] {
		minX, minY = math.Min(minX, q.X), math.Min(minY, q.Y)
		maxX, maxY = math.Max(maxX, q.X), math.Max(maxY, q.Y)
	}
	lonA, latA := p.Inverse(geo.Pt{X: minX, Y: minY})
	lonB, latB := p.Inverse(geo.Pt{X: maxX, Y: maxY})
	c0 := int(math.Floor((lonA-r.Lon0)/r.DLon - 0.5))
	c1 := int(math.Ceil((lonB-r.Lon0)/r.DLon - 0.5))
	w0 := int(math.Floor((r.Lat0-latB)/r.DLat - 0.5))
	w1 := int(math.Ceil((r.Lat0-latA)/r.DLat - 0.5))
	for w := max(w0, 0); w <= min(w1, r.H-1); w++ {
		for c := max(c0, 0); c <= min(c1, r.W-1); c++ {
			v := r.V[w*r.W+c]
			if !(v > 0) {
				continue
			}
			q := p.Forward(r.Lon0+(float64(c)+0.5)*r.DLon, r.Lat0-(float64(w)+0.5)*r.DLat)
			if !inside(q, rings) {
				continue
			}
			sum += float64(v)
			n++
		}
	}
	return sum, n
}

func inside(q geo.Pt, rings [][]geo.Pt) bool {
	if !geo.PointInRing(q, rings[0]) {
		return false
	}
	for _, h := range rings[1:] {
		if geo.PointInRing(q, h) {
			return false
		}
	}
	return true
}

// Load returns the GHSL raster for a lon/lat box (plus margin cells), downloading the tiles that
// cover it into cacheDir once (each tile ~60 MB zipped; the GeoTIFF is kept, the zip removed).
func Load(cacheDir string, minLon, minLat, maxLon, maxLat float64, refetch bool) (*Raster, error) {
	if err := os.MkdirAll(cacheDir, 0o755); err != nil {
		return nil, err
	}
	var out *Raster
	for _, t := range TilesFor(minLon, minLat, maxLon, maxLat) {
		tif, err := fetchTile(cacheDir, t, refetch)
		if errors.Is(err, errNoTile) {
			slog.Info("ghsl: no tile (no settlement)", "tile", t.Name())
			continue
		}
		if err != nil {
			return nil, err
		}
		r, err := crop(tif, minLon, minLat, maxLon, maxLat)
		if err != nil {
			return nil, fmt.Errorf("%s: %w", tif, err)
		}
		if out == nil {
			out = r
		} else {
			out = mosaic(out, r)
		}
	}
	if out == nil || out.W == 0 {
		return nil, errors.New("ghsl: no tile covers the area")
	}
	return out, nil
}

func fetchTile(dir string, t Tile, refetch bool) (string, error) {
	tif := filepath.Join(dir, t.Name()+".tif")
	if st, err := os.Stat(tif); err == nil && st.Size() > 0 && !refetch {
		return tif, nil
	}
	zipPath := filepath.Join(dir, t.Name()+".zip")
	url := TileURL + t.Name() + ".zip"
	slog.Info("ghsl: download", "tile", t.Name())
	var err error
	for attempt := 0; attempt < 3; attempt++ {
		if err = download(url, zipPath); err == nil || errors.Is(err, errNoTile) {
			break
		}
		slog.Warn("ghsl: download failed", "tile", t.Name(), "err", err)
		time.Sleep(time.Duration(attempt+1) * 5 * time.Second)
	}
	if err != nil {
		return "", err
	}
	zr, err := zip.OpenReader(zipPath)
	if err != nil {
		return "", err
	}
	defer zr.Close()
	for _, f := range zr.File {
		if !strings.HasSuffix(strings.ToLower(f.Name), ".tif") {
			continue
		}
		rc, err := f.Open()
		if err != nil {
			return "", err
		}
		tmp := tif + ".tmp"
		w, err := os.Create(tmp)
		if err != nil {
			rc.Close()
			return "", err
		}
		_, err = io.Copy(w, rc)
		rc.Close()
		if cerr := w.Close(); err == nil {
			err = cerr
		}
		if err != nil {
			return "", err
		}
		if err := os.Rename(tmp, tif); err != nil {
			return "", err
		}
		_ = os.Remove(zipPath)
		return tif, nil
	}
	return "", fmt.Errorf("ghsl: no GeoTIFF in %s", zipPath)
}

// errNoTile: the grid has no file for a tile without settlements (open sea).
var errNoTile = errors.New("ghsl: tile not published")

func download(url, path string) error {
	c := &http.Client{Timeout: 60 * time.Minute}
	resp, err := c.Get(url)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode == http.StatusNotFound {
		return errNoTile
	}
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("GET %s: %s", url, resp.Status)
	}
	tmp := path + ".part"
	f, err := os.Create(tmp)
	if err != nil {
		return err
	}
	n, err := io.Copy(f, resp.Body)
	if cerr := f.Close(); err == nil {
		err = cerr
	}
	if err != nil {
		return err
	}
	if resp.ContentLength > 0 && n != resp.ContentLength {
		return fmt.Errorf("GET %s: %d of %d bytes", url, n, resp.ContentLength)
	}
	return os.Rename(tmp, path)
}

// crop reads the part of a tile inside the box plus two cells.
func crop(path string, minLon, minLat, maxLon, maxLat float64) (*Raster, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	g, err := OpenGeoTIFF(f)
	if err != nil {
		return nil, err
	}
	return cropTIFF(g, minLon, minLat, maxLon, maxLat)
}

func cropTIFF(g *GeoTIFF, minLon, minLat, maxLon, maxLat float64) (*Raster, error) {
	x0 := max(0, int(math.Floor((minLon-g.Lon0)/g.DLon))-2)
	x1 := min(g.W, int(math.Ceil((maxLon-g.Lon0)/g.DLon))+2)
	y0 := max(0, int(math.Floor((g.Lat0-maxLat)/g.DLat))-2)
	y1 := min(g.H, int(math.Ceil((g.Lat0-minLat)/g.DLat))+2)
	if x1 <= x0 || y1 <= y0 {
		return &Raster{Lon0: g.Lon0, Lat0: g.Lat0, DLon: g.DLon, DLat: g.DLat}, nil
	}
	v, err := g.Window(x0, y0, x1-x0, y1-y0)
	if err != nil {
		return nil, err
	}
	return &Raster{Lon0: g.Lon0 + float64(x0)*g.DLon, Lat0: g.Lat0 - float64(y0)*g.DLat,
		DLon: g.DLon, DLat: g.DLat, W: x1 - x0, H: y1 - y0, V: v}, nil
}

// mosaic joins two crops of the same grid (neighbouring tiles).
func mosaic(a, b *Raster) *Raster {
	if b.W == 0 || b.H == 0 {
		return a
	}
	if a.W == 0 || a.H == 0 {
		return b
	}
	lon0 := math.Min(a.Lon0, b.Lon0)
	lat0 := math.Max(a.Lat0, b.Lat0)
	lon1 := math.Max(a.Lon0+float64(a.W)*a.DLon, b.Lon0+float64(b.W)*b.DLon)
	lat1 := math.Min(a.Lat0-float64(a.H)*a.DLat, b.Lat0-float64(b.H)*b.DLat)
	out := &Raster{Lon0: lon0, Lat0: lat0, DLon: a.DLon, DLat: a.DLat,
		W: int(math.Round((lon1 - lon0) / a.DLon)), H: int(math.Round((lat0 - lat1) / a.DLat))}
	out.V = make([]float32, out.W*out.H)
	for i := range out.V {
		out.V[i] = float32(math.NaN())
	}
	for _, s := range []*Raster{a, b} {
		dc := int(math.Round((s.Lon0 - lon0) / a.DLon))
		dr := int(math.Round((lat0 - s.Lat0) / a.DLat))
		for w := 0; w < s.H; w++ {
			copy(out.V[(w+dr)*out.W+dc:(w+dr)*out.W+dc+s.W], s.V[w*s.W:(w+1)*s.W])
		}
	}
	return out
}
