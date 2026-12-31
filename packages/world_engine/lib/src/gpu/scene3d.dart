import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:shared_gen/citypack_pb.dart';
import 'package:shared_gen/shared_gen.dart';

import '../chunk.dart';
import '../extrusion.dart' show texPxPerMetreU, texPxPerMetreV;
import '../model.dart' show RoadGraph;
import '../tracks.dart' show TrackGraph;
import '../nature.dart';
import '../nature_view.dart';
import '../palette.dart';
import '../relief_mesh.dart';
import '../roads.dart';
import '../streaming.dart';
import '../style_geometry.dart' show roofBandOf;
import '../surface_core.dart';
import '../terrain.dart';
import '../tuning.dart';
import 'mesh3.dart';
import '../facades.dart';
import '../roofs.dart';
import '../textures.dart' show neonTexPx;
import '../tree_shapes.dart';

/// Static 3D meshes of one chunk (specs/camera.md v2 "Klient F (3D)"): built once per chunk and
/// palette, uploaded to the GPU by world3d.dart.

/// Bias layers (a small depth bias towards the eye per layer) of the tunnel layer, drawn with
/// depth writes.
abstract final class GroundLayer {
  static const double tunnel = 1; // + index in tunnelPasses
}

/// The terrain is drawn this far under its height (m): ground and roads on it, whose heights
/// come from the same grid at their own vertices (and road profiles a little under the grid at
/// junctions), stay in front of it; hills still hide what is behind them.
const double terrainSinkM = 1.5;

/// Ground kinds in the top-down paint order (renderer.dart).
const groundOrder = [GroundKind.PARK, GroundKind.PLAZA, GroundKind.RAIL, GroundKind.WATER, GroundKind.PEDESTRIAN];

/// Slots of the bridge stack: the bridge passes.
int get bridgeSlots => bridgePasses.length;

/// Slots of the ground stack in paint order: the ground kinds (park = the green classes, water =
/// the water classes, shore and bank), the road passes on the ground, the building cast shadows
/// (style A, specs/style.md v2), then the tram rails.
const int groundSlots = 5 + 6 + 1 + 1;

/// The cast-shadow slot of the ground stack. world3d.dart draws it with depth writes and a strict
/// depth test, so overlapping shadows (one building's quads, neighbours) are not blended twice.
const int shadowSlot = 5 + 6;

/// Cast shadows lie this far (m) over the terrain: in front of it for the strict test.
const double castShadowLiftM = 0.02;

/// Rails lie this far (m) over the terrain, above the shadows (specs/style.md: shadows under rails).
const double railLiftM = 0.05;

/// Rails of the 3D views are this wide (m): the top view's stroke is thinner than a pixel there.
const double railWidthM = 0.18;

/// Displayed height of a thing [h] metres tall (specs/terrain.md: the extrusion of the top view,
/// also used by W for buildings and trees in the oblique view).
double displayHeight(double h, Tuning t, double camH) {
  final s = extrusionScale(h, t);
  return camH * (1 - 1 / s);
}

/// The flat ground of one chunk in top-down paint order: one mesh whose index ranges per slot are
/// drawn slot by slot across all chunks without depth writes (the top view's painter order, so
/// small height differences at junctions do not let a lower layer through), on the terrain.
class GroundStack {
  GroundStack(this.mesh, this.start, this.count);
  final Mesh3 mesh;

  /// First index and index count of each of the [groundSlots] slots.
  final List<int> start;
  final List<int> count;
}

/// The 3D meshes of one chunk's ground: terrain (with depth), the ground stack, the bridge stack
/// (bridge passes in paint order; their depth is written afterwards) and the deck skirts.
typedef ChunkGround = ({Mesh3 terrain, GroundStack stack, GroundStack bridges, Mesh3 skirts});

/// Terrain, ground kinds (or nature green and water), roads and bridges of chunk [c].
ChunkGround buildGround(
  LoadedChunk c,
  RoadMeshes roads,
  Palette pal,
  Terrain terrain, {
  required bool nature,
  TrackGraph? tracks,
  double railGaugeM = 1.435,
  List<ReliefMesh> castShadows = const [],
  ui.Color? castShadowColor,
}) {
  final d = c.data;
  final cm = c.chunkM;
  final x0 = d.x * cm, y0 = d.y * cm;
  final shadeOn = terrain.enabled && d.shade != null;
  double shade(double x, double y) => shadeOn ? shadeFactor(terrain.shadeAt(x, y)) : 1;
  // 1. terrain (or a plain square), sunk under its height
  final tm = Mesh3(1100, 6200);
  final h = d.terrain;
  final land = pal.land;
  if (h != null) {
    const n = terrainN;
    final step = cm / (n - 1);
    final sh = d.shade;
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < n; i++) {
        final k = j * n + i;
        final s = sh == null ? 1.0 : shadeFactor(sh[k]);
        tm.vert(x0 + i * step, y0 + j * step, h[k] - terrainSinkM, 0, land.r * s, land.g * s, land.b * s);
      }
    }
    for (var j = 0; j + 1 < n; j++) {
      for (var i = 0; i + 1 < n; i++) {
        final a = j * n + i;
        tm.quad(a, a + 1, a + n + 1, a + n);
      }
    }
  } else {
    const z = -0.5;
    final a = tm.vert(x0, y0, z, 0, land.r, land.g, land.b);
    tm.vert(x0 + cm, y0, z, 0, land.r, land.g, land.b);
    tm.vert(x0 + cm, y0 + cm, z, 0, land.r, land.g, land.b);
    tm.vert(x0, y0 + cm, z, 0, land.r, land.g, land.b);
    tm.quad(a, a + 1, a + 2, a + 3);
  }
  // 2. the ground stack
  final m = Mesh3(4096, 12288);
  final start = List<int>.filled(groundSlots, 0), count = List<int>.filled(groundSlots, 0);
  void add(ReliefMesh? r, ui.Color col, {bool shaded = false, SurfaceKind? surface}) {
    if (r == null) return;
    m.addRelief(r.xy, r.z, r.indices, col, 0,
        shade: shaded ? shade : null, u: surface == null ? Mesh3.plainU : surfaceU(surface));
  }

  var slot = 0;
  void open() => start[slot] = m.indexCount;
  void close() => count[slot] = m.indexCount - start[slot++];
  final nm = nature ? c.natureMeshes : null;
  for (final kind in groundOrder) {
    open();
    if (nm != null && kind == GroundKind.PARK) {
      for (final b in GreenBucket.values) {
        add(nm.green[b], greenColor(b, pal), shaded: true);
      }
    } else if (nm != null && kind == GroundKind.WATER) {
      for (final b in WaterBucket.values) {
        add(nm.water[b], waterColor(b, pal));
      }
      add(nm.shore, pal.night ? pal.water : const ui.Color(Tokens.colorWaterShore));
      add(nm.bank, pal.night ? pal.water : const ui.Color(Tokens.colorWaterLine));
    } else {
      add(c.ground[kind], pal.ground(kind), shaded: kind != GroundKind.WATER);
    }
    close();
  }
  final rm = roads.chunk(c.key);
  for (final p in groundPasses) {
    open();
    if (rm != null && !(p == RoadPass.crosswalks && pal.night)) {
      add(rm[p], passColor(p, pal), shaded: true, surface: passSurface(p));
    }
    close();
  }
  // Building cast shadows (specs/style.md v2), by day in a style A city: the caller passes them.
  open();
  if (castShadowColor != null) {
    for (final r in castShadows) {
      m.addRelief(r.xy, r.z, r.indices, castShadowColor, 0, lift: castShadowLiftM);
    }
  }
  close();
  // Tram rails on the ground (specs/trams.md "Kreslení"): two strips per track, on the chunk's grid.
  open();
  if (tracks != null) {
    const rail = ui.Color(Tokens.colorTramsRail);
    final step = cm / (terrainN - 1);
    double zAt(double x, double y) => (h == null ? 0 : bilinear(h, (x - x0) / step, (y - y0) / step)) + railLiftM;
    for (final e in tracks.edges) {
      if (e.drawLayer != 0) continue;
      final n = e.pointCount;
      for (var i = 0; i + 1 < n; i++) {
        final ax = e.pts[2 * i], ay = e.pts[2 * i + 1], bx = e.pts[2 * i + 2], by = e.pts[2 * i + 3];
        final mx = (ax + bx) / 2, my = (ay + by) / 2;
        if (mx < x0 || mx >= x0 + cm || my < y0 || my >= y0 + cm) continue;
        final dx = bx - ax, dy = by - ay, l = math.sqrt(dx * dx + dy * dy);
        if (l < 1e-3) continue;
        final nx = -dy / l, ny = dx / l;
        final za = zAt(ax, ay), zb = zAt(bx, by);
        for (final side in const [-1.0, 1.0]) {
          final o = side * railGaugeM / 2;
          final o0 = o - railWidthM / 2, o1 = o + railWidthM / 2;
          final v0 = m.vert(ax + nx * o0, ay + ny * o0, za, 0, rail.r, rail.g, rail.b);
          final v1 = m.vert(bx + nx * o0, by + ny * o0, zb, 0, rail.r, rail.g, rail.b);
          final v2 = m.vert(bx + nx * o1, by + ny * o1, zb, 0, rail.r, rail.g, rail.b);
          final v3 = m.vert(ax + nx * o1, ay + ny * o1, za, 0, rail.r, rail.g, rail.b);
          m.quad(v0, v1, v2, v3);
        }
      }
    }
  }
  close();
  // 3. bridges and overpasses at their own height, in paint order like the ground (consecutive
  // segments of a ramp are not quite coplanar); the renderer writes their depth after painting
  // them, so what drives under them stays hidden.
  final bm = Mesh3(1024, 3072);
  final bs = List<int>.filled(bridgePasses.length, 0), bc = List<int>.filled(bridgePasses.length, 0);
  for (var k = 0; k < bridgePasses.length; k++) {
    bs[k] = bm.indexCount;
    final r = rm?[bridgePasses[k]];
    final sk = passSurface(bridgePasses[k]);
    if (r != null) {
      bm.addRelief(r.xy, r.z, r.indices, passColor(bridgePasses[k], pal), 0,
          u: sk == null ? Mesh3.plainU : surfaceU(sk));
    }
    bc[k] = bm.indexCount - bs[k];
  }
  return (terrain: tm, stack: GroundStack(m, start, count), bridges: GroundStack(bm, bs, bc), skirts: Mesh3(256, 768));
}

/// Tunnel roads of chunk [c] (drawn only while the player is inside, like the top view).
Mesh3? buildTunnel(LoadedChunk c, RoadMeshes roads, Palette pal) {
  final rm = roads.chunk(c.key);
  if (rm == null) return null;
  final m = Mesh3(256, 768);
  for (var k = 0; k < tunnelPasses.length; k++) {
    final r = rm[tunnelPasses[k]];
    if (r == null) continue;
    m.addRelief(r.xy, r.z, r.indices, passColor(tunnelPasses[k], pal), GroundLayer.tunnel + k);
  }
  return m.isEmpty ? null : m;
}

/// Bridge decks get a thickness: the deck edge drops this far (m) under the road surface.
const double deckThicknessM = 1.2;

ui.Color _nightWall(ui.Color c) {
  const w = ui.Color(Tokens.colorFacadeNightWall);
  return ui.Color.from(alpha: c.a, red: c.r * w.r, green: c.g * w.g, blue: c.b * w.b);
}

/// Building masses of [buildings]: walls from the foot (base_z, or the displayed min height) to
/// base_z + the displayed height, lit by the palette's sun; flat roofs.
void addBuildings(
  Mesh3 m,
  Iterable<BuildingData> buildings,
  Palette pal,
  Tuning t,
  double camH, {
  double Function(BuildingData b)? baseOf,
  FacadeAtlas? facades,
  bool roofItems = true,
}) {
  var left = t.look.roof.itemsChunk;
  final layout = facades?.layout;
  // A plain texel: of the window texture, or the white one of the atlas (at night roofs are dimmed here).
  final pu = layout == null ? Mesh3.plainU : 0.25, pv = layout == null ? Mesh3.plainU : layout.plainY / layout.height;
  ui.Color dim(ui.Color c) => layout != null && pal.night ? _nightWall(c) : c;
  for (final b in buildings) {
    final n = b.vertexCount;
    if (n < 3) continue;
    final bz = baseOf?.call(b) ?? b.baseZ;
    final top = bz + displayHeight(b.height, t, camH);
    // A foot a little under base_z hides the gap on a slope (base_z is the lowest ground).
    final foot = b.minHeight > 0.5 ? bz + displayHeight(b.minHeight, t, camH) : bz - 1.5;
    final plan = b.planShade >= 0;
    final base = b.landmark > 0 || plan ? pal.landmark : pal.facades[b.seed % pal.facades.length];
    final jitter = plan ? 1.0 : 0.94 + ((b.seed >> 8) & 0xff) / 255 * 0.12;
    final xy = b.xy;
    // Facade texture (textures.dart): 16 px per metre along the wall, 20 px per metre up, over
    // the displayed height; a roof plan has plain walls.
    final uOff = ((b.seed >> 16) & 0xff).toDouble();
    final vBot = plan ? Mesh3.plainU : (foot - bz) * texPxPerMetreV / 256;
    final vTop = plan ? Mesh3.plainU : (top - bz) * texPxPerMetreV / 256;
    var start = 0;
    for (final end in b.ringEnds) {
      for (var i = start; i < end; i++) {
        final j = i + 1 < end ? i + 1 : start;
        final ax = xy[2 * i], ay = xy[2 * i + 1], bx = xy[2 * j], by = xy[2 * j + 1];
        final ex = bx - ax, ey = by - ay;
        final len = math.sqrt(ex * ex + ey * ey);
        if (len < 0.05) continue;
        final nx = ey / len, ny = -ex / len;
        final l = pal.wallLight(nx, ny, landmark: b.landmark > 0);
        final r = base.r * l.r * jitter, g = base.g * l.g * jitter, bb = base.b * l.b * jitter;
        if (facades != null && !plan) {
          final own = facades.of(b);
          final (a0, a1) = facadeU(own.a, facades.t, len, b.wallU[i], b.seed);
          final n = pal.night;
          final lr = (n ? 1 : l.r) * jitter, lg = (n ? 1 : l.g) * jitter, lb = (n ? 1 : l.b) * jitter;
          for (final q in own.bands) {
            final z0 = foot + (top - foot) * q.f0, z1 = foot + (top - foot) * q.f1;
            final vb = q.strip.bottom / layout!.height, vt = q.strip.top / layout.height;
            final w0 = m.vert(ax, ay, z0, 0, lr, lg, lb, 1, a0, vb);
            final w1 = m.vert(bx, by, z0, 0, lr, lg, lb, 1, a1, vb);
            final w2 = m.vert(bx, by, z1, 0, lr, lg, lb, 1, a1, vt);
            final w3 = m.vert(ax, ay, z1, 0, lr, lg, lb, 1, a0, vt);
            m.quad(w0, w1, w2, w3);
          }
          continue;
        }
        final u0 = plan ? Mesh3.plainU : (uOff + b.wallU[i] * texPxPerMetreU) / 256;
        final u1 = plan ? Mesh3.plainU : u0 + len * texPxPerMetreU / 256;
        final v0 = m.vert(ax, ay, foot, 0, r, g, bb, 1, u0, vBot);
        final v1 = m.vert(bx, by, foot, 0, r, g, bb, 1, u1, vBot);
        final v2 = m.vert(bx, by, top, 0, r, g, bb, 1, u1, vTop);
        final v3 = m.vert(ax, ay, top, 0, r, g, bb, 1, u0, vTop);
        m.quad(v0, v1, v2, v3);
      }
      start = end;
    }
    final flat = pal.flatRoofs && b.landmark == 0;
    final ui.Color rc;
    final double rl;
    if (plan) {
      rc = pal.modelRoof;
      rl = 0.7 + 0.1 * b.planShade;
    } else if (flat) {
      rc = pal.sunny(pal.roof!);
      rl = jitter;
    } else {
      rc = b.landmark > 0 ? base : pal.sunny(base);
      rl = pal.roofLight * jitter;
    }
    final roofC = dim(rc);
    final painted = plan ? null : facades?.roofOf(b, pal.sunX, pal.sunY);
    if (painted != null) {
      final r = painted.mesh, h = layout!.height, first = m.vertexCount;
      final sun = pal.night ? const ui.Color(0xFFFFFFFF) : pal.sunny(const ui.Color(0xFFFFFFFF));
      for (var i = 0; i < r.v.length; i += RoofMesh.stride) {
        final k = jitter * r.v[i + 4];
        m.vert(r.v[i], r.v[i + 1], top, 0, sun.r * k, sun.g * k, sun.b * k, 1, r.v[i + 2], r.v[i + 3] / h);
      }
      for (var i = 0; i < r.idx.length; i += 3) {
        m.tri(first + r.idx[i], first + r.idx[i + 1], first + r.idx[i + 2]);
      }
      if (roofItems) {
        final z = top + roofBandLiftM + 0.04, cr = sun.r * jitter, cg = sun.g * jitter, cb = sun.b * jitter;
        for (final o in painted.items) {
          if (left-- <= 0) break;
          final it = o.item, hx = o.dx * it.w / 2, hy = o.dy * it.w / 2, wx = -o.dy * it.h / 2, wy = o.dx * it.h / 2;
          final vt = it.strip.top / h, vb = it.strip.bottom / h;
          final v0 = m.vert(o.x - hx - wx, o.y - hy - wy, z, 0, cr, cg, cb, 1, it.u0, vb);
          final v1 = m.vert(o.x + hx - wx, o.y + hy - wy, z, 0, cr, cg, cb, 1, it.u1, vb);
          final v2 = m.vert(o.x + hx + wx, o.y + hy + wy, z, 0, cr, cg, cb, 1, it.u1, vt);
          final v3 = m.vert(o.x - hx + wx, o.y - hy + wy, z, 0, cr, cg, cb, 1, it.u0, vt);
          m.quad(v0, v1, v2, v3);
        }
      }
    }
    final rb = m.vertexCount;
    // A plain roof carries the roof texture (specs/style.md v3), landmarks and roof plans do not.
    final ru = plan || b.landmark > 0 ? pu : surfaceU(SurfaceKind.roof);
    for (var i = 0; i < n && painted == null; i++) {
      m.vert(xy[2 * i], xy[2 * i + 1], top, 0, roofC.r * rl, roofC.g * rl, roofC.b * rl, 1, ru, pv);
    }
    final roof = b.roof;
    for (var k = 0; k + 2 < roof.length && painted == null; k += 3) {
      m.tri(rb + roof[k], rb + roof[k + 1], rb + roof[k + 2]);
    }
    // Style A parapet (specs/style.md v2 "Střechy"): a roofEdge band inside the outline, a little
    // over the roof; landmarks and roof plans have none.
    if (flat && !plan && t.style.roofEdgeM > 0 && !(painted?.mesh.ridge ?? false)) addRoofBand(m, b, top + roofBandLiftM, dim(pal.roofEdge!), t.style.roofEdgeM, pu, pv);
    final look = pal.nightLook;
    final neon = plan ? null : look?.neonOf(seed: b.seed, height: b.height, landmark: b.landmark);
    if (neon != null) addNeon(m, b, foot, top, neon, look!.neonEdge, layout == null ? neonTexPx / 256 : pu, layout == null ? neonTexPx / 256 : pv);
  }
}

/// The parapet band lies this far (m) over its roof.
const double roofBandLiftM = 0.05;

/// Parapet band of [b] at height [z]: per footprint edge the quad (a, b, b', a') of [roofBandOf].
void addRoofBand(Mesh3 m, BuildingData b, double z, ui.Color c, double w, [double tu = Mesh3.plainU, double tv = Mesh3.plainU]) {
  final xy = b.xy;
  final inner = roofBandOf(b, w);
  var start = 0;
  for (final end in b.ringEnds) {
    for (var i = start; i < end; i++) {
      final j = i + 1 < end ? i + 1 : start;
      final v0 = m.vert(xy[2 * i], xy[2 * i + 1], z, 0, c.r, c.g, c.b, 1, tu, tv);
      final v1 = m.vert(xy[2 * j], xy[2 * j + 1], z, 0, c.r, c.g, c.b, 1, tu, tv);
      final v2 = m.vert(inner[4 * i + 2], inner[4 * i + 3], z, 0, c.r, c.g, c.b, 1, tu, tv);
      final v3 = m.vert(inner[4 * i], inner[4 * i + 1], z, 0, c.r, c.g, c.b, 1, tu, tv);
      m.quad(v0, v1, v2, v3);
    }
    start = end;
  }
}

/// Glowing crown at night (specs/citylook.md v2 "Neon"): a band [w] wide on the roof and down the walls.
void addNeon(Mesh3 m, BuildingData b, double foot, double top, ui.Color c, double w, double tu, double tv) {
  addRoofBand(m, b, top + roofBandLiftM, c, w, tu, tv);
  final xy = b.xy, z0 = math.max(foot, top - w);
  var start = 0;
  for (final end in b.ringEnds) {
    for (var i = start; i < end; i++) {
      final j = i + 1 < end ? i + 1 : start;
      final ax = xy[2 * i], ay = xy[2 * i + 1], bx = xy[2 * j], by = xy[2 * j + 1];
      final len = math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));
      if (len < 0.05) continue;
      // A little in front of the wall.
      final ox = (by - ay) / len * 0.08, oy = -(bx - ax) / len * 0.08;
      final v0 = m.vert(ax + ox, ay + oy, z0, 0, c.r, c.g, c.b, 1, tu, tv);
      final v1 = m.vert(bx + ox, by + oy, z0, 0, c.r, c.g, c.b, 1, tu, tv);
      final v2 = m.vert(bx + ox, by + oy, top, 0, c.r, c.g, c.b, 1, tu, tv);
      final v3 = m.vert(ax + ox, ay + oy, top, 0, c.r, c.g, c.b, 1, tu, tv);
      m.quad(v0, v1, v2, v3);
    }
    start = end;
  }
}

/// Side skirts of the bridge decks of chunk [c] (a deck seen from the side has a thickness): along
/// both outer edges of every bridge segment (drawLayer > 0) whose midpoint lies in the chunk, from
/// the deck down by [deckThicknessM]; none in a flat pack (decks at 0).
void addDeckSkirts(Mesh3 m, LoadedChunk c, RoadGraph graph, Palette pal) {
  final cm = c.chunkM;
  final x0 = c.data.x * cm, y0 = c.data.y * cm;
  final col = pal.bridgeEdge;
  const l = 0.8;
  final r = col.r * l, g = col.g * l, b = col.b * l;
  for (final ei in graph.edgesIn(c.data.x, c.data.y, cm)) {
    final e = graph.edges[ei];
    if (e.drawLayer <= 0 || e.z == null) continue;
    final hw = e.width / 2 + 1.2; // the bridgeEdge band (roads.dart)
    for (var s = 0; s + 1 < e.pointCount; s++) {
      final ax = e.pts[2 * s], ay = e.pts[2 * s + 1], bx = e.pts[2 * s + 2], by = e.pts[2 * s + 3];
      final mx = (ax + bx) / 2, my = (ay + by) / 2;
      if (mx < x0 || mx >= x0 + cm || my < y0 || my >= y0 + cm) continue;
      final za = e.zOnSeg(s, 0), zb = e.zOnSeg(s, 1);
      if (za < 0.5 && zb < 0.5) continue;
      final dx = bx - ax, dy = by - ay, len = math.sqrt(dx * dx + dy * dy);
      if (len < 1e-3) continue;
      final nx = -dy / len * hw, ny = dx / len * hw;
      for (final side in const [-1.0, 1.0]) {
        final px = nx * side, py = ny * side;
        final v0 = m.vert(ax + px, ay + py, za - deckThicknessM, 0, r, g, b);
        final v1 = m.vert(bx + px, by + py, zb - deckThicknessM, 0, r, g, b);
        final v2 = m.vert(bx + px, by + py, zb - 0.05, 0, r, g, b);
        final v3 = m.vert(ax + px, ay + py, za - 0.05, 0, r, g, b);
        m.quad(v0, v1, v2, v3);
      }
    }
  }
}

/// Size (crown radius, height) of a tree of size class [s].
(double, double) treeSize(int s, Tuning t) {
  final ts = t.nature.treeSizes;
  return switch (s) {
    0 => (ts.s.crownR, ts.s.height),
    1 => (ts.m.crownR, ts.m.height),
    _ => (ts.l.crownR, ts.l.height),
  };
}

/// One tree: a trunk post (when [trunk]) and a crown between its lowest and top point round a rim of 6
/// sides, or a star for palms and conifers (specs/citylook.md v4, [look] of the city).
void addTree(
  Mesh3 m,
  Tree tr,
  double zg,
  Palette pal,
  Tuning t,
  double camH, {
  required bool trunk,
  double alpha = 1,
  TreeLook? look,
}) {
  final (cr, h) = treeSize(tr.size, t);
  final top = zg + displayHeight(h, t, camH);
  final kind = TreeLook.kindOf(look, tr.jitter, tr.size);
  final crownBot = zg + (top - zg) * kind.bot;
  final sl = math.sqrt(pal.sunX * pal.sunX + pal.sunY * pal.sunY);
  final ux = sl > 1e-6 ? pal.sunX / sl : 0.0, uy = sl > 1e-6 ? pal.sunY / sl : 0.0;
  if (trunk) {
    final tc = pal.night
        ? pal.land
        : ui.Color(TreeLook.paleTrunk(look, tr.jitter) ? Tokens.colorGreenTrunkPale : Tokens.colorGreenTrunk);
    // specs/camera.md v3: a thinner post than the collision radius.
    final r = t.nature.trunkDrawRadiusM;
    m.box(tr.x, tr.y, zg, 0, r, r, crownBot - zg + (kind == TreeKind.palm ? 0 : 0.5), tc, sunX: ux, sunY: uy, a: alpha);
  }
  final base = pal.night ? pal.park : TreeLook.crownColor(look, kind);
  final j = crownJitter(tr.jitter);
  final segs = kind.rimCount(6);
  final topV = m.vert(tr.x, tr.y, zg + (top - zg) * kind.top, 0, base.r * j.$1 * 1.15, base.g * j.$2 * 1.15, base.b * j.$3 * 1.15, alpha);
  final botV = m.vert(tr.x, tr.y, crownBot, 0, base.r * j.$1 * 0.7, base.g * j.$2 * 0.7, base.b * j.$3 * 0.7, alpha);
  final ring = m.vertexCount;
  for (var k = 0; k < segs; k++) {
    final p = kind.rim(k, cr, segs);
    final a = p.a + tr.jitter * 0.1;
    final ca = math.cos(a), sa = math.sin(a);
    final l = 0.82 + 0.18 * (ca * ux + sa * uy);
    m.vert(tr.x + p.r * ca, tr.y + p.r * sa, zg + (top - zg) * p.z, 0, base.r * j.$1 * l, base.g * j.$2 * l, base.b * j.$3 * l, alpha);
  }
  for (var k = 0; k < segs; k++) {
    final a = ring + k, b = ring + (k + 1) % segs;
    m.tri(topV, a, b);
    m.tri(botV, b, a);
  }
}

/// Hillshade sun of the pack (specs/terrain.md `shade`): azimuth 315°, altitude 45°.
const double _sunAzDeg = 315;
const double _sunAltDeg = 45;

/// Far ring water stands this far over its level (m).
const double _ringWaterLiftM = 0.3;

/// Horn hillshade 0–255 (128 = flat) of an [n]² grid [h] with [step] m, as citypack computes
/// `Chunk.shade` (port of web/src/render/lodGeometry.ts gridShade).
Uint8List gridShade(Float32List h, int n, double step) {
  final zen = (90 - _sunAltDeg) * math.pi / 180;
  final az = ((360 - _sunAzDeg + 90) % 360) * math.pi / 180;
  double at(int i, int j) => h[j.clamp(0, n - 1) * n + i.clamp(0, n - 1)];
  final out = Uint8List(n * n);
  for (var j = 0; j < n; j++) {
    for (var i = 0; i < n; i++) {
      final dzdx = (at(i + 1, j) - at(i - 1, j)) / (2 * step);
      final dzdy = -(at(i, j + 1) - at(i, j - 1)) / (2 * step);
      final slope = math.atan(math.sqrt(dzdx * dzdx + dzdy * dzdy));
      final aspect = math.atan2(dzdy, -dzdx);
      final v = math.max(
        0.0,
        math.cos(zen) * math.cos(slope) + math.sin(zen) * math.sin(slope) * math.cos(az - aspect),
      );
      out[j * n + i] = (128 * v / math.cos(zen)).round().clamp(0, 255);
    }
  }
  return out;
}

/// One far ring tile `lod/{x}_{y}.pb` (specs/terrain.md "Upřesnění T2"): coarse terrain shaded
/// like the pack, water as one surface per class at its level, block masses in the facade colours,
/// wood and parkland masses. Port of web/src/render/lodGeometry.ts lodTris.
Mesh3 buildLodTile(Lod l, Palette pal, Tuning t, double camH, {required double gridM, required double tileM, required bool relief}) {
  final m = Mesh3(4096, 12288);
  final n = (tileM / gridM).round() + 1;
  final h = Float32List(n * n);
  final b = l.terrain;
  if (relief && b.length >= n * n * 2) {
    final bytes = b is Uint8List ? b : Uint8List.fromList(b);
    final bd = ByteData.sublistView(bytes);
    for (var i = 0; i < n * n; i++) {
      h[i] = bd.getInt16(2 * i, Endian.little) / 10;
    }
  }
  final x0 = l.x * tileM, y0 = l.y * tileM;
  final under = t.terrain.pipeline.underwaterM;
  final water = [
    for (final w in l.water)
      (
        xy: Float32List.fromList([for (final v in w.vertices) v / 10]),
        idx: w.indices,
        z: relief ? w.zDm / 10 : 0.0,
        cls: w.waterClass,
      ),
  ];
  // Grid samples under water drop to level − underwater_m (as near by).
  if (relief) {
    for (final w in water) {
      final cap = w.z - under, xy = w.xy, idx = w.idx;
      for (var q = 0; q + 2 < idx.length; q += 3) {
        final a = idx[q], bb = idx[q + 1], d = idx[q + 2];
        final ax = xy[2 * a], ay = xy[2 * a + 1], bx = xy[2 * bb], by = xy[2 * bb + 1], dx = xy[2 * d], dy = xy[2 * d + 1];
        final i0 = math.max(0, ((math.min(ax, math.min(bx, dx)) - x0) / gridM).ceil());
        final i1 = math.min(n - 1, ((math.max(ax, math.max(bx, dx)) - x0) / gridM).floor());
        final j0 = math.max(0, ((math.min(ay, math.min(by, dy)) - y0) / gridM).ceil());
        final j1 = math.min(n - 1, ((math.max(ay, math.max(by, dy)) - y0) / gridM).floor());
        for (var j = j0; j <= j1; j++) {
          for (var i = i0; i <= i1; i++) {
            final k = j * n + i;
            if (h[k] <= cap) continue;
            final px = x0 + i * gridM, py = y0 + j * gridM;
            final d1 = (px - bx) * (ay - by) - (ax - bx) * (py - by);
            final d2 = (px - dx) * (by - dy) - (bx - dx) * (py - dy);
            final d3 = (px - ax) * (dy - ay) - (dx - ax) * (py - ay);
            if ((d1 < 0 || d2 < 0 || d3 < 0) && (d1 > 0 || d2 > 0 || d3 > 0)) continue;
            h[k] = cap;
          }
        }
      }
    }
  }
  final shade = gridShade(h, n, gridM);
  final land = pal.land;
  final base = m.vertexCount;
  for (var j = 0; j < n; j++) {
    for (var i = 0; i < n; i++) {
      final s = shadeFactor(shade[j * n + i]);
      m.vert(x0 + i * gridM, y0 + j * gridM, h[j * n + i], 0, land.r * s, land.g * s, land.b * s);
    }
  }
  for (var j = 0; j + 1 < n; j++) {
    for (var i = 0; i + 1 < n; i++) {
      final a = base + j * n + i;
      m.quad(a, a + 1, a + n + 1, a + n);
    }
  }
  for (final w in water) {
    final c = waterColor(waterBucket(w.cls), pal);
    final wb = m.vertexCount;
    for (var i = 0; i < w.xy.length ~/ 2; i++) {
      m.vert(w.xy[2 * i], w.xy[2 * i + 1], w.z + _ringWaterLiftM, 0, c.r, c.g, c.b);
    }
    for (var q = 0; q + 2 < w.idx.length; q += 3) {
      m.tri(wb + w.idx[q], wb + w.idx[q + 1], wb + w.idx[q + 2]);
    }
  }
  for (var mi = 0; mi < l.masses.length; mi++) {
    final ms = l.masses[mi];
    final xy = Float32List.fromList([for (final v in ms.rings) v / 10]);
    final count = xy.length >> 1;
    if (count < 3) continue;
    final z0 = relief ? ms.baseZDm / 10 : 0.0;
    final z1 = z0 + displayHeight(ms.heightM, t, camH);
    final ui.Color col;
    if (ms.kind == LodKind.LOD_BLOCK) {
      final f = pal.facades[mi % pal.facades.length];
      // At night the near walls are × the dark wall of the window texture; far blocks have no texture.
      const w = ui.Color(Tokens.colorFacadeNightWall);
      col = pal.nightLook == null ? f : ui.Color.from(alpha: 1, red: f.r * w.r, green: f.g * w.g, blue: f.b * w.b);
    } else if (pal.night) {
      col = ms.kind == LodKind.LOD_WOOD ? _scaled(pal.park, 0.8) : pal.park;
    } else {
      col = ui.Color(ms.kind == LodKind.LOD_WOOD ? Tokens.colorGreenWood : Tokens.colorGreenParkland);
    }
    final ends = ms.ringEnds.isNotEmpty ? ms.ringEnds : [count];
    var start = 0;
    for (final end in ends) {
      for (var i = start; i < end; i++) {
        final k = i + 1 < end ? i + 1 : start;
        final ax = xy[2 * i], ay = xy[2 * i + 1], bx = xy[2 * k], by = xy[2 * k + 1];
        final ex = bx - ax, ey = by - ay, len = math.sqrt(ex * ex + ey * ey);
        if (len < 0.05) continue;
        final nx = ey / len, ny = -ex / len;
        final l = pal.wallLight(nx, ny);
        final r = col.r * l.r, g = col.g * l.g, bb = col.b * l.b;
        final v0 = m.vert(ax, ay, z0, 0, r, g, bb);
        final v1 = m.vert(bx, by, z0, 0, r, g, bb);
        final v2 = m.vert(bx, by, z1, 0, r, g, bb);
        final v3 = m.vert(ax, ay, z1, 0, r, g, bb);
        m.quad(v0, v1, v2, v3);
      }
      start = end;
    }
    final top = ms.kind == LodKind.LOD_BLOCK
        ? pal.sunny(pal.roof ?? _scaled(col, pal.roofLight))
        : _scaled(col, 1.08);
    final rb = m.vertexCount;
    for (var i = 0; i < count; i++) {
      m.vert(xy[2 * i], xy[2 * i + 1], z1, 0, top.r, top.g, top.b);
    }
    final roof = ms.roof;
    for (var k = 0; k + 2 < roof.length; k += 3) {
      m.tri(rb + roof[k], rb + roof[k + 1], rb + roof[k + 2]);
    }
  }
  return m;
}

ui.Color _scaled(ui.Color c, double k) =>
    ui.Color.from(alpha: 1, red: math.min(1, c.r * k), green: math.min(1, c.g * k), blue: math.min(1, c.b * k));

/// Tiles of [refs] whose square reaches within [r] m of ([x], [y]).
Iterable<({int x, int y})> lodTilesWithin(Iterable<({int x, int y})> refs, double tileM, double x, double y, double r) =>
    refs.where((t) {
      final cx = x.clamp(t.x * tileM, (t.x + 1) * tileM), cy = y.clamp(t.y * tileM, (t.y + 1) * tileM);
      return (cx - x) * (cx - x) + (cy - y) * (cy - y) <= r * r;
    });
