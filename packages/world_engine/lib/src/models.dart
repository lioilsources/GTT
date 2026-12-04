import 'dart:math' as math;
import 'dart:typed_data';

import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart' show Tuning;

import 'chunk.dart';
import 'model.dart' show City;
import 'tuning.dart';

/// One source building of a landmark model (specs/models.md, `ModelPart`) in world metres, as W
/// keeps it (web/src/world/models.ts): positions in single precision, so both clients drop the
/// same degenerate triangles.
class ModelPart3 {
  ModelPart3({
    required this.ax,
    required this.ay,
    required this.baseZ,
    required this.pos,
    required this.tris,
    required this.roles,
    required this.surfaces,
  });

  /// Anchor (m).
  final double ax;
  final double ay;

  /// Game height of the foot (m).
  final double baseZ;

  /// x, y absolute (m), z real metres above the foot, per vertex.
  final Float32List pos;
  final Uint32List tris;

  /// `ModelRole` per triangle.
  final Uint8List roles;

  /// `ModelSurface` per triangle (v2); empty in a v1 pack.
  final Uint8List surfaces;
}

/// One landmark model as client F draws it (specs/models.md): the roof plan from above, the parts
/// (the full mesh) in the 3D views.
class ModelData {
  ModelData({
    required this.landmarkId,
    required this.plan,
    required this.replaces,
    required this.cx,
    required this.cy,
    required this.radius,
    required this.tris,
    this.parts = const [],
    this.minX = 0,
    this.minY = 0,
    this.maxX = 0,
    this.maxY = 0,
  });

  final String landmarkId;

  /// Source buildings of the full model (3D views); empty in a model without parts.
  final List<ModelPart3> parts;

  /// Bounding box of the roof plan (m; W `modelDistance`).
  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  /// Roof-plan polygons as prisms from the ground to `height_m`, sorted by height ascending (the
  /// 2D draw order of the spec). Each has [BuildingData.planShade] 0–3 and `landmark` 1.
  final List<BuildingData> plan;

  /// Pack buildings the plan stands in for: chunk key → indices into `Chunk.buildings`.
  final Map<int, Set<int>> replaces;

  /// Centre and radius of the plan's bounding circle (m), for culling and the painter order.
  final double cx;
  final double cy;
  final double radius;
  final int tris;
}

/// A roof-plan polygon (`PlanPoly`, rings like `Building`: dm absolute, outer CCW, holes CW) as a
/// [BuildingData]. The base height (`base_z_dm`) is not used: F draws a flat world.
BuildingData? planBuilding(pb.PlanPoly p) {
  final n = p.points.length ~/ 2;
  if (n < 3 || n > 65535 || p.triangles.isEmpty) return null;
  final xy = Float32List(2 * n);
  for (var i = 0; i < 2 * n; i++) {
    xy[i] = p.points[i] / 10;
  }
  final ends = Int32List.fromList(p.ringEnds.isEmpty ? [n] : p.ringEnds);
  final outer = ends.first;
  var sx = 0.0, sy = 0.0;
  for (var i = 0; i < outer; i++) {
    sx += xy[2 * i];
    sy += xy[2 * i + 1];
  }
  final cx = sx / outer, cy = sy / outer;
  var r2 = 0.0;
  for (var i = 0; i < outer; i++) {
    final dx = xy[2 * i] - cx, dy = xy[2 * i + 1] - cy;
    r2 = math.max(r2, dx * dx + dy * dy);
  }
  final wallU = Float32List(n);
  var start = 0;
  for (final end in ends) {
    var u = 0.0;
    for (var i = start; i < end; i++) {
      wallU[i] = u;
      final j = i + 1 < end ? i + 1 : start;
      final dx = xy[2 * j] - xy[2 * i], dy = xy[2 * j + 1] - xy[2 * i + 1];
      u += math.sqrt(dx * dx + dy * dy);
    }
    start = end;
  }
  return BuildingData(
    xy: xy,
    ringEnds: ends,
    roof: Uint16List.fromList(p.triangles),
    height: math.max(0.1, p.heightM),
    minHeight: 0,
    landmark: 1,
    collide: false,
    seed: 0,
    cx: cx,
    cy: cy,
    radius: math.sqrt(r2),
    wallU: wallU,
    planShade: p.shade.clamp(0, 3),
  );
}

/// `models.pb` → what F draws. Models without a roof plan are skipped (nothing to draw instead of
/// the footprints, so those stay).
List<ModelData> prepareModels(pb.Models m) {
  final out = <ModelData>[];
  for (final md in m.models) {
    final plan = md.roofPlan.map(planBuilding).whereType<BuildingData>().toList();
    if (plan.isEmpty) continue;
    plan.sort((a, b) => a.height.compareTo(b.height));
    var x0 = double.infinity, y0 = double.infinity, x1 = -double.infinity, y1 = -double.infinity;
    for (final b in plan) {
      for (var i = 0; i < b.xy.length; i += 2) {
        x0 = math.min(x0, b.xy[i]);
        x1 = math.max(x1, b.xy[i]);
        y0 = math.min(y0, b.xy[i + 1]);
        y1 = math.max(y1, b.xy[i + 1]);
      }
    }
    final parts = [
      for (final p in md.parts)
        if (p.triangles.isNotEmpty) _part(p),
    ];
    final replaces = <int, Set<int>>{};
    for (final r in md.replaces) {
      (replaces[City.chunkKey(r.chunkX, r.chunkY)] ??= <int>{}).add(r.index);
    }
    out.add(
      ModelData(
        landmarkId: md.landmarkId,
        plan: plan,
        replaces: replaces,
        cx: (x0 + x1) / 2,
        cy: (y0 + y1) / 2,
        radius: math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0)) / 2,
        tris: md.tris,
        parts: parts,
        minX: x0,
        minY: y0,
        maxX: x1,
        maxY: y1,
      ),
    );
  }
  return out;
}

/// All buildings replaced by any model: chunk key → indices into `Chunk.buildings`.
Map<int, Set<int>> replacedBuildings(List<ModelData> models) {
  final out = <int, Set<int>>{};
  for (final m in models) {
    m.replaces.forEach((k, s) => (out[k] ??= <int>{}).addAll(s));
  }
  return out;
}

ModelPart3 _part(pb.ModelPart p) {
  final ax = p.anchorX / 10, ay = p.anchorY / 10;
  final src = p.positions;
  final pos = Float32List(src.length);
  for (var i = 0; i + 2 < src.length; i += 3) {
    pos[i] = ax + src[i] / 10;
    pos[i + 1] = ay + src[i + 1] / 10;
    pos[i + 2] = src[i + 2] / 10;
  }
  final n = src.length ~/ 3;
  final tris = Uint32List.fromList(p.triangles);
  // An index out of range would read garbage: such a triangle points at vertex 0 (degenerate).
  for (var i = 0; i < tris.length; i++) {
    if (tris[i] >= n) tris[i] = 0;
  }
  return ModelPart3(
    ax: ax,
    ay: ay,
    baseZ: p.baseZDm / 10,
    pos: pos,
    tris: tris,
    roles: Uint8List.fromList(p.roles),
    surfaces: Uint8List.fromList(p.surfaces),
  );
}

/// Distance (m) from ([x], [y]) to the model's roof-plan bounding box (W `modelDistance`).
double modelDistance(ModelData m, double x, double y) {
  final dx = math.max(math.max(m.minX - x, 0.0), x - m.maxX);
  final dy = math.max(math.max(m.minY - y, 0.0), y - m.maxY);
  return math.sqrt(dx * dx + dy * dy);
}

/// Which models the 3D views draw in full (specs/models.md "Šikmý pohled", W `fullModels`): within
/// [nearM] of the car, kept until [nearM] + [hysteresisM], at most [maxFull], the nearest win
/// (ties by index). [shown] is last frame's set.
Set<int> fullModels(List<double> dists, Set<int> shown, double nearM, double hysteresisM, int maxFull) {
  final cand = <int>[];
  for (var i = 0; i < dists.length; i++) {
    final d = dists[i];
    if (d <= nearM || (shown.contains(i) && d <= nearM + hysteresisM)) cand.add(i);
  }
  cand.sort((a, b) {
    final c = dists[a].compareTo(dists[b]);
    return c != 0 ? c : a - b;
  });
  return cand.take(math.max(0, maxFull)).toSet();
}

/// Mesh of a model triangle (specs/models.md v2 "Fasáda"): window walls, stone walls, roofs.
enum ModelMeshKind { walls, stone, roofs }

/// The sun and light of a palette, for the pure model geometry.
typedef ModelLight = ({double ambient, double sunX, double sunY, double roofLight});

/// Window texture of buildings: texture units per metre (W modelGeometry.ts, 256 px texture).
const double _uPerM = 16 / 256;
const double _vPerM = 20 / 256;

/// The roof texture holds four seams across.
const int _roofSeamsPerTile = 4;

/// Triangles of one model mesh: per vertex x, y, z, u, v, light, role ([modelVertexStride]
/// doubles), three vertices per triangle, in source order.
class ModelTriList {
  final v = <double>[];
  int get triangles => v.length ~/ (3 * modelVertexStride);
}

const int modelVertexStride = 7;

/// A v1 pack has no surfaces: roofs are the roof-like roles.
bool _isRoof(ModelPart3 p, int t) {
  if (t < p.surfaces.length) return p.surfaces[t] == pb.ModelSurface.SURFACE_ROOF.value;
  final r = t < p.roles.length ? p.roles[t] : pb.ModelRole.ROLE_WALL.value;
  return r == pb.ModelRole.ROLE_ROOF.value ||
      r == pb.ModelRole.ROLE_COPPER.value ||
      r == pb.ModelRole.ROLE_GOLD.value ||
      r == pb.ModelRole.ROLE_SLATE.value;
}

/// Texture coordinates of a model vertex (specs/models.md v2 "Fasáda", W `modelUV`): ([tx], [ty])
/// the horizontal tangent of the face, [h] the displayed height above the foot.
(double, double) modelUV(ModelMeshKind kind, double x, double y, double h, double tx, double ty, Tuning t) {
  final s = x * tx + y * ty;
  final m = t.models;
  return switch (kind) {
    ModelMeshKind.roofs => (s / (_roofSeamsPerTile * m.roofSeamM), 0.5),
    ModelMeshKind.stone => (s / m.facadeBayM, h / m.facadeStoreyM),
    ModelMeshKind.walls => (s * _uPerM, h * _vPerM),
  };
}

/// The full model (specs/models.md "Šikmý pohled", port of W `modelTris`): vertices at z = base_z
/// + displayHeight(z_v) (z_v ≤ 0 as is), flat light per triangle (walls ambient + (1 − ambient) ×
/// max(0, n · sun), roofs roofLight, in between by the slope); each triangle into the list of its
/// texture. [relief] false = a flat pack (base 0). Degenerate triangles are dropped.
Map<ModelMeshKind, ModelTriList> modelTriangles(ModelData m, Tuning t, ModelLight l, {bool relief = true}) {
  final out = {for (final k in ModelMeshKind.values) k: ModelTriList()};
  final camH = 1 / t.extrusion.k;
  double disp(double z) => z <= 0 ? z : camH * (1 - 1 / extrusionScale(z, t));
  for (final p in m.parts) {
    final base = relief ? p.baseZ : 0.0;
    final P = p.pos, tris = p.tris;
    for (var k = 0; k + 2 < tris.length; k += 3) {
      final a = 3 * tris[k], b = 3 * tris[k + 1], c = 3 * tris[k + 2];
      final ax = P[a], ay = P[a + 1], az = base + disp(P[a + 2]);
      final bx = P[b], by = P[b + 1], bz = base + disp(P[b + 2]);
      final cx = P[c], cy = P[c + 1], cz = base + disp(P[c + 2]);
      final ux = bx - ax, uy = by - ay, uz = bz - az, vx = cx - ax, vy = cy - ay, vz = cz - az;
      final nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
      final nl = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (nl < 1e-9) continue;
      final nh = math.sqrt(nx * nx + ny * ny);
      final wall = l.ambient + (1 - l.ambient) * (nh > 1e-9 ? math.max(0.0, (nx * l.sunX + ny * l.sunY) / nh) : 0.0);
      final tz = nz.abs() / nl;
      final light = (1 - tz) * wall + tz * l.roofLight;
      final ti = k ~/ 3;
      final role = ti < p.roles.length ? p.roles[ti] : pb.ModelRole.ROLE_WALL.value;
      final kind = _isRoof(p, ti)
          ? ModelMeshKind.roofs
          : role == pb.ModelRole.ROLE_STONE.value
          ? ModelMeshKind.stone
          : ModelMeshKind.walls;
      final flat = nh <= 1e-6 * nl;
      final tx = flat ? 1.0 : -ny / nh, ty = flat ? 0.0 : nx / nh;
      final o = out[kind]!.v;
      for (final (x, y, z) in [(ax, ay, az), (bx, by, bz), (cx, cy, cz)]) {
        final (u, v) = modelUV(kind, x, y, z - base, tx, ty, t);
        o.addAll([x, y, z, u, v, light, role.toDouble()]);
      }
    }
  }
  return out;
}
