import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

// specs/terrain.md "Jednotná zobrazená výška a kamera shora" and "Nápovědy reliéfu shora",
// client F (F-071). The render part needs the built Prague pack and is skipped without it; set
// RELIEF_PNG_DIR to keep the frames for a look by eye.

class FilePackSource implements PackSource {
  FilePackSource(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) => File('$root$path').readAsBytes();
}

const root = '../../build/packs/prague/';
const size = ui.Size(540, 960);

Future<Uint8List> frame(WorldRenderer r, CameraRig cam, String name) async {
  final rec = ui.PictureRecorder();
  r.render(ui.Canvas(rec), size, cam, playerLayer: 0, drawDynamic: (_, _) {});
  final img = await rec.endRecording().toImage(size.width.toInt(), size.height.toInt());
  final dir = Platform.environment['RELIEF_PNG_DIR'];
  if (dir != null) {
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name').writeAsBytesSync(png!.buffer.asUint8List());
  }
  return (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('control value: a hill 30 m higher 100 m away moves 13.6 m out (H = 250)', () {
    final r = Relief()
      ..on = true
      ..h = 250;
    final (x, y) = r.at(100, 0, 30);
    expect(x - 100, closeTo(13.6, 0.05));
    expect(y, 0);
    // z − z_ref is clamped to [−2H, 0.8H].
    expect(r.scale(10000), closeTo(5, 1e-9));
    expect(r.scale(-10000), closeTo(1 / 3, 1e-9));
    // Off = identity.
    r.on = false;
    expect(r.at(100, 0, 30), (100.0, 0.0));
  });

  test('a building on the plain projects as the flat extrusion', () {
    final t = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final r = Relief()
      ..on = true
      ..h = t.camera.topdown.heightM;
    for (final h in [3.0, 20.0, 80.0, 300.0]) {
      final s = extrusionScale(h, t);
      expect(r.scale(r.heightOfScale(s)), closeTo(s, 1e-9));
    }
  });

  test('z_ref follows the ground at rate 2/s and snaps on a teleport', () {
    final r = Relief();
    r.follow(10, 0, 2, snap: true);
    expect(r.zRef, 10);
    r.follow(20, 0.5, 2);
    expect(r.zRef, closeTo(20 - 10 * 0.36788, 1e-4));
  });

  test('hillshade factor: c × (0.75 + 0.5 × shade / 255)', () {
    expect(shadeFactor(0), 0.75);
    expect(shadeFactor(255), 1.25);
    expect(shadeFactor(128), closeTo(1.0, 0.002));
  });

  test('Prague: relief moves the picture, uphill arrows only on steep segments', () async {
    if (!File('${root}manifest.pb').existsSync()) return; // pack not built
    final t = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final city = await City.load(FilePackSource(root));
    if (!city.terrain.enabled) return; // a flat pack
    // The steepest kept ground edge: the camera goes there.
    RoadEdge? steep;
    var best = 0.0, seg = 0;
    for (final e in city.graph.edges) {
      if (!e.kept || e.drawLayer != 0 || e.stairs) continue;
      for (var s = 0; s + 1 < e.pointCount; s++) {
        final g = e.gradeOfSeg(s).abs();
        if (g > best && e.cum[s + 1] - e.cum[s] > 30) {
          best = g;
          steep = e;
          seg = s;
        }
      }
    }
    expect(best, greaterThan(arrowGrade), reason: 'Prague has streets steeper than 8 %');
    final e = steep!;
    final x = (e.pts[2 * seg] + e.pts[2 * seg + 2]) / 2, y = (e.pts[2 * seg + 1] + e.pts[2 * seg + 3]) / 2;

    RoadMeshes roads(bool relief) => RoadMeshes.build(
      city.graph,
      city.chunkM,
      sidewalkM: t.sidewalkWidthM,
      laneM: t.laneWidthM,
      relief: relief,
    );
    final flatRoads = roads(false), reliefRoads = roads(true);
    final key = City.chunkKey((x / city.chunkM).floor(), (y / city.chunkM).floor());
    final n0 = flatRoads.chunk(key)![RoadPass.laneLines]?.vertexCount ?? 0;
    final n1 = reliefRoads.chunk(key)![RoadPass.laneLines]!.vertexCount;
    expect(n1, greaterThan(n0), reason: 'arrows add marking quads on the steep street');

    final streamer = ChunkStreamer(city, FilePackSource(root), t, onLoaded: (c) => city.terrain.addChunk(c.data));
    await streamer.preload(x, y, 0);
    final textures = await FacadeTextures.create();
    final r = WorldRenderer(city: city, roads: reliefRoads, streamer: streamer, tuning: t, textures: textures)
      ..palette = Palette.forCity('prague');
    final cam = CameraRig()..snap(x, y, 0, t);
    cam.viewWidth = 2 * t.viewWidthM.slow;
    final flat = await frame(r, cam, 'relief_prague_off.png');
    r.relief
      ..on = true
      ..h = t.camera.topdown.heightM
      ..zRef = city.terrain.terrainAt(x, y) ?? 0;
    final shaded = await frame(r, cam, 'relief_prague_on.png');
    // CPU cost of a frame's recording with the per-frame projection (the picture is not rasterised).
    double recordMs(bool on) {
      r.relief.on = on;
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20; i++) {
        cam.x += 0.4;
        r.render(ui.Canvas(ui.PictureRecorder()), size, cam, playerLayer: 0, drawDynamic: (_, _) {});
      }
      return sw.elapsedMicroseconds / 20000;
    }

    recordMs(true);
    final offMs = recordMs(false), onMs = recordMs(true);
    var diff = 0;
    for (var i = 0; i < flat.length; i += 4) {
      if (flat[i] != shaded[i] || flat[i + 1] != shaded[i + 1] || flat[i + 2] != shaded[i + 2]) diff++;
    }
    expect(diff, greaterThan(flat.length ~/ 4 ~/ 20), reason: 'shading and projection change ≥ 5 % of the pixels');
    // ignore: avoid_print
    print('record ${offMs.toStringAsFixed(2)} ms flat, ${onMs.toStringAsFixed(2)} ms relief, grade ${(best * 100).toStringAsFixed(1)} %, changed $diff px');
    streamer.dispose();
  }, timeout: const Timeout(Duration(minutes: 2)));
}
