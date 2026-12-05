// Soak bench (specs/diag.md v2): the real game headless for many frames, printing the frame cost and
// the size of every growing structure each 2000 frames. Run by hand:
//   (cd app && flutter test test/bench/soak_bench.dart)
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drive_core/drive_core.dart';
import 'package:forge2d/forge2d.dart' hide initializeForge2D;
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/phone/phone_controller.dart';
import 'package:world_engine/world_engine.dart';

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

const _city = String.fromEnvironment('BENCH_CITY', defaultValue: 'nyc');
const _frames = int.fromEnvironment('BENCH_FRAMES', defaultValue: 20000);
const _renderFrom = int.fromEnvironment('BENCH_RENDER_FROM');
const _every = int.fromEnvironment('BENCH_EVERY', defaultValue: 2000);

int _shapes(World world) {
  const big = 1e7;
  return world
      .overlapAabb(
        Aabb(Vector2(-big, -big), Vector2(big, big)),
        filter: QueryFilter(categoryBits: Filter.allCategories, maskBits: Filter.allCategories),
      )
      .length;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final root = '../build/packs/$_city/';
  final has = File('${root}manifest.pb').existsSync();

  test('soak', () async {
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
    final phone = PhoneController(g, feedSeed: 1);
    var frame = 0;
    // No throttle (the car cruises by itself, specs/drive.md v2); long turns into walls now and then.
    g.inputHook = (i) => i.steer = (frame ~/ 240) % 3 == 0 ? 0.6 : 0;
    final sw = Stopwatch();
    var up = 0, rd = 0, n = 0;
    for (frame = 0; frame < _frames; frame++) {
      sw
        ..reset()
        ..start();
      g.update(1 / 60);
      up += sw.elapsedMicroseconds;
      sw.reset();
      if (frame >= _renderFrom) {
        final rec = ui.PictureRecorder();
        g.render(ui.Canvas(rec));
        rec.endRecording().dispose();
      }
      rd += sw.elapsedMicroseconds;
      n++;
      if (frame % 10 == 0) await Future<void>.delayed(Duration.zero);
      if (frame % _every == _every - 1) {
        final d = g.drive;
        // ignore: avoid_print
        print(
          'SOAK f=${frame + 1} t=${d.time.toStringAsFixed(0)}s at ${d.car.x.round()},${d.car.y.round()} L${d.car.layer} '
          'trees ${g.renderer.stats.trees} bld ${g.renderer.stats.buildings} update ${(up / n / 1000).toStringAsFixed(2)} '
          'render ${(rd / n / 1000).toStringAsFixed(2)} ms | shapes ${_shapes(d.world)} cars ${d.traffic?.cars.length} '
          'trams ${d.trams?.items.length} peds ${g.peds.peds.length} parked ${g.fleet.parked.length} '
          'loaded ${g.streamer.loaded.length} nature ${g.city.nature.chunks.length} props ${d.props.length} '
          'skids ${d.skids.length} trail ${d.flow.trail.length} stuck ${d.flow.events.length} '
          'fallen ${d.trees.fallen.length} cd ${d.trees.cd.length} treeEv ${d.trees.events.length} '
          'hits ${d.traffic?.hits} rss ${ProcessInfo.currentRss ~/ 1000000}MB | '
          '${[for (final s in g.profile.ranked().take(5)) '${s.name} ${g.profile.avgMs[s.index].toStringAsFixed(2)}'].join(' ')}',
        );
        up = rd = n = 0;
      }
    }
    phone.dispose();
    g.onRemove();
  }, skip: !has, timeout: const Timeout(Duration(minutes: 60)));
}
