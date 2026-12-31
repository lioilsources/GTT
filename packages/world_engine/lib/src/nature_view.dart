import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';

import 'chunk.dart';
import 'model.dart';
import 'nature.dart';
import 'palette.dart';
import 'relief_mesh.dart';
import 'terrain.dart';
import 'tuning.dart';
import 'tree_shapes.dart';

/// Water and green from above for client F (specs/nature.md "Vykreslení shora", P2): green fills by
/// class, water by class with the shore band and the bank line, trunks on the ground and crowns at
/// tree height (projected like roofs). Same colours and shapes as client W
/// (web/src/render/natureGeometry.ts); widths are presentation, like the road markings.

/// Green buckets, drawn in this order: wood, park (parkland, garden, cemetery), meadow, sand.
enum GreenBucket { wood, park, meadow, sand }

/// Water buckets: sea, river (and canal), lake, small.
enum WaterBucket { sea, river, lake, small }

GreenBucket greenBucket(pb.GreenClass c) => switch (c) {
  pb.GreenClass.GREEN_WOOD => GreenBucket.wood,
  pb.GreenClass.GREEN_GRASS => GreenBucket.meadow,
  pb.GreenClass.GREEN_SAND => GreenBucket.sand,
  _ => GreenBucket.park,
};

WaterBucket waterBucket(pb.WaterClass c) => switch (c) {
  pb.WaterClass.WATER_SEA => WaterBucket.sea,
  pb.WaterClass.WATER_LAKE => WaterBucket.lake,
  pb.WaterClass.WATER_SMALL => WaterBucket.small,
  _ => WaterBucket.river,
};

ui.Color greenColor(GreenBucket b, Palette pal) => pal.night
    ? pal.park
    : ui.Color(switch (b) {
        GreenBucket.wood => Tokens.colorGreenWood,
        GreenBucket.meadow => Tokens.colorGreenGrass,
        GreenBucket.sand => Tokens.colorGreenSand,
        GreenBucket.park => Tokens.colorGreenParkland,
      });

ui.Color waterColor(WaterBucket b, Palette pal) => pal.night
    ? pal.water
    : ui.Color(switch (b) {
        WaterBucket.sea => Tokens.colorWaterSea,
        WaterBucket.lake => Tokens.colorWaterLake,
        WaterBucket.small => Tokens.colorWaterSmall,
        WaterBucket.river => Tokens.colorWaterRiver,
      });

/// Bank line half width (m) and the bridge shadow on the water (band added to the deck, offset
/// away from the sun, sample step), as in client W.
const double bankHalfWidthM = 0.45;
const double bridgeShadowExtraM = 2.0;
const double bridgeShadowOffsetM = 3.0;
const double bridgeShadowStepM = 4.0;

class _Acc {
  final xy = <double>[];
  final z = <double>[];
  final idx = <int>[];

  void piece(NaturePiece p, double Function(double x, double y) h) {
    final base = z.length;
    if (base + p.xy.length ~/ 2 > 65535) return;
    for (var i = 0; i < p.xy.length; i += 2) {
      xy
        ..add(p.xy[i])
        ..add(p.xy[i + 1]);
      z.add(h(p.xy[i], p.xy[i + 1]));
    }
    for (final i in p.idx) {
      idx.add(base + i);
    }
  }

  void quad(double ax, double ay, double bx, double by, double hw, double h) {
    final dx = bx - ax, dy = by - ay;
    final l = math.sqrt(dx * dx + dy * dy);
    if (l < 1e-3 || z.length + 4 > 65535) return;
    final nx = -dy / l * hw, ny = dx / l * hw;
    final b = z.length;
    xy.addAll([ax - nx, ay - ny, bx - nx, by - ny, bx + nx, by + ny, ax + nx, ay + ny]);
    z.addAll([h, h, h, h]);
    idx.addAll([b, b + 1, b + 2, b, b + 2, b + 3]);
  }

  ReliefMesh? build() => idx.isEmpty
      ? null
      : ReliefMesh(Float32List.fromList(xy), Float32List.fromList(z), Uint16List.fromList(idx));
}

/// Static nature meshes of one chunk (heights: green on the terrain grid, water at its level).
class NatureMeshes {
  NatureMeshes._(this.green, this.water, this.shore, this.bank);

  final Map<GreenBucket, ReliefMesh> green;
  final Map<WaterBucket, ReliefMesh> water;
  final ReliefMesh? shore;
  final ReliefMesh? bank;

  static NatureMeshes build(ChunkData c, double chunkM) {
    final n = c.nature!;
    final x0 = c.x * chunkM, y0 = c.y * chunkM, step = chunkM / (terrainN - 1);
    final grid = c.terrain;
    double ground(double x, double y) => grid == null ? 0 : bilinear(grid, (x - x0) / step, (y - y0) / step);

    final g = <GreenBucket, _Acc>{};
    for (final p in n.green) {
      (g[greenBucket(p.cls)] ??= _Acc()).piece(p, ground);
    }
    final w = <WaterBucket, _Acc>{};
    for (final p in n.water) {
      (w[waterBucket(p.cls)] ??= _Acc()).piece(p, (_, _) => p.z);
    }
    final shore = _Acc();
    for (final p in n.shore) {
      final mx = (p.x0 + p.x1) / 2, my = (p.y0 + p.y1) / 2;
      WaterPiece? lvl;
      for (final q in n.water) {
        if (q.contains(mx, my)) {
          lvl = q;
          break;
        }
      }
      final z = (lvl ?? (n.water.isEmpty ? null : n.water.first))?.z ?? 0;
      shore.piece(p, (_, _) => z);
    }
    return NatureMeshes._(
      {for (final b in GreenBucket.values) b: ?g[b]?.build()},
      {for (final b in WaterBucket.values) b: ?w[b]?.build()},
      shore.build(),
      _bank(n, x0, y0, chunkM),
    );
  }

  /// The bank: edges of the chunk's water triangles that belong to one triangle only (shared
  /// edges cancel, also across pieces), without the edges on the chunk grid.
  static ReliefMesh? _bank(NatureChunk n, double x0, double y0, double chunkM) {
    int key(double x, double y) => (x * 10).round() * 0x100000 + (y * 10).round();
    final edges = <(int, int), (double, double, double, double, double)>{};
    final count = <(int, int), int>{};
    for (final w in n.water) {
      final xy = w.xy, idx = w.idx;
      for (var i = 0; i + 2 < idx.length; i += 3) {
        for (var e = 0; e < 3; e++) {
          final a = idx[i + e], b = idx[i + (e + 1) % 3];
          final ax = xy[2 * a], ay = xy[2 * a + 1], bx = xy[2 * b], by = xy[2 * b + 1];
          final ka = key(ax, ay), kb = key(bx, by);
          final k = ka < kb ? (ka, kb) : (kb, ka);
          count[k] = (count[k] ?? 0) + 1;
          edges.putIfAbsent(k, () => (ax, ay, bx, by, w.z));
        }
      }
    }
    final x1 = x0 + chunkM, y1 = y0 + chunkM;
    bool onGrid(double a, double b, double g) => (a - g).abs() < 0.15 && (b - g).abs() < 0.15;
    final out = _Acc();
    edges.forEach((k, e) {
      if (count[k] != 1) return;
      final (ax, ay, bx, by, z) = e;
      if (onGrid(ax, bx, x0) || onGrid(ax, bx, x1) || onGrid(ay, by, y0) || onGrid(ay, by, y1)) return;
      out.quad(ax, ay, bx, by, bankHalfWidthM, z);
    });
    return out.build();
  }

  /// Bridge shadows on this chunk's water (specs/nature.md: a dark band on the surface): bridge
  /// edges sampled every 4 m, a piece kept when its midpoint is over water; offset from the sun.
  static ReliefMesh? bridgeShadows(NatureChunk n, RoadGraph graph, double chunkM, double sunX, double sunY) {
    if (n.water.isEmpty) return null;
    final sl = math.sqrt(sunX * sunX + sunY * sunY);
    final ox = sl > 1e-6 ? -sunX / sl * bridgeShadowOffsetM : 0.0;
    final oy = sl > 1e-6 ? -sunY / sl * bridgeShadowOffsetM : 0.0;
    final cx0 = n.x * chunkM - 60, cy0 = n.y * chunkM - 60, cx1 = cx0 + chunkM + 120, cy1 = cy0 + chunkM + 120;
    final out = _Acc();
    for (final ei in graph.edgesIn(n.x, n.y, chunkM)) {
      final e = graph.edges[ei];
      if (e.drawLayer <= 0) continue;
      final hw = e.width / 2 + bridgeShadowExtraM;
      for (var s = 0; s + 1 < e.pointCount; s++) {
        final ax = e.pts[2 * s], ay = e.pts[2 * s + 1], bx = e.pts[2 * s + 2], by = e.pts[2 * s + 3];
        if (math.max(ax, bx) < cx0 || math.min(ax, bx) > cx1 || math.max(ay, by) < cy0 || math.min(ay, by) > cy1) {
          continue;
        }
        final l = math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));
        final k = math.max(1, (l / bridgeShadowStepM).ceil());
        for (var i = 0; i < k; i++) {
          final t0 = i / k, t1 = (i + 1) / k;
          final px = ax + (bx - ax) * t0, py = ay + (by - ay) * t0, qx = ax + (bx - ax) * t1, qy = ay + (by - ay) * t1;
          final mx = (px + qx) / 2 + ox, my = (py + qy) / 2 + oy;
          WaterPiece? w;
          for (final q in n.water) {
            if (q.contains(mx, my)) {
              w = q;
              break;
            }
          }
          if (w == null) continue;
          out.quad(px + ox, py + oy, qx + ox, qy + oy, hw, w.z);
        }
      }
    }
    return out.build();
  }

  void dispose() {
    for (final m in green.values) {
      m.dispose();
    }
    for (final m in water.values) {
      m.dispose();
    }
    shore?.dispose();
    bank?.dispose();
  }
}

/// Colour jitter of a crown (6 bits): brightness 0.88..1.12 and a slight yellow/blue shift.
(double, double, double) crownJitter(int j) {
  final b = 0.88 + (j & 7) / 7 * 0.24;
  final hue = ((j >> 3) / 7 - 0.5) * 0.12;
  return (b * (1 + hue), b, b * (1 - hue));
}

/// Crown segments per size S/M/L.
const List<int> crownSegs = [7, 9, 11];

/// Trunk dots and crowns of the trees around the camera, rebuilt every frame into two vertex
/// buffers (one drawVertices each). Crowns go far to near, like buildings.
class TreeBatch {
  final _trees = <Tree>[];
  final _dist = <double>[];
  final _order = <int>[];

  int drawn = 0;

  /// Shapes of the city (specs/citylook.md v4); null = round crowns.
  TreeLook? look;

  /// Trees within [radius] of the vanishing point, at most [cap] (the nearest), without [hidden].
  void collect(NatureMap nature, double vx, double vy, double radius, int cap, bool Function(Tree)? hidden) {
    _trees.clear();
    nature.treesNear(vx, vy, radius, _trees);
    if (hidden != null) _trees.removeWhere(hidden);
    _dist
      ..clear()
      ..addAll(_trees.map((t) => (t.x - vx) * (t.x - vx) + (t.y - vy) * (t.y - vy)));
    _order
      ..clear()
      ..addAll(List.generate(_trees.length, (i) => i));
    // Far to near; the cap drops the farthest.
    _order.sort((a, b) => _dist[b].compareTo(_dist[a]));
    if (_order.length > cap) _order.removeRange(0, _order.length - cap);
    drawn = _order.length;
  }

  (double, double) _size(int s, Tuning t) {
    final ts = t.nature.treeSizes;
    return switch (s) {
      0 => (ts.s.crownR, ts.s.height),
      1 => (ts.m.crownR, ts.m.height),
      _ => (ts.l.crownR, ts.l.height),
    };
  }

  /// Trunk dots on the ground (one mesh).
  ui.Vertices? trunks(Relief relief, Terrain? terrain, Palette pal, Tuning t) {
    if (_order.isEmpty) return null;
    const segs = 8;
    final r = t.nature.trunkRadiusM;
    final n = _order.length;
    final pos = Float32List(2 * n * (segs + 1));
    final idx = Uint16List(3 * n * segs);
    final col = pal.night ? pal.land : const ui.Color(Tokens.colorGreenTrunk);
    var v = 0, q = 0;
    for (final i in _order) {
      final tr = _trees[i];
      final z = relief.on ? (terrain?.terrainAt(tr.x, tr.y) ?? 0) : 0.0;
      final s = relief.scale(z);
      final (cx, cy) = relief.at(tr.x, tr.y, z);
      if (v + segs + 1 > 65535) break;
      final c = v;
      pos[2 * v] = cx;
      pos[2 * v + 1] = cy;
      v++;
      for (var k = 0; k < segs; k++) {
        final a = k * 2 * math.pi / segs;
        pos[2 * v] = cx + r * s * math.cos(a);
        pos[2 * v + 1] = cy + r * s * math.sin(a);
        idx[q++] = c;
        idx[q++] = c + 1 + k;
        idx[q++] = c + 1 + (k + 1) % segs;
        v++;
      }
    }
    _trunkColor = col;
    return ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(pos, 0, 2 * v),
      indices: Uint16List.sublistView(idx, 0, q),
    );
  }

  ui.Color _trunkColor = const ui.Color(Tokens.colorGreenTrunk);
  ui.Color get trunkColor => _trunkColor;

  /// Crowns at tree height, projected from (vx, vy) like roofs; crowns within the fade radius of
  /// the player ([wood] trees: the forest radius) get the fade alpha.
  ui.Vertices? crowns(
    double vx,
    double vy,
    Relief relief,
    Terrain? terrain,
    NatureMap nature,
    Palette pal,
    Tuning t,
  ) {
    if (_order.isEmpty) return null;
    final bases = [for (final k in TreeKind.values) pal.night ? pal.park : TreeLook.crownColor(look, k)];
    final sl = math.sqrt(pal.sunX * pal.sunX + pal.sunY * pal.sunY);
    final ux = sl > 1e-6 ? pal.sunX / sl : 0.0, uy = sl > 1e-6 ? pal.sunY / sl : 0.0;
    final fadeR = t.nature.crownFade.radiusM, woodR = t.flow.forest.crownFadeRadiusM;
    final fadeA = (t.nature.crownFade.alpha * 255).round();
    final maxR = math.max(fadeR, woodR);
    var nv = 0, ni = 0;
    for (final i in _order) {
      final tr = _trees[i];
      final n = TreeLook.kindOf(look, tr.jitter, tr.size).rimCount(crownSegs[tr.size]);
      nv += n + 1;
      ni += 3 * n;
    }
    nv = math.min(nv, 65535);
    final pos = Float32List(2 * nv), cols = Int32List(nv);
    final idx = Uint16List(ni);
    var v = 0, q = 0;
    var base = bases[0];
    int shade(double k, (double, double, double) j, int a) {
      int ch(double c, double m) => (c * 255 * k * m).clamp(0, 255).toInt();
      return a << 24 | ch(base.r, j.$1) << 16 | ch(base.g, j.$2) << 8 | ch(base.b, j.$3);
    }

    for (final i in _order) {
      final tr = _trees[i];
      final kind = TreeLook.kindOf(look, tr.jitter, tr.size);
      final segs = kind.rimCount(crownSegs[tr.size]);
      base = bases[kind.index];
      if (v + segs + 1 > nv) break;
      final (cr, h) = _size(tr.size, t);
      final zg = relief.on ? (terrain?.terrainAt(tr.x, tr.y) ?? 0) : 0.0;
      // The crown top as a roof: the flat extrusion of the tree height, on the terrain.
      final ext = extrusionScale(h, t);
      final s = relief.on ? relief.scale(zg + relief.heightOfScale(ext)) : ext;
      final cx = vx + (tr.x - vx) * s, cy = vy + (tr.y - vy) * s;
      final rr = cr * s;
      var a = 255;
      final d2 = _dist[i];
      if (d2 < maxR * maxR) {
        final inWood = d2 < woodR * woodR && nature.greenAt(tr.x, tr.y)?.cls == pb.GreenClass.GREEN_WOOD;
        final r = inWood ? woodR : fadeR;
        if (d2 < r * r) a = fadeA;
      }
      final j = crownJitter(tr.jitter);
      final c = v;
      final off = kind.star == 0 ? rr * kind.r * 0.25 : 0.0;
      // Lit centre towards the sun, darker rim lit where it faces the sun.
      pos[2 * v] = cx + ux * off;
      pos[2 * v + 1] = cy + uy * off;
      cols[v] = shade(1.18, j, a);
      v++;
      for (var k = 0; k < segs; k++) {
        final p = kind.rim(k, rr, segs);
        // Stars turn with the tree, so palms in a row do not all point the same way.
        final ang = kind.star == 0 ? p.a : p.a + tr.jitter * 0.1;
        final ca = math.cos(ang), sa = math.sin(ang);
        pos[2 * v] = cx + p.r * ca;
        pos[2 * v + 1] = cy + p.r * sa;
        cols[v] = shade(0.85 + 0.12 * (ca * ux + sa * uy), j, a);
        idx[q++] = c;
        idx[q++] = c + 1 + k;
        idx[q++] = c + 1 + (k + 1) % segs;
        v++;
      }
    }
    return ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(pos, 0, 2 * v),
      colors: Int32List.sublistView(cols, 0, v),
      indices: Uint16List.sublistView(idx, 0, q),
    );
  }
}
