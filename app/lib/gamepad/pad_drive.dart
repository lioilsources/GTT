import 'dart:math' as math;

import 'package:drive_core/drive_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_gen/shared_gen.dart' show Tuning;

import '../game/pause.dart';
import 'gamepad_service.dart';
import 'input_mix.dart';
import 'look.dart';
import 'pad_keys.dart' show PadIdx;

/// Mode of the `gamepad` module from the open overlays (specs/gamepad.md "Režim"): `minigame`
/// while only a minigame outside the car is open, `overlay` for any other overlay, else `drive`.
/// Minigames in the car (drift, sprint, taxi) open no overlay and stay `drive`.
String padMode(Iterable<GameOverlay> open) {
  if (open.isEmpty) return 'drive';
  return open.every((o) => o == GameOverlay.minigame) ? 'minigame' : 'overlay';
}

/// The Spolu horn for the controller's `horn` (set while Spolu is installed, specs/coop.md); null =
/// no horn, the button does nothing.
VoidCallback? coopPadHorn;

/// Context buttons in the order of specs/gamepad.md "Akce jízdy": `ctx1` (A) = the first visible
/// one, `ctx2` (R1) = the second.
/// Race buttons (specs/raceworld.md "Ovladač"): "Zpět na trať" and "Vypsat závod" before "Hrát".
enum CtxKind { boothAnswer, photo, shop, raceTrack, raceAnnounce, play, car, travel, toRoad }

/// The registry the context buttons report into: each kind gives its action while its button is
/// visible (the same condition its layer draws it by), null otherwise.
class ContextButtons {
  final Map<CtxKind, VoidCallback? Function()> _visible = {};

  void register(CtxKind kind, VoidCallback? Function() visible) => _visible[kind] = visible;
  void unregister(CtxKind kind) => _visible.remove(kind);

  /// The visible buttons' actions in priority order.
  List<VoidCallback> visible() => [for (final k in CtxKind.values) ?_visible[k]?.call()];

  /// The kinds of the visible buttons in the same order (the HUD badges).
  List<CtxKind> visibleKinds() => [
    for (final k in CtxKind.values)
      if (_visible[k]?.call() != null) k,
  ];
}

/// The button id (`a`, `r1`, …) that does [action] while driving, null when none
/// (`gamepadBtn_<id>` labels of the HUD badges and the Settings table).
String? padButtonFor(Tuning t, String action) {
  final row = gamepadConfig(t).map['drive']!;
  final i = row.indexOf(action);
  return i < 0 ? null : gamepadButtonIds[i];
}

/// One frame of the analog controls for the Map: triggers 0..1, the sum of both sticks (up positive).
typedef PadAnalog = ({double dt, double zoomIn, double zoomOut, double x, double y});

/// The controller in one game (specs/gamepad.md "Ve hře"): one module step per frame before the
/// drive step, the drive input of the controller, the look, the active device and the edge
/// actions for the screen.
class PadDrive {
  PadDrive(this.tuning, this.service) : config = gamepadConfig(tuning) {
    state = rules.initWith(config);
    try {
      keyboard.install();
    } catch (_) {
      // No binding (pure tests): no keyboard.
    }
  }

  final Tuning tuning;
  final GamepadService service;
  final GamepadConfig config;
  final rules = GamepadRules();
  late GamepadState state;

  /// Drive input of the controller this frame.
  final input = ControlInput();
  final look = LookController();
  final keyboard = KeyboardTracker();
  final context = ContextButtons();

  /// Source of the last input; presentation only (touch pads, hints, HUD badges).
  final active = ValueNotifier<InputDevice>(
    const {TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.linux}.contains(defaultTargetPlatform)
        ? InputDevice.keyboard
        : InputDevice.touch,
  );

  /// The HUD hidden by the `hud` action; not saved, visible after start and after a disconnect.
  final hudHidden = ValueNotifier<bool>(false);

  /// Kinds of the visible context buttons in `ctx1`, `ctx2` order; refreshed every step while the
  /// controller is the active device (the letters of the context buttons).
  final ctxShown = ValueNotifier<List<CtxKind>>(const []);

  /// The edge action that triggers the context button [kind] now (`ctx1`, `ctx2`), null when it
  /// is neither the first nor the second visible one.
  String? ctxAction(CtxKind kind) => switch (ctxShown.value.indexOf(kind)) {
    0 => 'ctx1',
    1 => 'ctx2',
    _ => null,
  };

  /// Mode of the last step.
  String mode = 'drive';

  /// Edge actions except `hop` (the game hops itself), e.g. `ctx1`, `view_next`, `close`.
  void Function(String action)? onAction;

  /// Right stick scroll in an overlay (specs/gamepad.md v2 "Překryvy ovladačem"): logical px this
  /// frame, positive = down.
  bool Function(double dy)? onScroll;

  /// Analog controls of the Map (specs/phone.md v11): the triggers and both sticks in an overlay;
  /// true = taken, so the right stick does not scroll and the left one does not move the focus.
  bool Function(PadAnalog a)? onAnalog;

  /// A trigger 0..1 past its dead zone; 0 while held over from another mode.
  double _trigger(int i, bool live) {
    if (!live || state.blocked & (1 << i) != 0) return 0;
    return math.max(0, service.reader.buttons[i] - config.trigDeadPm) / (1000 - config.trigDeadPm);
  }

  /// The Spolu horn (pressed edge of the held `horn`); null without Spolu.
  VoidCallback? onHorn;
  bool _horn = false;
  int _keyDowns = 0;

  static const _zeroAxes = [0, 0, 0, 0];
  static const _zeroButtons = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];

  /// One step; returns the edge actions of this frame (also sent to [onAction]).
  List<String> step(double dt, String mode, {VoidCallback? hop}) {
    this.mode = mode;
    final r = service.reader;
    final live = service.enabled && r.connected;
    final ms = (dt * 1000).round();
    state = rules.apply(
      state,
      GamepadAction(
        dtMs: ms < 0 ? 0 : ms,
        mode: mode,
        axes: live ? List.of(r.axes) : _zeroAxes,
        buttons: live ? List.of(r.buttons) : _zeroButtons,
      ),
    );
    if (state.down != 0 || state.lx != 0 || state.ly != 0 || state.rx != 0 || state.ry != 0) {
      active.value = InputDevice.gamepad;
    }
    if (keyboard.downs != _keyDowns) {
      _keyDowns = keyboard.downs;
      active.value = InputDevice.keyboard;
    }
    // Throttle from the controller (specs/gamepad.md v2 "Plyn", specs/drive.md v8) only while it is
    // the active device; touch and keyboard keep the automatic cruise. The game does not step the
    // pad under the autopilot, and `?bench` disables the service.
    final pad = service.enabled && active.value == InputDevice.gamepad;
    input
      ..reset()
      ..steer = state.steer / 1000
      ..brake = state.brake / 1000
      ..throttle = state.throttle / 1000
      ..pedal = pad
      ..boost = state.boost
      ..handbrake = state.handbrake;
    if (pad) {
      final k = context.visibleKinds();
      if (!listEquals(k, ctxShown.value)) ctxShown.value = k;
    }
    // The right stick scrolls the overlay content (stick up = towards the top); the cursor speed of
    // the tuning (`gamepad.cursor.speed_px_s`) at full deflection.
    final analog = mode == 'overlay' &&
        (onAnalog?.call((
              dt: dt,
              zoomIn: _trigger(PadIdx.r2, live),
              zoomOut: _trigger(PadIdx.l2, live),
              x: (state.lx + state.rx) / 1000,
              y: (state.ly + state.ry) / 1000,
            )) ??
            false);
    final stickNav = analog && (state.lx != 0 || state.ly != 0);
    if (mode == 'overlay' && state.ry != 0 && !analog) {
      onScroll?.call(-state.ry / 1000 * tuning.gamepad.cursor.speedPxS * dt);
    }
    if (state.horn && !_horn) onHorn?.call();
    _horn = state.horn;
    for (final a in state.actions) {
      if (stickNav && a.startsWith('nav_')) continue;
      if (a == 'hop') {
        hop?.call();
      } else {
        onAction?.call(a);
      }
    }
    return state.actions;
  }

  /// Drops everything held (a disconnect, specs/gamepad.md "Odpojení"): a step with zeros, then a
  /// new init.
  void reset() {
    step(0, mode);
    state = rules.initWith(config);
    input.reset();
    _horn = false;
  }

  void dispose() {
    keyboard.dispose();
    active.dispose();
    hudHidden.dispose();
    ctxShown.dispose();
  }
}
