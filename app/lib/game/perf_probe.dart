import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:world_engine/world_engine.dart' show RoadEdge;

import 'camera_view.dart';
import 'metropole_game.dart';

/// Measuring builds only (`--dart-define=PERF_LOG=true`, `--dart-define=BENCH=true`): frame timings
/// to the log every 240 frames and the benchmark started by itself (specs/bench.md), for profile
/// runs on a desktop or a simulator without touching the screen.
const perfLog = bool.fromEnvironment('PERF_LOG');
const autoBench = bool.fromEnvironment('BENCH');

/// Every [cycleS] seconds the next camera view (all four, not stored), 0 = off.
const cycleS = int.fromEnvironment('CYCLE_S');

/// Start on the nearest bridge (`--dart-define=SPAWN_BRIDGE=true`), driving along it.
const spawnBridge = bool.fromEnvironment('SPAWN_BRIDGE');

/// Start on the road point nearest landmark `SPAWN_LANDMARK` (an id of landmarks.yaml), at least
/// `SPAWN_DIST` m (default 60) from it, facing it: the landmark model in front of the chase view.
const spawnLandmark = String.fromEnvironment('SPAWN_LANDMARK');
const spawnDist = int.fromEnvironment('SPAWN_DIST', defaultValue: 60);

/// With [spawnLandmark]: the road point nearest `SPAWN_AT` = "x,y" (m) instead, still facing it.
const spawnAt = String.fromEnvironment('SPAWN_AT');

/// Overrides `models.max_full` (specs/models.md), −1 = as tuned; 0 = no model in full (baseline).
const modelsMax = int.fromEnvironment('MODELS_MAX', defaultValue: -1);

/// Every [modelsToggleS] seconds `models.max_full` flips between its value and 0 (A/B timing of the
/// landmark models), 0 = off.
const modelsToggleS = int.fromEnvironment('MODELS_TOGGLE_S');

/// Night from the start (`--dart-define=NIGHT=true`).
const forceNight = bool.fromEnvironment('NIGHT');

/// Surface textures off from the start (`--dart-define=SURFACE_OFF=true`), the v2 picture for a
/// before/after measurement (specs/style.md v3).
const surfaceOff = bool.fromEnvironment('SURFACE_OFF');

/// Every [shotS] seconds the game layer as `shot_<n>_<view>.png` into the documents dir, 0 = off.
const shotS = int.fromEnvironment('SHOT_S');

void installPerfProbe(MetropoleGame game) {
  if (surfaceOff) game.tuning.surface.enabled = false;
  if (!perfLog && !autoBench && cycleS == 0 && shotS == 0 && !spawnBridge && !forceNight && spawnLandmark.isEmpty &&
      modelsMax < 0 && modelsToggleS == 0) {
    return;
  }
  if (modelsMax >= 0) game.tuning.models.maxFull = modelsMax;
  if (spawnLandmark.isNotEmpty) _spawnAtLandmark(game, spawnLandmark);
  if (modelsToggleS > 0) {
    final on = game.tuning.models.maxFull;
    Timer.periodic(const Duration(seconds: modelsToggleS), (_) {
      final m = game.tuning.models;
      m.maxFull = m.maxFull == 0 ? on : 0;
      debugPrint('MODELS max_full ${m.maxFull}');
    });
  }
  if (forceNight) Timer(const Duration(seconds: 2), () => game.setNight(true));
  if (spawnBridge) {
    final g = game.city.graph, car = game.drive.car;
    RoadEdge? best;
    var bd = double.infinity;
    for (final e in g.edges) {
      if (!e.bridge || e.pointCount < 2) continue;
      final dx = e.pts[0] - car.x, dy = e.pts[1] - car.y;
      final d = dx * dx + dy * dy;
      if (d < bd) {
        bd = d;
        best = e;
      }
    }
    if (best != null) {
      final e = best;
      // Before the ramp: a little back from the bridge's first point, along its first segment.
      final dx = e.pts[2] - e.pts[0], dy = e.pts[3] - e.pts[1];
      final l = math.sqrt(dx * dx + dy * dy);
      final h = math.atan2(dy, dx);
      game.drive.spawn(e.pts[0] - dx / l * 5, e.pts[1] - dy / l * 5, h);
      game.camera.snap(game.drive.car.x, game.drive.car.y, h, game.tuning);
      debugPrint('SPAWN bridge ${e.pts[0].round()},${e.pts[1].round()}');
    }
  }
  if (cycleS > 0) {
    Timer.periodic(Duration(seconds: cycleS), (_) {
      game.view = const bool.fromEnvironment('CYCLE_PAIR')
          ? (game.view == CameraView.chase ? CameraView.topdown : CameraView.chase)
          : CameraView.values[(game.view.index + 1) % CameraView.values.length];
      debugPrint('VIEW ${game.view.name} life ${SchedulerBinding.instance.lifecycleState?.name}');
    });
  }
  if (shotS > 0) {
    var n = 0;
    Timer.periodic(Duration(seconds: shotS), (_) async {
      final size = game.viewSize;
      if (size.isEmpty) return;
      final rec = ui.PictureRecorder();
      game.render(ui.Canvas(rec));
      final img = await rec.endRecording().toImage(size.width.round(), size.height.round());
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/shot_${n++}_${game.view.name}.png');
      await f.writeAsBytes(png!.buffer.asUint8List());
      debugPrint('SHOT ${f.path}');
    });
  }
  final build = <int>[], raster = <int>[], total = <int>[];
  int pct(List<int> a, double p) => a[((a.length - 1) * p).round()];
  SchedulerBinding.instance.addTimingsCallback((ts) {
    for (final f in ts) {
      build.add(f.buildDuration.inMicroseconds);
      raster.add(f.rasterDuration.inMicroseconds);
      total.add(f.totalSpan.inMicroseconds);
    }
    if (total.length < 240) return;
    for (final a in [build, raster, total]) {
      a.sort();
    }
    final s3 = game.scene3d;
    debugPrint(
      'PERF view=${game.view.name}${game.view3dOn ? '' : '(top)'} '
      'build p50 ${pct(build, .5)} p99 ${pct(build, .99)} '
      'raster p50 ${pct(raster, .5)} p99 ${pct(raster, .99)} '
      'total p50 ${pct(total, .5)} p99 ${pct(total, .99)} us; '
      '3d chunks ${s3?.chunksDrawn} calls ${world3d?.stats.drawCalls} tris ${world3d?.stats.triangles} '
      'models ${s3?.modelsDrawn} peds ${game.peds.peds.length} cars ${game.drive.traffic?.cars.length} rss ${ProcessInfo.currentRss ~/ 1000000}MB '
      'life ${SchedulerBinding.instance.lifecycleState?.name}',
    );
    build.clear();
    raster.clear();
    total.clear();
  });
  if (autoBench) {
    game.benchResult.addListener(() {
      final r = game.benchResult.value;
      if (r != null) debugPrint('BENCH ${jsonEncode(r.toJson())}');
    });
    Timer(const Duration(seconds: 3), game.startBench);
  }
}

void _spawnAtLandmark(MetropoleGame game, String id) {
  final lm = game.city.landmarks.items.where((l) => l.id == id).firstOrNull;
  if (lm == null) {
    debugPrint('SPAWN landmark $id not found');
    return;
  }
  final lx = lm.x / 10, ly = lm.y / 10;
  final at = spawnAt.split(',').map(double.tryParse).toList();
  final near = at.length == 2 && at[0] != null && at[1] != null;
  final qx = near ? at[0]! : lx, qy = near ? at[1]! : ly;
  var bx = 0.0, by = 0.0, bd = double.infinity;
  for (final e in game.city.graph.edges) {
    if (e.bridge || e.tunnel || e.stairs) continue;
    for (var i = 0; i + 1 < e.pts.length; i += 2) {
      final dx = e.pts[i] - qx, dy = e.pts[i + 1] - qy;
      final d = math.sqrt(dx * dx + dy * dy);
      if ((!near && d < spawnDist) || d >= bd) continue;
      bd = d;
      bx = e.pts[i];
      by = e.pts[i + 1];
    }
  }
  if (!bd.isFinite) return;
  final h = math.atan2(ly - by, lx - bx);
  game.drive.spawn(bx, by, h);
  game.camera.snap(bx, by, h, game.tuning);
  debugPrint('SPAWN landmark $id at ${bx.round()},${by.round()} (${bd.round()} m)');
}
