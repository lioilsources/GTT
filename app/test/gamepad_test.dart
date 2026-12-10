import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show KeyEventDeviceType, Size;

import 'package:drive_core/drive_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/camera_view.dart';
import 'package:metropole/game/pause.dart';
import 'package:metropole/gamepad/gamepad_service.dart';
import 'package:metropole/gamepad/input_mix.dart';
import 'package:metropole/gamepad/look.dart';
import 'package:metropole/gamepad/orientation.dart';
import 'package:metropole/gamepad/pad_drive.dart';
import 'package:metropole/gamepad/pad_keys.dart';
import 'package:metropole/gamepad/pad_reader.dart';
import 'package:metropole/gamepad/pad_settings.dart';
import 'package:metropole/gamepad/pad_source.dart';
import 'package:metropole/gamepad/pad_ui.dart';
import 'package:radio_core/radio_core.dart';
import 'package:metropole/phone/phone_sheet.dart' show messageKey;
import 'package:shared_gen/shared_gen.dart' show Tuning, tr;
import 'package:world_engine/world_engine.dart' show CameraRig;

/// A timer the test fires by hand.
class _FakeTimer implements Timer {
  _FakeTimer(this.d, this.f);
  final Duration d;
  final void Function() f;
  bool active = true;
  @override
  void cancel() => active = false;
  @override
  bool get isActive => active;
  @override
  int get tick => 0;
  void fire() {
    if (!active) return;
    active = false;
    f();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());

  group('raw keys of the gamepads package (iOS SF Symbol names)', () {
    test('face buttons, PlayStation symbols, shoulders, triggers, stick clicks, menu keys', () {
      expect(padKey('a.circle'), const PadButtonKey(PadIdx.a));
      expect(padKey('b.circle'), const PadButtonKey(PadIdx.b));
      expect(padKey('x.circle'), const PadButtonKey(PadIdx.x));
      expect(padKey('y.circle'), const PadButtonKey(PadIdx.y));
      expect(padKey('xmark.circle'), const PadButtonKey(PadIdx.a));
      expect(padKey('circle.circle'), const PadButtonKey(PadIdx.b));
      expect(padKey('square.circle'), const PadButtonKey(PadIdx.x));
      expect(padKey('triangle.circle'), const PadButtonKey(PadIdx.y));
      expect(padKey('l1.rectangle.roundedbottom'), const PadButtonKey(PadIdx.l1));
      expect(padKey('rb.rectangle.roundedbottom'), const PadButtonKey(PadIdx.r1));
      expect(padKey('lt.rectangle.roundedtop'), const PadButtonKey(PadIdx.l2));
      expect(padKey('r2.rectangle.roundedtop'), const PadButtonKey(PadIdx.r2));
      expect(padKey('l.joystick.press.down'), const PadButtonKey(PadIdx.l3));
      expect(padKey('r.joystick.press.down'), const PadButtonKey(PadIdx.r3));
      expect(padKey('buttonMenu'), const PadButtonKey(PadIdx.menu));
      expect(padKey('buttonOptions'), const PadButtonKey(PadIdx.options));
    });

    test('sticks and d-pad by axis; Home and Capture are never read', () {
      expect(padKey('l.joystick - xAxis'), const PadAxisKey(0));
      expect(padKey('l.joystick - yAxis'), const PadAxisKey(1));
      expect(padKey('r.joystick - xAxis'), const PadAxisKey(2));
      expect(padKey('r.joystick - yAxis'), const PadAxisKey(3));
      expect(padKey('dpad - xAxis'), const PadDpadKey(x: true));
      expect(padKey('dpad - yAxis'), const PadDpadKey(x: false));
      expect(padKey('buttonHome'), isNull);
      expect(padKey('house.circle'), isNull);
      expect(padKey('rectangle.fill.on.rectangle.fill.circle'), isNull);
      expect(padKey('something.unknown'), isNull);
    });

    test('per mille: rounded and clipped', () {
      expect(perMille(0.4996), 500);
      expect(perMille(-1.2), -1000);
      expect(perMille(-0.2, lo: 0), 0);
      expect(perMille(double.nan), 0);
    });
  });

  group('adapter (PadReader)', () {
    test('first listed controller, analog face buttons kept, d-pad split, other pads ignored', () async {
      final src = FakePadSource()..connect('0', 'Backbone One', event: false);
      final r = PadReader(src)..start();
      final changes = <bool>[];
      r.onChange = changes.add;
      await r.refresh();
      expect(r.connected, isTrue);
      expect(r.name, 'Backbone One');
      expect(changes, [true]);
      src
        ..send('0', 'a.circle', 0.42) // analog face button (the package normaliser would drop it)
        ..send('0', 'rt.rectangle.roundedtop', 0.75)
        ..send('0', 'l.joystick - yAxis', 1.0)
        ..send('0', 'dpad - xAxis', -1.0)
        ..send('1', 'b.circle', 1.0);
      expect(r.buttons[PadIdx.a], 420);
      expect(r.buttons[PadIdx.r2], 750);
      expect(r.axes[1], 1000);
      expect(r.buttons[PadIdx.left], 1000);
      expect(r.buttons[PadIdx.right], 0);
      expect(r.buttons[PadIdx.b], 0);
      expect(r.raw.keys, contains('a.circle'));
      src.disconnect('0');
      expect(r.connected, isFalse);
      expect(r.buttons[PadIdx.a], 0);
    });

    test('an event of a controller connected before start adopts it; raw keys keep the last 16', () {
      final src = FakePadSource();
      final r = PadReader(src)..start();
      src.send('7', 'buttonMenu', 1);
      expect(r.id, '7');
      expect(r.buttons[PadIdx.menu], 1000);
      for (var i = 0; i < 20; i++) {
        src.send('7', 'k$i', 0);
      }
      expect(r.raw, hasLength(PadReader.rawKeep));
      expect(r.raw.keys.last, 'k19');
    });
  });

  group('orientation (specs/gamepad.md "Orientace (F)")', () {
    test('landscape only on a phone with a controller and the setting on', () {
      const land = [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight];
      const port = [DeviceOrientation.portraitUp];
      expect(orientations(phone: true, connected: true, rotate: true), land);
      expect(orientations(phone: true, connected: true, rotate: false), port);
      expect(orientations(phone: true, connected: false, rotate: true), port);
      expect(orientations(phone: false, connected: true, rotate: true), port);
    });

    test('phone = iOS / Android with the shorter side under 600 px', () {
      expect(isPhone(TargetPlatform.iOS, const Size(393, 852)), isTrue);
      expect(isPhone(TargetPlatform.iOS, const Size(852, 393)), isTrue);
      expect(isPhone(TargetPlatform.iOS, const Size(768, 1024)), isFalse);
      expect(isPhone(TargetPlatform.macOS, const Size(393, 852)), isFalse);
      expect(isPhone(TargetPlatform.android, const Size(412, 915)), isTrue);
    });

    late FakePadSource src;
    late List<List<DeviceOrientation>> applied;
    late List<_FakeTimer> timers;
    late GamepadService svc;
    late List<String> events;

    GamepadService service({bool phone = true, GamepadPrefs prefs = const GamepadPrefs()}) {
      src = FakePadSource();
      applied = [];
      timers = [];
      events = [];
      final s = GamepadService(
        source: src,
        store: MemoryGamepadPrefsStore(prefs),
        phone: phone,
        applyOrientation: (o) async => applied.add(o),
        timer: (d, f) {
          final t = _FakeTimer(d, f);
          timers.add(t);
          return t;
        },
      )..graceS = tuning.gamepad.disconnectGraceS;
      s.onConnected.add(() => events.add('connected'));
      s.onDisconnected.add(() => events.add('disconnected'));
      return s;
    }

    test('start with a controller: landscape before the first frame, no toast', () async {
      svc = service();
      src.connect('0', 'Backbone One', event: false);
      await svc.start();
      expect(svc.connected, isTrue);
      expect(applied, [
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
      ]);
      expect(events, isEmpty);
    });

    test('connect, short drop-out within the grace, disconnect → portrait and the pause hook', () async {
      svc = service();
      await svc.start();
      expect(applied.last, [DeviceOrientation.portraitUp]);
      src.connect('0', 'Backbone One');
      await Future<void>.delayed(Duration.zero);
      expect(svc.connected, isTrue);
      expect(svc.landscape, isTrue);
      expect(applied.last, [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      expect(events, ['connected']);
      // A Bluetooth drop-out shorter than disconnect_grace_s.
      src.disconnect('0');
      expect(timers.single.d, Duration(milliseconds: (tuning.gamepad.disconnectGraceS * 1000).round()));
      src.connect('0', 'Backbone One');
      expect(timers.single.isActive, isFalse);
      timers.single.fire();
      expect(svc.connected, isTrue);
      expect(events, ['connected']);
      // A real disconnect.
      src.disconnect('0');
      await Future<void>.delayed(Duration.zero);
      expect(svc.connected, isTrue);
      timers.last.fire();
      await Future<void>.delayed(Duration.zero);
      expect(svc.connected, isFalse);
      expect(applied.last, [DeviceOrientation.portraitUp]);
      expect(events, ['connected', 'disconnected']);
    });

    test('rotate off keeps portrait; a tablet never rotates', () async {
      svc = service(prefs: const GamepadPrefs(rotate: false));
      src.connect('0', 'Pad', event: false);
      await svc.start();
      expect(applied.last, [DeviceOrientation.portraitUp]);
      await svc.setRotate(true);
      expect(applied.last, [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      svc = service(phone: false);
      src.connect('0', 'Pad', event: false);
      await svc.start();
      expect(applied.last, [DeviceOrientation.portraitUp]);
    });

    test('a return from the background asks again', () async {
      svc = service();
      await svc.start();
      expect(svc.connected, isFalse);
      src.connect('0', 'Pad', event: false); // came while in the background, no event seen
      await svc.resumed();
      expect(svc.connected, isTrue);
      expect(svc.landscape, isTrue);
    });
  });

  group('settings (gamepad.json)', () {
    test('unreadable text or field = the default', () {
      expect(GamepadPrefs.parse(null).rotate, isTrue);
      expect(GamepadPrefs.parse('nonsense').invertY, isFalse);
      final p = GamepadPrefs.parse('{"rotate": false, "invertY": "yes"}');
      expect(p.rotate, isFalse);
      expect(p.invertY, isFalse);
      expect(GamepadPrefs.parse('{"invertY": true}').invertY, isTrue);
    });

    test('file store round trip', () async {
      final dir = await Directory.systemTemp.createTemp('pad');
      final s = FileGamepadPrefsStore(() async => dir);
      expect((await s.read()).rotate, isTrue);
      await s.write(const GamepadPrefs(rotate: false, invertY: true));
      final p = await s.read();
      expect((p.rotate, p.invertY), (false, true));
      await dir.delete(recursive: true);
    });

    test('controls table: map.drive in index order without none, then the left and right stick', () {
      final rows = padControlRows(tuning);
      final drive = gamepadConfig(tuning).map['drive']!;
      final buttons = [
        for (var i = 0; i < 16; i++)
          if (drive[i] != 'none') ('gamepadBtn_${gamepadButtonIds[i]}', 'gamepadAct_${drive[i]}'),
      ];
      expect(rows.sublist(0, buttons.length), buttons);
      expect(rows.first, ('gamepadBtn_a', 'gamepadAct_ctx1'));
      expect(rows.where((r) => r.$2 == 'gamepadAct_none'), isEmpty);
      expect(rows.sublist(buttons.length), [
        ('gamepadBtn_ls', 'gamepadAct_steer'),
        ('gamepadBtn_ls_up', 'gamepadAct_${tuning.gamepad.map.stick.up}'),
        ('gamepadBtn_ls_down', 'gamepadAct_${tuning.gamepad.map.stick.down}'),
        ('gamepadBtn_rs', 'gamepadAct_look'),
      ]);
      expect(rows, contains(('gamepadBtn_ls_up', 'gamepadAct_boost')));
      expect(rows, contains(('gamepadBtn_r2', 'gamepadAct_throttle')));
      // Every row has its text in i18n (generated l10n only).
      for (final (b, a) in rows) {
        expect(tr('cs', messageKey(b)), isNotEmpty);
        expect(tr('en', messageKey(a)), isNotEmpty);
      }
    });
  });

  group('input (specs/controls.md v5)', () {
    test('steer = largest magnitude with ties touch, keyboard, gamepad; brake max; boost / handbrake or', () {
      final touch = ControlInput()..steer = 0.5;
      final keys = ControlInput()..steer = -0.5;
      final pad = ControlInput()
        ..steer = 0.3
        ..brake = 0.4
        ..boost = true;
      final out = ControlInput();
      composeInput(out, [touch, keys, pad]);
      expect(out.steer, 0.5);
      expect(out.brake, 0.4);
      expect(out.boost, isTrue);
      expect(out.handbrake, isFalse);
      pad.steer = -0.9;
      keys.handbrake = true;
      touch.brake = 1;
      composeInput(out, [touch, keys, pad]);
      expect(out.steer, -0.9);
      expect(out.brake, 1);
      expect(out.handbrake, isTrue);
    });

    test('the keyboard ignores key events that came from a controller', () {
      final kb = KeyboardTracker();
      KeyEvent down(LogicalKeyboardKey k, KeyEventDeviceType d) => KeyDownEvent(
        physicalKey: PhysicalKeyboardKey.arrowLeft,
        logicalKey: k,
        timeStamp: Duration.zero,
        deviceType: d,
      );
      kb.handle(down(LogicalKeyboardKey.arrowLeft, KeyEventDeviceType.directionalPad));
      kb.handle(down(LogicalKeyboardKey.gameButtonA, KeyEventDeviceType.gamepad));
      expect(kb.pressed, isEmpty);
      expect(kb.lastDevice, KeyEventDeviceType.gamepad);
      kb.handle(down(LogicalKeyboardKey.arrowLeft, KeyEventDeviceType.keyboard));
      expect(kb.pressed, {LogicalKeyboardKey.arrowLeft});
      kb.handle(
        const KeyUpEvent(
          physicalKey: PhysicalKeyboardKey.arrowLeft,
          logicalKey: LogicalKeyboardKey.arrowLeft,
          timeStamp: Duration.zero,
        ),
      );
      expect(kb.pressed, isEmpty);
    });

    test('mode from the open overlays', () {
      expect(padMode(const []), 'drive');
      expect(padMode(const [GameOverlay.minigame]), 'minigame');
      expect(padMode(const [GameOverlay.minigame, GameOverlay.result]), 'overlay');
      expect(padMode(const [GameOverlay.phone]), 'overlay');
    });
  });

  group('PadDrive (one game)', () {
    late FakePadSource src;
    late GamepadService svc;

    Future<PadDrive> drive() async {
      src = FakePadSource()..connect('0', 'Pad', event: false);
      svc = GamepadService(source: src, store: MemoryGamepadPrefsStore(), phone: true, applyOrientation: (_) async {});
      await svc.start();
      return PadDrive(tuning, svc);
    }

    test('safety latch: A that closed a card does not fire the context action until released', () async {
      final p = await drive();
      final actions = <String>[];
      p.onAction = actions.add;
      p.step(1 / 60, 'overlay');
      src.send('0', 'a.circle', 1);
      p.step(1 / 60, 'overlay');
      expect(actions, ['confirm']);
      // The card closed; A is still held.
      p.step(1 / 60, 'drive');
      p.step(1 / 60, 'drive');
      expect(actions, ['confirm']);
      src.send('0', 'a.circle', 0);
      p.step(1 / 60, 'drive');
      src.send('0', 'a.circle', 1);
      p.step(1 / 60, 'drive');
      expect(actions, ['confirm', 'ctx1']);
      expect(p.active.value, InputDevice.gamepad);
      p.dispose();
    });

    test('drive v2: stick steers, L2 brakes, R2 throttles, B hops, the face and shoulder actions', () async {
      final p = await drive();
      final actions = <String>[];
      var hops = 0;
      p.onAction = actions.add;
      p.step(1 / 60, 'drive', hop: () => hops++);
      src
        ..send('0', 'l.joystick - xAxis', 1)
        ..send('0', 'lt.rectangle.roundedtop', 0.5);
      p.step(1 / 60, 'drive', hop: () => hops++);
      expect(p.input.steer, 1);
      expect(p.input.brake, closeTo(0.47, 0.01));
      expect(p.input.throttle, 0);
      expect(p.input.pedal, isTrue);
      src
        ..send('0', 'lt.rectangle.roundedtop', 0)
        ..send('0', 'rt.rectangle.roundedtop', 0.5);
      p.step(1 / 60, 'drive', hop: () => hops++);
      expect(p.input.brake, 0);
      expect(p.input.throttle, closeTo(0.47, 0.01));
      expect(p.input.boost, isFalse);
      // Left stick up = boost and full throttle; down = handbrake (hysteresis in the module).
      src
        ..send('0', 'l.joystick - xAxis', 0)
        ..send('0', 'l.joystick - yAxis', 1);
      p.step(1 / 60, 'drive');
      expect((p.input.boost, p.input.throttle, p.input.handbrake), (true, 1.0, false));
      src.send('0', 'l.joystick - yAxis', -1);
      p.step(1 / 60, 'drive');
      expect((p.input.boost, p.input.handbrake), (false, true));
      src
        ..send('0', 'l.joystick - yAxis', 0)
        ..send('0', 'rt.rectangle.roundedtop', 0);
      for (final (key, action) in [
        ('a.circle', 'ctx1'),
        ('r1.rectangle.roundedbottom', 'ctx2'),
        ('x.circle', 'radio_toggle'),
        ('y.circle', 'hud'),
        ('l1.rectangle.roundedbottom', 'daynight'),
        ('buttonOptions', 'passport'),
        ('buttonMenu', 'phone'),
      ]) {
        actions.clear();
        src.send('0', key, 1);
        p.step(1 / 60, 'drive');
        src.send('0', key, 0);
        p.step(1 / 60, 'drive');
        expect(actions, [action], reason: key);
      }
      actions.clear();
      src.send('0', 'b.circle', 1);
      p.step(1 / 60, 'drive', hop: () => hops++);
      expect(hops, 1);
      expect(actions, isEmpty);
      src
        ..send('0', 'b.circle', 0)
        ..send('0', 'dpad - yAxis', 1);
      p.step(1 / 60, 'drive', hop: () => hops++);
      expect(actions, ['view_next']);
      src
        ..send('0', 'dpad - yAxis', 0)
        ..send('0', 'dpad - xAxis', 1);
      p.step(1 / 60, 'drive');
      expect(actions, ['view_next', 'radio_next']);
      // A disconnect drops everything held.
      src.disconnect('0');
      p.reset();
      expect(p.input.steer, 0);
      expect(p.state.down, 0);
      p.dispose();
    });

    test('throttle (pedal) only while the controller is the active device and the service is on', () async {
      final p = await drive();
      p.step(1 / 60, 'drive'); // the first step blocks what is held at start
      src.send('0', 'rt.rectangle.roundedtop', 1);
      p.step(1 / 60, 'drive');
      expect((p.input.pedal, p.input.throttle), (true, 1.0));
      // A key on a real keyboard makes the keyboard the active device: auto cruise again.
      p.keyboard.handle(
        const KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.arrowLeft,
          logicalKey: LogicalKeyboardKey.arrowLeft,
          timeStamp: Duration.zero,
        ),
      );
      src.send('0', 'rt.rectangle.roundedtop', 0);
      p.step(1 / 60, 'drive');
      expect(p.active.value, InputDevice.keyboard);
      expect(p.input.pedal, isFalse);
      // Touch as the active device (the game sets it on a pointer down).
      p.active.value = InputDevice.touch;
      p.step(1 / 60, 'drive');
      expect(p.input.pedal, isFalse);
      // `?bench`: the service is off, nothing from the controller.
      svc.enabled = false;
      p.active.value = InputDevice.gamepad;
      p.step(1 / 60, 'drive');
      expect(p.input.pedal, isFalse);
      // The composed input carries the pedal of the controller.
      final out = ControlInput();
      composeInput(out, [ControlInput(), ControlInput(), ControlInput()..pedal = true]);
      expect(out.pedal, isTrue);
      p.dispose();
    });

    test('context buttons: ctx1 / ctx2 follow the visible order while the controller is active', () async {
      final p = await drive();
      var shop = true;
      p.context
        ..register(CtxKind.shop, () => shop ? () {} : null)
        ..register(CtxKind.photo, () => () {});
      p.step(1 / 60, 'drive');
      expect(p.ctxShown.value, isEmpty); // not the active device yet
      p.active.value = InputDevice.gamepad;
      p.step(1 / 60, 'drive');
      expect(p.ctxShown.value, [CtxKind.photo, CtxKind.shop]);
      expect((p.ctxAction(CtxKind.photo), p.ctxAction(CtxKind.shop), p.ctxAction(CtxKind.car)), ('ctx1', 'ctx2', null));
      shop = false;
      p.step(1 / 60, 'drive');
      expect(p.ctxShown.value, [CtxKind.photo]);
      p.dispose();
    });

    test('the button letter of an action for the HUD badges (map v2)', () {
      expect(padButtonFor(tuning, 'ctx1'), 'a');
      expect(padButtonFor(tuning, 'hop'), 'b');
      expect(padButtonFor(tuning, 'radio_toggle'), 'x');
      expect(padButtonFor(tuning, 'hud'), 'y');
      expect(padButtonFor(tuning, 'daynight'), 'l1');
      expect(padButtonFor(tuning, 'ctx2'), 'r1');
      expect(padButtonFor(tuning, 'phone'), 'menu');
      expect(padButtonFor(tuning, 'passport'), 'options');
      expect(padButtonFor(tuning, 'boost'), isNull);
      expect(padButtonFor(tuning, 'nonsense'), isNull);
    });
  });

  group('look (specs/camera.md v4)', () {
    final l = tuning.gamepad.look;

    test('follows the stick, returns after release, R3 looks back the short way', () {
      final rig = CameraRig();
      final c = LookController();
      void run(CameraView v, int rx, int ry, bool back, double s) {
        for (var i = 0; i < (s * 60).round(); i++) {
          c.update(rig, v, rx: rx, ry: ry, back: back, dt: 1 / 60, l: l);
        }
      }

      run(CameraView.chase, 1000, 1000, false, 2);
      expect(rig.lookYaw, closeTo(-l.yawMaxDeg.chase * math.pi / 180, 1e-3));
      expect(rig.lookPitch, closeTo(l.pitchMaxDeg * math.pi / 180, 1e-3));
      run(CameraView.chase, 0, 0, false, 3);
      expect(rig.lookYaw.abs(), lessThan(1e-3));
      expect(rig.lookPitch.abs(), lessThan(1e-3));
      // Looking back from a yaw to the right goes on to the right (shorter way), not across 0.
      run(CameraView.chase, 1000, 0, false, 2);
      c.update(rig, CameraView.chase, rx: 1000, ry: 0, back: true, dt: 1 / 60, l: l);
      expect(rig.lookYaw, lessThan(-l.yawMaxDeg.chase * math.pi / 180));
      run(CameraView.chase, 0, 0, true, 2);
      expect(rig.lookYaw.abs(), closeTo(math.pi, 1e-2));
    });

    test('from above: pan up to pan_frac of the view width; invertY flips the axis', () {
      final rig = CameraRig();
      final c = LookController();
      for (var i = 0; i < 180; i++) {
        c.update(rig, CameraView.topdown, rx: 1000, ry: 1000, back: false, dt: 1 / 60, l: l, invertY: true);
      }
      expect(rig.lookPanX, closeTo(l.panFrac, 1e-3));
      expect(rig.lookPanY, closeTo(-l.panFrac, 1e-3));
      expect(rig.lookYaw, 0);
    });

    test('a view switch and a teleport (snap) straighten the look at once', () {
      final rig = CameraRig();
      final c = LookController();
      for (var i = 0; i < 30; i++) {
        c.update(rig, CameraView.cockpit, rx: 1000, ry: 1000, back: false, dt: 1 / 60, l: l);
      }
      expect(rig.lookYaw, isNot(0));
      expect(rig.lookShift, greaterThan(0));
      c.update(rig, CameraView.chase, rx: 0, ry: 0, back: false, dt: 0, l: l);
      expect((rig.lookYaw, rig.lookShift), (0, 0));
      for (var i = 0; i < 30; i++) {
        c.update(rig, CameraView.chase, rx: 1000, ry: 0, back: false, dt: 1 / 60, l: l);
      }
      rig.snap(0, 0, 0, tuning);
      expect(rig.lookYaw, 0);
    });

    test('labels follow the pan: toScreen and apply agree', () {
      final rig = CameraRig()..snap(0, 0, math.pi / 2, tuning);
      const size = Size(852, 393);
      final a = rig.toScreen(10, 20, size, tuning);
      rig
        ..lookPanX = 0.2
        ..lookPanY = 0.1;
      final b = rig.toScreen(10, 20, size, tuning);
      expect(b.dx, closeTo(a.dx - 0.2 * size.width, 1e-6));
      expect(b.dy, closeTo(a.dy + 0.1 * size.width, 1e-6));
      expect(
        rig.visibleRadius(size, tuning),
        greaterThan((CameraRig()..snap(0, 0, 0, tuning)).visibleRadius(size, tuning)),
      );
    });
  });

  test('radio on the d-pad: no off position, off → the last station, wraps round both ways', () {
    const ids = ['a', 'b', 'c'];
    var p = const RadioPrefs(on: false, station: 'b', volume: 1);
    p = radioPadStep(p, ids, -1);
    expect((p.on, p.station), (true, 'b'));
    p = radioPadStep(p, ids, -1);
    expect(p.station, 'a');
    p = radioPadStep(p, ids, -1);
    expect((p.on, p.station), (true, 'c'));
    p = radioPadStep(p, ids, 1);
    expect((p.on, p.station), (true, 'a'));
    p = radioPadStep(radioPadStep(p, ids, 1), ids, 1);
    expect((p.on, p.station), (true, 'c'));
    // An unknown stored station starts at the end the step points to.
    expect(radioPadStep(p.copyWith(station: 'x'), ids, 1).station, 'a');
    expect(radioPadStep(p.copyWith(station: 'x'), ids, -1).station, 'c');
    // The HUD tap keeps its off position after the last station.
    expect(radioHudCycle(p, ids).on, isFalse);
  });

  test('previous camera view: the cycle backwards', () {
    expect(prevCameraView(CameraView.topdown), CameraView.cockpit);
    expect(prevCameraView(CameraView.topdown, has3d: false), CameraView.high);
    expect(prevCameraView(nextCameraView(CameraView.chase)), CameraView.chase);
  });
}
