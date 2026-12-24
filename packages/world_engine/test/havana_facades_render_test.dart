import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

// Painted facades of Havana in client F (F-241, specs/citylook.md v3): the top view with the window
// textures, with the atlas by day and at night. Needs the built Havana pack and the atlas (skipped
// without them); RELIEF_PNG_DIR keeps the frames.

class FilePackSource implements PackSource {
  FilePackSource(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) => File('$root$path').readAsBytes();
}

const root = '../../build/packs/havana/';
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

  test('Havana: painted facades from above, day and night (specs/citylook.md v3)', () async {
    const dir = '../../assets/cities/havana/facade/';
    if (!File('${root}manifest.pb').existsSync() || !File('${dir}layout.json').existsSync()) return;
    final t = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final city = await City.load(FilePackSource(root));
    expect(city.manifest.cityId, 'havana');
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
    )..palette = Palette.forCity('havana');
    r.relief
      ..on = city.terrain.enabled
      ..h = t.camera.topdown.heightM
      ..zRef = city.terrain.terrainAt(bx, by) ?? 0;
    final cam = CameraRig()..snap(bx, by, city.startHeading, t);
    cam.viewWidth = 3 * t.viewWidthM.slow;
    final plain = await frame(r, cam, 'havana_windows_day.png');
    r.facades = await FacadeAtlas.load((f) async => File('$dir$f').readAsBytes(), t.look, city.districtAt);
    expect(r.facades, isNotNull);
    final painted = await frame(r, cam, 'havana_facades_day.png');
    expect(painted, isNot(plain));
    r.palette = Palette.nightPalette.withNight('havana', t.look);
    await frame(r, cam, 'havana_facades_night.png');
    streamer.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
