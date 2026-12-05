// Frame cost bench (specs/diag.md v2 "Rozpis snímku"): drives the real game headless with a city
// pack and prints the CPU time of update and render per frame. Not part of `flutter test`
// (no _test suffix); run by hand:
//   (cd app && flutter test test/bench/frame_cost_bench.dart)
// and on the efficiency cores of an Apple Silicon Mac (closer to a weak phone):
//   (cd app && taskpolicy -c background flutter test test/bench/frame_cost_bench.dart)
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drive_core/drive_core.dart';
import 'package:flame/game.dart' show Vector2;
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:world_engine/world_engine.dart';

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

const _city = String.fromEnvironment('BENCH_CITY', defaultValue: 'nyc');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final root = '../build/packs/$_city/';
  final has = File('${root}manifest.pb').existsSync();

  Future<GameAssets> load(void Function(Tuning t) edit) async {
    await initializeForge2D();
    final src = _FilePack(root);
    final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
    edit(tuning);
    final cars = {
      for (final f in Directory('../content/cars').listSync().whereType<File>())
        for (final s in [parseCarSpec(f.readAsStringSync())]) s.id: s,
    };
    return GameAssets(
      city: await City.load(src),
      source: src,
      tuning: tuning,
      car: cars[tuning.cars.startCar]!,
      cars: cars,
      textures: await FacadeTextures.create(),
    );
  }

  Future<void> run(String name, {double dt = 1 / 60, int frames = 600, void Function(Tuning t)? edit, void Function(MetropoleGame g)? setup}) async {
    final g = MetropoleGame(await load(edit ?? (_) {}));
    await g.preload();
    g.onGameResize(Vector2(390, 844));
    setup?.call(g);
    var frame = 0;
    g.inputHook = (i) {
      i.throttle = 1;
      i.steer = (frame ~/ 90).isEven ? 0.3 : -0.3;
    };
    final up = <int>[], rd = <int>[];
    final sw = Stopwatch();
    for (frame = 0; frame < frames; frame++) {
      if (frame % 300 == 299) g.respawn();
      sw
        ..reset()
        ..start();
      g.update(dt);
      final u = sw.elapsedMicroseconds;
      sw.reset();
      final rec = ui.PictureRecorder();
      g.render(ui.Canvas(rec));
      rec.endRecording().dispose();
      final r = sw.elapsedMicroseconds;
      if (frame >= 60) {
        up.add(u);
        rd.add(r);
      }
      // Chunk loads finish on the event loop.
      if (frame % 10 == 0) await Future<void>.delayed(Duration.zero);
    }
    up.sort();
    rd.sort();
    double avg(List<int> a) => a.reduce((x, y) => x + y) / a.length / 1000;
    String p(List<int> a, double q) => (a[((a.length - 1) * q).round()] / 1000).toStringAsFixed(2);
    // ignore: avoid_print
    print(
      'BENCH $_city $name dt=${(dt * 1000).round()}ms update avg ${avg(up).toStringAsFixed(2)} p50 ${p(up, .5)} '
      'p99 ${p(up, .99)} | render avg ${avg(rd).toStringAsFixed(2)} p50 ${p(rd, .5)} p99 ${p(rd, .99)} ms '
      '| cars ${g.drive.traffic?.cars.length} peds ${g.peds.peds.length} q ${g.quality.label}',
    );
    g.onRemove();
  }

  test('frame cost', () async {
    await run('base');
    await run('base', dt: 0.1, frames: 200);
    await run('no-traffic', edit: (t) => t.traffic.enabled = false);
    await run('no-peds', edit: (t) => t.pedestrians.enabled = false);
    await run('no-trams', edit: (t) => t.trams.enabled = false);
    await run('substeps1', edit: (t) => t.drive.substeps = 1);
  }, skip: !has, timeout: const Timeout(Duration(minutes: 10)));
}
