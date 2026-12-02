import 'dart:math' as math;
import 'dart:typed_data';

import 'package:shared_gen/citypack_pb.dart' as pb;

import 'model.dart';

/// Water and green of one chunk (specs/nature.md, citypack v4) in world metres: classed water and
/// green pieces, the shore band, trees and name labels. Pure (port of web/src/world/nature.ts),
/// shared by the drive (surface under the car, water, soft trees) and the renderer.
class NaturePiece {
  NaturePiece(this.xy, this.idx, this.name, this.x0, this.y0, this.x1, this.y1, this.area);

  final Float32List xy;
  final Uint16List idx;
  final String name;
  final double x0, y0, x1, y1;

  /// Area of the piece (m²): the smaller named piece wins the HUD name.
  final double area;

  /// Point in the triangulated piece (bounding box first).
  bool contains(double x, double y) {
    if (x < x0 || x > x1 || y < y0 || y > y1) return false;
    for (var i = 0; i + 2 < idx.length; i += 3) {
      final a = 2 * idx[i], b = 2 * idx[i + 1], c = 2 * idx[i + 2];
      final ax = xy[a], ay = xy[a + 1], bx = xy[b], by = xy[b + 1], cx = xy[c], cy = xy[c + 1];
      final d1 = (x - bx) * (ay - by) - (ax - bx) * (y - by);
      final d2 = (x - cx) * (by - cy) - (bx - cx) * (y - cy);
      final d3 = (x - ax) * (cy - ay) - (cx - ax) * (y - ay);
      final neg = d1 < 0 || d2 < 0 || d3 < 0, pos = d1 > 0 || d2 > 0 || d3 > 0;
      if (!(neg && pos)) return true;
    }
    return false;
  }
}

class WaterPiece extends NaturePiece {
  WaterPiece(NaturePiece p, this.cls, this.z) : super(p.xy, p.idx, p.name, p.x0, p.y0, p.x1, p.y1, p.area);
  final pb.WaterClass cls;

  /// Water level (game height, m).
  final double z;
}

class GreenPiece extends NaturePiece {
  GreenPiece(NaturePiece p, this.cls, this.surface) : super(p.xy, p.idx, p.name, p.x0, p.y0, p.x1, p.y1, p.area);
  final pb.GreenClass cls;
  final pb.Surface surface;
}

/// Tree sizes (Chunk.trees low 2 bits).
const int treeS = 0;
const int treeM = 1;
const int treeL = 2;

class Tree {
  Tree(this.x, this.y, this.size, this.jitter, this.key);
  final double x, y;

  /// 0 S, 1 M, 2 L.
  final int size;

  /// Colour jitter 0..63.
  final int jitter;

  /// Tree key `"<cx>_<cy>/<index in Chunk.trees>"` (specs/flow.md).
  final String key;
}

class NatureLabel {
  NatureLabel(this.name, this.axis, this.water, this.area);
  final String name;

  /// Polyline (water) or one point (green), interleaved metres.
  final Float32List axis;
  final bool water;

  /// Area of the whole body (m²).
  final double area;
}

class NatureChunk {
  NatureChunk(this.x, this.y, this.water, this.green, this.shore, this.trees, this.labels);
  final int x, y;
  final List<WaterPiece> water;
  final List<GreenPiece> green;

  /// Shallow band inside the water along the bank.
  final List<NaturePiece> shore;
  final List<Tree> trees;
  final List<NatureLabel> labels;
}

NaturePiece? _piece(pb.Mesh m) {
  final n = m.vertices.length >> 1;
  if (n < 3 || n > 65535 || m.indices.length < 3) return null;
  final xy = Float32List(2 * n);
  var x0 = double.infinity, y0 = double.infinity, x1 = double.negativeInfinity, y1 = double.negativeInfinity;
  for (var i = 0; i < 2 * n; i += 2) {
    final x = m.vertices[i] / 10, y = m.vertices[i + 1] / 10;
    xy[i] = x;
    xy[i + 1] = y;
    x0 = math.min(x0, x);
    x1 = math.max(x1, x);
    y0 = math.min(y0, y);
    y1 = math.max(y1, y);
  }
  final idx = Uint16List.fromList(m.indices);
  var area = 0.0;
  for (var i = 0; i + 2 < idx.length; i += 3) {
    final a = idx[i], b = idx[i + 1], c = idx[i + 2];
    area +=
        ((xy[2 * b] - xy[2 * a]) * (xy[2 * c + 1] - xy[2 * a + 1]) -
                (xy[2 * c] - xy[2 * a]) * (xy[2 * b + 1] - xy[2 * a + 1]))
            .abs() /
        2;
  }
  return NaturePiece(xy, idx, m.name, x0, y0, x1, y1, area);
}

/// Decodes Chunk.trees (3 bytes per tree: x, y in metres from the chunk's south-west corner,
/// size | jitter << 2).
List<Tree> decodeTrees(List<int> bytes, int cx, int cy, double chunkM) {
  final out = <Tree>[];
  final ox = cx * chunkM, oy = cy * chunkM;
  for (var i = 0; i + 2 < bytes.length; i += 3) {
    final b = bytes[i + 2];
    out.add(Tree(ox + bytes[i], oy + bytes[i + 1], math.min(b & 3, treeL), b >> 2, '${cx}_$cy/${i ~/ 3}'));
  }
  return out;
}

/// The nature part of a decoded chunk (classes default as in client W: water river, green parkland).
/// Whether it is used depends on Manifest.nature_version ([NatureMap.enabled]).
NatureChunk prepareNature(pb.Chunk c, double chunkM) {
  final water = <WaterPiece>[], green = <GreenPiece>[], shore = <NaturePiece>[];
  for (final m in c.ground) {
    if (m.kind == pb.GroundKind.WATER) {
      final p = _piece(m);
      if (p != null) {
        final cls = m.waterClass == pb.WaterClass.WATER_NONE ? pb.WaterClass.WATER_RIVER : m.waterClass;
        water.add(WaterPiece(p, cls, m.zDm / 10));
      }
    } else if (m.kind == pb.GroundKind.PARK) {
      final p = _piece(m);
      if (p != null) {
        final cls = m.greenClass == pb.GreenClass.GREEN_NONE ? pb.GreenClass.GREEN_PARKLAND : m.greenClass;
        green.add(GreenPiece(p, cls, m.surface));
      }
    }
  }
  for (final m in c.shore) {
    final p = _piece(m);
    if (p != null) shore.add(p);
  }
  final labels = [
    for (final l in c.labels)
      if (l.name.isNotEmpty && l.axis.length >= 2)
        NatureLabel(l.name, Float32List.fromList([for (final v in l.axis) v / 10]), l.water, l.areaM2.toDouble()),
  ];
  return NatureChunk(c.x, c.y, water, green, shore, decodeTrees(c.trees, c.x, c.y, chunkM), labels);
}

/// Driving surface names as in nature.grip (specs/nature.md "Jízda").
enum SurfaceName { asphalt, grass, sand, dirt, forest }

SurfaceName surfaceName(pb.Surface s) => switch (s) {
  pb.Surface.SURFACE_GRASS => SurfaceName.grass,
  pb.Surface.SURFACE_SAND => SurfaceName.sand,
  pb.Surface.SURFACE_DIRT => SurfaceName.dirt,
  pb.Surface.SURFACE_FOREST => SurfaceName.forest,
  _ => SurfaceName.asphalt,
};

/// Nature of the loaded chunks with point queries. Pieces are clipped to the chunk grid, so a point
/// only needs its own chunk; a tree belongs to the chunk of its trunk. Off (a pack without
/// nature_version) it holds nothing: surface asphalt everywhere, no water, no trees.
class NatureMap {
  NatureMap(this.chunkM, {this.enabled = true});

  final double chunkM;
  bool enabled;
  final Map<int, NatureChunk> chunks = {};

  /// Bumped on every add or remove (renderers and the tree candidate cache rebuild on it).
  int version = 0;

  void add(NatureChunk n) {
    if (!enabled) return;
    chunks[City.chunkKey(n.x, n.y)] = n;
    version++;
  }

  void remove(int x, int y) {
    if (chunks.remove(City.chunkKey(x, y)) != null) version++;
  }

  bool get isEmpty => chunks.isEmpty;

  NatureChunk? _at(double x, double y) => chunks[City.chunkKey((x / chunkM).floor(), (y / chunkM).floor())];

  /// The water piece under (x, y), or null.
  WaterPiece? waterAt(double x, double y) {
    final c = _at(x, y);
    if (c == null) return null;
    for (final w in c.water) {
      if (w.contains(x, y)) return w;
    }
    return null;
  }

  /// The green piece under (x, y) (the smallest when pieces overlap), or null.
  GreenPiece? greenAt(double x, double y) {
    final c = _at(x, y);
    if (c == null) return null;
    GreenPiece? best;
    for (final g in c.green) {
      if ((best == null || g.area < best.area) && g.contains(x, y)) best = g;
    }
    return best;
  }

  /// Surface under (x, y): the green piece's, asphalt outside green (specs/nature.md "Jízda").
  SurfaceName surfaceAt(double x, double y) {
    final g = greenAt(x, y);
    return g == null ? SurfaceName.asphalt : surfaceName(g.surface);
  }

  /// Name of the named park the point is in ("" when none): HUD "street · park".
  String parkAt(double x, double y) {
    final c = _at(x, y);
    if (c == null) return '';
    GreenPiece? best;
    for (final g in c.green) {
      if (g.name.isNotEmpty && (best == null || g.area < best.area) && g.contains(x, y)) best = g;
    }
    return best?.name ?? '';
  }

  /// Trees whose trunk is within [r] of (x, y), appended to [out].
  List<Tree> treesNear(double x, double y, double r, List<Tree> out) {
    final cm = chunkM;
    final x0 = ((x - r) / cm).floor(), x1 = ((x + r) / cm).floor();
    final y0 = ((y - r) / cm).floor(), y1 = ((y + r) / cm).floor();
    final r2 = r * r;
    for (var cx = x0; cx <= x1; cx++) {
      for (var cy = y0; cy <= y1; cy++) {
        final c = chunks[City.chunkKey(cx, cy)];
        if (c == null) continue;
        for (final t in c.trees) {
          final dx = t.x - x, dy = t.y - y;
          if (dx * dx + dy * dy <= r2) out.add(t);
        }
      }
    }
    return out;
  }
}
