import 'dart:math' as math;
import 'dart:typed_data';

import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';

/// One ferry route of `ferries.pb` (specs/nature.md v2 "Lodě") in world metres.
class FerryRoute {
  FerryRoute(this.name, this.pts, this.z) : cum = _cumOf(pts);

  factory FerryRoute.fromPb(pb.FerryRoute r) {
    final pts = Float64List(r.points.length & ~1);
    for (var j = 0; j < pts.length; j++) {
      pts[j] = r.points[j] / 10;
    }
    return FerryRoute(r.name, pts, r.zDm / 10);
  }

  final String name;

  /// x0, y0, x1, y1, … (m).
  final Float64List pts;

  /// Water level under the route (m).
  final double z;

  /// Distance along the route at each point (m).
  final Float64List cum;

  double get length => cum.isEmpty ? 0 : cum[cum.length - 1];

  static Float64List _cumOf(Float64List p) {
    final n = p.length ~/ 2;
    final c = Float64List(n);
    for (var i = 1; i < n; i++) {
      final dx = p[2 * i] - p[2 * i - 2], dy = p[2 * i + 1] - p[2 * i - 1];
      c[i] = c[i - 1] + math.sqrt(dx * dx + dy * dy);
    }
    return c;
  }
}

/// The ferry routes of a pack; empty without `ferries.pb` (an older pack).
List<FerryRoute> ferryRoutesOf(pb.FerryRoutes? f) => [
  if (f != null)
    for (final r in f.routes) FerryRoute.fromPb(r),
];

/// Where ship [i] is along a route of length [len] at world time [t] (specs/nature.md "Pohyb"):
/// distance `s` from the route start and whether its bow points along the route.
({double s, bool forward}) shipAlong(int i, double len, double t, double speed, double dwell) {
  final run = len / speed;
  final period = 2 * (run + dwell);
  final k = i * 0.618034;
  final phi = (k - k.floorToDouble()) * period;
  final tau = (t + phi) % period;
  if (tau < dwell) return (s: 0.0, forward: false);
  if (tau < dwell + run) return (s: speed * (tau - dwell), forward: true);
  if (tau < 2 * dwell + run) return (s: len, forward: true);
  return (s: len - speed * (tau - 2 * dwell - run), forward: false);
}

/// A ship placed for this frame.
class Ship {
  /// Route index in `ferries.pb` order.
  int route = 0;
  double x = 0;
  double y = 0;

  /// Water level (m).
  double z = 0;

  /// Bow direction, radians from +x towards +y (north).
  double heading = 0;

  /// Distance to the car (m).
  double dist = 0;
}

/// The ships of a city (specs/nature.md v2 "Lodě"): one per route long enough for a hull, the
/// nearest `max_visible` to the car within `view_m` placed per frame without allocations.
class Ships {
  Ships(this.routes, this.t) : _pool = [for (var k = 0; k < t.maxVisible; k++) Ship()];

  final List<FerryRoute> routes;
  final TuningNatureShips t;
  final List<Ship> _pool;
  int _count = 0;

  bool get isEmpty => routes.isEmpty;

  /// The ships placed by the last [update], nearest first (ties: lower route index).
  int get count => _count;
  Ship operator [](int k) => _pool[k];

  /// Places the ships at world time [time] for a car at ([carX], [carY]).
  void update(double time, double carX, double carY) {
    _count = 0;
    final cap = _pool.length;
    if (cap == 0) return;
    final view = t.viewM;
    for (var i = 0; i < routes.length; i++) {
      final r = routes[i];
      final len = r.length;
      // A route shorter than two hulls has no ship.
      if (len < 2 * t.lengthM) continue;
      final a = shipAlong(i, len, time, t.speedMps, t.dwellS);
      // Segment holding s (the last one at s = len).
      final cum = r.cum, p = r.pts;
      var j = 0;
      while (j < cum.length - 2 && cum[j + 1] <= a.s) {
        j++;
      }
      final segL = cum[j + 1] - cum[j];
      final f = segL > 0 ? ((a.s - cum[j]) / segL).clamp(0.0, 1.0) : 0.0;
      final x = p[2 * j] + (p[2 * j + 2] - p[2 * j]) * f;
      final y = p[2 * j + 1] + (p[2 * j + 3] - p[2 * j + 1]) * f;
      final dx = x - carX, dy = y - carY;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d > view) continue;
      // Insert sorted by distance; an equal distance keeps the earlier (lower) index first.
      var at = _count;
      while (at > 0 && _pool[at - 1].dist > d) {
        at--;
      }
      if (at >= cap) continue;
      final s = _count < cap ? _pool[_count] : _pool[cap - 1];
      for (var m = (_count < cap ? _count : cap - 1); m > at; m--) {
        _pool[m] = _pool[m - 1];
      }
      _pool[at] = s;
      if (_count < cap) _count++;
      var h = math.atan2(p[2 * j + 3] - p[2 * j + 1], p[2 * j + 2] - p[2 * j]);
      if (!a.forward) h += math.pi;
      s
        ..route = i
        ..x = x
        ..y = y
        ..z = r.z
        ..heading = h
        ..dist = d;
    }
  }
}

/// The hull outline (specs/nature.md "Vzhled"): an elongated hexagon [length] × [beam] with a
/// pointed bow (+x) and stern, straight sides over the middle half; x, y pairs counter-clockwise.
Float64List shipHull(double length, double beam) {
  final l = length / 2, q = length / 4, b = beam / 2;
  return Float64List.fromList([l, 0, q, b, -q, b, -l, 0, -q, -b, q, -b]);
}

/// [outline] (convex, counter-clockwise) moved [d] metres inwards: every edge shifted along its
/// inner normal, corners where the shifted neighbours meet (the deck: the hull less 1 m).
Float64List insetOutline(Float64List outline, double d) {
  final n = outline.length ~/ 2;
  final out = Float64List(outline.length);
  for (var k = 0; k < n; k++) {
    final p = (k + n - 1) % n, j = (k + 1) % n;
    // Edges p→k and k→j, their inner (left) normals.
    var ax = outline[2 * k] - outline[2 * p], ay = outline[2 * k + 1] - outline[2 * p + 1];
    var bx = outline[2 * j] - outline[2 * k], by = outline[2 * j + 1] - outline[2 * k + 1];
    final la = math.sqrt(ax * ax + ay * ay), lb = math.sqrt(bx * bx + by * by);
    ax /= la;
    ay /= la;
    bx /= lb;
    by /= lb;
    // The corner moves along the bisector of the normals by d / cos(half the turn).
    final nx = -ay - by, ny = ax + bx;
    final c = 1 + (-ay * -by + ax * bx);
    out[2 * k] = outline[2 * k] + nx * d / c;
    out[2 * k + 1] = outline[2 * k + 1] + ny * d / c;
  }
  return out;
}
