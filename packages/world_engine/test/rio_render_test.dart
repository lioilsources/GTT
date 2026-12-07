import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

// Rio in client F (F-120, plans/M10_RIO.md): style G palette at the start on the Avenida Atlântica
// in Leme: terracotta roofs (color.city.rio.roof) by the beach. Needs the built Rio pack (skipped
// without it); RELIEF_PNG_DIR keeps the frame.

class FilePackSource implements PackSource {
  FilePackSource(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) => File('$root$path').readAsBytes();
}

const root = '../../build/packs/rio/';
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

  test('Rio: the beach road in Leme in the style G palette, terracotta roofs', () async {
    if (!File('${root}manifest.pb').existsSync()) return;
    final t = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final city = await City.load(FilePackSource(root));
    expect(city.manifest.cityId, 'rio');
    // The start: the Avenida Atlântica in Leme (city.yaml start, X2).
    final bx = city.startX, by = city.startY;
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
    )..palette = Palette.forCity('rio');
    r.relief
      ..on = city.terrain.enabled
      ..h = t.camera.topdown.heightM
      ..zRef = city.terrain.terrainAt(bx, by) ?? 0;
    final cam = CameraRig()..snap(bx, by, city.startHeading, t);
    cam.viewWidth = 3 * t.viewWidthM.slow;
    final px = await frame(r, cam, 'rio_leme_day.png');
    expect(countColor(px, Tokens.colorCityRioRoof, tol: 30), greaterThan(2000), reason: 'style G roofs on screen');
    streamer.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
