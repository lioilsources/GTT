import 'dart:math' as math;

import 'package:world_engine/core.dart';

/// What the driver asks for this frame. [steer] > 0 turns right.
class ControlInput {
  double steer = 0;

  /// 0..1; without it the car accelerates by itself up to cruise speed. With [pedal] it is the
  /// controller trigger (specs/drive.md v8).
  double throttle = 0;

  /// Throttle from a game controller (specs/drive.md v8 "Plyn z ovladače"): no automatic cruise,
  /// wanted speed = cruise × throttle, the car coasts without throttle.
  bool pedal = false;

  /// 0..1; held while slow or stopped it reverses.
  double brake = 0;
  bool handbrake = false;

  /// Asks for top speed instead of cruise.
  bool boost = false;

  /// Engine off: no automatic throttle and no engine braking (scenario input "coast",
  /// specs/terrain.md "Scénáře"; the game itself never sets it).
  bool coast = false;

  void reset() {
    coast = false;
    pedal = false;
    steer = 0;
    throttle = 0;
    brake = 0;
    handbrake = false;
    boost = false;
  }
}

/// Full throttle (specs/drive.md v6, v8): boost, the throttle key, or the trigger at `drive.pedal.full`.
bool fullThrottle(ControlInput input, TuningDrive t) =>
    input.boost || (input.pedal ? input.throttle >= t.pedal.full : input.throttle > 0);

/// A screen point in logical pixels.
typedef ScreenPt = ({double x, double y});

/// A screen rectangle in logical pixels.
typedef ScreenRect = ({double left, double top, double width, double height});

bool _inRect(ScreenRect r, ScreenPt p, double pad) =>
    p.x >= r.left - pad && p.x <= r.left + r.width + pad && p.y >= r.top - pad && p.y <= r.top + r.height + pad;

enum ControlSchemeId { a, b, c }

/// Layout unit (specs/controls.md v4): the shorter screen side, so in landscape the pads keep their
/// portrait size instead of growing with the width; in portrait it is the width.
double layoutUnit(double w, double h) => math.min(w, h);

/// The handbrake button bottom left, the same rect in A, B and C (specs/controls.md v3, v4).
ScreenRect handbrakeButtonRect(double w, double h) {
  final u = layoutUnit(w, h);
  return (left: u * 0.03, top: h - u * 0.3, width: u * 0.17, height: u * 0.17);
}

/// A touch layout: pointer events in, [ControlInput] out. Pure logic; the app draws the hints
/// from the read-only state each scheme exposes.
abstract class ControlScheme {
  ControlScheme(this.tuning);
  final TuningControls tuning;

  ControlSchemeId get id;
  void down(int pointer, ScreenPt p, double screenW, double screenH);
  void move(int pointer, ScreenPt p, double screenW, double screenH);
  void up(int pointer);
  void update(ControlInput out);

  static ControlScheme create(ControlSchemeId id, TuningControls t) => switch (id) {
        ControlSchemeId.a => SchemeA(t),
        ControlSchemeId.b => SchemeB(t),
        ControlSchemeId.c => SchemeC(t),
      };
}

/// A (default): the car accelerates by itself; dragging the thumb sideways steers,
/// dragging down brakes and reverses, dragging up boosts; a second finger anywhere is
/// the handbrake; v3: a finger that starts on the handbrake button is the handbrake and never steers.
class SchemeA extends ControlScheme {
  SchemeA(super.tuning);

  int? _main;
  ScreenPt origin = (x: 0, y: 0);
  ScreenPt pos = (x: 0, y: 0);
  double _w = 1, _h = 1;
  final Set<int> _extra = {};
  final Set<int> _hand = {};

  bool get active => _main != null;
  bool get handHeld => _hand.isNotEmpty || _extra.isNotEmpty;

  @override
  ControlSchemeId get id => ControlSchemeId.a;

  @override
  void down(int pointer, ScreenPt p, double screenW, double screenH) {
    _w = math.max(screenW, 1);
    _h = math.max(screenH, 1);
    if (_inRect(handbrakeButtonRect(screenW, screenH), p, 8)) {
      _hand.add(pointer);
    } else if (_main == null) {
      _main = pointer;
      origin = p;
      pos = p;
    } else {
      _extra.add(pointer);
    }
  }

  @override
  void move(int pointer, ScreenPt p, double screenW, double screenH) {
    if (pointer == _main) pos = p;
  }

  @override
  void up(int pointer) {
    if (pointer == _main) {
      _main = null;
      // A remaining finger becomes the steering thumb.
      if (_extra.isNotEmpty) {
        _main = _extra.first;
        _extra.remove(_main);
        origin = pos;
      }
    } else {
      _extra.remove(pointer);
      _hand.remove(pointer);
    }
  }

  @override
  void update(ControlInput out) {
    if (_hand.isNotEmpty) out.handbrake = true;
    if (_main == null) return;
    final t = tuning;
    out.steer = ((pos.x - origin.x) / (t.aFullSteerWidth * layoutUnit(_w, _h))).clamp(-1.0, 1.0);
    final v = (pos.y - origin.y) / _h;
    if (v > t.aDeadZoneHeight) out.brake = ((v - t.aDeadZoneHeight) / t.aFullBrakeHeight).clamp(0.0, 1.0);
    if (v < -t.aDeadZoneHeight) out.boost = true;
    if (_extra.isNotEmpty) out.handbrake = true;
  }
}

/// B: hold the left or right half to steer; both halves brake (and reverse). v2: a finger that
/// starts on the Boost button bottom centre boosts until lifted and steers nothing; v3: the same
/// for the handbrake button bottom left.
class SchemeB extends ControlScheme {
  SchemeB(super.tuning);

  final Map<int, bool> _right = {};
  final Set<int> _boost = {};
  final Set<int> _hand = {};

  bool get leftHeld => _right.values.any((v) => !v);
  bool get rightHeld => _right.values.any((v) => v);
  bool get boostHeld => _boost.isNotEmpty;
  bool get handHeld => _hand.isNotEmpty;

  @override
  ControlSchemeId get id => ControlSchemeId.b;

  /// Layout in layout units (presentation, specs/controls.md v2, v4), centred.
  static ScreenRect boostButton(double w, double h) {
    final u = layoutUnit(w, h);
    return (left: w / 2 - u * 0.12, top: h - u * 0.28, width: u * 0.24, height: u * 0.2);
  }

  @override
  void down(int pointer, ScreenPt p, double screenW, double screenH) {
    if (_inRect(boostButton(screenW, screenH), p, 8)) {
      _boost.add(pointer);
    } else if (_inRect(handbrakeButtonRect(screenW, screenH), p, 8)) {
      _hand.add(pointer);
    } else {
      _right[pointer] = p.x > screenW / 2;
    }
  }

  @override
  void move(int pointer, ScreenPt p, double screenW, double screenH) {
    if (_right.containsKey(pointer)) _right[pointer] = p.x > screenW / 2;
  }

  @override
  void up(int pointer) {
    _right.remove(pointer);
    _boost.remove(pointer);
    _hand.remove(pointer);
  }

  @override
  void update(ControlInput out) {
    if (rightHeld && leftHeld) {
      out.brake = 1;
    } else if (rightHeld) {
      out.steer = 1;
    } else if (leftHeld) {
      out.steer = -1;
    }
    if (_boost.isNotEmpty) out.boost = true;
    if (_hand.isNotEmpty) out.handbrake = true;
  }
}

/// C: a virtual steering wheel at the bottom centre, brake pedal bottom right,
/// handbrake button bottom left; v2: a Boost button above the brake pedal. The layout is
/// expressed in screen-width units.
class SchemeC extends ControlScheme {
  SchemeC(super.tuning);

  int? _wheel;
  double _grabAngle = 0;

  /// Current wheel rotation, radians, + = clockwise (right).
  double wheelAngle = 0;
  final Set<int> _brake = {};
  final Set<int> _hand = {};
  final Set<int> _boost = {};

  bool get brakeHeld => _brake.isNotEmpty;
  bool get handHeld => _hand.isNotEmpty;
  bool get boostHeld => _boost.isNotEmpty;

  @override
  ControlSchemeId get id => ControlSchemeId.c;

  // Layout in layout units (specs/controls.md v4): wheel centred, pedal and Boost right.
  static ScreenPt wheelCentre(double w, double h) => (x: w / 2, y: h - layoutUnit(w, h) * 0.26);
  static double wheelRadius(double w, double h) => layoutUnit(w, h) * 0.2;
  static ScreenRect pedal(double w, double h) {
    final u = layoutUnit(w, h);
    return (left: w - u * 0.2, top: h - u * 0.42, width: u * 0.17, height: u * 0.3);
  }

  static ScreenRect handButton(double w, double h) => handbrakeButtonRect(w, h);
  static ScreenRect boostButton(double w, double h) {
    final u = layoutUnit(w, h);
    return (left: w - u * 0.2, top: h - u * 0.64, width: u * 0.17, height: u * 0.17);
  }

  double _angle(ScreenPt p, double w, double h) {
    final c = wheelCentre(w, h);
    return math.atan2(p.x - c.x, -(p.y - c.y));
  }

  @override
  void down(int pointer, ScreenPt p, double screenW, double screenH) {
    final c = wheelCentre(screenW, screenH);
    if (_inRect(pedal(screenW, screenH), p, 8)) {
      _brake.add(pointer);
    } else if (_inRect(boostButton(screenW, screenH), p, 8)) {
      _boost.add(pointer);
    } else if (_inRect(handButton(screenW, screenH), p, 8)) {
      _hand.add(pointer);
    } else if (_wheel == null && math.sqrt(math.pow(p.x - c.x, 2) + math.pow(p.y - c.y, 2)) < wheelRadius(screenW, screenH) * 1.6) {
      _wheel = pointer;
      _grabAngle = _angle(p, screenW, screenH) - wheelAngle;
    }
  }

  @override
  void move(int pointer, ScreenPt p, double screenW, double screenH) {
    if (pointer != _wheel) return;
    var a = _angle(p, screenW, screenH) - _grabAngle;
    while (a > math.pi) {
      a -= 2 * math.pi;
    }
    while (a < -math.pi) {
      a += 2 * math.pi;
    }
    wheelAngle = a.clamp(-tuning.cMaxWheelRad, tuning.cMaxWheelRad);
  }

  @override
  void up(int pointer) {
    if (pointer == _wheel) {
      _wheel = null;
      wheelAngle = 0;
    }
    _brake.remove(pointer);
    _hand.remove(pointer);
    _boost.remove(pointer);
  }

  @override
  void update(ControlInput out) {
    out.steer = wheelAngle / tuning.cMaxWheelRad;
    if (_brake.isNotEmpty) out.brake = 1;
    if (_hand.isNotEmpty) out.handbrake = true;
    if (_boost.isNotEmpty) out.boost = true;
  }
}
