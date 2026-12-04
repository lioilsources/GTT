package stuckmap

import (
	"bytes"
	"compress/gzip"
	"encoding/binary"
	"errors"
	"fmt"
	"io"
	"math"
)

// Graph is the part of the pack's graph.pb (tools/citypack/proto/citypack.proto, message Graph)
// the map needs. metro has no protobuf dependency, so the few fields are read straight from the
// wire format.
type Graph struct {
	Edges []Edge
	Names []string
}

// Edge of the road graph: polyline in metres, street name, alley or kept road, tunnel, width.
type Edge struct {
	Points [][2]float64
	Name   string
	Kept   bool
	Tunnel bool
	WidthM float32
}

// Field numbers of citypack.proto.
const (
	graphEdges  = 2
	graphNames  = 3
	edgePoints  = 3
	edgeName    = 5
	edgeTunnel  = 11
	edgeKept    = 12
	edgeWidthM  = 13
	wireVarint  = 0
	wireFixed64 = 1
	wireLen     = 2
	wireFixed32 = 5
)

var errTruncated = errors.New("truncated protobuf")

type wire struct {
	b []byte
}

func (w *wire) varint() (uint64, error) {
	v, n := binary.Uvarint(w.b)
	if n <= 0 {
		return 0, errTruncated
	}
	w.b = w.b[n:]
	return v, nil
}

func (w *wire) bytes() ([]byte, error) {
	n, err := w.varint()
	if err != nil {
		return nil, err
	}
	if uint64(len(w.b)) < n {
		return nil, errTruncated
	}
	v := w.b[:n]
	w.b = w.b[n:]
	return v, nil
}

// field reads the next tag and returns its number, wire type and, for LEN and fixed fields, the raw
// bytes (varints come back as the value with nil bytes).
func (w *wire) field() (num int, typ int, val uint64, raw []byte, err error) {
	tag, err := w.varint()
	if err != nil {
		return 0, 0, 0, nil, err
	}
	num, typ = int(tag>>3), int(tag&7)
	switch typ {
	case wireVarint:
		val, err = w.varint()
	case wireFixed64:
		if len(w.b) < 8 {
			return 0, 0, 0, nil, errTruncated
		}
		raw, w.b = w.b[:8], w.b[8:]
	case wireLen:
		raw, err = w.bytes()
	case wireFixed32:
		if len(w.b) < 4 {
			return 0, 0, 0, nil, errTruncated
		}
		raw, w.b = w.b[:4], w.b[4:]
	default:
		err = fmt.Errorf("unsupported wire type %d", typ)
	}
	return
}

func zigzag(v uint64) int64 { return int64(v>>1) ^ -int64(v&1) }

// DecodeGraph reads edges and names of a graph.pb (gzip-compressed in packs, plain accepted too).
func DecodeGraph(b []byte) (*Graph, error) {
	if len(b) >= 2 && b[0] == 0x1f && b[1] == 0x8b {
		zr, err := gzip.NewReader(bytes.NewReader(b))
		if err != nil {
			return nil, err
		}
		if b, err = io.ReadAll(zr); err != nil {
			return nil, err
		}
	}
	g := &Graph{}
	type rawEdge struct {
		Edge
		name uint64
	}
	var edges []rawEdge
	w := &wire{b}
	for len(w.b) > 0 {
		num, typ, _, raw, err := w.field()
		if err != nil {
			return nil, err
		}
		switch {
		case num == graphEdges && typ == wireLen:
			e, name, err := decodeEdge(raw)
			if err != nil {
				return nil, fmt.Errorf("edge %d: %w", len(edges), err)
			}
			edges = append(edges, rawEdge{e, name})
		case num == graphNames && typ == wireLen:
			g.Names = append(g.Names, string(raw))
		}
	}
	for _, e := range edges {
		if e.name < uint64(len(g.Names)) {
			e.Edge.Name = g.Names[e.name]
		}
		g.Edges = append(g.Edges, e.Edge)
	}
	return g, nil
}

func decodeEdge(b []byte) (Edge, uint64, error) {
	var e Edge
	var name uint64
	var coords []int64
	w := &wire{b}
	for len(w.b) > 0 {
		num, typ, val, raw, err := w.field()
		if err != nil {
			return e, 0, err
		}
		switch num {
		case edgePoints:
			if typ == wireLen { // packed
				p := &wire{raw}
				for len(p.b) > 0 {
					v, err := p.varint()
					if err != nil {
						return e, 0, err
					}
					coords = append(coords, zigzag(v))
				}
			} else if typ == wireVarint {
				coords = append(coords, zigzag(val))
			}
		case edgeName:
			name = val
		case edgeTunnel:
			e.Tunnel = val != 0
		case edgeKept:
			e.Kept = val != 0
		case edgeWidthM:
			if typ == wireFixed32 {
				e.WidthM = math.Float32frombits(binary.LittleEndian.Uint32(raw))
			}
		}
	}
	for i := 0; i+1 < len(coords); i += 2 {
		e.Points = append(e.Points, [2]float64{float64(coords[i]) / 10, float64(coords[i+1]) / 10})
	}
	return e, name, nil
}

// NearestStreet returns the name of the nearest named street to (x, y) and the distance to its
// centre line in metres; "" when no edge has a name.
func (g *Graph) NearestStreet(x, y float64) (string, float64) {
	best, bd := "", math.Inf(1)
	for _, e := range g.Edges {
		if e.Name == "" {
			continue
		}
		for i := 1; i < len(e.Points); i++ {
			if d := segDist(x, y, e.Points[i-1], e.Points[i]); d < bd {
				best, bd = e.Name, d
			}
		}
	}
	if best == "" {
		return "", 0
	}
	return best, bd
}

func segDist(x, y float64, a, b [2]float64) float64 {
	dx, dy := b[0]-a[0], b[1]-a[1]
	l2 := dx*dx + dy*dy
	t := 0.0
	if l2 > 0 {
		t = math.Max(0, math.Min(1, ((x-a[0])*dx+(y-a[1])*dy)/l2))
	}
	return math.Hypot(x-(a[0]+t*dx), y-(a[1]+t*dy))
}
