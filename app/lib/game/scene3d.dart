import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drive_core/drive_core.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/painting.dart';
import 'package:flutter_gpu/gpu.dart' as gpu3 show Texture;
import 'package:world_engine/world_engine.dart';

import 'metropole_game.dart';
import 'paint/relief.dart';
import 'paint/trams_painter.dart' show tramBodyColor, tramDecker;

/// A car-like box of the 3D views drawn for another module (Spolu ghosts): position, heading,
/// road layer, car model (its 3D shape), half length and width, ARGB colour and opacity.
typedef Box3 = ({
  double x,
  double y,
  double heading,
  int layer,
  String carId,
  double hl,
  double hw,
  int color,
  double alpha,
  // A ring on the ground around it (radius, width, ARGB; radius 0 = none).
  double ringR,
  double ringW,
  int ringColor,
});

/// The ground marks texture covers this square around the point ahead of the car (m) at
/// [_marksPx]² pixels.
const double _marksM = 360;

/// Small marks (props, bollards, signals) are painted this far from the car (m): beyond it they
/// are below a pixel in the 3D views and only cost raster time.
const double _smallMarksM = 140;
const int _marksPx = 1024;

/// Chunks are built at most this many per frame (a chunk's meshes take a few ms).
const int _buildsPerFrame = 1;

/// Trees of the 3D views: at most this many, the nearest (specs/nature.md budget).
const int _treeCap3 = 1200;

/// The 3D view of this frame (chase or [cockpit], specs/camera.md) for a [size] screen.
View3 scene3dPose(MetropoleGame game, ui.Size size, {required bool cockpit}) {
  final t = game.tuning;
  final car = game.drive.car, rig = game.camera;
  final ter = game.city.terrain;
  final rel = game.renderer.relief;
  final zRef = rel.on ? rel.zRef : 0.0;
  if (cockpit) {
    final c = t.camera.cockpit;
    // Look with the right stick (specs/camera.md v4): yaw, and the horizon moved by an
    // off-axis shift (the camera does not tilt, vertical edges stay vertical).
    final p = cockpitPose(car.x, car.y, scene3dCarZ(game), rig.heading + rig.lookYaw, c);
    return View3(
      p,
      size.width,
      size.height,
      cockpitFovDeg(c, size.width, size.height),
      near: c.nearM,
      horizontalFov: true,
      shift: cockpitShift(c) - 2 * rig.lookShift,
    );
  }
  final c = chaseView(t.camera.chase, size.width, size.height);
  final p = chasePose(
    car.x + rig.shakeX,
    car.y + rig.shakeY,
    zRef,
    rig.heading + rig.lookYaw,
    c,
    zoom: rig.zoom,
    groundAt: ter.enabled ? ter.terrainAt : null,
  );
  // Pitch of the look (specs/camera.md v4): the aim point rises over the horizon.
  final pitch = rig.lookPitch;
  if (pitch == 0) return View3(p, size.width, size.height, c.fovDeg);
  final e = p.eye, tg = p.target;
  final d = math.sqrt((tg.x - e.x) * (tg.x - e.x) + (tg.y - e.y) * (tg.y - e.y));
  final up = Pose3(e, P3(tg.x, tg.y, tg.z + d * math.tan(pitch)));
  return View3(up, size.width, size.height, c.fovDeg);
}

/// Height of the player's car body base: the ride surface with a jump, plus a hop.
double scene3dCarZ(MetropoleGame game) {
  final d = game.drive, t = game.tuning;
  var z = game.city.terrain.enabled ? d.jump.z : 0.0;
  // On the ground the car is drawn on the upper of overlapping roads (specs/traffic.md v11).
  if (!d.jump.airborne) z = game.city.terrain.topZ(d.car.x, d.car.y, z, d.car.layer);
  if (game.city.terrain.enabled) z += d.jump.lift;
  if (d.hop.airborne) z += hopArc(d.hop.t, t.hop.airS, t.hop.heightM);
  return z;
}

/// Which moving things the 3D views draw (specs/camera.md "Klient F (3D)"): those within the
/// detail box of [nearM] around the car (`near_world_m` in the cockpit), in a tunnel only the
/// tunnel layer, outside it all the others. Every body the player's car can collide with passes
/// this pick when it stands in the view (D4, plan 09; test cockpit_bodies_test.dart).
class DynamicPick {
  const DynamicPick({required this.carX, required this.carY, required this.nearM, required this.inTunnel});

  /// The pick of [game] this frame; [cockpit] selects the cockpit's detail limit.
  factory DynamicPick.of(MetropoleGame game, {required bool cockpit}) {
    final car = game.drive.car;
    return DynamicPick(
      carX: car.x,
      carY: car.y,
      nearM: cockpit ? game.tuning.camera.cockpit.nearWorldM : chaseNearM,
      inTunnel: car.layer < 0,
    );
  }

  final double carX, carY, nearM;
  final bool inTunnel;

  bool near(double x, double y) => (x - carX).abs() < nearM && (y - carY).abs() < nearM;

  /// A thing on road [layer]: in a tunnel only the tunnel layer is drawn (like the top view).
  bool shown(int layer) => (layer < 0) == inTunnel;

  bool traffic(TrafficCar c) => shown(c.layer) && near(c.x, c.y);
  bool tram(TramCarPose c) => shown(c.layer) && near(c.x, c.y);

  /// Parked cars stand on the ground layer.
  bool parked(ParkedCar p) => !inTunnel && near(p.x, p.y);
}

class _LodGpu {
  Lod? data;
  bool loading = false;
  Palette? pal;
  GpuMesh? mesh;
}

class _ChunkGpu {
  _ChunkGpu(this.chunk);
  final LoadedChunk chunk;
  Palette? pal;
  RoadMeshes? roads;

  /// Cast shadows baked into [stack] (the quality level allowed them, specs/quality.md).
  bool? shadows;

  /// Buildings built for the painted facade atlas; the base palette and items they were built with.
  bool atlas = false, items = false;
  Palette? wallPal;
  GpuMesh? ground;
  GpuStack? stack;
  GpuStack? bridges;
  GpuMesh? skirts;
  GpuMesh? buildings;
  GpuMesh? tunnel;

  /// Buildings a landmark model replaces (specs/models.md), per model index: drawn while that
  /// model is not drawn in full.
  Map<int, GpuMesh> replaced = const {};
}

/// The GPU meshes of one landmark model drawn in full.
class _ModelGpu {
  _ModelGpu(this.pal, this.relief, this.meshes);
  final Palette pal;
  final bool relief;

  /// Window walls, stone walls, roofs (the empty ones left out) with their kind.
  final List<(ModelMeshKind, GpuMesh)> meshes;
}

/// The 3D views of client F (specs/camera.md v2 "Klient F (3D)"): poses the camera, keeps the
/// GPU meshes of the loaded chunks, builds the moving things every frame and draws through
/// [World3D]. The game calls [render] instead of the top-down renderer while a 3D view is on.
class Scene3D {
  Scene3D(this.game, this.gpu) {
    unawaited(ModelTextures.create().then((t) => _modelTex = t, onError: (_) {}));
  }

  final MetropoleGame game;
  final World3D gpu;

  final _chunks = <LoadedChunk, _ChunkGpu>{};
  final _lods = <int, _LodGpu>{};
  final _trees = <Tree>[];
  final _dynamic = Mesh3(8192, 24576);
  // Ship hull and deck outlines (specs/nature.md v2 "Lodě"), built once.
  late final Float64List _hull = shipHull(t.nature.ships.lengthM, t.nature.ships.beamM);
  late final Float64List _deck = insetOutline(_hull, 1);
  final _treeMesh = Mesh3(8192, 24576);
  double _clock = 0;

  // Far scenery (specs/models.md v10): landmark silhouettes and cable cars, drawn without the fog.
  late final FarScenery _farScenery = FarScenery(game.city.silhouettes, game.city.cableways, t.models);
  final _far = Mesh3(4096, 12288);

  /// Far scenery triangles of the last frame (HUD, tests).
  int farTriangles = 0;

  // Landmark models (specs/models.md "Šikmý pohled"): the ones drawn in full (last frame's set for
  // the hysteresis), their GPU meshes, and the model textures (stone bays, roof seams).
  Set<int> _full = {};
  final _modelGpu = <int, _ModelGpu>{};
  ModelTextures? _modelTex;
  ({gpu3.Texture stone, gpu3.Texture roof})? _modelTexDay, _modelTexNight;

  /// Models drawn in full this frame (HUD, tests).
  int modelsDrawn = 0;

  /// Per-frame numbers (HUD).
  int chunksDrawn = 0;
  int buildMicros = 0;

  // Ground marks: the last finished texture and where it lies; one picture in flight.
  Decal3? _decal;
  bool _marksBusy = false;
  final _sky = Paint();
  final _img = Paint()..filterQuality = FilterQuality.low;
  ui.ImageFilter? _risoFilter;
  Paint? _risoPaint;

  Tuning get t => game.tuning;

  // The facade textures of the top view as GPU textures (wrapped once).
  late final gpu3.Texture? _dayTex = gpu.texture(game.data.textures.day);
  late final gpu3.Texture? _nightTex = gpu.texture(game.data.textures.night);
  late final gpu3.Texture? _cityNightTex = gpu.texture(game.data.textures.cityNight ?? game.data.textures.night);

  // Painted facades (specs/citylook.md v3): uploaded once per game; until both pictures are there,
  // buildings are built with the window texture.
  gpu3.Texture? _atlasDay, _atlasNight;
  bool _dayAsked = false, _nightAsked = false;

  FacadeAtlas? get _facades => (game.night ? _atlasNight : _atlasDay) == null ? null : game.data.facades;

  /// The atlas picture of the side that is on (day or night): the other one waits until it is needed.
  void _loadAtlas() {
    final a = game.data.facades, night = game.night;
    if (a == null || (night ? _nightAsked : _dayAsked)) return;
    night ? _nightAsked = true : _dayAsked = true;
    unawaited(() async {
      final tex = await gpu.atlasTexture(await a.image(night: night));
      night ? _atlasNight = tex : _atlasDay = tex;
    }());
  }

  // Surface detail maps (specs/style.md v3), uploaded once per game.
  late final gpu3.Texture? _surfaceTex = gpu.surfaceTexture(game.data.surface);

  /// Strengths of this frame: 0 while `surface.enabled` (or the city's switch) is off.
  SurfaceParams3 _surfaceParams(bool night) {
    final id = game.city.id, s = t.surface;
    final maps = game.data.surface;
    double k(SurfaceKind kind) => maps.has(kind) ? surfaceK(t, id, kind, night: night) : 0;
    return SurfaceParams3(
      kRoad: k(SurfaceKind.road),
      kSidewalk: k(SurfaceKind.sidewalk),
      kRoof: k(SurfaceKind.roof),
      tileRoad: surfaceTileM(t, id, SurfaceKind.road),
      tileSidewalk: surfaceTileM(t, id, SurfaceKind.sidewalk),
      tileRoof: surfaceTileM(t, id, SurfaceKind.roof),
      fadeStart: s.fadeStartM,
      fadeEnd: s.fadeEndM,
    );
  }

  /// The pose of this frame (chase or [cockpit]).
  View3 pose(ui.Size size, {required bool cockpit}) => scene3dPose(game, size, cockpit: cockpit);

  /// Height of the player's car body base: the ride surface with a jump, plus a hop.
  double carZ() => scene3dCarZ(game);

  double _vehicleZ(double x, double y, double heading, int layer) =>
      game.city.terrain.topZ(x, y, game.city.terrain.vehicleZ(x, y, heading, layer), layer);

  double _heightAt(double x, double y, int layer) {
    final ter = game.city.terrain;
    return ter.enabled ? ter.heightAt(x, y, layer) : 0;
  }

  void dispose() {
    _chunks.clear();
    _decal = null;
    _modelGpu.clear();
  }

  /// Draws the world in 3D: sky on the canvas, then the GPU image. Returns false if nothing could
  /// be drawn (the caller falls back to the top view).
  bool render(ui.Canvas canvas, ui.Size size, {required bool cockpit, required double dt}) {
    if (failed) return false;
    try {
      return _render(canvas, size, cockpit: cockpit, dt: dt);
    } catch (e, st) {
      // A device that cannot draw the 3D views stays top-down for this game.
      failed = true;
      debugPrint('Scene3D: $e\n$st');
      return false;
    }
  }

  /// The GPU could not draw a frame: the game draws from above.
  bool failed = false;

  bool _render(ui.Canvas canvas, ui.Size size, {required bool cockpit, required double dt}) {
    _clock += dt;
    final view = pose(size, cockpit: cockpit);
    final rig = game.camera;
    rig
      ..view3 = view
      ..nearM = cockpit ? t.camera.cockpit.nearWorldM : chaseNearM
      ..groundZ = (x, y) => _heightAt(x, y, 0) + 0.3;
    final pal = game.renderer.palette;
    final car = game.drive.car;
    final sw = Stopwatch()..start();
    _syncChunks(pal, car.x, car.y);
    buildMicros = sw.elapsedMicroseconds;
    // Chunks in front of the eye within the streaming window.
    final e = view.pose.eye;
    final fl = math.sqrt(view.forwardX * view.forwardX + view.forwardY * view.forwardY);
    final fx = fl > 1e-6 ? view.forwardX / fl : 0.0, fy = fl > 1e-6 ? view.forwardY / fl : 0.0;
    final cm = game.city.chunkM;
    final ground = <GpuMesh>[], buildings = <GpuMesh>[], skirts = <GpuMesh>[];
    final stacks = <GpuStack>[], bridges = <GpuStack>[];
    final inTunnel = car.layer < 0;
    final models = inTunnel ? const <ModelDraw3>[] : _updateModels(game.basePalette, car.x, car.y, night: pal.night);
    // Near detail (specs/terrain.md "Upřesnění T2"): the chunks within the detail limit and the
    // rest of their bounding rectangle; beyond it the far ring.
    final nearM = rig.nearM;
    var nx0 = 1 << 30, ny0 = 1 << 30, nx1 = -(1 << 30), ny1 = -(1 << 30);
    for (final g in _chunks.values) {
      final d = g.chunk.data;
      final dx = math.max(0.0, math.max(d.x * cm - car.x, car.x - (d.x + 1) * cm));
      final dy = math.max(0.0, math.max(d.y * cm - car.y, car.y - (d.y + 1) * cm));
      if (dx * dx + dy * dy > nearM * nearM) continue;
      nx0 = math.min(nx0, d.x);
      ny0 = math.min(ny0, d.y);
      nx1 = math.max(nx1, d.x);
      ny1 = math.max(ny1, d.y);
    }
    for (final g in _chunks.values) {
      final d = g.chunk.data;
      if (d.x < nx0 || d.x > nx1 || d.y < ny0 || d.y > ny1) continue;
      final cx = (d.x + 0.5) * cm, cy = (d.y + 0.5) * cm;
      if ((cx - e.x) * fx + (cy - e.y) * fy < -cm * 0.75) continue;
      // In a tunnel only the tunnel layer is drawn, on the tunnel shade (like the top view).
      final gm = inTunnel ? g.tunnel : g.ground, bm = inTunnel ? null : g.buildings;
      if (gm != null) ground.add(gm);
      if (bm != null) buildings.add(bm);
      if (inTunnel) continue;
      g.replaced.forEach((i, m) {
        if (!_modelGpu.containsKey(i) || !_full.contains(i)) buildings.add(m);
      });
      final st = g.stack, br = g.bridges, sk = g.skirts;
      if (st != null) stacks.add(st);
      if (br != null) bridges.add(br);
      if (sk != null) skirts.add(sk);
    }
    chunksDrawn = ground.length;
    if (inTunnel) {
      _treeMesh.clear();
    } else {
      _buildTrees(pal, view);
    }
    _buildDynamic(pal, cockpit: cockpit, inTunnel: inTunnel);
    _marks(car.x + fx * _marksM * 0.3, car.y + fy * _marksM * 0.3);
    final night = pal.night;
    final air = pal.air;
    final horizon = pal.horizon;
    _far.clear();
    // Not in a tunnel; the top view never comes here.
    farTriangles = inTunnel || _farScenery.isEmpty
        ? 0
        : _farScenery.build(_far, pal, view.pose.eye, car.x, car.y, game.drive.time, horizon, game.city.terrain.terrainAt);
    final zenith = pal.zenith;
    final zc = carZ();
    final facade = night ? (pal.nightLook == null ? _nightTex : _cityNightTex) : _dayTex;
    if (facade == null) return false;
    final q = game.quality.current;
    final surfaceTex = q.surface ? _surfaceTex : null;
    final frame = Frame3(
      facade: facade,
      walls: night ? _atlasNight : _atlasDay,
      view: view,
      car: P3(car.x, car.y, zc + 1),
      fogColor: horizon,
      // The city's haze lies over the whole world (specs/citylook.md), else only on the far ring.
      fogStart: air != null && q.haze ? air.start : fogStartM,
      fogEnd: air != null && q.haze ? air.end : fogEndM,
      fade: !cockpit,
      ground: ground,
      stacks: stacks,
      bridges: bridges,
      skirts: skirts,
      buildings: buildings,
      models: models,
      trees: _treeMesh,
      dynamic: _dynamic,
      far: _far.isEmpty ? null : _far,
      decal: inTunnel ? null : _decal,
      ring: inTunnel ? const [] : _ring(pal, car.x, car.y),
      ringMask: nx1 < nx0 ? null : (nx0 * cm, ny0 * cm, (nx1 + 1) * cm, (ny1 + 1) * cm),
      surface: surfaceTex,
      surfaceParams: surfaceTex == null ? null : _surfaceParams(night),
    );
    // Resolution and multisampling of the 3D image by the quality level (specs/quality.md).
    final dpr = math.min(ui.PlatformDispatcher.instance.views.first.devicePixelRatio, q.dpr3d);
    final pw = (size.width * dpr).round(), ph = (size.height * dpr).round();
    if (pw <= 0 || ph <= 0) return false;
    final img = gpu.draw(frame, pw, ph, multisample: q.msaa);
    if (img == null) return false;
    // The FPS overlay reads the renderer's numbers.
    game.renderer.stats
      ..chunks = chunksDrawn
      ..drawCalls = gpu.stats.drawCalls
      ..buildingPrepMicros = buildMicros;
    // Sky: zenith at the top to the horizon at the horizon line (a far point at eye height).
    final hz = view.toScreen(e.x + fx * 2000, e.y + fy * 2000, e.z);
    final hy = (hz?.$2 ?? size.height * 0.3).clamp(1.0, size.height);
    // Risograph (specs/style.md "Šikmé pohledy"): over the sky and the whole 3D image (the cars
    // are in it), under the overlays and HUD.
    final riso = game.renderer.worldFilter;
    if (riso != null) {
      if (!identical(riso, _risoFilter)) _risoPaint = Paint()..imageFilter = (_risoFilter = riso);
      canvas.saveLayer(Offset.zero & size, _risoPaint!);
    }
    if (inTunnel) {
      canvas.drawRect(Offset.zero & size, _sky..shader = null..color = const ui.Color(Tokens.colorWorldTunnelShade).withValues(alpha: 1));
    } else {
      _sky.shader = air == null
          ? ui.Gradient.linear(Offset.zero, Offset(0, hy), [zenith, horizon])
          : ui.Gradient.linear(Offset.zero, Offset(0, hy), [zenith, air.horizon, horizon], const [0, 0.88, 1]);
      canvas.drawRect(Offset.zero & size, _sky);
    }
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Offset.zero & size,
      _img,
    );
    if (riso != null) canvas.restore();
    img.dispose();
    return true;
  }

  /// Keeps one GPU entry per loaded chunk; builds at most [_buildsPerFrame] per frame, nearest
  /// first (a new palette or road set rebuilds the same way, old meshes stay drawn meanwhile).
  bool get _shadowsAllowed => game.quality.current.castShadow;

  void _syncChunks(Palette pal, double x, double y) {
    final live = game.streamer.chunks;
    final set = live.toSet();
    _chunks.removeWhere((c, _) => !set.contains(c));
    final roads = game.renderer.roads;
    final cm = game.city.chunkM;
    final todo = <_ChunkGpu>[];
    for (final c in live) {
      final g = _chunks.putIfAbsent(c, () => _ChunkGpu(c));
      if (!identical(g.pal, pal) || !identical(g.roads, roads) || g.shadows != _shadowsAllowed || _wallsStale(g)) todo.add(g);
    }
    _loadAtlas();
    if (todo.isEmpty) return;
    double dist(_ChunkGpu g) {
      final d = g.chunk.data;
      final dx = (d.x + 0.5) * cm - x, dy = (d.y + 0.5) * cm - y;
      return dx * dx + dy * dy;
    }

    todo.sort((a, b) {
      // Never built first, then the nearest.
      final na = a.ground == null ? 0 : 1, nb = b.ground == null ? 0 : 1;
      if (na != nb) return na - nb;
      return dist(a).compareTo(dist(b));
    });
    // Facades and roofs of a new chunk are chosen and cut over several frames before its first build.
    final atlas = _facades;
    if (atlas != null) {
      todo.removeWhere((g) => !identical(g.wallPal, game.basePalette) && !game.facadesReady(g.chunk));
    }
    for (final g in todo.take(_buildsPerFrame)) {
      _build(g, pal, roads);
    }
  }

  /// Whether the buildings of [g] must be built again: only day and night, the atlas and the roof items
  /// matter to them, not rain or cast shadows (specs/citylook.md).
  bool _wallsStale(_ChunkGpu g) =>
      !identical(g.wallPal, game.basePalette) ||
      g.atlas != (_facades != null) ||
      (g.atlas && g.items != game.quality.current.surface);

  void _buildWalls(_ChunkGpu g) {
    final c = g.chunk, pal = game.basePalette, facades = _facades;
    g
      ..wallPal = pal
      ..atlas = facades != null
      ..items = game.quality.current.surface;
    GpuMesh walls(Mesh3 m) => gpu.upload(m)..atlas = facades != null;
    final bm = Mesh3(8192, 24576);
    addBuildings(bm, c.data.buildings.where(c.shows), pal, t, t.camera.topdown.heightM, facades: facades, roofItems: g.items);
    // Buildings replaced by a model (hidden from the main mesh) in their own mesh per model.
    final replaced = <int, GpuMesh>{};
    if (c.hidden.isNotEmpty) {
      final models = game.city.models;
      for (var i = 0; i < models.length; i++) {
        final set = models[i].replaces[c.key];
        if (set == null || set.isEmpty) continue;
        final rm = Mesh3(1024, 3072);
        addBuildings(rm, c.data.buildings.where((b) => set.contains(b.index)), pal, t, t.camera.topdown.heightM, facades: facades, roofItems: g.items);
        if (!rm.isEmpty) replaced[i] = walls(rm);
      }
    }
    g
      ..buildings = bm.isEmpty ? null : walls(bm)
      ..replaced = replaced;
  }

  void _build(_ChunkGpu g, Palette pal, RoadMeshes roads) {
    final c = g.chunk;
    final nature = game.city.nature.enabled;
    g.shadows = _shadowsAllowed;
    final shadowColor = _shadowsAllowed && castShadowOn(t.style, game.city.id, night: pal.night) ? pal.castShadow : null;
    final sd = shadowDirection(pal.sunX, pal.sunY);
    final gr = buildGround(
      c,
      roads,
      pal,
      game.city.terrain,
      nature: nature,
      tracks: game.city.trams.isEmpty ? null : game.city.trams,
      railGaugeM: t.trams.railGaugeM,
      // Style A cast shadows as from above (specs/style.md v2, "Šikmé pohledy"), by day only.
      castShadows: shadowColor == null
          ? const []
          : c.shadows(dirX: sd.$1, dirY: sd.$2, ratio: pal.air?.shadowRatio ?? t.style.shadowRatio, maxM: t.style.shadowMaxM),
      castShadowColor: shadowColor,
    );
    addDeckSkirts(gr.skirts, c, game.city.graph, pal);
    if (_wallsStale(g)) _buildWalls(g);
    g
      ..pal = pal
      ..roads = roads
      ..ground = gr.terrain.isEmpty ? null : gpu.upload(gr.terrain)
      ..stack = gr.stack.mesh.isEmpty ? null : gpu.uploadStack(gr.stack)
      ..bridges = gr.bridges.mesh.isEmpty ? null : gpu.uploadStack(gr.bridges)
      ..skirts = gr.skirts.isEmpty ? null : gpu.upload(gr.skirts)
      ..tunnel = switch (buildTunnel(c, roads, pal)) {
        final m? => gpu.upload(m),
        null => null,
      };
  }

  /// Far ring tiles within [ringM] of the car (specs/terrain.md "Upřesnění T2"): loaded in the
  /// background, built one per frame, kept while within 2 km.
  List<GpuMesh> _ring(Palette pal, double x, double y) {
    final man = game.city.manifest;
    if (man.lods.isEmpty || man.lodChunks <= 0) return const [];
    final cm = game.city.chunkM;
    final tileM = man.lodChunks * cm, gridM = man.lodGridM > 0 ? man.lodGridM.toDouble() : 32.0;
    final out = <GpuMesh>[];
    var built = false;
    final keep = <int>{};
    for (final r in man.lods) {
      final cx = x.clamp(r.x * tileM, (r.x + 1) * tileM), cy = y.clamp(r.y * tileM, (r.y + 1) * tileM);
      final d2 = (cx - x) * (cx - x) + (cy - y) * (cy - y);
      if (d2 > 2000.0 * 2000.0) continue;
      final key = City.chunkKey(r.x, r.y);
      keep.add(key);
      if (d2 > ringM * ringM) continue;
      final g = _lods.putIfAbsent(key, _LodGpu.new);
      final l = g.data;
      if (l == null) {
        if (!g.loading) {
          g.loading = true;
          unawaited(
            game.data.source.read('lod/${r.x}_${r.y}.pb').then((b) => g.data = decodeLod(b), onError: (_) {}),
          );
        }
        continue;
      }
      if (!built && !identical(g.pal, pal)) {
        built = true;
        final m = buildLodTile(l, pal, t, t.camera.topdown.heightM,
            gridM: gridM, tileM: tileM, relief: game.city.terrain.enabled);
        g
          ..pal = pal
          ..mesh = m.isEmpty ? null : gpu.upload(m);
      }
      final m = g.mesh;
      if (m != null) out.add(m);
    }
    _lods.removeWhere((k, _) => !keep.contains(k));
    return out;
  }

  /// Landmark models in the 3D views (specs/models.md "Šikmý pohled", as W): the nearest within
  /// `models.near_m` of the car (kept to near_m + hysteresis_m), at most `models.max_full`, drawn
  /// in full with depth; the buildings they replace are then not drawn. Beyond, the replaced
  /// buildings stand as footprints (the roof plan is the top view's). At most one model mesh is
  /// built per frame; until it is, the footprints stay.
  List<ModelDraw3> _updateModels(Palette pal, double x, double y, {required bool night}) {
    final models = game.city.models;
    final mt = t.models;
    if (!mt.enabled || models.isEmpty) {
      _full = {};
      modelsDrawn = 0;
      return const [];
    }
    final dists = [for (final m in models) modelDistance(m, x, y)];
    _full = fullModels(dists, _full, mt.nearM, mt.hysteresisM, mt.maxFull);
    // Meshes of models well out of reach are freed (rebuilt when the car comes back).
    _modelGpu.removeWhere((i, _) => dists[i] > mt.nearM + mt.hysteresisM + 200);
    final relief = game.city.terrain.enabled;
    var built = false;
    for (final i in _full) {
      final g = _modelGpu[i];
      if (g != null && identical(g.pal, pal) && g.relief == relief) continue;
      if (built) continue;
      built = true;
      final mm = buildModelMeshes(models[i], pal, game.city.id, t, relief: relief);
      _modelGpu[i] = _ModelGpu(pal, relief, [
        for (final (k, m) in [
          (ModelMeshKind.walls, mm.walls),
          (ModelMeshKind.stone, mm.stone),
          (ModelMeshKind.roofs, mm.roofs),
        ])
          if (!m.isEmpty) (k, gpu.upload(m)),
      ]);
    }
    final tex = _modelTextures(night);
    final out = <ModelDraw3>[];
    var n = 0;
    for (final i in _full) {
      final g = _modelGpu[i];
      if (g == null) continue;
      n++;
      for (final (k, m) in g.meshes) {
        out.add((
          mesh: m,
          texture: switch (k) {
            ModelMeshKind.walls => null,
            ModelMeshKind.stone => tex?.stone,
            ModelMeshKind.roofs => tex?.roof,
          },
        ));
      }
    }
    modelsDrawn = n;
    return out;
  }

  /// The model textures of the day or night on the GPU (wrapped once); null until they are drawn
  /// (the meshes then use the facade texture's plain white).
  ({gpu3.Texture stone, gpu3.Texture roof})? _modelTextures(bool night) {
    final mt = _modelTex;
    if (mt == null) return null;
    if (night) {
      return _modelTexNight ??= switch ((gpu.texture(mt.stoneNight), gpu.texture(mt.roofNight))) {
        (final s?, final r?) => (stone: s, roof: r),
        _ => null,
      };
    }
    return _modelTexDay ??= switch ((gpu.texture(mt.stoneDay), gpu.texture(mt.roofDay))) {
      (final s?, final r?) => (stone: s, roof: r),
      _ => null,
    };
  }

  void _buildTrees(Palette pal, View3 view) {
    final m = _treeMesh..clear();
    final nature = game.city.nature;
    if (!nature.enabled) return;
    final car = game.drive.car;
    final r = game.camera.nearM;
    _trees.clear();
    nature.treesNear(car.x, car.y, r, _trees);
    final hidden = game.renderer.treeHidden;
    if (hidden != null) _trees.removeWhere(hidden);
    final e = view.pose.eye;
    final fx = view.forwardX, fy = view.forwardY;
    // Behind the eye: not drawn.
    _trees.removeWhere((tr) => (tr.x - e.x) * fx + (tr.y - e.y) * fy < -20);
    // The quality level scales the cap (specs/quality.md).
    final cap = (_treeCap3 * game.treeScale).round();
    if (_trees.length > cap) {
      double d2(Tree tr) => (tr.x - car.x) * (tr.x - car.x) + (tr.y - car.y) * (tr.y - car.y);
      _trees.sort((a, b) => d2(a).compareTo(d2(b)));
      _trees.removeRange(cap, _trees.length);
    }
    final camH = t.camera.topdown.heightM;
    // specs/camera.md v3: no trunk within tree_clear_m of the eye (the car drives through soft trees).
    final clear = t.camera.treeClearM;
    final look = TreeLook.of(game.city.id, t.look);
    for (final tr in _trees) {
      final dx = tr.x - car.x, dy = tr.y - car.y;
      final ex = tr.x - e.x, ey = tr.y - e.y;
      final zg = _heightAt(tr.x, tr.y, 0);
      addTree(m, tr, zg, pal, t, camH,
          look: look,
          trunk: dx * dx + dy * dy < trunkPostM * trunkPostM && ex * ex + ey * ey >= clear * clear);
    }
  }

  /// Cars as their shapes (specs/cars3d.md); trams, ships and pedestrians as boxes. The player's
  /// car not in the cockpit.
  void _buildDynamic(Palette pal, {required bool cockpit, required bool inTunnel}) {
    final m = _dynamic..clear();
    final car = game.drive.car;
    final pick = DynamicPick(carX: car.x, carY: car.y, nearM: game.camera.nearM, inTunnel: inTunnel);
    final near = pick.near, shown = pick.shown;
    final sl = math.sqrt(pal.sunX * pal.sunX + pal.sunY * pal.sunY);
    final ux = sl > 1e-6 ? pal.sunX / sl : 0.0, uy = sl > 1e-6 ? pal.sunY / sl : 0.0;
    final shapes = game.data.shapes;
    final detail2 = t.cars.shape.detailM * t.cars.shape.detailM;
    // A dark patch on the road under every car: without it a car seems to hover (specs/cars3d.md).
    final sh = pal.shadow;
    void underCar(double x, double y, double z, double h, double hl, double hw, double a) {
      final c = math.cos(h), s = math.sin(h), l = hl * 1.04, w = hw * 1.12;
      int v(double p, double q) =>
          m.vert(x + p * c - q * s, y + p * s + q * c, z + 0.04, 0, sh.r, sh.g, sh.b, sh.a * a);
      m.quad(v(-l, -w), v(l, -w), v(l, w), v(-l, w));
    }

    void carBox(double x, double y, double z, double h, double hl, double hw, ui.Color body,
        {double a = 1, CarShape? shape, bool braking = false, bool night = false, int lamp = -1}) {
      underCar(x, y, z, h, hl, hw, a);
      if (shape != null) {
        final dx = x - car.x, dy = y - car.y;
        shapes!.add(m, shape, x, y, z, h, hl, hw, body,
            sunX: ux, sunY: uy, detail: dx * dx + dy * dy < detail2, braking: braking, night: night, lamp: lamp, a: a);
        return;
      }
      // Body and cabin (the cabin a bit narrower and set back), lit by the sun.
      m.box(x, y, z + 0.25, h, hl, hw, 0.75, body, sunX: ux, sunY: uy, a: a);
      final cx = x - math.cos(h) * hl * 0.08, cy = y - math.sin(h) * hl * 0.08;
      m.box(cx, cy, z + 1.0, h, hl * 0.5, hw * 0.82, 0.5, const ui.Color(Tokens.colorCarCabin), sunX: ux, sunY: uy, a: a);
      // Wheels as a dark slab under the body.
      m.box(x, y, z, h, hl * 0.86, hw * 0.92, 0.25, const ui.Color(Tokens.colorCarTyre), sunX: ux, sunY: uy, a: a);
    }

    // A car of the tank in the air (specs/ram.md "Podívaná"): the same three boxes turned by the
    // pitch and roll about the car's centre, lifted by the arc and so that it never sinks in.
    void ramBox(double x, double y, double zg, double h, double hl, double hw, ui.Color body, RamState r, CarShape? shape) {
      final a = (1 - r.fade).clamp(0.0, 1.0);
      if (a <= 0) return;
      if (shape != null) {
        shapes!.add(m, shape, x, y, zg, h, hl, hw, body, sunX: ux, sunY: uy, a: a, pitch: r.pitch, roll: r.roll, lift: r.z);
        return;
      }
      const hz = 0.75;
      final tm = turnMatrix(h, r.pitch, r.roll);
      final low = tm[6].abs() * hl + tm[7].abs() * hw + tm[8].abs() * hz;
      final cz = zg + r.z + math.max(hz, low);
      m.turnedBox(x, y, cz, h, r.pitch, r.roll, 0, 0, -0.125, hl, hw, 0.375, body, sunX: ux, sunY: uy, a: a);
      m.turnedBox(x, y, cz, h, r.pitch, r.roll, -hl * 0.08, 0, 0.5, hl * 0.5, hw * 0.82, 0.25,
          const ui.Color(Tokens.colorCarCabin), sunX: ux, sunY: uy, a: a);
      m.turnedBox(x, y, cz, h, r.pitch, r.roll, 0, 0, -0.625, hl * 0.86, hw * 0.92, 0.125,
          const ui.Color(Tokens.colorTrafficUnderside), sunX: ux, sunY: uy, a: a);
    }

    final tr = game.drive.traffic;
    if (tr != null) {
      const bodies = Tokens.colorTrafficBodies;
      final blink = (_clock / math.max(t.police.lightBlinkS, 0.05)).floor() & 1;
      for (final c in tr.cars) {
        if (!pick.traffic(c)) continue;
        final z = game.city.terrain.topZ(c.x, c.y, c.surfaceZ(game.city.terrain), c.layer);
        final shape = c.police ? shapes?.police : shapes?.traffic[c.colour % shapes.traffic.length];
        final braking = c.braking || c.hitTimer > 0;
        if (c.ram.shows) {
          final body = c.police ? Tokens.colorPoliceBody : bodies[c.colour % bodies.length];
          ramBox(c.x, c.y, z, c.heading, c.halfLength, c.halfWidth, ui.Color(body), c.ram, shape);
          continue;
        }
        if (c.police) {
          carBox(c.x, c.y, z, c.heading, c.halfLength, c.halfWidth, const ui.Color(Tokens.colorPoliceBody),
              shape: shape, braking: braking, night: pal.night, lamp: c.pursuing || c.blocking ? blink : -1);
          if (shape != null) continue;
          final lc = ui.Color(blink == 0 ? Tokens.colorPoliceLightRed : Tokens.colorPoliceLightBlue);
          m.box(c.x, c.y, z + 1.5, c.heading, 0.25, c.halfWidth * 0.7, 0.22, lc, topLight: 1);
        } else {
          carBox(c.x, c.y, z, c.heading, c.halfLength, c.halfWidth, ui.Color(bodies[c.colour % bodies.length]),
              shape: shape, braking: braking, night: pal.night);
        }
      }
    }
    for (final p in game.fleet.parked) {
      if (!pick.parked(p)) continue;
      final spec = game.data.cars[p.carId];
      if (spec == null) continue;
      final lk = game.parkedLook?.call(p);
      final body = ui.Color(lk?.paint ?? paintArgb(spec));
      final hl = spec.lengthM * t.carScale / 2, hw = spec.widthM * t.carScale / 2, shape = shapes?.cars[p.carId];
      if (p.ram.shows) {
        ramBox(p.x, p.y, _vehicleZ(p.x, p.y, p.heading, 0), p.heading, hl, hw, body, p.ram, shape);
        continue;
      }
      carBox(p.x, p.y, _vehicleZ(p.x, p.y, p.heading, 0), p.heading, hl, hw, body, shape: shape);
    }
    final trams = game.drive.trams;
    if (trams != null) {
      // Double-decker (specs/trams.md v4): narrower, twice as tall, two window bands and a cream band.
      final decker = tramDecker(t.trams, game.city.id);
      final tramBody = tramBodyColor(game.city.id);
      final hl = t.trams.carLengthM / 2, hw = t.trams.carWidthM / 2 * (decker ? t.trams.deckerWidthFrac : 1.0);
      for (final c in trams.items) {
        if (!pick.tram(c)) continue;
        final z = _vehicleZ(c.x, c.y, c.heading, c.layer);
        if (decker) {
          m.box(c.x, c.y, z + 0.3, c.heading, hl, hw, 5.2, const ui.Color(Tokens.colorTramsDeckerBody),
              sunX: ux, sunY: uy);
          m.box(c.x, c.y, z + 1.4, c.heading, hl * 0.97, hw * 1.01, 0.8, const ui.Color(Tokens.colorTramsWindow),
              sunX: ux, sunY: uy, topLight: 0.8);
          m.box(c.x, c.y, z + 2.5, c.heading, hl * 0.98, hw * 1.02, 0.35,
              const ui.Color(Tokens.colorTramsDeckerStripe), sunX: ux, sunY: uy);
          m.box(c.x, c.y, z + 3.4, c.heading, hl * 0.97, hw * 1.01, 0.8, const ui.Color(Tokens.colorTramsWindow),
              sunX: ux, sunY: uy, topLight: 0.8);
          m.box(c.x, c.y, z + 5.5, c.heading, hl * 0.9, hw * 0.8, 0.05, const ui.Color(Tokens.colorTramsDeckerRoof),
              sunX: ux, sunY: uy, topLight: 1);
        } else if (c.tram.swayAge >= 0 && c.tram.sway(t.ram.tramSwayRad, t.ram.tramSwayS) != 0) {
          // Sway after a hit (specs/ram.md 6): the body tilts about its long axis.
          final roll = c.tram.sway(t.ram.tramSwayRad, t.ram.tramSwayS);
          m.turnedBox(c.x, c.y, z + 0.3, c.heading, 0, roll, 0, 0, 1.3, hl, hw, 1.3, tramBody,
              sunX: ux, sunY: uy);
          m.turnedBox(c.x, c.y, z + 0.3, c.heading, 0, roll, 0, 0, 1.7, hl * 0.97, hw * 1.01, 0.4,
              const ui.Color(Tokens.colorTramsWindow), sunX: ux, sunY: uy, topLight: 0.8);
        } else {
          m.box(c.x, c.y, z + 0.3, c.heading, hl, hw, 2.6, tramBody, sunX: ux, sunY: uy);
          m.box(c.x, c.y, z + 1.6, c.heading, hl * 0.97, hw * 1.01, 0.8, const ui.Color(Tokens.colorTramsWindow),
              sunX: ux, sunY: uy, topLight: 0.8);
        }
      }
    }
    final ships = game.ships;
    if (ships != null && !inTunnel) {
      // Hull hull_height_m above the water level, the deck on it, the cabin cabin_height_m tall.
      final st = t.nature.ships;
      for (var k = 0; k < ships.count; k++) {
        final s = ships[k];
        m.prism(s.x, s.y, s.z, s.heading, _hull, st.hullHeightM, const ui.Color(Tokens.colorShipHull), sunX: ux, sunY: uy);
        m.prism(s.x, s.y, s.z + st.hullHeightM, s.heading, _deck, 0.05, const ui.Color(Tokens.colorShipDeck),
            sunX: ux, sunY: uy);
        m.box(s.x, s.y, s.z + st.hullHeightM, s.heading, st.cabinLengthM / 2, st.cabinBeamM / 2, st.cabinHeightM,
            const ui.Color(Tokens.colorShipCabin), sunX: ux, sunY: uy);
      }
    }
    if (!inTunnel) {
      final peds = game.peds;
      const shirts = Tokens.colorPedestriansShirts;
      for (final o in peds.peds) {
        if (!near(o.x, o.y)) continue;
        final z = game.city.terrain.topZ(o.x, o.y, _heightAt(o.x, o.y, 0), 0);
        final rr = peds.radius;
        m.box(o.x, o.y, z, o.heading, rr * 0.35, rr * 0.75, 1.4, ui.Color(shirts[o.id % shirts.length]), sunX: ux, sunY: uy);
        m.box(o.x, o.y, z + 1.4, o.heading, rr * 0.3, rr * 0.3, 0.45, const ui.Color(Tokens.colorPedestriansHead),
            sunX: ux, sunY: uy);
      }
    }
    for (final b in game.boxes3d?.call() ?? const <Box3>[]) {
      if (!shown(b.layer) || !near(b.x, b.y)) continue;
      final z = _vehicleZ(b.x, b.y, b.heading, b.layer);
      carBox(b.x, b.y, z, b.heading, b.hl, b.hw, ui.Color(b.color),
          a: b.alpha, shape: shapes?.cars[b.carId], night: pal.night);
      if (b.ringR > 0) _groundRing(m, b.x, b.y, z + 0.15, b.ringR, b.ringW, ui.Color(b.ringColor), b.alpha);
    }
    if (!cockpit) {
      final look = game.playerLook?.call();
      final body = ui.Color(look?.paint ?? paintArgb(game.drive.spec));
      final a = game.drive.flow.animT > 0 ? 1 - game.drive.flow.animT / rescueAnimS : 1.0;
      carBox(car.x, car.y, carZ(), car.heading, car.halfLength, car.halfWidth, body,
          a: a.clamp(0.0, 1.0), shape: shapes?.cars[game.drive.spec.id], braking: car.braking && !car.reversing, night: pal.night);
    }
  }

  /// A flat ring on the ground (a Spolu ghost's ring).
  void _groundRing(Mesh3 m, double x, double y, double z, double r, double w, ui.Color c, double a) {
    const segs = 32;
    final base = m.vertexCount;
    for (var k = 0; k <= segs; k++) {
      final ang = k * 2 * math.pi / segs, ca = math.cos(ang), sa = math.sin(ang);
      m.vert(x + (r - w / 2) * ca, y + (r - w / 2) * sa, z, 0, c.r, c.g, c.b, a);
      m.vert(x + (r + w / 2) * ca, y + (r + w / 2) * sa, z, 0, c.r, c.g, c.b, a);
    }
    for (var k = 0; k < segs; k++) {
      final i = base + 2 * k;
      m.quad(i, i + 2, i + 3, i + 1);
    }
  }

  /// Ground marks (specs/camera.md v2): everything the top view paints into the world on the
  /// ground goes into a top-down picture around ([cx], [cy]); when it is rasterised it is draped
  /// over the ground. One picture in flight; the last finished one stays meanwhile.
  void _marks(double cx, double cy) {
    // Rasterising a picture costs a few ms of raster time whatever it holds, so the marks are
    // redrawn only when their square moved [_marksMoveM] or after [_marksEveryS] (new skids, a
    // route, signal states); they lie still in the world meanwhile. Moving things are 3D.
    if (_marksBusy) return;
    final dx = cx - _marksX, dy = cy - _marksY;
    if (dx * dx + dy * dy < _marksMoveM * _marksMoveM && _clock - _marksAt < _marksEveryS) return;
    _marksX = cx;
    _marksY = cy;
    _marksAt = _clock;
    final g = game;
    final x0 = cx - _marksM / 2, y0 = cy - _marksM / 2, y1 = y0 + _marksM;
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec);
    const k = _marksPx / _marksM;
    c.scale(k, -k);
    c.translate(-x0, -y1);
    // Positions are world metres: no top-down relief projection while painting the marks.
    final saved = mapRelief;
    mapRelief = Relief();
    try {
      g.paintGroundMarks(c, g.drive.car.x, g.drive.car.y, _smallMarksM);
    } finally {
      mapRelief = saved;
    }
    final pic = rec.endRecording();
    _marksBusy = true;
    unawaited(
      pic.toImage(_marksPx, _marksPx).then((img) {
        pic.dispose();
        _marksBusy = false;
        final tex = gpu.texture(img);
        if (tex == null) return;
        _decal = Decal3(tex, _drape(x0, y0), _drapeIdx);
        _decalImage?.dispose();
        _decalImage = img;
      }, onError: (_) => _marksBusy = false),
    );
  }

  ui.Image? _decalImage;
  double _marksX = double.nan, _marksY = double.nan, _marksAt = -1e9;
  static const double _marksMoveM = 40;
  static const double _marksEveryS = 1;

  static const int _dn = 33;
  static final Uint32List _drapeIdx = () {
    final idx = Uint32List(6 * (_dn - 1) * (_dn - 1));
    var q = 0;
    for (var j = 0; j + 1 < _dn; j++) {
      for (var i = 0; i + 1 < _dn; i++) {
        final a = j * _dn + i;
        idx.setAll(q, [a, a + 1, a + _dn + 1, a, a + _dn + 1, a + _dn]);
        q += 6;
      }
    }
    return idx;
  }();

  /// The draped grid of the marks square with its south-west corner at ([x0], [y0]).
  Float32List _drape(double x0, double y0) {
    final out = Float32List(5 * _dn * _dn);
    const step = _marksM / (_dn - 1);
    var o = 0;
    for (var j = 0; j < _dn; j++) {
      for (var i = 0; i < _dn; i++) {
        final x = x0 + i * step, y = y0 + j * step;
        out[o++] = x;
        out[o++] = y;
        out[o++] = _heightAt(x, y, 0) + 0.05;
        out[o++] = i / (_dn - 1);
        out[o++] = 1 - j / (_dn - 1);
      }
    }
    return out;
  }
}
