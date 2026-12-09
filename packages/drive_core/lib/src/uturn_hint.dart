import 'package:shared_gen/shared_gen.dart';

import 'controls.dart';
import 'boost_hint.dart' show BoostHintEvent;

/// The U-turn hint (specs/drive.md v4 "Nápověda otočky"): a toast when the handbrake is held at
/// U-turn speed for `uturn.hint_after_s` without a turn, at most `uturn.hint_max` times per device.
/// Pure logic; [shown] is what the client persists. Events reuse [BoostHintEvent] (show / used).
class UturnHint {
  UturnHint(this.tuning, this.shown);

  final TuningDrive tuning;
  int shown;
  bool _held = false;

  /// Seconds the current press has been held; null = no count running.
  double? _count;

  /// One frame of game time (0 while paused). [turned] = the gate spins or a turn is done this drive.
  BoostHintEvent? step(double dt, bool handbrake, double speed, bool turned) {
    final u = tuning.uturn;
    final press = handbrake && !_held;
    _held = handbrake;
    if (turned) {
      _count = null;
      if (shown >= u.hintMax) return null;
      shown = u.hintMax;
      return BoostHintEvent.used;
    }
    if (shown >= u.hintMax || dt <= 0) return null;
    if (!handbrake) {
      _count = null;
      return null;
    }
    if (press) _count = speed.abs() >= u.minMps ? 0 : null;
    final c = _count;
    if (c == null) return null;
    if (c + dt < u.hintAfterS) {
      _count = c + dt;
      return null;
    }
    _count = null;
    shown += 1;
    return BoostHintEvent.show;
  }

  /// The hint text for the active scheme; [keyboard] = a desktop platform.
  /// [pad]: the controller is the active device (specs/controls.md v5).
  static MessageKey textFor(ControlSchemeId scheme, {required bool keyboard, bool pad = false}) {
    if (pad) return MessageKey.uturnHintPad;
    if (keyboard) return MessageKey.uturnHintKeys;
    return switch (scheme) {
      ControlSchemeId.a => MessageKey.uturnHintA,
      ControlSchemeId.b => MessageKey.uturnHintB,
      ControlSchemeId.c => MessageKey.uturnHintC,
    };
  }
}
