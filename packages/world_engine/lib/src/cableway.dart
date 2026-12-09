import 'dart:math' as math;
import 'dart:typed_data';

import 'package:shared_gen/citypack_pb.dart' as pb;

import 'view3d.dart' show fogFactor;

/// A cable car as scenery (specs/models.md v10 "Lanovka", `Models.cableways`): stations in world
/// metres, z = game height of the cable anchor.
class CablewayData {
  CablewayData(this.id, this.stations);

  factory CablewayData.fromPb(pb.Cableway c) {
    final n = c.stations.length ~/ 3;
    final s = Float64List(3 * n);
    for (var i = 0; i < 3 * n; i++) {
      s[i] = c.stations[i] / 10;
    }
    return CablewayData(c.id, s);
  }

  final String id;

  /// x, y, z per station (m).
  final Float64List stations;

  int get stationCount => stations.length ~/ 3;
}

/// One span (two consecutive stations) in metres; [index] counts over all cableways and their
/// spans (the cabin phase).
class CableSpan {
  CableSpan(this.index, this.ax, this.ay, this.az, this.bx, this.by, this.bz)
    : length = math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));

  final int index;
  final double ax, ay, az, bx, by, bz;

  /// Horizontal length (m).
  final double length;

  /// Unit horizontal direction a → b.
  double get dirX => length > 1e-9 ? (bx - ax) / length : 1;
  double get dirY => length > 1e-9 ? (by - ay) / length : 0;

  /// Heading a → b (rad from +x towards +y).
  double get heading => math.atan2(by - ay, bx - ax);

  /// Cable height at [u] ∈ [0, 1] with the sag: lerp(z_a, z_b, u) − sag_frac · L · 4u(1 − u).
  double cableZ(double u, double sagFrac) => az + (bz - az) * u - sagFrac * length * 4 * u * (1 - u);

  /// Point of the cable [side] (+1 left, −1 right of a → b, [gauge] apart) at [u]: x, y.
  (double, double) cableXY(double u, double side, double gauge) {
    final o = side * gauge / 2;
    return (ax + (bx - ax) * u - dirY * o, ay + (by - ay) * u + dirX * o);
  }
}

/// All spans of [ways] in order (cableways, then their stations).
List<CableSpan> cableSpans(List<CablewayData> ways) {
  final out = <CableSpan>[];
  for (final w in ways) {
    final s = w.stations;
    for (var k = 0; k + 1 < w.stationCount; k++) {
      out.add(CableSpan(out.length, s[3 * k], s[3 * k + 1], s[3 * k + 2], s[3 * k + 3], s[3 * k + 4], s[3 * k + 5]));
    }
  }
  return out;
}

/// Where cabin A of span [i] is at world time [t] (specs/models.md "Kabinky"): u ∈ [0, 1] along
/// the span; cabin B is at 1 − u. [run] = L / speed, [dwell] at each station.
double cabinU(int i, double t, double run, double dwell) {
  final period = 2 * (run + dwell);
  if (period <= 0) return 0;
  final k = i * 0.618034;
  final phi = (k - k.floorToDouble()) * period;
  final tau = (t + phi) % period;
  if (tau < dwell) return 0;
  if (tau < dwell + run) return run > 0 ? (tau - dwell) / run : 1;
  if (tau < 2 * dwell + run) return 1;
  return run > 0 ? 1 - (tau - 2 * dwell - run) / run : 0;
}

/// Pull-in factor of far scenery (specs/models.md "Vtažení"): k = min(1, drawM / (d + r)), [d] the
/// anchor's distance from the eye, [r] the reach of the geometry around the anchor (massif radius,
/// span length), so no vertex lies farther than drawM; every vertex P is drawn at E + (P − E) · k
/// (same projection, nearer depth).
double pullInK(double drawM, double d, [double r = 0]) => d + r > drawM ? drawM / (d + r) : 1.0;

/// Haze instead of the scene fog: h = min(hazeMax, fog(d)).
double farHaze(double d, double hazeMax) => math.min(hazeMax, fogFactor(d));

/// Far enlargement (specs/models.md "Zvětšení v dálce"): s = clamp(d / refM, 1, maxScale), real
/// size up to [refM] from the eye.
double farScale(double d, double refM, double maxScale) =>
    refM > 0 ? (d / refM).clamp(1.0, math.max(1.0, maxScale)) : 1.0;
