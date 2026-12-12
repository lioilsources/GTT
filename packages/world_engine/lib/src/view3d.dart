import 'dart:math' as math;
import 'dart:typed_data';

import 'package:shared_gen/shared_gen.dart';

/// Pure part of the 3D views of client F (specs/camera.md v2 "Klient F (3D)", specs/terrain.md
/// "Upřesnění T2"): camera poses, the view-projection matrix, the fog and the occluder test.
/// Port of web/src/render/chase.ts; world_engine/src/gpu draws with it.

/// Far ring radius, fog start and end (m, specs/terrain.md; the fog ramps in squared).
const double ringM = 1500;
const double fogStartM = 500;
const double fogEndM = 1500;

/// Chase view: traffic, pedestrians, roads and labels are kept this far around the car (m).
const double chaseNearM = 300;

/// Tree trunks are drawn as posts this far from the car (m).
const double trunkPostM = 150;

/// Occluding buildings (specs/terrain.md): within 6 m of the camera–car segment, 0.3 coverage.
const double fadeRadiusM = 6;
const double fadeCoverage = 0.3;

/// The eye stays at least this high over the ground under it (a hill behind the car).
const double eyeClearanceM = 4;

/// Near plane of the chase view (m).
const double chaseNearPlaneM = 2;

/// Fog at distance [d]: ((d − start) / (end − start))², clamped to 0..1.
double fogFactor(double d) {
  final k = ((d - fogStartM) / (fogEndM - fogStartM)).clamp(0.0, 1.0);
  return k * k;
}

/// World point: x east, y north, z up (metres).
class P3 {
  const P3(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;
}

class Pose3 {
  const Pose3(this.eye, this.target);
  final P3 eye;
  final P3 target;
}

/// The chase values of one screen shape (specs/camera.md v5).
typedef ChaseView = ({double distanceM, double heightM, double lookAheadM, double fovDeg});

/// Chase values for a [w] × [h] screen: the `*_landscape_*` ones when it is wider than tall
/// (specs/camera.md v5).
ChaseView chaseView(TuningCameraChase c, double w, double h) => w <= h
    ? (distanceM: c.distanceM, heightM: c.heightM, lookAheadM: c.lookAheadM, fovDeg: c.fovDeg)
    : (
        distanceM: c.distanceLandscapeM,
        heightM: c.heightLandscapeM,
        lookAheadM: c.lookAheadLandscapeM,
        fovDeg: c.fovLandscapeDeg,
      );

/// Camera `distance_m` behind the car along [heading] at `zRef + height_m`, aiming `look_ahead_m`
/// ahead at [zRef]. [zoom] (edge / landing zoom-out) scales distance and height; [groundAt] lifts
/// the eye over a hill behind the car.
Pose3 chasePose(
  double x,
  double y,
  double zRef,
  double heading,
  ChaseView c, {
  double zoom = 1,
  double? Function(double x, double y)? groundAt,
}) {
  final dx = math.cos(heading), dy = math.sin(heading);
  final d = c.distanceM * zoom;
  final ex = x - dx * d, ey = y - dy * d;
  var ez = zRef + c.heightM * zoom;
  final g = groundAt?.call(ex, ey);
  if (g != null) ez = math.max(ez, g + eyeClearanceM);
  return Pose3(P3(ex, ey, ez), P3(x + dx * c.lookAheadM, y + dy * c.lookAheadM, zRef));
}

/// Cockpit (specs/camera.md v3): the eye `forward_m` ahead of the car's centre along [heading],
/// `eye_height_m` over [zCar] (ride surface with jump and hop), looking level along [heading]; the
/// horizon is placed by the off-axis [cockpitShift], not by a pitch.
Pose3 cockpitPose(double x, double y, double zCar, double heading, TuningCameraCockpit c) {
  final dx = math.cos(heading), dy = math.sin(heading);
  final eye = P3(x + dx * c.forwardM, y + dy * c.forwardM, zCar + c.eyeHeightM);
  return Pose3(eye, P3(eye.x + dx * 100, eye.y + dy * 100, eye.z));
}

/// Cockpit fov (degrees, specs/camera.md v3): horizontal, `fov_deg` in portrait, `fov_landscape_deg`
/// in landscape.
double cockpitFovDeg(TuningCameraCockpit c, double w, double h) => w <= h ? c.fovDeg : c.fovLandscapeDeg;

/// Off-axis shift of the cockpit projection (clip y per unit of view depth): the level horizon lands
/// at `horizon_frac` of the screen height from the top.
double cockpitShift(TuningCameraCockpit c) => 1 - 2 * c.horizonFrac;

/// Occluder test of the fade: [p] is nearer the camera than the car, at most [fadeRadiusM] from
/// the eye–car segment and above half the car ([car] is 1 m over its base).
bool occludes(P3 eye, P3 car, P3 p) {
  final vx = car.x - eye.x, vy = car.y - eye.y, vz = car.z - eye.z;
  final l2 = vx * vx + vy * vy + vz * vz;
  if (l2 < 1e-6) return false;
  final t = ((p.x - eye.x) * vx + (p.y - eye.y) * vy + (p.z - eye.z) * vz) / l2;
  if (t <= 0 || t >= 1 || p.z <= car.z - 0.5) return false;
  final qx = eye.x + vx * t - p.x, qy = eye.y + vy * t - p.y, qz = eye.z + vz * t - p.z;
  return qx * qx + qy * qy + qz * qz <= fadeRadiusM * fadeRadiusM;
}

/// A perspective view of one frame: [m] is the column-major view-projection matrix with clip z in
/// 0..1 (Metal / Vulkan), screen in logical pixels of [width] × [height].
class View3 {
  /// [fovDeg] holds for the shorter screen side, or horizontally with [horizontalFov] (cockpit);
  /// [shift] moves the view axis off the screen centre vertically (clip units, + = up).
  View3(
    this.pose,
    this.width,
    this.height,
    double fovDeg, {
    this.near = chaseNearPlaneM,
    this.far = 2400,
    bool horizontalFov = false,
    double shift = 0,
  }) {
    final e = pose.eye, t = pose.target;
    // View: right-handed look-at with z up.
    var fx = t.x - e.x, fy = t.y - e.y, fz = t.z - e.z;
    final fl = math.sqrt(fx * fx + fy * fy + fz * fz);
    fx /= fl;
    fy /= fl;
    fz /= fl;
    // s = f × up(0,0,1)
    var sx = fy, sy = -fx, sz = 0.0;
    final sl = math.sqrt(sx * sx + sy * sy);
    if (sl < 1e-9) {
      sx = 1;
      sy = 0;
    } else {
      sx /= sl;
      sy /= sl;
    }
    // u = s × f
    final ux = sy * fz - sz * fy, uy = sz * fx - sx * fz, uz = sx * fy - sy * fx;
    forwardX = fx;
    forwardY = fy;
    forwardZ = fz;
    // fov holds for the shorter screen side (or horizontally).
    final f = 1 / math.tan(fovDeg * math.pi / 360);
    final aspect = width / height;
    final double xs, ys;
    if (horizontalFov || width <= height) {
      xs = f;
      ys = f * aspect;
    } else {
      ys = f;
      xs = f / aspect;
    }
    _xs = xs;
    // Clip: x' = xs · (s·d), y' = ys · (u·d), w = f·d, z = (far / (far − near)) (w − near).
    final a = far / (far - near);
    final dx = -e.x, dy = -e.y, dz = -e.z;
    final sd = sx * dx + sy * dy + sz * dz, ud = ux * dx + uy * dy + uz * dz, fd = fx * dx + fy * dy + fz * dz;
    // Column-major: m[col * 4 + row].
    m[0] = xs * sx;
    m[4] = xs * sy;
    m[8] = xs * sz;
    m[12] = xs * sd;
    // Off-axis: y' gains shift · w (w = f·d below).
    m[1] = ys * ux + shift * fx;
    m[5] = ys * uy + shift * fy;
    m[9] = ys * uz + shift * fz;
    m[13] = ys * ud + shift * fd;
    m[3] = fx;
    m[7] = fy;
    m[11] = fz;
    m[15] = fd;
    m[2] = a * fx;
    m[6] = a * fy;
    m[10] = a * fz;
    m[14] = a * (fd - near);
  }

  final Pose3 pose;
  final double width;
  final double height;
  final double near;
  final double far;
  final Float64List m = Float64List(16);
  late final double forwardX, forwardY, forwardZ;
  late final double _xs;

  /// Screen position (logical pixels) of a world point and its depth along the view axis (m);
  /// null when it is behind the near plane.
  (double, double)? toScreen(double x, double y, double z) {
    final w = m[3] * x + m[7] * y + m[11] * z + m[15];
    if (w < near) return null;
    final cx = m[0] * x + m[4] * y + m[8] * z + m[12];
    final cy = m[1] * x + m[5] * y + m[9] * z + m[13];
    return (width * (0.5 + 0.5 * cx / w), height * (0.5 - 0.5 * cy / w));
  }

  /// Depth of a world point along the view axis (m).
  double depth(double x, double y, double z) => m[3] * x + m[7] * y + m[11] * z + m[15];

  /// Pixels per metre at view depth [w] (for sizing things on screen).
  double pixelsPerMetre(double w) => 0.5 * width * _xs / math.max(w, near);
}
