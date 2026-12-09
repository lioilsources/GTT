import 'package:drive_core/drive_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_gen/shared_gen.dart' show Tuning;

import '../game/pause.dart';
import 'gamepad_service.dart';
import 'input_mix.dart';
import 'look.dart';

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

/// Context buttons in the order of specs/gamepad.md "Akce jízdy": X = the first visible one, Y =
/// the second.
enum CtxKind { boothAnswer, photo, shop, play, car, travel, toRoad }

/// The registry the context buttons report into: each kind gives its action while its button is
/// visible (the same condition its layer draws it by), null otherwise.
class ContextButtons {
  final Map<CtxKind, VoidCallback? Function()> _visible = {};

  void register(CtxKind kind, VoidCallback? Function() visible) => _visible[kind] = visible;
  void unregister(CtxKind kind) => _visible.remove(kind);

  /// The visible buttons' actions in priority order.
  List<VoidCallback> visible() => [for (final k in CtxKind.values) ?_visible[k]?.call()];
}

/// The button id (`a`, `r1`, …) that does [action] while driving, null when none
/// (`gamepadBtn_<id>` labels of the HUD badges and the Settings table).
String? padButtonFor(Tuning t, String action) {
  final row = gamepadConfig(t).map['drive']!;
  final i = row.indexOf(action);
  return i < 0 ? null : gamepadButtonIds[i];
}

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

  /// Mode of the last step.
  String mode = 'drive';

  /// Edge actions except `hop` (the game hops itself), e.g. `ctx1`, `view_next`, `close`.
  void Function(String action)? onAction;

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
    input
      ..reset()
      ..steer = state.steer / 1000
      ..brake = state.brake / 1000
      ..boost = state.boost
      ..handbrake = state.handbrake;
    if (state.down != 0 || state.lx != 0 || state.ly != 0 || state.rx != 0 || state.ry != 0) {
      active.value = InputDevice.gamepad;
    }
    if (keyboard.downs != _keyDowns) {
      _keyDowns = keyboard.downs;
      active.value = InputDevice.keyboard;
    }
    if (state.horn && !_horn) onHorn?.call();
    _horn = state.horn;
    for (final a in state.actions) {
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
  }
}
