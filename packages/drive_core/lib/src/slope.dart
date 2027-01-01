import 'dart:math' as math;

import 'package:world_engine/core.dart';
import 'package:world_engine/core.dart' as we show arrowGrade, arrowSpacingM;

/// Fixed numbers of specs/terrain.md that are part of the rule text, not tuning (the same as
/// `TERRAIN_SPEC` in web/src/drive/slope.ts).
abstract final class TerrainSpec {
  /// AI drives uphill slower above this grade…
  static const aiUphillGrade = 0.08;

  /// …by this factor.
  static const aiUphillFactor = 0.8;

  /// A hard landing keeps this share of the speed.
  static const hardLandingKeep = 0.85;

  /// Camera shake after a hard landing (s).
  static const shakeS = 0.3;

  /// Car shadow scale 1 / (1 + gap / this) (m).
  static const shadowGapM = 4.0;

  /// Short zoom-out at an edge (start of airborne) and on a hard landing: factor and duration (s).
  static const zoomOut = 1.15;
  static const zoomOutS = 0.4;

  /// z_ref follows the ground under the car exponentially at this rate (1/s).
  static const zRefRate = 2.0;

  /// Uphill arrows on road segments steeper than this, every [arrowSpacingM] metres.
  static const arrowGrade = we.arrowGrade;
  static const arrowSpacingM = we.arrowSpacingM;

  /// The HUD shows the grade only above this.
  static const hudMinGrade = 0.02;

  // The projection of client F (z − z_ref clamped to [−2H, 0.8H]) is `projectionScale` in
  // world_engine (the renderer needs it).
}

/// Slope step (specs/terrain.md "Svah"): the acceleration along the gradient (m/s², world x/y)
/// and the grip factor k = 1 / sqrt(1 + |grad|²).
({double ax, double ay, double k}) slopeAccel(double gx, double gy, TuningSlopePhysics t) {
  final k = 1 / math.sqrt(1 + gx * gx + gy * gy);
  final a = -t.gravity * t.slopeForceScale * k;
  return (ax: a * gx, ay: a * gy, k: k);
}

/// Vertical state of the player's car (specs/terrain.md "Skok"): body height z and speed vz,
/// airborne past the suspension travel. [step] runs after the horizontal move of each step.
class JumpState {
  double z = 0;
  double vz = 0;
  bool airborne = false;

  /// Ground height of the previous step.
  double gPrev = 0;

  /// z − g after the last step (drives the shadow).
  double gap = 0;

  /// Drawn height above [z] (m): a step between two ride surfaces, easing out (specs/terrain.md v8).
  double lift = 0;

  /// Above this [lift] (m) the car on the ground cannot take off.
  static const double liftHold = 0.1;

  /// Height the body is drawn at.
  double get shownZ => z + lift;

  /// Was airborne since the last ground contact (a landing is reported at the next contact).
  bool _flew = false;

  /// Teleport or a new surface start: z = g, vz = 0, on the ground.
  void reset(double g) {
    z = g;
    vz = 0;
    gPrev = g;
    gap = 0;
    lift = 0;
    airborne = false;
    _flew = false;
  }

  /// On a surface change (ramp) g_prev is taken on the new surface: no false ground speed. A car on
  /// the ground takes a step up, or one of at most [maxStep] down, with it, and only its drawn height eases there.
  void rebase(double g, [double maxStep = 0]) {
    final d = g - gPrev;
    if (!airborne && d >= -maxStep) {
      z += d;
      lift -= d;
    }
    gPrev = g;
  }

  /// Eases [lift] out over the time constant [blendS].
  void ease(double dt, double blendS) {
    lift *= math.exp(-dt / blendS);
    if (lift.abs() < 0.005) lift = 0;
  }

  /// One step with ground height [g]: returns the landing speed (m/s, positive) when the body
  /// touches the ground after having been airborne, else null. [hold] keeps a car on the ground there
  /// (decks and tunnels of fast roads, specs/artery.md v3).
  double? step(double g, double dt, double gravity, double travel, {bool hold = false}) {
    final vg = (g - gPrev) / dt;
    vz -= gravity * dt;
    z += vz * dt;
    // Still easing from a step between surfaces: the wheels hold the ground, no kick off its edge.
    if ((hold || lift.abs() > liftHold) && !airborne) {
      z = g;
      vz = 0;
    }
    double? landing;
    if (z <= g) {
      if (_flew) landing = vg - vz;
      _flew = false;
      z = g;
      vz = vg;
    }
    gap = z - g;
    airborne = gap > travel;
    if (airborne) _flew = true;
    gPrev = g;
    return landing;
  }
}

/// Shadow scale of the car at [gap] (m) above the ground (specs/terrain.md).
double shadowScale(double gap) => 1 / (1 + math.max(0.0, gap) / TerrainSpec.shadowGapM);
