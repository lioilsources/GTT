import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

// Hong Kong in client F (F-140, plans/M11_HONGKONG.md): style H palette at the Central piers,
// Victoria Harbour (sea_from_land) in its class colour, left-hand traffic and real heights from the
// manifest. Needs the built Hong Kong pack (skipped without it); RELIEF_PNG_DIR keeps the frame.

class FilePackSource implements PackSource {
  FilePackSource(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) => File('$root$path').readAsBytes();
}

const root = '../../build/packs/hongkong/';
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

  test('Hong Kong: the Central piers in the style H palette, Victoria Harbour in its class colour', () async {
    if (!File('${root}manifest.pb').existsSync()) return;
    final t = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final city = await City.load(FilePackSource(root));
    expect(city.manifest.cityId, 'hongkong');
    expect(city.manifest.driveSide, 'left');
    expect(city.manifest.exaggeration, 1.0);
    // The origin is the Central piers (city.yaml origin); the harbour opens north of them.
    const bx = 0.0, by = 80.0;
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
    )..palette = Palette.forCity('hongkong');
    r.relief
      ..on = city.terrain.enabled
      ..h = t.camera.topdown.heightM
      ..zRef = city.terrain.terrainAt(bx, by) ?? 0;
    final cam = CameraRig()..snap(bx, by, city.startHeading, t);
    cam.viewWidth = 3 * t.viewWidthM.slow;
    final px = await frame(r, cam, 'hongkong_central_day.png');
    expect(countColor(px, Tokens.colorWaterSea, tol: 24), greaterThan(2000), reason: 'Victoria Harbour as sea on screen');
    streamer.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
