import 'dart:io';
import 'dart:math' as math;

import 'package:drive_core/drive_core.dart';
import 'package:flame/game.dart' show Vector2;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:world_engine/world_engine.dart';

/// Quick 180 through the whole input chain (specs/drive.md v4, specs/controls.md v3): real pointer
/// gestures on the same Listener as GameScreen → MetropoleGame.pointerDown/Move/Up → scheme →
/// drive → gate, in the NYC pack (West 46th Street, a straight two-way street).
class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
  const root = '../build/packs/nyc/';
  final has = File('${root}manifest.pb').existsSync();
  late GameAssets assets;
  const size = Size(412, 915);

  setUpAll(() async {
    if (!has) return;
    await initializeForge2D();
    final src = _FilePack(root);
    final cars = {
      for (final f in Directory('../content/cars').listSync().whereType<File>())
        for (final s in [parseCarSpec(f.readAsStringSync())]) s.id: s,
    };
    assets = GameAssets(
      city: await City.load(src),
      source: src,
      tuning: tuning,
      car: cars[tuning.cars.startCar]!,
      cars: cars,
      textures: await FacadeTextures.create(),
    );
  });

  /// The game on West 46th Street heading east-south-east, under the GameScreen's Listener.
  Future<MetropoleGame> start(WidgetTester tester, ControlSchemeId scheme) async {
    final g = MetropoleGame(assets);
    // Real file IO (chunks, textures) outside the fake clock of testWidgets.
    await tester.runAsync(g.preload);
    g.onGameResize(Vector2(size.width, size.height));
    g.scheme = ControlScheme.create(scheme, tuning.controls);
    g.drive.spawn(284.4, -73.9, -0.5108);
    await tester.binding.setSurfaceSize(size);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => g.pointerDown(e.pointer, e.localPosition),
          onPointerMove: (e) => g.pointerMove(e.pointer, e.localPosition),
          onPointerUp: (e) => g.pointerUp(e.pointer),
          onPointerCancel: (e) => g.pointerUp(e.pointer),
          child: const SizedBox.expand(),
        ),
      ),
    );
    return g;
  }

  /// Frames until [until] holds (or [max] frames); logs the gate (specs/drive.md "Brána otočky").
  void frames(MetropoleGame g, int max, {bool Function()? until, List<String>? log}) {
    for (var i = 0; i < max; i++) {
      g.update(1 / 60);
      final c = g.drive.car, u = c.uturn, inp = g.drive.input;
      log?.add('v ${c.forwardSpeed.toStringAsFixed(1)} steer ${inp.steer.toStringAsFixed(2)} hb ${inp.handbrake} '
          'boost ${inp.boost} ${u.phase} ${u.last} held ${u.held} turns ${u.turns}');
      if (until?.call() ?? false) return;
    }
  }

  double turned(MetropoleGame g, double h0) {
    final d = g.drive.car.heading - h0;
    return math.atan2(math.sin(d), math.cos(d)).abs();
  }

  for (final viaButton in [false, true]) {
    testWidgets('A: thumb to the side, then ${viaButton ? 'the handbrake button' : 'a second finger'} – a U-turn',
        (tester) async {
      final g = await start(tester, ControlSchemeId.a);
      final h0 = g.drive.car.heading;
      final log = <String>[];
      final want = tuning.drive.uturn.minMps + 1;
      // Thumb down, up for boost only when the city pace is under min_mps.
      final o = Offset(size.width / 2, size.height * 0.7);
      final thumb = await tester.startGesture(o, pointer: 1);
      final up = tuning.speedMps.cruise < want ? -0.12 * size.height : 0.0;
      await thumb.moveTo(o + Offset(0, up));
      frames(g, 600, until: () => g.drive.car.forwardSpeed >= want, log: log);
      expect(g.drive.car.forwardSpeed, greaterThanOrEqualTo(want), reason: log.join('\n'));
      await thumb.moveTo(o + Offset(0.22 * size.width, up));
      frames(g, 2, log: log);
      expect(g.drive.input.steer, closeTo(1, 1e-6));
      final r = handbrakeButtonRect(size.width, size.height);
      final at = viaButton ? Offset(r.left + r.width / 2, r.top + r.height / 2) : const Offset(80, 300);
      final hand = await tester.startGesture(at, pointer: 2);
      frames(g, 3, log: log);
      expect(g.drive.input.handbrake, isTrue, reason: 'the handbrake reaches the drive');
      expect(g.drive.input.steer, closeTo(1, 1e-6), reason: 'the handbrake finger does not steal the steering');
      frames(g, 120, until: () => g.drive.car.uturn.last == 'turn' || g.drive.car.uturn.last == 'abort', log: log);
      await hand.up();
      await thumb.up();
      expect(g.drive.car.uturn.turns, 1, reason: log.join('\n'));
      expect(turned(g, h0), greaterThan(math.pi * 0.9));
      g.onRemove();
    }, skip: !has);
  }

  testWidgets('A: handbrake first, the thumb comes inside the window – a U-turn', (tester) async {
    final g = await start(tester, ControlSchemeId.a);
    final log = <String>[];
    final want = tuning.drive.uturn.minMps + 1;
    final o = Offset(size.width / 2, size.height * 0.7);
    final thumb = await tester.startGesture(o, pointer: 1);
    final up = tuning.speedMps.cruise < want ? -0.12 * size.height : 0.0;
    await thumb.moveTo(o + Offset(0, up));
    frames(g, 600, until: () => g.drive.car.forwardSpeed >= want + 1, log: log);
    final hand = await tester.startGesture(const Offset(80, 300), pointer: 2);
    frames(g, ((tuning.drive.uturn.windowS * 60) ~/ 2), log: log);
    await thumb.moveTo(o + Offset(-0.22 * size.width, up));
    frames(g, 120, until: () => g.drive.car.uturn.last == 'turn' || g.drive.car.uturn.last == 'abort', log: log);
    await hand.up();
    await thumb.up();
    expect(g.drive.car.uturn.turns, 1, reason: log.join('\n'));
    g.onRemove();
  }, skip: !has);

  testWidgets('B: hold the right half, tap the handbrake button – a U-turn', (tester) async {
    final g = await start(tester, ControlSchemeId.b);
    final log = <String>[];
    final want = tuning.drive.uturn.minMps + 1;
    TestGesture? boost;
    if (tuning.speedMps.cruise < want) {
      final b = SchemeB.boostButton(size.width, size.height);
      boost = await tester.startGesture(Offset(b.left + b.width / 2, b.top + b.height / 2), pointer: 3);
    }
    frames(g, 600, until: () => g.drive.car.forwardSpeed >= want, log: log);
    final side = await tester.startGesture(Offset(size.width * 0.8, size.height * 0.5), pointer: 1);
    frames(g, 2, log: log);
    final r = handbrakeButtonRect(size.width, size.height);
    final hand = await tester.startGesture(Offset(r.left + r.width / 2, r.top + r.height / 2), pointer: 2);
    frames(g, 120, until: () => g.drive.car.uturn.last == 'turn' || g.drive.car.uturn.last == 'abort', log: log);
    await hand.up();
    await side.up();
    await boost?.up();
    expect(g.drive.car.uturn.turns, 1, reason: log.join('\n'));
    g.onRemove();
  }, skip: !has);

  testWidgets('C: turn the wheel, tap the handbrake button – a U-turn', (tester) async {
    final g = await start(tester, ControlSchemeId.c);
    final log = <String>[];
    final want = tuning.drive.uturn.minMps + 1;
    TestGesture? boost;
    if (tuning.speedMps.cruise < want) {
      final b = SchemeC.boostButton(size.width, size.height);
      boost = await tester.startGesture(Offset(b.left + b.width / 2, b.top + b.height / 2), pointer: 3);
    }
    frames(g, 600, until: () => g.drive.car.forwardSpeed >= want, log: log);
    final c = SchemeC.wheelCentre(size.width, size.height), rad = SchemeC.wheelRadius(size.width, size.height);
    final wheel = await tester.startGesture(Offset(c.x, c.y - rad), pointer: 1);
    for (var k = 1; k <= 6; k++) {
      final a = math.pi / 2 * k / 6;
      await wheel.moveTo(Offset(c.x + rad * math.sin(a), c.y - rad * math.cos(a)));
    }
    frames(g, 2, log: log);
    final r = handbrakeButtonRect(size.width, size.height);
    final hand = await tester.startGesture(Offset(r.left + r.width / 2, r.top + r.height / 2), pointer: 2);
    frames(g, 120, until: () => g.drive.car.uturn.last == 'turn' || g.drive.car.uturn.last == 'abort', log: log);
    await hand.up();
    await wheel.up();
    await boost?.up();
    expect(g.drive.car.uturn.turns, 1, reason: log.join('\n'));
    g.onRemove();
  }, skip: !has);

  testWidgets('keyboard: arrow to the side + Space – a U-turn', (tester) async {
    final g = await start(tester, ControlSchemeId.a);
    final log = <String>[];
    final want = tuning.drive.uturn.minMps + 1;
    final boost = tuning.speedMps.cruise < want;
    if (boost) await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    frames(g, 600, until: () => g.drive.car.forwardSpeed >= want, log: log);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
    frames(g, 2, log: log);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    frames(g, 120, until: () => g.drive.car.uturn.last == 'turn' || g.drive.car.uturn.last == 'abort', log: log);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
    if (boost) await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    expect(g.drive.car.uturn.turns, 1, reason: log.join('\n'));
    g.onRemove();
  }, skip: !has);

  /// Donut (specs/drive.md v5): slow down on the handbrake, then full lock; it spins while held.
  Future<void> donut(WidgetTester tester, MetropoleGame g, Future<void> Function() lock, Future<void> Function() release,
      List<String> log) async {
    frames(g, 900, until: () => g.drive.car.forwardSpeed.abs() < tuning.drive.donut.maxMps - 1, log: log);
    await lock();
    final lapS = 2 * math.pi / tuning.drive.donut.yawRadS;
    frames(g, (1.6 * lapS * 60).ceil(), log: log);
    expect(g.drive.car.uturn.phase, 'donut', reason: log.join('\n'));
    expect(g.drive.car.uturn.laps, greaterThanOrEqualTo(1), reason: log.join('\n'));
    await release();
    frames(g, 2, log: log);
    expect(g.drive.car.uturn.phase, 'drive');
    expect(g.drive.car.uturn.donuts, 1);
  }

  testWidgets('donut A: second finger holds the handbrake, the thumb goes full lock', (tester) async {
    final g = await start(tester, ControlSchemeId.a);
    final log = <String>[];
    final o = Offset(size.width / 2, size.height * 0.7);
    final thumb = await tester.startGesture(o, pointer: 1);
    final hand = await tester.startGesture(const Offset(80, 300), pointer: 2);
    await donut(tester, g, () => thumb.moveTo(o + Offset(0.22 * size.width, 0)), () async {
      await hand.up();
    }, log);
    await thumb.up();
    g.onRemove();
  }, skip: !has);

  testWidgets('donut C: the handbrake button and the wheel turned past 90°', (tester) async {
    final g = await start(tester, ControlSchemeId.c);
    final log = <String>[];
    final r = handbrakeButtonRect(size.width, size.height);
    final hand = await tester.startGesture(Offset(r.left + r.width / 2, r.top + r.height / 2), pointer: 2);
    final c = SchemeC.wheelCentre(size.width, size.height), rad = SchemeC.wheelRadius(size.width, size.height);
    TestGesture? wheel;
    await donut(tester, g, () async {
      wheel = await tester.startGesture(Offset(c.x, c.y - rad), pointer: 1);
      for (var k = 1; k <= 8; k++) {
        final a = math.pi * 0.58 * k / 8;
        await wheel!.moveTo(Offset(c.x - rad * math.sin(a), c.y - rad * math.cos(a)));
      }
    }, () => hand.up(), log);
    await wheel?.up();
    g.onRemove();
  }, skip: !has);

  testWidgets('donut keyboard: Space, then arrow to the side', (tester) async {
    final g = await start(tester, ControlSchemeId.a);
    final log = <String>[];
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await donut(tester, g, () => tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight), () async {
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    }, log);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    g.onRemove();
  }, skip: !has);
}
