import 'dart:math' as math;

import 'package:shared_gen/shared_gen.dart';

import 'chunk.dart';
import 'facades.dart';

/// Painted roofs (specs/citylook.md v5 "Střechy"), port of web/src/render/roofs.ts: the material of a
/// building, its roof triangles cut into strips of the atlas (and along the ridge) and the items on it.
class RoofKind {
  const RoofKind({
    required this.id,
    required this.classes,
    required this.weight,
    required this.districts,
    required this.ridge,
    required this.tileM,
    required this.stripM,
    required this.strip,
    required this.items,
  });

  factory RoofKind.fromJson(Map<String, Object?> j) => RoofKind(
    id: j['id']! as String,
    classes: {for (final c in j['classes']! as List) FacadeClass.values.byName(c as String)},
    weight: (j['weight']! as num).toDouble(),
    districts: (j['districts']! as List).cast<String>(),
    ridge: j['ridge']! as bool,
    tileM: (j['tileM']! as num).toDouble(),
    stripM: (j['stripM']! as num).toDouble(),
    strip: facadeStrip(j['strip']),
    items: {for (final e in (j['items']! as Map<String, Object?>).entries) e.key: (e.value! as num).toDouble()},
  );

  final String id;
  final Set<FacadeClass> classes;
  final double weight;
  final List<String> districts;
  final bool ridge;

  /// Metres of the atlas width and of the strip's height.
  final double tileM, stripM;
  final FacadeStrip strip;

  /// Weights of the items.
  final Map<String, double> items;
}

/// An item of the roofs in the atlas: u in shares of its width, metres.
typedef RoofItem = ({double u0, double u1, FacadeStrip strip, double w, double h});

RoofItem roofItemFromJson(Map<String, Object?> j) => (
  u0: (j['u0']! as num).toDouble(),
  u1: (j['u1']! as num).toDouble(),
  strip: facadeStrip(j['strip']),
  w: (j['w']! as num).toDouble(),
  h: (j['h']! as num).toDouble(),
);

/// The box of a footprint along its longest edge: middle, axis, half length and half width.
typedef RoofBox = ({double cx, double cy, double dx, double dy, double hl, double hw, double area});

RoofBox roofBox(BuildingData b) {
  final n = b.ringEnds.isEmpty ? 0 : b.ringEnds[0], xy = b.xy;
  var best = -1.0, dx = 1.0, dy = 0.0, area = 0.0;
  for (var i = 0; i < n; i++) {
    final j = (i + 1) % n, ex = xy[2 * j] - xy[2 * i], ey = xy[2 * j + 1] - xy[2 * i + 1];
    final l = math.sqrt(ex * ex + ey * ey);
    area += xy[2 * i] * xy[2 * j + 1] - xy[2 * j] * xy[2 * i + 1];
    if (l > best + 1e-6) (best, dx, dy) = (l, ex / l, ey / l);
  }
  var p0 = double.infinity, p1 = -double.infinity, q0 = double.infinity, q1 = -double.infinity;
  for (var i = 0; i < n; i++) {
    final p = xy[2 * i] * dx + xy[2 * i + 1] * dy, q = -xy[2 * i] * dy + xy[2 * i + 1] * dx;
    p0 = math.min(p0, p);
    p1 = math.max(p1, p);
    q0 = math.min(q0, q);
    q1 = math.max(q1, q);
  }
  final pm = (p0 + p1) / 2, qm = (q0 + q1) / 2, cx = pm * dx - qm * dy, cy = pm * dy + qm * dx;
  final hl = (p1 - p0) / 2, hw = (q1 - q0) / 2, a = area.abs() / 2;
  return hl >= hw
      ? (cx: cx, cy: cy, dx: dx, dy: dy, hl: hl, hw: hw, area: a)
      : (cx: cx, cy: cy, dx: -dy, dy: dx, hl: hw, hw: hl, area: a);
}

/// Weighted draw as for facades, by bits 16–23 of the seed.
RoofKind pickRoof(List<RoofKind> all, FacadeClass cls, String? district, int seed) {
  var c = [
    for (final a in all)
      if (a.classes.contains(cls) && (a.districts.isEmpty || (district != null && a.districts.contains(district)))) a,
  ];
  if (c.isEmpty) c = [for (final a in all) if (a.districts.isEmpty) a];
  if (c.isEmpty) return all.first;
  var r = ((seed >> 16) & 255) * c.fold(0.0, (s, a) => s + a.weight) / 256;
  for (final a in c) {
    if (r < a.weight) return a;
    r -= a.weight;
  }
  return c.last;
}

bool hasRidge(RoofKind k, TuningLookRoof t, RoofBox x, int rings) =>
    k.ridge && rings == 1 && 2 * x.hw <= t.ridgeMaxM && x.area >= t.ridgeFill * 4 * x.hl * x.hw;

/// Part of a convex polygon (p, q pairs) with q on one side of a line.
List<double> _clip(List<double> poly, double at, {required bool above}) {
  final out = <double>[], n = poly.length ~/ 2;
  for (var i = 0; i < n; i++) {
    final j = (i + 1) % n, p0 = poly[2 * i], q0 = poly[2 * i + 1], p1 = poly[2 * j], q1 = poly[2 * j + 1];
    final in0 = above ? q0 >= at : q0 <= at, in1 = above ? q1 >= at : q1 <= at;
    if (in0) out.addAll([p0, q0]);
    if (in0 != in1) out.addAll([p0 + (p1 - p0) * (at - q0) / (q1 - q0), at]);
  }
  return out;
}

/// Roof pieces: x, y, u (atlas widths), v (atlas px), shade per vertex ([stride] numbers); triangles.
class RoofMesh {
  RoofMesh(this.v, this.idx, this.box, {required this.ridge});
  static const stride = 5;
  final List<double> v;
  final List<int> idx;
  final RoofBox box;
  final bool ridge;
}

/// The roof of [b] cut to the strips of its material; the sun chooses the light side of a ridge.
RoofMesh roofMesh(BuildingData b, RoofKind k, TuningLookRoof t, double sunX, double sunY) {
  final x = roofBox(b), ridge = hasRidge(k, t, x, b.ringEnds.length);
  final scale = 2 * x.hw > t.wideM ? 2 : 1, s = k.stripM * scale, tile = k.tileM * scale;
  final v0 = k.strip.top, dv = k.strip.bottom - v0, v = <double>[], idx = <int>[], xy = b.xy;
  // Across: from the ridge to both sides, else from one edge.
  final base = ridge ? 0.0 : -x.hw, sunSide = -sunX * x.dy + sunY * x.dx;
  double along(int i) => (xy[2 * i] - x.cx) * x.dx + (xy[2 * i + 1] - x.cy) * x.dy;
  double across(int i) => -(xy[2 * i] - x.cx) * x.dy + (xy[2 * i + 1] - x.cy) * x.dx;
  for (var i = 0; i + 2 < b.roof.length; i += 3) {
    final a = b.roof[i], c = b.roof[i + 1], d = b.roof[i + 2];
    final tri = [along(a), across(a), along(c), across(c), along(d), across(d)];
    final lo = math.min(tri[1], math.min(tri[3], tri[5])), hi = math.max(tri[1], math.max(tri[3], tri[5]));
    for (var n = ((lo - base) / s + 1e-6).floor(); base + n * s < hi - 1e-6; n++) {
      final from = base + n * s;
      final poly = _clip(_clip(tri, from, above: true), from + s, above: false);
      if (poly.length < 6) continue;
      // Left of the axis the strip runs from the ridge outwards, so tiles hang to both eaves.
      final down = ridge && n < 0;
      final shade = ridge ? ((n >= 0) == (sunSide >= 0) ? t.ridgeLight : t.ridgeDark) : 1.0;
      final first = v.length ~/ RoofMesh.stride;
      for (var m = 0; m < poly.length; m += 2) {
        final p = poly[m], q = poly[m + 1], f = ((q - from) / s).clamp(0.0, 1.0);
        v.addAll([
          x.cx + p * x.dx - q * x.dy,
          x.cy + p * x.dy + q * x.dx,
          (p + x.hl) / tile,
          v0 + dv * (down ? 1 - f : f),
          shade,
        ]);
      }
      for (var m = 1; m + 1 < poly.length ~/ 2; m++) {
        idx.addAll([first, first + m, first + m + 1]);
      }
    }
  }
  return RoofMesh(v, idx, x, ridge: ridge);
}

/// Distance from a point to the nearest edge of the footprint, negative outside of it.
double insideBy(BuildingData b, double px, double py) {
  var inside = false, d = double.infinity, start = 0;
  final xy = b.xy;
  for (final end in b.ringEnds) {
    for (var i = start; i < end; i++) {
      final j = i + 1 < end ? i + 1 : start;
      final ax = xy[2 * i], ay = xy[2 * i + 1], bx = xy[2 * j], by = xy[2 * j + 1], ex = bx - ax, ey = by - ay;
      if ((ay > py) != (by > py) && px < (bx - ax) * (py - ay) / (by - ay) + ax) inside = !inside;
      final l2 = ex * ex + ey * ey, f = (((px - ax) * ex + (py - ay) * ey) / (l2 == 0 ? 1 : l2)).clamp(0.0, 1.0);
      final ox = px - ax - ex * f, oy = py - ay - ey * f;
      d = math.min(d, math.sqrt(ox * ox + oy * oy));
    }
    start = end;
  }
  return inside ? d : -d;
}

typedef PlacedItem = ({RoofItem item, String id, double x, double y, double dx, double dy});

/// Items on a flat roof, always the same for one building.
List<PlacedItem> roofItems(BuildingData b, RoofKind k, Map<String, RoofItem> all, TuningLookRoof t, RoofBox x) {
  final kinds = [for (final e in k.items.entries) if (all.containsKey(e.key)) e], out = <PlacedItem>[];
  final total = kinds.fold(0.0, (s, e) => s + e.value), n = math.min(t.itemsBuilding, (x.area / t.itemAreaM2).floor());
  if (total <= 0) return out;
  var s = b.seed & 0xFFFFFFFF;
  double unit() => (s = (s * 1664525 + 1013904223) & 0xFFFFFFFF) / 4294967296;
  double radius(RoofItem i) => math.sqrt(i.w * i.w + i.h * i.h) / 2;
  // A place that does not fit is skipped; three tries per item.
  for (var i = 0; i < 3 * n && out.length < n; i++) {
    var r = unit() * total;
    final p = (unit() * 2 - 1) * x.hl, q = (unit() * 2 - 1) * x.hw, turn = (unit() * 4).floor();
    var id = kinds.last.key;
    for (final e in kinds) {
      if ((r -= e.value) < 0) {
        id = e.key;
        break;
      }
    }
    final item = all[id]!, px = x.cx + p * x.dx - q * x.dy, py = x.cy + p * x.dy + q * x.dx, rad = radius(item);
    if (insideBy(b, px, py) < rad + t.insetM) continue;
    if (out.any((o) => math.sqrt((o.x - px) * (o.x - px) + (o.y - py) * (o.y - py)) < rad + radius(o.item))) continue;
    final (dx, dy) = switch (turn) {
      0 => (x.dx, x.dy),
      1 => (-x.dy, x.dx),
      2 => (-x.dx, -x.dy),
      _ => (x.dy, -x.dx),
    };
    out.add((item: item, id: id, x: px, y: py, dx: dx, dy: dy));
  }
  return out;
}
