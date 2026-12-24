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
    final city = await City.load(src);
    // Painted facades (specs/citylook.md v3); look.facade.enabled = false measures without them.
    final dir = '../assets/cities/$_city/facade/';
    final facades = !File('${dir}layout.json').existsSync()
        ? null
        : await FacadeAtlas.load((f) async => File('$dir$f').readAsBytes(), tuning.look, city.districtAt);
    return GameAssets(
      city: city,
      facades: facades,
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
    // Slow frames (100 ms) ask for many physics steps: full quality vs the CPU items of Q0.
    for (final q in const [2, 0]) {
      await run('Q$q', dt: 0.1, frames: 200, setup: (g) => g.quality.forced = q);
    }
    await run('Q2', setup: (g) => g.quality.forced = 2);
    await run('Q2 no facades', edit: (t) => t.look.facade.enabled = false, setup: (g) => g.quality.forced = 2);
    await run('Q0', setup: (g) => g.quality.forced = 0);
  }, skip: !has, timeout: const Timeout(Duration(minutes: 10)));
}
