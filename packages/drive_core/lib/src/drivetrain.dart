import 'dart:math' as math;

import 'package:shared_gen/shared_gen.dart';

/// Per-drivetrain numbers of `drive.drivetrain.<rwd|fwd|awd>` (specs/drive.md v6 "Pohon").
/// Port of web/src/drive/drivetrain.ts.
class Drivetrain {
  const Drivetrain({
    required this.frontShare,
    required this.traction,
    required this.powerYaw,
    required this.handbrakeYaw,
    required this.countersteerGain,
    required this.countersteerMaxInput,
    required this.uturnTime,
    required this.donutYaw,
    required this.donutBoostYaw,
    required this.donutThrottleHold,
  });

  final double frontShare;
  final double traction;
  final double powerYaw;
  final double handbrakeYaw;
  final double countersteerGain;
  final double countersteerMaxInput;
  final double uturnTime;
  final double donutYaw;
  final double donutBoostYaw;
  final bool donutThrottleHold;
}

/// The car's drivetrain parameters; null for a car without `drivetrain` (micro: the v5 model).
Drivetrain? drivetrainOf(TuningDrive t, String? kind) {
  final g = t.drivetrain;
  switch (kind) {
    case 'rwd':
      final d = g.rwd;
      return Drivetrain(
        frontShare: d.frontShare, traction: d.traction, powerYaw: d.powerYaw, handbrakeYaw: d.handbrakeYaw,
        countersteerGain: d.countersteerGain, countersteerMaxInput: d.countersteerMaxInput, uturnTime: d.uturnTime,
        donutYaw: d.donutYaw, donutBoostYaw: d.donutBoostYaw, donutThrottleHold: d.donutThrottleHold, //
      );
    case 'fwd':
      final d = g.fwd;
      return Drivetrain(
        frontShare: d.frontShare, traction: d.traction, powerYaw: d.powerYaw, handbrakeYaw: d.handbrakeYaw,
        countersteerGain: d.countersteerGain, countersteerMaxInput: d.countersteerMaxInput, uturnTime: d.uturnTime,
        donutYaw: d.donutYaw, donutBoostYaw: d.donutBoostYaw, donutThrottleHold: d.donutThrottleHold, //
      );
    case 'awd':
      final d = g.awd;
      return Drivetrain(
        frontShare: d.frontShare, traction: d.traction, powerYaw: d.powerYaw, handbrakeYaw: d.handbrakeYaw,
        countersteerGain: d.countersteerGain, countersteerMaxInput: d.countersteerMaxInput, uturnTime: d.uturnTime,
        donutYaw: d.donutYaw, donutBoostYaw: d.donutBoostYaw, donutThrottleHold: d.donutThrottleHold, //
      );
  }
  return null;
}

/// Step 5b of specs/drive.md v6: lateral grip of each axle after the load transfer and the friction
/// circle of the driven tyres, as `(front, rear)`. [accel] = the longitudinal acceleration of steps 2–3
/// (m/s², + = forward engine force), [power] = the engine's full acceleration (`power` × surface),
/// [full] = the player asks for power (boost or the throttle key), otherwise the auto-throttle uses
/// only `cruise_use` of it. [gripF], [gripR] = the axle grips of v5 (handbrake, weather included).
(double, double) axleGrips(TuningDrive t, Drivetrain d, double accel, double power, bool full, double gripF, double gripR) {
  final g = t.drivetrain;
  final use = accel > 0 ? (full ? 1.0 : g.cruiseUse) : 0.0;
  final along = accel > 0 ? accel * use : accel;
  final shift = (along * g.loadTransfer).clamp(-g.loadMax, g.loadMax).toDouble();
  final thr = power > 0 ? math.min(1.0, accel * use / power) : 0.0;
  return (
    _circle(gripF * (1 - shift), d.traction * d.frontShare * thr, g.minLateral),
    _circle(gripR * (1 + shift), d.traction * (1 - d.frontShare) * thr, g.minLateral),
  );
}

/// Lateral grip left of [grip] when the fraction [x] of it pulls lengthwise, at least [min] of it.
double _circle(double grip, double x, double min) => grip * math.max(min, math.sqrt(math.max(0.0, 1 - x * x)));
