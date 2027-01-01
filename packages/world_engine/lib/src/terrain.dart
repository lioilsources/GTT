import 'dart:math' as math;
import 'dart:typed_data';

import 'package:shared_gen/citypack_pb.dart' as pb;

import 'chunk.dart';
import 'model.dart';

/// One loaded chunk's terrain grid (game heights in metres) and hillshade.
class TerrainGrid {
  TerrainGrid(this.h, this.shade);
  final Float32List h;
  final Uint8List? shade;
}

/// Heights of the world (specs/terrain.md "Výška pod bodem"): the terrain grids of the loaded
/// chunks and the road graph's profiles. A pack without `terrain_version` is flat: every height
/// is 0, every gradient 0. Pure logic (port of web/src/world/terrain.ts).
class Terrain {
  Terrain(pb.Manifest m, this.graph)
    : enabled = m.terrainVersion > 0,
      z0 = m.z0M,
      exaggeration = m.exaggeration > 0 ? m.exaggeration : 1,
      chunkM = m.chunkM > 0 ? m.chunkM.toDouble() : 256 {
    step = chunkM / (terrainN - 1);
  }

  final RoadGraph graph;

  /// The pack carries heights (manifest.terrain_version > 0).
  bool enabled;

  /// Real elevation of game height 0 (m).
  final double z0;
  final double exaggeration;
  final double chunkM;

  /// Grid step (m): chunk_m / 32.
  late final double step;

  final Map<int, TerrainGrid> _grids = {};

  /// Bumped when a grid is added or removed (users rebuild what depends on it).
  int version = 0;

  static int _key(int x, int y) => (x + 32768) << 16 | (y + 32768);

  void addChunk(ChunkData c) {
    final h = c.terrain;
    if (!enabled || h == null) return;
    _grids[_key(c.x, c.y)] = TerrainGrid(h, c.shade);
    version++;
  }

  void removeChunk(ChunkData c) {
    if (_grids.remove(_key(c.x, c.y)) != null) version++;
  }

  bool hasGrid(int cx, int cy) => _grids.containsKey(_key(cx, cy));

  /// The grid of chunk (cx, cy) or null.
  TerrainGrid? grid(int cx, int cy) => _grids[_key(cx, cy)];

  /// Bilinear terrain height at (x, y), or null outside the loaded chunks (flat pack: 0).
  double? terrainAt(double x, double y) {
    if (!enabled) return 0;
    final cx = (x / chunkM).floor(), cy = (y / chunkM).floor();
    final g = _grids[_key(cx, cy)];
    if (g == null) return null;
    return bilinear(g.h, (x - cx * chunkM) / step, (y - cy * chunkM) / step);
  }

  /// Hillshade 0–255 at (x, y) (128 = flat, also outside the loaded chunks and in a flat pack).
  double shadeAt(double x, double y) {
    if (!enabled) return 128;
    final cx = (x / chunkM).floor(), cy = (y / chunkM).floor();
    final g = _grids[_key(cx, cy)];
    final s = g?.shade;
    if (s == null) return 128;
    return bilinear(s, (x - cx * chunkM) / step, (y - cy * chunkM) / step);
  }

  /// Height of the node nearest to (x, y) (specs/terrain.md: outside the loaded chunks).
  /// The search grows from 25 m to 400 m: one 400 m search scans thousands of road segments, and
  /// drawing asked for it per point (specs/diag.md v2), while a road is nearly always much closer.
  double nearestNodeZ(double x, double y) {
    final g = graph;
    EdgeHit? hit;
    for (var m = 25.0; hit == null && m <= 400; m *= 2) {
      hit = g.nearest(x, y, maxDist: m);
    }
    if (hit == null) return 0;
    final e = hit.edge;
    final ax = g.nodeXY[2 * e.from], ay = g.nodeXY[2 * e.from + 1];
    final bx = g.nodeXY[2 * e.to], by = g.nodeXY[2 * e.to + 1];
    final da = (x - ax) * (x - ax) + (y - ay) * (y - ay), db = (x - bx) * (x - bx) + (y - by) * (y - by);
    return g.nodeZ[da <= db ? e.from : e.to];
  }

  /// Height of an edge's surface under (x, y): projection onto its polyline, linear between vertices.
  double edgeZ(RoadEdge e, double x, double y) {
    final ez = e.z;
    if (!enabled || ez == null || ez.isEmpty) return 0;
    final p = e.pts;
    var best = double.infinity;
    var z = ez[0];
    for (var s = 0; s + 1 < e.pointCount; s++) {
      final ax = p[2 * s], ay = p[2 * s + 1], bx = p[2 * s + 2], by = p[2 * s + 3];
      final dx = bx - ax, dy = by - ay;
      final l2 = dx * dx + dy * dy;
      final t = l2 == 0 ? 0.0 : (((x - ax) * dx + (y - ay) * dy) / l2).clamp(0.0, 1.0);
      final qx = ax + dx * t - x, qy = ay + dy * t - y;
      final d = qx * qx + qy * qy;
      if (d < best) {
        best = d;
        z = e.zOnSeg(s, t);
      }
    }
    return z;
  }

  /// groundZ(x, y, surface) of specs/terrain.md: the edge's surface when [surface] is an edge,
  /// else the terrain (the nearest node's height outside the loaded chunks).
  double groundZ(double x, double y, RoadEdge? surface) {
    if (!enabled) return 0;
    if (surface != null) return edgeZ(surface, x, y);
    return terrainAt(x, y) ?? nearestNodeZ(x, y);
  }

  /// Gradient (m/m) of groundZ at (x, y) by central differences over ±1 m.
  (double, double) grad(double x, double y, RoadEdge? surface) {
    if (!enabled) return (0, 0);
    return (
      (groundZ(x + 1, y, surface) - groundZ(x - 1, y, surface)) / 2,
      (groundZ(x, y + 1, surface) - groundZ(x, y - 1, surface)) / 2,
    );
  }

  /// Height of a thing on layer [layer] at (x, y) for drawing: on the ground the terrain, on a
  /// bridge or in a tunnel the nearest edge of that layer.
  double heightAt(double x, double y, int layer) {
    if (!enabled) return 0;
    if (layer != 0) {
      final hit = graph.nearest(x, y, maxDist: 30, where: (e) => e.drawLayer == layer);
      if (hit != null) return hit.edge.zAt(hit.t * hit.edge.length);
    }
    return terrainAt(x, y) ?? nearestNodeZ(x, y);
  }

  /// Height a vehicle known only by its pose stands at for drawing (specs/traffic.md v10: trams,
  /// Spolu ghosts, race rivals): the surface of the road under it on [layer], the one that runs along
  /// [heading] first (two roads crossing at different heights); off every road [heightAt].
  double vehicleZ(double x, double y, double heading, int layer) {
    if (!enabled) return 0;
    final hx = math.cos(heading), hy = math.sin(heading);
    EdgeHit? best;
    var along = false;
    for (final h in graph.near(x, y, 20)) {
      if (h.dist > h.edge.width / 2 || h.edge.z == null || h.edge.layerAt(h.t) != layer) continue;
      final a = (h.dirX * hx + h.dirY * hy).abs() >= 0.7;
      if (best != null && (along && !a || along == a && h.dist >= best.dist)) continue;
      best = h;
      along = a;
    }
    return best == null ? heightAt(x, y, layer) : best.edge.zAt(best.t * best.edge.length);
  }

  /// Height a vehicle of [layer] with its own surface [z] is drawn at (specs/traffic.md v11): where ground
  /// roads overlap at different heights the upper one shows, so the vehicle stands on that one; the lift
  /// grows over the first 1.5 m inside the other road.
  double topZ(double x, double y, double z, int layer) {
    if (!enabled || layer != 0) return z;
    var top = z;
    for (final h in graph.near(x, y, 20)) {
      final e = h.edge, inside = e.width / 2 - h.dist;
      if (inside <= 0 || !e.kept || e.bridge || e.tunnel || e.z == null || e.layerAt(h.t) != 0) continue;
      final d = e.zAt(h.t * e.length) - z;
      if (d > 0 && d <= 1.5) top = math.max(top, z + d * math.min(1.0, inside / 1.5));
    }
    return top;
  }

  /// Approximate real elevation (m) of game height [z] (specs/terrain.md HUD).
  double altitude(double z) => z0 + z / exaggeration;
}

/// Bilinear sample of a [terrainN]² grid at fractional grid coordinates (clamped to the grid).
double bilinear(List<num> h, double u, double v) {
  const n = terrainN;
  final i = u.floor().clamp(0, n - 2), j = v.floor().clamp(0, n - 2);
  final fu = (u - i).clamp(0.0, 1.0), fv = (v - j).clamp(0.0, 1.0);
  final a = h[j * n + i], b = h[j * n + i + 1], c = h[(j + 1) * n + i], d = h[(j + 1) * n + i + 1];
  return (a * (1 - fu) + b * fu) * (1 - fv) + (c * (1 - fu) + d * fu) * fv;
}

bool _groundEdge(RoadEdge e) => !e.bridge && !e.tunnel && e.layerFrom == 0 && e.layerTo == 0;

/// Whether the car rides an edge's own surface (specs/terrain.md: ramps, bridges, tunnels).
bool ridesEdge(RoadEdge? e, int layer, double dist, double margin) {
  if (e == null || e.z == null) return false;
  if (layer != 0) return true;
  return !_groundEdge(e) && dist <= e.width / 2 + margin;
}

/// Collision layer of the player's car on its road edge (specs/terrain.md v3 "Konstrukce"): the
/// tracker's layer, except on the layer-0 part of a structure (a bridge, also an Overture level-0
/// one, or a ramp): where its surface stands more than [clear] above the terrain it counts as +1,
/// more than [clear] below it as −1, while the car is on that surface.
int structureLayer(
  RoadEdge e,
  int layer,
  double dist,
  double margin,
  double edgeZ,
  double? terrainZ,
  double carZ,
  double clear,
) {
  if (layer != 0 || e.z == null) return layer;
  if (_groundEdge(e)) return 0;
  if (dist > e.width / 2 + margin || !onSurface(edgeZ, terrainZ, carZ, clear)) return 0;
  if (terrainZ != null && edgeZ < terrainZ - clear) return -1;
  return terrainZ != null && edgeZ > terrainZ + clear ? 1 : 0;
}

/// Whether a tunnel edge holds the car between its walls (specs/terrain.md v8): in from [mouth]
/// metres of its ends (a third of a short one), within the road and on its surface. Its layer
/// is then −1 however shallow the tunnel is: the buildings over it leave the car alone and rails keep
/// it on the road. [was] = held in the last step: it lasts to the end of the tunnel.
bool tunnelHolds(
  RoadEdge e,
  double along,
  double dist,
  double margin,
  double mouth,
  bool was,
  double edgeZ,
  double? terrainZ,
  double carZ,
  double clear,
) {
  if (!e.tunnel) return false;
  if (e.z != null && !onSurface(edgeZ, terrainZ, carZ, clear)) return false;
  if (was) return dist <= e.width / 2 + margin;
  final m = math.min(mouth, e.length / 3);
  return dist <= e.width / 2 && along >= m && along <= e.length - m;
}

/// The height of a road under the car changed by [dz] over [moved] m: too steep for a road, so its axis
/// projection jumped (2 cm of slack for a car nearly standing).
bool axisJumps(double dz, double moved, double maxGrade) => dz.abs() > moved * maxGrade + 0.02;

/// A ground road [dz] above the terrain (negative = under it) is a surface of its own. It is drawn at its
/// own height, so the car follows it from [follow] m up, and once on it ([on]) until half of that. Under
/// the terrain only from [clear]: a higher road drawn over this one holds the car till then.
bool leavesTerrain(double dz, bool on, double follow, double clear) => dz > (on ? follow / 2 : follow) || dz < -clear;

/// The car (body height [carZ]) is on an edge surface at [edgeZ], or over it: not more than
/// [clear] below it. A surface sunk under the terrain (a tunnel mouth) needs both ways.
bool onSurface(double edgeZ, double? terrainZ, double carZ, double clear) {
  if (carZ < edgeZ - clear) return false;
  return !(terrainZ != null && edgeZ < terrainZ - clear) || carZ <= edgeZ + clear;
}

/// [structureLayer] for a pack without heights: on the layer-0 half of a ramp the car is on the
/// structure's layer while within width/2 + margin of the axis, but only when it got onto the edge
/// along the graph ([linked]), never from a road under it.
int flatStructureLayer(RoadEdge e, int layer, double dist, double margin, bool linked) {
  if (layer != 0 || !linked || e.layerFrom == e.layerTo) return layer;
  return dist > e.width / 2 + margin ? 0 : e.drawLayer;
}

/// Uphill arrows on road segments steeper than this, every [arrowSpacingM] metres
/// (specs/terrain.md "Nápovědy reliéfu shora").
const double arrowGrade = 0.08;
const double arrowSpacingM = 24.0;

/// Projection of client F (specs/terrain.md "Jednotná zobrazená výška"): the factor s for a point
/// [dz] = z − z_ref above the reference at camera height [h] (dz clamped to [−2H, 0.8H]).
double projectionScale(double dz, double h) {
  final d = dz.clamp(-2 * h, 0.8 * h);
  return h / (h - d);
}

/// Per-frame top-down projection of client F (specs/terrain.md "Jednotná zobrazená výška"):
/// a point at height z moves away from the vanishing point (the point under the camera) by
/// `s = H / (H − (z − z_ref))`. Off (a flat pack) it is the identity.
class Relief {
  bool on = false;
  double vpX = 0;
  double vpY = 0;

  /// The smoothed ground height under the car.
  double zRef = 0;

  /// Camera height above z_ref (`camera.topdown.height_m`).
  double h = 250;

  /// Heights of things on the map (traffic, props); null = flat.
  Terrain? terrain;

  /// Bumped every frame the projection moved (cached projected meshes compare it).
  int frame = 0;

  double scale(double z) => on ? projectionScale(z - zRef, h) : 1;

  /// Follows the ground [g] under the car at `zRefRate` (1/s); [snap] jumps (start, teleports).
  void follow(double g, double dt, double rate, {bool snap = false}) {
    zRef = snap || dt <= 0 ? g : zRef + (g - zRef) * (1 - math.exp(-rate * dt));
  }

  /// Projects pairs of [xy] with per-point heights [z] into [out] (same length as [xy]).
  void project(Float32List xy, Float32List z, Float32List out) {
    final n = z.length;
    for (var i = 0; i < n; i++) {
      final s = projectionScale(z[i] - zRef, h);
      out[2 * i] = vpX + (xy[2 * i] - vpX) * s;
      out[2 * i + 1] = vpY + (xy[2 * i + 1] - vpY) * s;
    }
  }

  /// (x, y) of a thing at height [z] on screen (world metres after projection).
  (double, double) at(double x, double y, double z) {
    if (!on) return (x, y);
    final s = projectionScale(z - zRef, h);
    return (vpX + (x - vpX) * s, vpY + (y - vpY) * s);
  }

  /// [at] for a thing of layer [layer] standing on the ground or its road.
  (double, double) onMap(double x, double y, [int layer = 0]) {
    final t = terrain;
    if (!on || t == null) return (x, y);
    return at(x, y, t.heightAt(x, y, layer));
  }

  /// [at] for a thing whose height [z] of the loaded [terrain] is known.
  (double, double) onMapZ(double x, double y, double Function(Terrain t) z) {
    final t = terrain;
    return !on || t == null ? (x, y) : at(x, y, z(t));
  }

  /// [at] for a vehicle known only by its pose (specs/traffic.md v10): a tram, a shared-ride car or
  /// a computer driver on the road under it.
  (double, double) onRoad(double x, double y, double heading, int layer) =>
      onMapZ(x, y, (t) => t.vehicleZ(x, y, heading, layer));

  /// Displayed height (m) of a building whose flat extrusion factor is [s] (the same factor on a
  /// plain: H / (H − h) = s).
  double heightOfScale(double s) => h * (1 - 1 / s);
}
