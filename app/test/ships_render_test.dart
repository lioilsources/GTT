import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/paint/relief.dart';
import 'package:metropole/game/paint/ships_painter.dart';
import 'package:world_engine/world_engine.dart';

// Ships from above (specs/nature.md v2 "Lodě", F-106) on the Istanbul pack: the nearest ship to
// the start drawn over the water. Needs build/packs/istanbul with ferries.pb (skipped without it);
// SHIPS_PNG_DIR keeps the frame.

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) => File('$root$path').readAsBytes();
}

const root = '../build/packs/istanbul/';
const size = ui.Size(540, 960);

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

  test('Istanbul: ships on the ferry routes near the start, over the water', () async {
    if (!File('${root}ferries.pb').existsSync()) return;
    final t = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
    final city = await City.load(_FilePack(root));
    final ships = Ships(city.ferries, t.nature.ships)..update(0, city.startX, city.startY);
    expect(ships.count, t.nature.ships.maxVisible);
    // The camera over the nearest ship.
    final sx = ships[0].x, sy = ships[0].y;
    final streamer = ChunkStreamer(
      city,
      _FilePack(root),
      t,
      onLoaded: (c) {
        city.terrain.addChunk(c.data);
        if (c.data.nature case final n?) city.nature.add(n);
      },
    );
    await streamer.preload(sx, sy, 0);
    final r = WorldRenderer(
      city: city,
      roads: RoadMeshes.build(city.graph, city.chunkM, sidewalkM: t.sidewalkWidthM, laneM: t.laneWidthM, relief: true),
      streamer: streamer,
      tuning: t,
      textures: await FacadeTextures.create(),
    )..palette = Palette.forCity('istanbul');
    r.relief
      ..on = city.terrain.enabled
      ..h = t.camera.topdown.heightM
      ..zRef = city.terrain.terrainAt(sx, sy) ?? 0;
    mapRelief = r.relief;
    final cam = CameraRig()..snap(sx, sy, ships[0].heading - 1.2, t);
    cam.viewWidth = 4 * t.viewWidthM.slow;
    final painter = ShipsPainter(t.nature.ships);
    final rec = ui.PictureRecorder();
    r.render(
      ui.Canvas(rec),
      size,
      cam,
      playerLayer: 0,
      drawDynamic: (_, _) {},
      drawOnWater: (c) => painter.paint(c, ships),
    );
    final img = await rec.endRecording().toImage(size.width.toInt(), size.height.toInt());
    final dir = Platform.environment['SHIPS_PNG_DIR'];
    if (dir != null) {
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/f_ships_render.png').writeAsBytesSync(png!.buffer.asUint8List());
    }
    final px = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
    expect(countColor(px, Tokens.colorShipCabin), greaterThan(200), reason: 'a cabin on screen');
    expect(countColor(px, Tokens.colorShipDeck), greaterThan(200), reason: 'a deck on screen');
    streamer.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
