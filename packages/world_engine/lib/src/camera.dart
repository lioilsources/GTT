import 'dart:math' as math;
import 'dart:ui';

import 'package:shared_gen/shared_gen.dart';

import 'view3d.dart';

/// Rotating follow camera: the car always points up and sits at `car_anchor` (METROPOLE_PLAN 6.1).
class CameraRig {
  double x = 0;
  double y = 0;

  /// World heading that points up on screen (radians, 0 = east, CCW).
  double heading = math.pi / 2;
  double viewWidth = 1; // set by snap() from tuning

  /// Short zoom-out factor on top of [viewWidth] (specs/terrain.md: × 1.15 at an edge and on a
  /// hard landing) and the shake offset (m) after a hard landing.
  double zoom = 1;
  double shakeX = 0;
  double shakeY = 0;

  /// High view (specs/camera.md): the view width × `camera.high.view_scale`; the glide of
  /// [follow] takes it there at `camera.zoom_follow_rate`.
  bool high = false;

  /// The 3D view drawn this frame (chase, cockpit; specs/camera.md v2), null from above. While set,
  /// [toScreen] projects through it and [visibleRadius] is [nearM].
  View3? view3;

  /// Detail limit of the 3D view (m): traffic, pedestrians and labels are kept this far.
  double nearM = chaseNearM;

  /// Ground height under a point for the 3D projection (null = 0).
  double Function(double x, double y)? groundZ;

  /// Look with the right stick (specs/camera.md v4 "Pohled páčkou"), presentation only: the yaw
  /// (rad, + = left, counter-clockwise like the heading) of the 3D views, the pitch (rad, + = up) of
  /// the chase view, the horizon shift of the cockpit (fraction of the screen height, + = horizon
  /// lower) and the pan of the views from above (fractions of the view width, + = right / forward).
  /// [snap] zeroes them (a teleport straightens the look).
  double lookYaw = 0;
  double lookPitch = 0;
  double lookShift = 0;
  double lookPanX = 0;
  double lookPanY = 0;

  void resetLook() {
    lookYaw = 0;
    lookPitch = 0;
    lookShift = 0;
    lookPanX = 0;
    lookPanY = 0;
  }

  /// View width factor of the current view (1, or `camera.high.view_scale` in the high view).
  double viewScale(Tuning t) => high ? t.camera.high.viewScale : 1.0;

  void snap(double px, double py, double h, Tuning t) {
    x = px;
    y = py;
    heading = h;
    viewWidth = t.viewWidthM.slow * viewScale(t);
    resetLook();
  }

  /// Follows the car; heading and zoom are smoothed so drifts do not whip the map around.
  void follow(double px, double py, double carHeading, double speed, double dt, Tuning t, {bool reversing = false}) {
    x = px;
    y = py;
    if (!reversing) {
      final d = _wrap(carHeading - heading);
      final rate = 1 - math.exp(-dt * t.camera.headingFollowRate);
      heading = _wrap(heading + d * rate);
    }
    final k = (speed / math.max(t.speedMps.topDefault, 1)).clamp(0.0, 1.0);
    final target = (t.viewWidthM.slow + (t.viewWidthM.fast - t.viewWidthM.slow) * k) * viewScale(t);
    viewWidth += (target - viewWidth) * (1 - math.exp(-dt * t.camera.zoomFollowRate));
  }

  double pixelsPerMetre(Size size) => size.width / (viewWidth * zoom);

  /// Applies world → screen to [canvas]. World y points north, screen y down.
  void apply(Canvas canvas, Size size, Tuning t) {
    final ppm = pixelsPerMetre(size);
    canvas.translate(size.width * (t.carAnchor.x - lookPanX), size.height * t.carAnchor.y + size.width * lookPanY);
    canvas.scale(ppm, -ppm);
    canvas.rotate(math.pi / 2 - heading);
    canvas.translate(-x - shakeX, -y - shakeY);
  }

  Offset toScreen(double wx, double wy, Size size, Tuning t) {
    final v = view3;
    if (v != null) return _toScreen3(v, wx, wy, size, t);
    final ppm = pixelsPerMetre(size);
    final a = math.pi / 2 - heading;
    final dx = wx - x - shakeX, dy = wy - y - shakeY;
    final rx = dx * math.cos(a) - dy * math.sin(a);
    final ry = dx * math.sin(a) + dy * math.cos(a);
    return Offset(
      size.width * (t.carAnchor.x - lookPanX) + rx * ppm,
      size.height * t.carAnchor.y + size.width * lookPanY - ry * ppm,
    );
  }

  /// 3D: the projected point; a point behind the eye or farther than [nearM] lies far off screen
  /// in the direction it would have from above, so edge arrows keep working (specs/camera.md).
  Offset _toScreen3(View3 v, double wx, double wy, Size size, Tuning t) {
    final dx = wx - x, dy = wy - y;
    if (dx * dx + dy * dy <= nearM * nearM) {
      final p = v.toScreen(wx, wy, groundZ?.call(wx, wy) ?? 0);
      if (p != null) return Offset(p.$1, p.$2);
    }
    // Edge arrows aim by the real direction of the turned look.
    final a = screenAngle(math.atan2(dy, dx)) + lookYaw;
    const far = 1e5;
    return Offset(size.width * t.carAnchor.x + math.cos(a) * far, size.height * t.carAnchor.y + math.sin(a) * far);
  }

  /// Screen angle (radians, clockwise from screen-right) of a world direction.
  double screenAngle(double worldAngle) => -(worldAngle - heading + math.pi / 2);

  /// Radius around the car (metres) that covers the whole screen.
  double visibleRadius(Size size, Tuning t) {
    if (view3 != null) return nearM;
    final w = viewWidth * zoom, h = w * size.height / size.width;
    final dx = math.max(t.carAnchor.x, 1 - t.carAnchor.x) * w;
    final dy = math.max(t.carAnchor.y, 1 - t.carAnchor.y) * h;
    // A panned look shows ground farther from the car.
    final pan = math.sqrt(lookPanX * lookPanX + lookPanY * lookPanY) * w;
    return math.sqrt(dx * dx + dy * dy) + pan;
  }

  static double _wrap(double a) {
    while (a > math.pi) {
      a -= 2 * math.pi;
    }
    while (a < -math.pi) {
      a += 2 * math.pi;
    }
    return a;
  }
}
