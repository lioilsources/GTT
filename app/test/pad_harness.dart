// Helpers for the overlay controller tests (specs/gamepad.md v2 "Překryvy ovladačem"): a fake
// controller whose presses go through the real `gamepad` module (overlay mode) into the overlay
// stack, like the game screen wires it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/gamepad/gamepad_service.dart';
import 'package:metropole/gamepad/input_mix.dart';
import 'package:metropole/gamepad/pad_drive.dart';
import 'package:metropole/gamepad/pad_overlay.dart';
import 'package:metropole/gamepad/pad_settings.dart';
import 'package:metropole/gamepad/pad_source.dart';
import 'package:shared_gen/shared_gen.dart';

/// Raw keys of the fake controller (iOS SF Symbol names, plans/M12_GAMEPAD.md J0).
const padRaw = {
  'a': 'a.circle',
  'b': 'b.circle',
  'menu': 'line.3.horizontal.circle',
  'l1': 'lb.rectangle.roundedbottom',
  'r1': 'rb.rectangle.roundedbottom',
};

/// A fake controller connected to a fresh [gamepad] service, its presses stepped through a
/// [PadDrive] in `overlay` mode into [padOverlays].
class PadHarness {
  PadHarness._(this.src, this.pad);

  final FakePadSource src;
  final PadDrive pad;

  /// The edge actions the module emitted (all presses so far).
  final actions = <String>[];

  static Future<PadHarness> start(Tuning tuning) async {
    final src = FakePadSource();
    gamepad = GamepadService(
      source: src,
      store: MemoryGamepadPrefsStore(),
      phone: false,
      applyOrientation: (_) async {},
    );
    await gamepad.start();
    src.connect('0', 'Pad');
    final pad = PadDrive(tuning, gamepad);
    final h = PadHarness._(src, pad);
    pad
      ..onAction = ((a) {
        h.actions.add(a);
        padOverlays.handle(a);
      })
      ..onScroll = padOverlays.scroll
      ..onAnalog = padOverlays.analog;
    pad.active.addListener(() => padOverlays.device.value = pad.active.value);
    // The first step enters overlay mode (a mode change blocks what is held, specs/gamepad.md).
    h._step();
    return h;
  }

  void _step([double dt = 1 / 60]) => pad.step(dt, 'overlay');

  Future<void> _settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// One press and release of button [id] (`a`, `b`, `menu`, `l1`, `r1`).
  Future<void> press(WidgetTester tester, String id) async {
    src.send('0', padRaw[id]!, 1);
    _step();
    src.send('0', padRaw[id]!, 0);
    _step();
    await _settle(tester);
  }

  /// One step of the d-pad in direction [dir] (`up`, `down`, `left`, `right`).
  Future<void> nav(WidgetTester tester, String dir) async {
    final x = dir == 'left' || dir == 'right';
    final v = dir == 'right' || dir == 'up' ? 1.0 : -1.0;
    final key = x ? 'dpad - xAxis' : 'dpad - yAxis';
    src.send('0', key, v);
    _step();
    src.send('0', key, 0);
    _step();
    await _settle(tester);
  }

  /// The right stick held at [v] (−1 down … 1 up) for [frames] frames.
  Future<void> scroll(WidgetTester tester, double v, {int frames = 30}) async {
    src.send('0', 'r.joystick - yAxis', v);
    for (var i = 0; i < frames; i++) {
      _step();
    }
    src.send('0', 'r.joystick - yAxis', 0);
    _step();
    await _settle(tester);
  }

  /// Raw element [key] held at [v] for [frames] frames.
  Future<void> hold(WidgetTester tester, String key, double v, {int frames = 30}) async {
    src.send('0', key, v);
    for (var i = 0; i < frames; i++) {
      _step();
    }
    src.send('0', key, 0);
    _step();
    await _settle(tester);
  }

  void dispose() {
    pad.dispose();
    padOverlays.device.value = InputDevice.touch;
  }
}

/// The widget that has the primary focus now (the element under the focus ring).
Widget? focusedWidget() => FocusManager.instance.primaryFocus?.context?.widget;

/// True when the focused element is (or contains, or lies inside) one found by [f].
bool focusOn(Finder f) {
  final c = FocusManager.instance.primaryFocus?.context;
  if (c == null) return false;
  bool above(Element from, Object target) {
    if (identical(from, target)) return true;
    var found = false;
    from.visitAncestorElements((e) {
      if (identical(e, target)) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  for (final e in f.evaluate()) {
    if (above(e, c) || above(c as Element, e)) return true;
  }
  return false;
}

/// The rect of the focusable element that is or holds [f] (inside it, or the nearest around it).
Rect focusRectOf(Finder f) {
  final e = f.evaluate().first;
  FocusNode? inner;
  void visit(Element x) {
    if (inner != null) return;
    final w = x.widget;
    if (w is Focus && w is! FocusScope) {
      // The node of a Focus widget is reachable from its child.
      x.visitChildElements((c) => inner ??= Focus.maybeOf(c, createDependency: false));
      return;
    }
    x.visitChildElements(visit);
  }

  visit(e);
  final n = inner ?? Focus.maybeOf(e, createDependency: false);
  return n!.rect;
}

/// The landscape reference size of plan 08 5.2.
void landscape(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(852, 393)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}
