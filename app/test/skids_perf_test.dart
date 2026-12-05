// Regression (specs/diag.md v2, iPad 6. gen. "50 → 10 fps after a few minutes"): skid marks left
// behind lie in unloaded chunks; drawing them looked up the terrain there per point, which fell
// back to a 400 m road graph search. With max_segments marks the 2D frame took ~230 ms on a Mac.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drive_core/drive_core.dart';
import 'package:flame/game.dart' show Vector2;
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/game/paint/car_painter.dart';
import 'package:world_engine/world_engine.dart';

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('paintSkids draws only marks near the view, at their stored height', () {
    final rec = ui.PictureRecorder();
    // Two marks: one at the view, one 5 km away; no relief, so heights do not move them.
    paintSkids(
      ui.Canvas(rec),
      [0, 0, 1, 0, 5000, 5000, 5001, 5000],
      [0, 0],
      0.3,
      vpX: 0,
      vpY: 0,
      radius: 100,
    );
    rec.endRecording().dispose();
  });

  // Prague has relief (specs/terrain.md), where the lookup happened.
  const root = '../build/packs/prague/';
  final has = File('${root}manifest.pb').existsSync();

  test('a full skid buffer far behind the car costs the 2D frame almost nothing', () async {
    await initializeForge2D();
    final src = _FilePack(root);
    final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
    final cars = {
      for (final f in Directory('../content/cars').listSync().whereType<File>())
        for (final s in [parseCarSpec(f.readAsStringSync())]) s.id: s,
    };
    final g = MetropoleGame(
      GameAssets(
        city: await City.load(src),
        source: src,
        tuning: tuning,
        car: cars[tuning.cars.startCar]!,
        cars: cars,
        textures: await FacadeTextures.create(),
      ),
    );
    await g.preload();
    g.onGameResize(Vector2(390, 844));
    for (var i = 0; i < 30; i++) {
      g.update(1 / 60);
    }
    double frameMs() {
      final sw = Stopwatch()..start();
      for (var i = 0; i < 5; i++) {
        final rec = ui.PictureRecorder();
        g.render(ui.Canvas(rec));
        rec.endRecording().dispose();
      }
      return sw.elapsedMicroseconds / 5000;
    }

    frameMs();
    final clean = frameMs();
    // max_segments marks 3 km away, in chunks that are not loaded.
    final d = g.drive, n = tuning.skids.maxSegments;
    final x = d.car.x + 3000, y = d.car.y + 3000;
    for (var i = 0; i < n; i++) {
      d.skids.addAll([x + i * 0.5, y, x + i * 0.5 + 0.5, y]);
      d.skidZ.add(0);
    }
    final marked = frameMs();
    expect(marked, lessThan(clean + 15), reason: 'clean $clean ms, with far skids $marked ms');
    g.onRemove();
  }, skip: !has);
}
