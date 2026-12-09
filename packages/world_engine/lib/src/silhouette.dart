import 'dart:math' as math;
import 'dart:typed_data';

import 'package:shared_gen/citypack_pb.dart' as pb;

import 'models.dart' show ModelLight;

/// A landmark seen from afar (specs/models.md v10 "Vzdálená silueta", `Models.silhouettes`): one
/// hand-built part and the terrain massif under it, in world metres.
class SilhouetteData {
  SilhouetteData({
    required this.landmarkId,
    required this.ax,
    required this.ay,
    required this.baseZ,
    required this.pos,
    required this.tris,
    required this.massif,
    required this.massifN,
    required this.massifStepM,
  });

  factory SilhouetteData.fromPb(pb.Silhouette s) {
    final p = s.part;
    final ax = p.anchorX / 10, ay = p.anchorY / 10, base = p.baseZDm / 10;
    final src = p.positions;
    final n = src.length ~/ 3;
    final pos = Float64List(3 * n);
    for (var i = 0; i < n; i++) {
      pos[3 * i] = ax + src[3 * i] / 10;
      pos[3 * i + 1] = ay + src[3 * i + 1] / 10;
      // Real metres above the foot, no building display scale.
      pos[3 * i + 2] = base + src[3 * i + 2] / 10;
    }
    final tris = Uint32List.fromList(p.triangles);
    for (var i = 0; i < tris.length; i++) {
      if (tris[i] >= n) tris[i] = 0;
    }
    final mn = s.massifN;
    final ok = mn >= 2 && s.massif.length == mn * mn;
    return SilhouetteData(
      landmarkId: s.landmarkId,
      ax: ax,
      ay: ay,
      baseZ: base,
      pos: pos,
      tris: tris,
      massif: ok ? Float64List.fromList([for (final v in s.massif) v / 10]) : Float64List(0),
      massifN: ok ? mn : 0,
      massifStepM: s.massifStepDm / 10,
    );
  }

  final String landmarkId;

  /// Anchor (m) and game height of the foot (m).
  final double ax, ay, baseZ;

  /// x, y, z per vertex, absolute (m).
  final Float64List pos;
  final Uint32List tris;

  /// massifN² game heights (m), rows from the south, west to east, centred on the anchor; empty
  /// without a massif.
  final Float64List massif;
  final int massifN;
  final double massifStepM;
}

/// Flat-lit triangles: x, y, z, light per vertex, three vertices per triangle.
class LitTris {
  LitTris(this.v);
  final Float32List v;
  int get vertexCount => v.length ~/ 4;
}

/// Light of a triangle like the models (specs/models.md "Šikmý pohled"): walls ambient + (1 −
/// ambient) × max(0, n · sun), flat faces roofLight, in between by the slope; null if degenerate.
double? triLight(
  double ax,
  double ay,
  double az,
  double bx,
  double by,
  double bz,
  double cx,
  double cy,
  double cz,
  ModelLight l,
) {
  final ux = bx - ax, uy = by - ay, uz = bz - az, vx = cx - ax, vy = cy - ay, vz = cz - az;
  final nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
  final nl = math.sqrt(nx * nx + ny * ny + nz * nz);
  if (nl < 1e-9) return null;
  final nh = math.sqrt(nx * nx + ny * ny);
  final wall = l.ambient + (1 - l.ambient) * (nh > 1e-9 ? math.max(0.0, (nx * l.sunX + ny * l.sunY) / nh) : 0.0);
  final tz = nz.abs() / nl;
  return (1 - tz) * wall + tz * l.roofLight;
}

/// The statue's lit triangles (degenerate ones dropped).
LitTris statueTris(SilhouetteData s, ModelLight l) {
  final out = <double>[];
  final p = s.pos, t = s.tris;
  for (var k = 0; k + 2 < t.length; k += 3) {
    final a = 3 * t[k], b = 3 * t[k + 1], c = 3 * t[k + 2];
    final li = triLight(p[a], p[a + 1], p[a + 2], p[b], p[b + 1], p[b + 2], p[c], p[c + 1], p[c + 2], l);
    if (li == null) continue;
    for (final i in [a, b, c]) {
      out.addAll([p[i], p[i + 1], p[i + 2], li]);
    }
  }
  return LitTris(Float32List.fromList(out));
}

/// The massif's lit triangles: two per cell, the diagonal from south-west to north-east; empty
/// without a massif.
LitTris massifTris(SilhouetteData s, ModelLight l) {
  final n = s.massifN;
  if (n < 2) return LitTris(Float32List(0));
  final out = Float32List(2 * (n - 1) * (n - 1) * 3 * 4);
  final h = s.massif, step = s.massifStepM, half = (n - 1) / 2;
  double xOf(int i) => s.ax + (i - half) * step;
  double yOf(int j) => s.ay + (j - half) * step;
  var o = 0;
  void tri(int i0, int j0, int i1, int j1, int i2, int j2) {
    final ax = xOf(i0), ay = yOf(j0), az = h[j0 * n + i0];
    final bx = xOf(i1), by = yOf(j1), bz = h[j1 * n + i1];
    final cx = xOf(i2), cy = yOf(j2), cz = h[j2 * n + i2];
    final li = triLight(ax, ay, az, bx, by, bz, cx, cy, cz, l) ?? l.roofLight;
    for (final (x, y, z) in [(ax, ay, az), (bx, by, bz), (cx, cy, cz)]) {
      out[o++] = x;
      out[o++] = y;
      out[o++] = z;
      out[o++] = li;
    }
  }

  for (var j = 0; j + 1 < n; j++) {
    for (var i = 0; i + 1 < n; i++) {
      tri(i, j, i + 1, j, i + 1, j + 1);
      tri(i, j, i + 1, j + 1, i, j + 1);
    }
  }
  return LitTris(out);
}
