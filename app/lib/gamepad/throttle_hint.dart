/// The throttle hint (specs/gamepad.md v2 "Nápověda plynu"): with the controller as the active
/// device, while driving and not under the autopilot, a car that stands (|v| < `drive.stop_speed_mps`)
/// without throttle, brake and boost for `gamepad.throttle_hint_s` of game time asks for the toast
/// `throttleHintPad`; the next one only after the car moved. Not persisted. Pure logic.
class ThrottleHint {
  ThrottleHint({required this.afterS, required this.stopMps});

  /// `gamepad.throttle_hint_s`.
  final double afterS;

  /// `drive.stop_speed_mps`.
  final double stopMps;

  double _idle = 0;
  bool _armed = true;

  /// One frame of game time (0 while paused); true = show the toast now. [pad] = the controller is
  /// the active device, the mode is `drive` and no autopilot drives.
  bool step(
    double dt, {
    required bool pad,
    required double speed,
    required double throttle,
    required double brake,
    required bool boost,
  }) {
    if (speed.abs() >= stopMps) {
      _armed = true;
      _idle = 0;
      return false;
    }
    if (dt <= 0) return false;
    if (!pad || throttle > 0 || brake > 0 || boost) {
      _idle = 0;
      return false;
    }
    if (!_armed) return false;
    _idle += dt;
    if (_idle < afterS) return false;
    _armed = false;
    _idle = 0;
    return true;
  }
}
