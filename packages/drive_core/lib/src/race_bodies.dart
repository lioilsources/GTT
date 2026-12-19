import 'package:forge2d/forge2d.dart';

import 'car.dart';
import 'drive_world.dart';

/// User data of a race driver body.
class _RaceAi {
  const _RaceAi(this.k);
  final int k;
}

/// A contact of the player with race driver [k] (specs/raceworld.md "Náraz hráče do jezdce"):
/// closing speed along the contact normal in dm/s and whether the player moved into it faster.
typedef RaceTouch = ({int k, int dv, bool attacker});

/// The computer drivers of a derby race as kinematic boxes in the tram category (specs/raceworld.md
/// "Derby sám"): they bounce the player like a tram and nothing moves them. The client sets each
/// driver's pose every frame; [solid] gives the mask (the player's car) or none. New contacts with
/// the player are queued in [touches] (drained by the client after the drive step).
class RaceBodies {
  RaceBodies(this.drive, {required this.halfLength, required this.halfWidth}) {
    _prevTouch = drive.onTramTouch;
    drive.onTramTouch = _touch;
  }

  final DriveWorld drive;
  final double halfLength, halfWidth;
  void Function(Shape other, double nx, double ny)? _prevTouch;
  final Map<int, ({Body body, Shape shape, bool solid})> _bodies = {};
  final Map<int, double> _lastTouch = {};

  /// New contacts since the last drain.
  final List<RaceTouch> touches = [];

  int get count => _bodies.length;

  /// Puts driver [k] at a pose with a velocity (m, rad, m/s); [solid] = collides with the player.
  void set(int k, double x, double y, double heading, double vx, double vy, {required bool solid}) {
    var b = _bodies[k];
    if (b == null) {
      final body = drive.world.createBody(BodyDef(type: BodyType.kinematic, position: Vector2(x, y)));
      final t = drive.tuning;
      final shape = body.createShape(
        Polygon.box(halfLength, halfWidth),
        ShapeDef(
          material: SurfaceMaterial(friction: t.drive.carFriction, restitution: t.drive.carRestitution),
          filter: Filter(categoryBits: catTram, maskBits: 0),
        ),
      );
      body.userData = _RaceAi(k);
      b = (body: body, shape: shape, solid: false);
    }
    if (b.solid != solid) {
      b.shape.filter = Filter(categoryBits: catTram, maskBits: solid ? catCar : 0);
    }
    _bodies[k] = (body: b.body, shape: b.shape, solid: solid);
    b.body
      ..setTransform(Vector2(x, y), Rot.fromAngle(heading))
      ..linearVelocity = Vector2(vx, vy);
  }

  /// Drained contacts.
  List<RaceTouch> drain() {
    final out = List<RaceTouch>.of(touches);
    touches.clear();
    return out;
  }

  void _touch(Shape other, double nx, double ny) {
    _prevTouch?.call(other, nx, ny);
    final ud = other.body.userData;
    if (ud is! _RaceAi) return;
    final k = ud.k;
    final step = 1 / drive.tuning.drive.stepHz;
    final last = _lastTouch[k];
    _lastTouch[k] = drive.time;
    // Still in the contact of the previous step: not a new hit.
    if (last != null && drive.time - last <= step * 1.5) return;
    // Normal from the player towards the driver.
    final px = -nx, py = -ny;
    final (vx, vy) = drive.preVelocity;
    final va = other.body.linearVelocity;
    final intoP = vx * px + vy * py, intoA = -(va.x * px + va.y * py);
    final dv = ((intoP + intoA) * 10).round();
    if (dv <= 0) return;
    touches.add((k: k, dv: dv, attacker: intoP >= intoA));
  }

  /// Removes every body (the race closed).
  void clear() {
    for (final b in _bodies.values) {
      b.body.destroy();
    }
    _bodies.clear();
    _lastTouch.clear();
    touches.clear();
  }

  void dispose() {
    clear();
    if (drive.onTramTouch == _touch) drive.onTramTouch = _prevTouch;
  }
}
