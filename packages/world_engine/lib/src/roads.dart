import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'model.dart';
import 'relief_mesh.dart';
import 'terrain.dart';
import 'palette.dart';
import 'style_geometry.dart';
import 'surface_core.dart';

/// Draw passes for road geometry; each pass is one colour, drawn across all visible chunks
/// before the next pass so neighbouring chunks overlap correctly.
enum RoadPass {
  sidewalk,
  alley,
  asphalt,
  laneLines,
  centerLines,

  /// Zebra crossings at junctions (specs/style.md v2), above the lane markings; day only.
  crosswalks,
  bridgeEdge,
  bridgeDeck,
  bridgeLaneLines,
  bridgeCenterLines,
  tunnel,
  tunnelLaneLines,
}

const groundPasses = [
  RoadPass.sidewalk,
  RoadPass.alley,
  RoadPass.asphalt,
  RoadPass.laneLines,
  RoadPass.centerLines,
  RoadPass.crosswalks,
];
const bridgePasses = [RoadPass.bridgeEdge, RoadPass.bridgeDeck, RoadPass.bridgeLaneLines, RoadPass.bridgeCenterLines];
const tunnelPasses = [RoadPass.tunnel, RoadPass.tunnelLaneLines];

/// The surface texture of a pass (specs/style.md v3): the carriageway (asphalt, alleys, bridge
/// decks) and the sidewalk band; null for markings, zebras, bridge edges and tunnels.
SurfaceKind? passSurface(RoadPass p) => switch (p) {
  RoadPass.asphalt || RoadPass.alley || RoadPass.bridgeDeck => SurfaceKind.road,
  RoadPass.sidewalk => SurfaceKind.sidewalk,
  _ => null,
};

ui.Color passColor(RoadPass p, Palette pal) => switch (p) {
  RoadPass.sidewalk => pal.sidewalk,
  RoadPass.alley => pal.alley,
  RoadPass.asphalt => pal.asphalt,
  RoadPass.laneLines || RoadPass.bridgeLaneLines || RoadPass.tunnelLaneLines || RoadPass.crosswalks => pal.marking,
  RoadPass.centerLines || RoadPass.bridgeCenterLines => pal.centerLine,
  RoadPass.bridgeEdge => pal.bridgeEdge,
  RoadPass.bridgeDeck => pal.bridgeDeck,
  RoadPass.tunnel => pal.tunnel,
};

class _Tris {
  final pos = <double>[];
  final zs = <double>[];
  final idx = <int>[];

  int get vertexCount => zs.length;

  /// A strip from a to b, [hw] either side of the axis shifted by [offset]; heights [za] at a and
  /// [zb] at b.
  void quad(double ax, double ay, double bx, double by, double hw, [double offset = 0, double za = 0, double zb = 0]) {
    final dx = bx - ax, dy = by - ay;
    final l = math.sqrt(dx * dx + dy * dy);
    if (l < 1e-3) return;
    final nx = -dy / l, ny = dx / l;
    final o0 = offset - hw, o1 = offset + hw;
    final b = vertexCount;
    pos.addAll([
      ax + nx * o0, ay + ny * o0, //
      bx + nx * o0, by + ny * o0,
      bx + nx * o1, by + ny * o1,
      ax + nx * o1, ay + ny * o1,
    ]);
    zs.addAll([za, zb, zb, za]);
    idx.addAll([b, b + 1, b + 2, b, b + 2, b + 3]);
  }

  /// A convex polygon of [n] points starting at float [at] of [xy], all at height [z].
  void polygon(List<double> xy, int at, int n, [double z = 0]) {
    final b = vertexCount;
    for (var k = 0; k < 2 * n; k++) {
      pos.add(xy[at + k]);
    }
    for (var k = 0; k < n; k++) {
      zs.add(z);
    }
    for (var k = 1; k + 1 < n; k++) {
      idx.addAll([b, b + k, b + k + 1]);
    }
  }

  void disc(double cx, double cy, double r, [int segs = 10, double z = 0]) {
    final b = vertexCount;
    pos.addAll([cx, cy]);
    zs.add(z);
    for (var i = 0; i < segs; i++) {
      final a = i * 2 * math.pi / segs;
      pos.addAll([cx + r * math.cos(a), cy + r * math.sin(a)]);
      zs.add(z);
    }
    for (var i = 0; i < segs; i++) {
      idx.addAll([b, b + 1 + i, b + 1 + (i + 1) % segs]);
    }
  }

  ReliefMesh? build() {
    if (idx.isEmpty || vertexCount > 65535) return null;
    return ReliefMesh(Float32List.fromList(pos), Float32List.fromList(zs), Uint16List.fromList(idx), worldUv: true);
  }
}

/// Static road meshes by chunk. A chunk is built when it is first drawn and the [keep] last used ones
/// stay, so neither the start nor the memory grows with the size of the city (Prompts/12 ch. 7).
class RoadMeshes {
  RoadMeshes._(this._build);

  /// Chunks kept; more than the streamer holds around the car (streaming.keep).
  static const int keep = 96;

  final Map<RoadPass, ReliefMesh> Function(int key) _build;
  final Map<int, Map<RoadPass, ReliefMesh>> _meshes = {};

  Map<RoadPass, ReliefMesh>? chunk(int key) {
    final m = _meshes.remove(key) ?? _build(key);
    _meshes[key] = m; // last used last
    if (_meshes.length > keep) _disposeOf(_meshes.remove(_meshes.keys.first)!);
    return m.isEmpty ? null : m;
  }

  static void _disposeOf(Map<RoadPass, ReliefMesh> m) {
    for (final v in m.values) {
      v.dispose();
    }
  }

  void dispose() {
    _meshes.values.forEach(_disposeOf);
    _meshes.clear();
  }

  /// [crosswalks] = zebra parameters when the city has them (`style.crosswalks`), else null.
  /// [relief] adds the uphill arrows (specs/terrain.md "Nápovědy reliéfu shora"); every vertex
  /// carries the height of its edge either way (0 in a flat pack).
  static RoadMeshes build(
    RoadGraph graph,
    double chunkM, {
    required double sidewalkM,
    required double laneM,
    CrosswalkParams? crosswalks,
    bool relief = false,
  }) => RoadMeshes._(
    (key) => _buildChunk(graph, chunkM, key, sidewalkM: sidewalkM, laneM: laneM, crosswalks: crosswalks, relief: relief),
  );

  static Map<RoadPass, ReliefMesh> _buildChunk(
    RoadGraph graph,
    double chunkM,
    int only, {
    required double sidewalkM,
    required double laneM,
    required CrosswalkParams? crosswalks,
    required bool relief,
  }) {
    final acc = <RoadPass, _Tris>{};
    // Pieces of the neighbours go to a bin.
    final bin = _Tris();
    _Tris tris(int key, RoadPass p) => key == only ? acc[p] ??= _Tris() : bin;

    // Within a pass later strips cover earlier ones: ground roads from the lowest up, so where they overlap
    // the upper one shows, on which the vehicles stand (specs/traffic.md v11). Kept edges with heights only.
    final order = graph.edgesIn((only >> 16) - 32768, (only & 0xFFFF) - 32768, chunkM).toList();
    if (order.isEmpty) return const {};
    if (relief) {
      final mean = {
        for (final i in order)
          i: graph.edges[i].drawLayer == 0 && graph.edges[i].z != null
              ? graph.edges[i].zAt(graph.edges[i].length / 2)
              : double.negativeInfinity,
      };
      order.sort((a, b) {
        final c = mean[a]!.compareTo(mean[b]!);
        return c != 0 ? c : a - b;
      });
    }
    for (final oi in order) {
      final e = graph.edges[oi];
      final layer = e.drawLayer;
      final hw = e.width / 2;
      final carriage = e.kept ? carriageHalfWidth(e, sidewalkM, laneM) : hw;
      final n = e.pointCount;
      for (var s = 0; s + 1 < n; s++) {
        final ax = e.pts[2 * s], ay = e.pts[2 * s + 1], bx = e.pts[2 * s + 2], by = e.pts[2 * s + 3];
        final key = _chunkKey((ax + bx) / 2, (ay + by) / 2, chunkM);
        final last = s + 2 == n;
        final za = e.zOnSeg(s, 0), zb = e.zOnSeg(s, 1);
        void stroke(RoadPass p, double r, {bool joints = true}) {
          final t = tris(key, p);
          t.quad(ax, ay, bx, by, r, 0, za, zb);
          if (joints) {
            t.disc(ax, ay, r, 10, za);
            if (last) t.disc(bx, by, r, 10, zb);
          }
        }

        if (layer < 0) {
          stroke(RoadPass.tunnel, carriage);
        } else if (layer > 0) {
          stroke(RoadPass.bridgeEdge, hw + 1.2);
          stroke(RoadPass.bridgeDeck, carriage + 1.0);
        } else if (e.kept) {
          stroke(RoadPass.sidewalk, hw);
          stroke(RoadPass.asphalt, carriage);
        } else {
          stroke(RoadPass.alley, hw);
        }
      }
      if (e.kept) _markings(e, layer, carriage, laneM, chunkM, tris);
      if (relief && layer >= 0 && !e.stairs) _uphillArrows(e, layer, chunkM, tris);
    }
    if (crosswalks != null) {
      final nodes = {
        for (final i in order) ...[graph.edges[i].from, graph.edges[i].to],
      }.toList()..sort();
      final q = crosswalkQuads(graph, crosswalks, nodes: nodes);
      for (var i = 0; i + 8 <= q.length; i += 8) {
        final key = _chunkKey((q[i] + q[i + 4]) / 2, (q[i + 1] + q[i + 5]) / 2, chunkM);
        final cx = (q[i] + q[i + 4]) / 2, cy = (q[i + 1] + q[i + 5]) / 2;
        final hit = relief ? graph.nearest(cx, cy, maxDist: 30, where: (e) => e.drawLayer == 0) : null;
        final z = hit == null ? 0.0 : hit.edge.zAt(hit.t * hit.edge.length);
        tris(key, RoadPass.crosswalks).polygon(q, i, 4, z);
      }
    }
    final out = <RoadPass, ReliefMesh>{};
    acc.forEach((p, t) {
      final v = t.build();
      if (v != null) out[p] = v;
    });
    return out;
  }

  static void _markings(
    RoadEdge e,
    int layer,
    double carriage,
    double laneM,
    double chunkM,
    _Tris Function(int, RoadPass) tris,
  ) {
    final lanePass = layer < 0
        ? RoadPass.tunnelLaneLines
        : layer > 0
        ? RoadPass.bridgeLaneLines
        : RoadPass.laneLines;
    final centerPass = layer > 0 ? RoadPass.bridgeCenterLines : RoadPass.centerLines;
    final lanes = math.max(1, (2 * carriage / laneM).round());
    final laneW = 2 * carriage / lanes;
    const lineHw = 0.3;
    var dist = 0.0;
    for (var s = 0; s + 1 < e.pointCount; s++) {
      final ax = e.pts[2 * s], ay = e.pts[2 * s + 1], bx = e.pts[2 * s + 2], by = e.pts[2 * s + 3];
      final key = _chunkKey((ax + bx) / 2, (ay + by) / 2, chunkM);
      final dx = bx - ax, dy = by - ay;
      final l = math.sqrt(dx * dx + dy * dy);
      if (l < 1e-3) continue;
      final twoWay = e.oneway == 0 && lanes >= 2;
      final za = e.zOnSeg(s, 0), zb = e.zOnSeg(s, 1);
      if (twoWay && layer >= 0) {
        tris(key, centerPass)
          ..quad(ax, ay, bx, by, lineHw, -0.5, za, zb)
          ..quad(ax, ay, bx, by, lineHw, 0.5, za, zb);
      }
      // Dashed lane dividers: 6 m paint, 9 m gap.
      for (var k = 1; k < lanes; k++) {
        final off = -carriage + k * laneW;
        if (twoWay && (off.abs() < laneW / 2)) continue;
        var t = (15 - dist % 15) % 15;
        while (t < l) {
          final t1 = math.min(t + 6, l);
          tris(key, lanePass).quad(
            ax + dx * t / l,
            ay + dy * t / l,
            ax + dx * t1 / l,
            ay + dy * t1 / l,
            lineHw,
            off,
            e.zOnSeg(s, t / l),
            e.zOnSeg(s, t1 / l),
          );
          t += 15;
        }
      }
      dist += l;
    }
  }

  /// Uphill arrows (specs/terrain.md "Nápovědy reliéfu shora"): on segments steeper than
  /// `arrowGrade`, a chevron in the marking colour every `arrowSpacingM` metres pointing uphill
  /// (tip 2 m uphill, wings 1.6 m back and 1.4 m aside, 0.9 m thick; same shape as client W).
  static void _uphillArrows(RoadEdge e, int layer, double chunkM, _Tris Function(int, RoadPass) tris) {
    final pass = layer > 0 ? RoadPass.bridgeLaneLines : RoadPass.laneLines;
    const sp = arrowSpacingM;
    for (var s = 0; s + 1 < e.pointCount; s++) {
      final g = e.gradeOfSeg(s);
      if (g.abs() <= arrowGrade) continue;
      final d0 = e.cum[s], d1 = e.cum[s + 1], l = d1 - d0;
      final ax = e.pts[2 * s], ay = e.pts[2 * s + 1], bx = e.pts[2 * s + 2], by = e.pts[2 * s + 3];
      final ux = (bx - ax) / l * g.sign, uy = (by - ay) / l * g.sign;
      final rise = g.abs();
      for (var d = ((d0 - sp / 2) / sp).ceil() * sp + sp / 2; d < d1; d += sp) {
        final f = (d - d0) / l;
        final x = ax + (bx - ax) * f, y = ay + (by - ay) * f, z = e.zOnSeg(s, f);
        final t = tris(_chunkKey(x, y, chunkM), pass);
        final tipX = x + ux * 2, tipY = y + uy * 2;
        for (final side in const [-1, 1]) {
          final wx = x - ux * 1.6 - uy * side * 1.4, wy = y - uy * 1.6 + ux * side * 1.4;
          t.quad(wx, wy, tipX, tipY, 0.45, 0, z - rise * 1.6, z + rise * 2);
        }
      }
    }
  }

  static int _chunkKey(double x, double y, double chunkM) => City.chunkKey((x / chunkM).floor(), (y / chunkM).floor());
}
