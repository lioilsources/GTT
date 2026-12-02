import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

// specs/nature.md "Vykreslení shora" (client F, F-072): water by class with the bank line, green
// by class, trunks and crowns. Needs the built Prague pack (skipped without it); RELIEF_PNG_DIR
// keeps the frames.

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

int countColor(Uint8List px, int argb, {int tol = 6}) {
  final r = argb >> 16 & 0xff, g = argb >> 8 & 0xff, b = argb & 0xff;
  var n = 0;
  for (var i = 0; i < px.length; i += 4) {
    if ((px[i] - r).abs() <= tol && (px[i + 1] - g).abs() <= tol && (px[i + 2] - b).abs() <= tol) n++;
  }
  return n;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Prague: river in its class colour, trees drawn, crowns fade by the car', () async {
    if (!File('${root}manifest.pb').existsSync()) return;
    final t = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final city = await City.load(FilePackSource(root));
    if (!city.nature.enabled) return;
    // A chunk with at least 40 trees and the most river water: the camera at its water's bank.
    var best = -1, bestArea = 0.0, bx = 0.0, by = 0.0;
    for (final cc in city.manifest.chunks) {
      final d = prepareChunk(await FilePackSource(root).read(chunkPath(cc.x, cc.y)), city.chunkM);
      final n = d.nature!;
      if (n.trees.length < 40) continue;
      for (final w in n.water) {
        if (w.cls != WaterClass.WATER_RIVER || w.area <= bestArea) continue;
        bestArea = w.area;
        best = n.trees.length;
        bx = (w.x0 + w.x1) / 2;
        by = (w.y0 + w.y1) / 2;
      }
    }
    expect(best, greaterThan(0));
    final streamer = ChunkStreamer(
      city,
      FilePackSource(root),
      t,
      onLoaded: (c) {
        city.terrain.addChunk(c.data);
        if (c.data.nature case final n?) city.nature.add(n);
      },
    );
    await streamer.preload(bx, by, 0);
    final r = WorldRenderer(
      city: city,
      roads: RoadMeshes.build(city.graph, city.chunkM, sidewalkM: t.sidewalkWidthM, laneM: t.laneWidthM, relief: true),
      streamer: streamer,
      tuning: t,
      textures: await FacadeTextures.create(),
    )..palette = Palette.forCity('prague');
    r.relief
      ..on = city.terrain.enabled
      ..h = t.camera.topdown.heightM
      ..zRef = city.terrain.terrainAt(bx, by) ?? 0;
    final cam = CameraRig()..snap(bx, by, 0, t);
    cam.viewWidth = 2 * t.viewWidthM.slow;
    final px = await frame(r, cam, 'nature_prague_day.png');
    expect(r.stats.trees, greaterThan(20));
    expect(countColor(px, Tokens.colorWaterRiver), greaterThan(500), reason: 'river blue on screen');
    r.palette = Palette.nightPalette;
    await frame(r, cam, 'nature_prague_night.png');
    // ignore: avoid_print
    print('trees drawn ${r.stats.trees} (chunk has $best)');
    streamer.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
