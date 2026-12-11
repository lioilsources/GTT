import 'dart:ui' show KeyEventDeviceType;

import 'package:drive_core/drive_core.dart' show ControlInput;
import 'package:flutter/services.dart';

/// Input sources of the drive (specs/controls.md v5): the touch scheme, the keyboard and the
/// controller. The active device is the source of the last input and drives presentation only.
enum InputDevice { touch, keyboard, gamepad }

/// Composes [sources] (in the tie order touch, keyboard, gamepad) into [out]: `steer` = the value
/// with the largest magnitude (the first on a tie), `brake` and `throttle` = maximum, `boost` and
/// `handbrake` = or (specs/controls.md v5 "Ovladač a skládání vstupu"); `pedal` = or (only the
/// controller sets it, while it is the active device, specs/gamepad.md v2 "Plyn").
void composeInput(ControlInput out, List<ControlInput> sources) {
  var steer = 0.0, brake = 0.0, throttle = 0.0;
  var boost = false, hand = false, pedal = false;
  for (final s in sources) {
    if (s.steer.abs() > steer.abs()) steer = s.steer;
    if (s.brake > brake) brake = s.brake;
    if (s.throttle > throttle) throttle = s.throttle;
    boost = boost || s.boost;
    hand = hand || s.handbrake;
    pedal = pedal || s.pedal;
  }
  out
    ..steer = steer
    ..brake = brake
    ..throttle = throttle
    ..pedal = pedal
    ..boost = boost
    ..handbrake = hand;
}

/// Keys held on a real keyboard. `HardwareKeyboard.logicalKeysPressed` has no device type, so the
/// held set is kept here from the key events: events that came from a controller
/// (`KeyEvent.deviceType ≠ keyboard`, Android d-pad and buttons) are not counted.
class KeyboardTracker {
  KeyboardTracker({HardwareKeyboard? keyboard}) : _kb = keyboard ?? HardwareKeyboard.instance;

  final HardwareKeyboard _kb;
  final Set<LogicalKeyboardKey> pressed = {};
  bool _on = false;

  /// The last key event (debug row "Ovladač": what a controller sends as keys).
  String lastKey = '';
  KeyEventDeviceType? lastDevice;

  /// Bumped on every counted key down (the game marks the keyboard as the active device).
  int downs = 0;

  void install() {
    if (_on) return;
    _on = true;
    _kb.addHandler(handle);
  }

  void dispose() {
    if (!_on) return;
    _on = false;
    _kb.removeHandler(handle);
  }

  /// Public for tests; never consumes the event.
  bool handle(KeyEvent e) {
    lastKey = e.logicalKey.keyLabel.isEmpty ? e.logicalKey.debugName ?? '?' : e.logicalKey.keyLabel;
    lastDevice = e.deviceType;
    if (e.deviceType != KeyEventDeviceType.keyboard) return false;
    switch (e) {
      case KeyDownEvent():
        pressed.add(e.logicalKey);
        downs++;
      case KeyUpEvent():
        pressed.remove(e.logicalKey);
      case KeyRepeatEvent():
        break;
    }
    return false;
  }
}
