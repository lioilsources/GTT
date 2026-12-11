import 'dart:io';
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show World, Vector2;
import 'package:metropole/game/camera_view.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/gamepad/gamepad_service.dart';
import 'package:metropole/gamepad/input_mix.dart';
import 'package:metropole/gamepad/pad_drive.dart';
import 'package:metropole/gamepad/pad_settings.dart';
import 'package:metropole/gamepad/pad_source.dart';
import 'package:metropole/gamepad/pad_ui.dart';
import 'package:metropole/gamepad/throttle_hint.dart';
import 'package:metropole/l10n/app_localizations.dart';
import 'package:metropole/ui/hud.dart';
import 'package:world_engine/world_engine.dart';

// Gamepad v2 in the drive (plan 09 G2, specs/gamepad.md v2 "Plyn", specs/drive.md v8): a fake
// controller through PadDrive and composeInput into the car, the throttle hint, the HUD letters.

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

Widget _app(Widget body) => MaterialApp(
  locale: const Locale('cs'),
  localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: body),
);

const _r2 = 'rt.rectangle.roundedtop';
const _lx = 'l.joystick - xAxis', _ly = 'l.joystick - yAxis';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
  final d = tuning.drive;
  final cruise = tuning.speedMps.cruise;
  final dt = 1 / d.stepHz;
  CarSpec spec() => parseCarSpec(File('../content/cars/${tuning.cars.startCar}.json').readAsStringSync());

  group('throttle hint (pure)', () {
    final after = tuning.gamepad.throttleHintS, stop = d.stopSpeedMps;
    bool idle(ThrottleHint h, double s, {bool pad = true, double v = 0, double thr = 0, double brake = 0}) {
      var shown = false;
      for (var i = 0; i < (s * 60).round(); i++) {
        if (h.step(1 / 60, pad: pad, speed: v, throttle: thr, brake: brake, boost: false)) shown = true;
      }
      return shown;
    }

    test('standing without throttle for throttle_hint_s → once; again only after the car moved', () {
      final h = ThrottleHint(afterS: after, stopMps: stop);
      expect(idle(h, after - 0.1), isFalse);
      expect(idle(h, 0.2), isTrue);
      expect(idle(h, after * 3), isFalse);
      expect(idle(h, 0.1, v: stop * 4), isFalse); // moved
      expect(idle(h, after + 0.1), isTrue);
    });

    test('throttle, brake, another device or the pause reset the count', () {
      final h = ThrottleHint(afterS: after, stopMps: stop);
      expect(idle(h, after * 0.8), isFalse);
      expect(idle(h, 0.05, thr: 0.01), isFalse);
      expect(idle(h, after * 0.8), isFalse);
      expect(idle(h, 0.05, brake: 0.5), isFalse);
      expect(idle(h, after * 0.8), isFalse);
      expect(idle(h, after * 2, pad: false), isFalse);
      expect(h.step(0, pad: true, speed: 0, throttle: 0, brake: 0, boost: false), isFalse);
      expect(idle(h, after * 0.8), isFalse);
      expect(idle(h, after * 0.3), isTrue);
    });
  });

  group('the car with a fake controller', () {
    setUpAll(() async => initializeForge2D());
    late FakePadSource src;
    late GamepadService svc;

    Future<({World w, Car car, PadDrive pad, ControlInput inp, ControlInput touch})> rig({double v = 0}) async {
      src = FakePadSource()..connect('0', 'Pad', event: false);
      svc = GamepadService(source: src, store: MemoryGamepadPrefsStore(), phone: true, applyOrientation: (_) async {});
      await svc.start();
      final pad = PadDrive(tuning, svc);
      final w = World(gravity: Vector2.zero());
      final car = Car(w, spec(), d, x: 0, y: 0, heading: 0, scale: tuning.carScale);
      car.body.linearVelocity = Vector2(v, 0);
      pad.step(dt, 'drive'); // the first step blocks what is held at start
      return (w: w, car: car, pad: pad, inp: ControlInput(), touch: ControlInput());
    }

    /// [s] seconds of drive steps; returns the largest engine-sound throttle seen.
    int run(({World w, Car car, PadDrive pad, ControlInput inp, ControlInput touch}) r, double s) {
      var maxThr = 0;
      for (var i = 0; i < (s / dt).round(); i++) {
        r.pad.step(dt, 'drive');
        composeInput(r.inp, [r.touch, ControlInput(), r.pad.input]);
        r.car.drive(r.inp, dt, cruise: cruise, top: tuning.speedMps.topDefault);
        r.w.step(dt, subStepCount: d.substeps);
        final c = r.car;
        final a = audioAction(
          forwardSpeed: c.forwardSpeed,
          accel: c.accel,
          power: c.spec.power * c.powerScale,
          fullThrottle: fullThrottle(r.inp, d),
          rearSlip: c.rearSlip,
          braking: c.braking,
          surface: 'asphalt',
        );
        if (a.throttlePm > maxThr) maxThr = a.throttlePm;
      }
      return maxThr;
    }

    test('without R2 the car stays; with R2 it drives about cruise; off R2 it coasts with the engine idle', () async {
      final r = await rig();
      r.pad.active.value = InputDevice.gamepad;
      run(r, 3);
      expect(r.inp.pedal, isTrue);
      expect(r.car.speed, lessThan(d.stopSpeedMps));
      src.send('0', _r2, 1);
      run(r, 12);
      expect(r.car.speed, closeTo(cruise, 1.0));
      // Half throttle: a slower wanted speed.
      src.send('0', _r2, 0.5);
      run(r, 12);
      expect(r.car.speed, lessThan(cruise * 0.7));
      expect(r.car.speed, greaterThan(cruise * 0.3));
      // Off the throttle: the car slows down, the engine sound has no load (idle).
      src.send('0', _r2, 0);
      final v0 = r.car.speed;
      expect(run(r, 2), 0);
      expect(r.car.speed, lessThan(v0 - 1));
      run(r, 20);
      expect(r.car.speed, lessThan(d.stopSpeedMps));
      r.w.destroy();
      r.pad.dispose();
    });

    test('touch as the active device: the car drives by itself (no pedal)', () async {
      final r = await rig();
      r.pad.active.value = InputDevice.touch;
      run(r, 12);
      expect(r.inp.pedal, isFalse);
      expect(r.car.speed, closeTo(cruise, 1.0));
      r.w.destroy();
      r.pad.dispose();
    });

    test('?bench (service off) ignores the controller: auto cruise', () async {
      final r = await rig();
      svc.enabled = false;
      r.pad.active.value = InputDevice.gamepad;
      run(r, 12);
      expect(r.inp.pedal, isFalse);
      expect(r.car.speed, closeTo(cruise, 1.0));
      r.w.destroy();
      r.pad.dispose();
    });

    test('one-thumb U-turn: at city speed the left stick sideways and down turns the car round', () async {
      final r = await rig(v: cruise);
      r.pad.active.value = InputDevice.gamepad;
      src.send('0', _r2, 1);
      run(r, 1);
      expect(r.car.forwardSpeed, greaterThan(tuning.drive.uturn.minMps));
      final turns = r.car.uturn.turns;
      src
        ..send('0', _r2, 0)
        ..send('0', _lx, 0.8)
        ..send('0', _ly, -0.65);
      run(r, 0.1);
      expect(r.pad.input.handbrake, isTrue);
      expect(r.pad.input.boost, isFalse);
      run(r, d.uturn.maxS + 0.5);
      expect(r.car.uturn.turns, greaterThan(turns));
      r.w.destroy();
      r.pad.dispose();
    });
  });

  group('HUD letters (specs/gamepad.md "Mapování za jízdy")', () {
    testWidgets('context buttons: A on the first visible one, R1 on the second, none for touch', (tester) async {
      final src = FakePadSource()..connect('0', 'Pad', event: false);
      final svc = GamepadService(
        source: src,
        store: MemoryGamepadPrefsStore(),
        phone: true,
        applyOrientation: (_) async {},
      );
      await svc.start();
      final pad = PadDrive(tuning, svc);
      var photo = true;
      pad.context
        ..register(CtxKind.photo, () => photo ? () {} : null)
        ..register(CtxKind.shop, () => () {});
      await tester.pumpWidget(
        _app(
          PadScope(
            pad: pad,
            child: const Column(
              children: [
                PadCtxBadge(kind: CtxKind.photo, child: Text('photo')),
                PadCtxBadge(kind: CtxKind.shop, child: Text('shop')),
                PadCtxBadge(kind: CtxKind.car, child: Text('car')),
              ],
            ),
          ),
        ),
      );
      final a = find.byKey(ValueKey('padBadge_${tr('cs', MessageKey.gamepadBtnA)}'));
      final r1 = find.byKey(ValueKey('padBadge_${tr('cs', MessageKey.gamepadBtnR1)}'));
      pad.step(1 / 60, 'drive');
      await tester.pump();
      expect(a, findsNothing);
      pad.active.value = InputDevice.gamepad;
      pad.step(1 / 60, 'drive');
      await tester.pump();
      expect(find.descendant(of: find.byType(PadCtxBadge).at(0), matching: a), findsOneWidget);
      expect(find.descendant(of: find.byType(PadCtxBadge).at(1), matching: r1), findsOneWidget);
      photo = false;
      pad.step(1 / 60, 'drive');
      await tester.pump();
      expect(find.descendant(of: find.byType(PadCtxBadge).at(1), matching: a), findsOneWidget);
      expect(r1, findsNothing);
      pad.active.value = InputDevice.touch;
      await tester.pump();
      expect(a, findsNothing);
      pad.dispose();
    });
  });

  group('game loop (NYC pack)', () {
    const root = '../build/packs/nyc/';
    final has = File('${root}manifest.pb').existsSync();
    late GameAssets assets;
    late FakePadSource src;
    setUpAll(() async {
      if (!has) return;
      await initializeForge2D();
      final s = _FilePack(root);
      final cars = {
        for (final f in Directory('../content/cars').listSync().whereType<File>())
          for (final c in [parseCarSpec(f.readAsStringSync())]) c.id: c,
      };
      assets = GameAssets(
        city: await City.load(s),
        source: s,
        tuning: tuning,
        car: cars[tuning.cars.startCar]!,
        cars: cars,
        textures: await FacadeTextures.create(),
      );
    });
    setUp(() async {
      src = FakePadSource();
      gamepad = GamepadService(
        source: src,
        store: MemoryGamepadPrefsStore(),
        phone: true,
        applyOrientation: (_) async {},
      );
      await gamepad.start();
    });

    Future<MetropoleGame> start(WidgetTester tester) async {
      late MetropoleGame g;
      await tester.runAsync(() async {
        g = MetropoleGame(assets);
        await g.preload();
      });
      for (var i = 0; i < 12; i++) {
        g.update(1 / 60);
      }
      return g;
    }

    void frames(MetropoleGame g, double s) {
      for (var i = 0; i < (s * 60).round(); i++) {
        g.update(1 / 60);
      }
    }

    testWidgets('R2 drives, no R2 stands with the throttle hint once, touch drives by itself', (tester) async {
      if (!has) return markTestSkipped('no NYC pack');
      final g = await start(tester);
      var hints = 0;
      g.onThrottleHint = () => hints++;
      src.connect('0', 'Pad');
      // Any controller input makes it the active device; R2 tapped and released.
      src.send('0', _r2, 1);
      frames(g, 0.1);
      src.send('0', _r2, 0);
      expect(g.pad.active.value, InputDevice.gamepad);
      g.respawn();
      frames(g, tuning.gamepad.throttleHintS + 1);
      expect(g.drive.car.speed, lessThan(d.stopSpeedMps));
      expect(g.drive.input.pedal, isTrue);
      expect(hints, 1);
      frames(g, tuning.gamepad.throttleHintS * 2);
      expect(hints, 1);
      // R2 drives (the city may stop the car later: traffic, walls; the peak speed counts).
      src.send('0', _r2, 1);
      var peak = 0.0;
      for (var i = 0; i < 120; i++) {
        g.update(1 / 60);
        if (g.drive.car.speed > peak) peak = g.drive.car.speed;
      }
      expect(peak, greaterThan(cruise * 0.5));
      // A touch: auto cruise again, the car does not stop off R2.
      src.send('0', _r2, 0);
      g.pointerDown(1, Offset.zero);
      g.pointerUp(1);
      g.respawn();
      frames(g, 2);
      expect(g.pad.active.value, InputDevice.touch);
      expect(g.drive.input.pedal, isFalse);
      expect(g.drive.car.speed, greaterThan(d.stopSpeedMps * 4));
      expect(hints, 1);
      g.onRemove();
    });

    testWidgets('HUD round buttons carry the v2 letters with the controller active', (tester) async {
      if (!has) return markTestSkipped('no NYC pack');
      final g = await start(tester);
      await tester.pumpWidget(
        _app(
          Hud(
            game: g,
            scheme: ControlSchemeId.a,
            camera: CameraViewController(store: MemoryCameraViewStore()),
            radioButton: const SizedBox(width: 36, height: 36),
            onNight: () {},
            onTuning: () {},
            onPhone: () {},
            onPassport: () {},
            onHop: () {},
          ),
        ),
      );
      Finder badge(MessageKey k) => find.byKey(ValueKey('padBadge_${tr('cs', k)}'));
      expect(badge(MessageKey.gamepadBtnX), findsNothing);
      g.pad.active.value = InputDevice.gamepad;
      await tester.pump();
      for (final k in [
        MessageKey.gamepadBtnX, // radio
        MessageKey.gamepadBtnL1, // day / night
        MessageKey.gamepadBtnMenu, // phone
        MessageKey.gamepadBtnOptions, // Passport
        MessageKey.gamepadBtnUp, // next view
      ]) {
        expect(badge(k), findsOneWidget, reason: k.key);
      }
      g.onRemove();
    });
  });
}
