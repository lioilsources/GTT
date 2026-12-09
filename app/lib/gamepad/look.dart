import 'dart:math' as math;

import 'package:shared_gen/shared_gen.dart' show TuningGamepadLook;
import 'package:world_engine/world_engine.dart' show CameraRig;

import '../game/camera_view.dart';

/// Look with the right stick (specs/camera.md v4 "Pohled páčkou"): the target of each look value
/// from the stick, and the exponential follow / return of the real look stored on the [CameraRig].
/// Presentation only; a view switch, an overlay and a teleport ([CameraRig.snap]) straighten it.
class LookTarget {
  const LookTarget({this.yaw = 0, this.pitch = 0, this.shift = 0, this.panX = 0, this.panY = 0});
  final double yaw, pitch, shift, panX, panY;
}

double _rad(double deg) => deg * math.pi / 180;

/// The target for stick [rx], [ry] (per mille after the dead zone) and R3 held ([back]).
LookTarget lookTarget(CameraView view, int rx, int ry, bool back, TuningGamepadLook l, {bool invertY = false}) {
  final x = rx / 1000, y = (invertY ? -ry : ry) / 1000;
  return switch (view) {
    CameraView.chase => LookTarget(
      yaw: back ? math.pi : -x * _rad(l.yawMaxDeg.chase),
      pitch: back ? 0 : y * _rad(l.pitchMaxDeg),
    ),
    CameraView.cockpit => LookTarget(yaw: back ? math.pi : -x * _rad(l.yawMaxDeg.cockpit), shift: y * l.horizonShift),
    CameraView.topdown ||
    CameraView.high => LookTarget(panX: back ? 0 : x * l.panFrac, panY: back ? -l.panFrac : y * l.panFrac),
  };
}

double _wrap(double a) {
  while (a > math.pi) {
    a -= 2 * math.pi;
  }
  while (a <= -math.pi) {
    a += 2 * math.pi;
  }
  return a;
}

/// One frame: the rig's look goes to [t] at `follow_rate` while [active] (stick out of its dead
/// zone or R3 held), else at `return_rate`; a yaw between 120° and 180° takes the shorter way.
void lookStep(CameraRig rig, LookTarget t, {required bool active, required double dt, required TuningGamepadLook l}) {
  final k = 1 - math.exp(-(active ? l.followRate : l.returnRate) * dt);
  var ty = t.yaw;
  if ((ty - 2 * math.pi - rig.lookYaw).abs() < (ty - rig.lookYaw).abs()) ty -= 2 * math.pi;
  rig
    ..lookYaw = _wrap(rig.lookYaw + (ty - rig.lookYaw) * k)
    ..lookPitch += (t.pitch - rig.lookPitch) * k
    ..lookShift += (t.shift - rig.lookShift) * k
    ..lookPanX += (t.panX - rig.lookPanX) * k
    ..lookPanY += (t.panY - rig.lookPanY) * k;
}

/// Per game: snaps the look on a view switch and steps it once a frame.
class LookController {
  CameraView? _view;

  void update(
    CameraRig rig,
    CameraView view, {
    required int rx,
    required int ry,
    required bool back,
    required double dt,
    required TuningGamepadLook l,
    bool invertY = false,
  }) {
    if (view != _view) {
      _view = view;
      rig.resetLook();
    }
    lookStep(
      rig,
      lookTarget(view, rx, ry, back, l, invertY: invertY),
      active: rx != 0 || ry != 0 || back,
      dt: dt,
      l: l,
    );
  }
}
