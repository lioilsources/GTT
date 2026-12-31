import 'dart:math' as math;

import 'package:forge2d/forge2d.dart';
import 'package:world_engine/core.dart';

import 'controls.dart';
import 'ram.dart' show catFlying;
import 'drivetrain.dart';
import 'uturn.dart';

/// Collision categories.
const int catBuildings = 1;
const int catCar = 2;

/// AI traffic (specs/traffic.md): collides with the player's car and, on the ground, parked cars.
const int catTraffic = 4;

/// Parked cars (specs/cars.md): dynamic bodies the player and traffic can push.
const int catParked = 8;

/// Tram cars (specs/trams.md): kinematic, never pushed; collide with the player, traffic and parked
/// cars in the same layer.
const int catTram = 64;

/// Pedestrian-zone bollards (specs/zones.md): static, layer 0, collide only with the player's car.
const int catZone = 32;

/// Car class that rides through pedestrian zones and gets no handbrake yaw (specs/zones.md).
const String microClass = 'micro';

/// Whether [s] is a micro vehicle (scooter, bike).
bool isMicro(CarSpec s) => s.class_ == microClass;

/// The `catZone` bit of the player's mask (specs/zones.md): micro vehicles never have it, and
/// nobody has it while the car centre is inside a zone, so a car that got in always gets out.
int zoneMask(String carClass, bool insideZone) => carClass == microClass || insideZone ? 0 : catZone;

/// Player car on a Box2D body with a custom tyre model (METROPOLE_PLAN 7.2):
/// each step the lateral velocity at each axle is cancelled by an impulse capped by
/// that axle's grip; past the cap the axle slides, which is the drift.
/// All handling numbers come from `drive` in tuning.yaml and from the car spec.
class Car {
  Car(this.world, this.spec, this.t, {required double x, required double y, required double heading, required this.scale}) {
    halfLength = spec.lengthM * scale / 2;
    halfWidth = spec.widthM * scale / 2;
    body = world.createBody(BodyDef(
      type: BodyType.dynamic,
      position: Vector2(x, y),
      rotation: Rot.fromAngle(heading),
      angularDamping: t.angularDamping,
      isBullet: true,
    ));
    _shape = body.createShape(
      Polygon.box(halfLength, halfWidth, radius: t.bodyRoundM),
      ShapeDef(
        density: spec.mass / (4 * halfLength * halfWidth),
        material: SurfaceMaterial(friction: t.carFriction, restitution: t.carRestitution),
        filter: Filter(categoryBits: catCar, maskBits: _mask(0, zoneMask(spec.class_, false))),
        enableContactEvents: true,
        // Static contacts are read in the pre-solve callback (specs/flow.md, DriveWorld).
        enablePreSolveEvents: true,
      ),
    );
  }

  final World world;
  final CarSpec spec;
  final TuningDrive t;
  final double scale;
  late final Body body;
  late Shape _shape;

  /// The body's one shape (contact tests, specs/flow.md).
  Shape get shape => _shape;
  late final double halfLength;
  late final double halfWidth;

  /// Grip multiplier on both axles, an input from the client (rain, specs/weather.md); 1 = the
  /// rules of specs/drive.md as they are.
  double gripScale = 1;

  /// Top speed multiplier (a damaged car in a derby race, specs/raceworld.md "Zpomalení").
  double topScale = 1;

  /// Share of the artery numbers (specs/artery.md): 0 = city, 1 = on a fast road.
  double arteryMix = 0;

  /// Brake and engine multipliers of the surface under the car (specs/nature.md "Jízda"); 1 on asphalt.
  double brakeScale = 1;
  double powerScale = 1;

  /// Longitudinal acceleration the engine and brakes asked for in the last drive step (m/s²);
  /// 0 = no engine force (the slope force then holds a stopped car, specs/terrain.md "Svah").
  double accel = 0;

  /// Current front wheel angle (radians, + = left).
  double wheelAngle = 0;
  int layer = 0;

  /// Current `catZone` bit (0 or [catZone]), see [zoneMask].
  late int zoneBits = zoneMask(spec.class_, false);

  /// Lateral slip left over at each axle in the last step, m/s (skid marks).
  double rearSlip = 0;
  double frontSlip = 0;
  bool braking = false;
  bool reversing = false;

  /// Quick 180 gate (specs/drive.md v3 "Brána otočky"); `uturn.last` is this step's event.
  final UturnState uturn = UturnState();
  late final UturnConfig _uturnCfg = UturnConfig.fromTuning(t, drivetrain);

  /// Drivetrain of specs/drive.md v6 "Pohon"; null = no drivetrain model (micro, the v5 rules).
  late final Drivetrain? drivetrain = drivetrainOf(t, spec.drivetrain);
  final UturnAction _uturnAct = UturnAction();

  // Spin of step 3b: nose at the start, entry speed, rotation so far, velocity set last step.
  double _uturnUx = 0, _uturnUy = 0, _uturnV0 = 0, _uturnRot = 0, _uturnVx = 0, _uturnVy = 0;

  /// The car left [drive] (hop) since the last step: a running spin is called off.
  bool _uturnAway = false;

  double get x => body.position.x;
  double get y => body.position.y;
  double get heading => body.angle;
  Vector2 get velocity => body.linearVelocity;
  double get speed => body.linearVelocity.length;
  double get axleOffset => halfLength * t.axleOffset;

  /// Signed speed along the car's nose.
  double get forwardSpeed {
    final r = body.rotation;
    final v = body.linearVelocity;
    return v.x * r.cos + v.y * r.sin;
  }

  /// Sideways slip angle of the whole car (radians), 0 when rolling straight or slow.
  double get slipAngle {
    final r = body.rotation;
    final v = body.linearVelocity;
    if (v.length < t.countersteerMinMps) return 0;
    final f = v.x * r.cos + v.y * r.sin;
    final l = -v.x * r.sin + v.y * r.cos;
    return math.atan2(l, f.abs());
  }

  // Buildings, parked cars and zone bollards only exist on the ground layer; bridges and tunnels
  // use rails instead. Traffic cars switch their own mask by layer (traffic.dart).
  static int _mask(int layer, int zone) =>
      (layer == 0 ? catBuildings | catParked | zone : 0) | catTraffic | catTram | catFlying;

  /// Airborne in a hop (specs/hop.md v2): only buildings collide, and only on the ground layer.
  bool airborne = false;

  int get maskBits => airborne ? (layer == 0 ? catBuildings : 0) : _mask(layer, zoneBits);

  /// Switches the hop mask on take-off and landing.
  void setAirborne(bool v) {
    if (v == airborne) return;
    airborne = v;
    _shape.filter = Filter(categoryBits: catCar, maskBits: maskBits);
  }

  /// One step in the air (specs/hop.md): no input, no tyre forces, no spin, air drag only.
  void fly() {
    final v = body.linearVelocity;
    final drag = body.mass * (t.dragLinear + t.dragQuadratic * v.length);
    body.applyForce(Vector2(-v.x * drag, -v.y * drag));
    body.angularVelocity = 0;
    rearSlip = 0;
    frontSlip = 0;
    braking = false;
    reversing = false;
    _uturnAway = true;
  }

  /// One step airborne after a terrain edge (specs/terrain.md "Skok"): no tyres, throttle, brake,
  /// steering or slope, only drag; the angular velocity is kept. Call before `world.step`.
  void coast() {
    final v = body.linearVelocity;
    final drag = body.mass * (t.dragLinear + t.dragQuadratic * v.length);
    body.applyForce(Vector2(-v.x * drag, -v.y * drag));
    _uturnAway = true;
    accel = 0;
    braking = false;
    reversing = false;
    rearSlip = 0;
    frontSlip = 0;
  }

  /// Radius of the circle around the centre that covers the whole body.
  double get boundingRadius => math.sqrt(halfLength * halfLength + halfWidth * halfWidth) + t.bodyRoundM;

  void setLayer(int l) {
    if (l == layer) return;
    layer = l;
    _shape.filter = Filter(categoryBits: catCar, maskBits: maskBits);
  }

  /// Sets the zone bit from [zoneMask]; touches the shape only when it changes.
  void setInsideZone(bool inside) {
    final z = zoneMask(spec.class_, inside);
    if (z == zoneBits) return;
    zoneBits = z;
    _shape.filter = Filter(categoryBits: catCar, maskBits: maskBits);
  }

  /// Applies controls and tyre forces; call before `world.step`. [slopeF] is the slope
  /// acceleration along the heading this step (m/s², + = pulls forward, i.e. downhill;
  /// specs/terrain.md "Svah"), which the cruise hold cancels (specs/drive.md v2 step 2). Client F
  /// 0 on the flat.
  void drive(ControlInput input, double dt, {required double cruise, required double top, double slopeF = 0}) {
    final rot = body.rotation;
    final fx = rot.cos, fy = rot.sin; // nose
    final v = body.linearVelocity;
    final w = body.angularVelocity;
    final m = body.mass;
    final speedF = v.x * fx + v.y * fy;
    final speed = v.length;
    final am = arteryMix, art = t.artery;
    final cityTop = math.min(top, spec.topSpeed);
    final topSpeed = (cityTop + (spec.topSpeed * art.topScale - cityTop) * am) * topScale;

    // Steering: wheels turn at steer_speed, less lock at speed.
    var lock = t.steerLockRad - t.steerLockDropRad * (speed / math.max(topSpeed, 1)).clamp(0.0, 1.0);
    if (am > 0 && speed > 1) {
      lock += (math.min(lock, math.atan(art.steerLatMps2 * 2 * axleOffset / (speed * speed))) - lock) * am;
    }
    var target = -input.steer * lock;
    final slip = slipAngle;
    final d = drivetrain;
    if (speedF > t.countersteerMinMps &&
        slip.abs() > t.countersteerMinSlipRad &&
        input.steer.abs() < (d?.countersteerMaxInput ?? t.countersteerMaxInput)) {
      target += (slip * (d?.countersteerGain ?? t.countersteerGain)).clamp(-lock, lock);
    }
    final maxStep = spec.steerSpeed * dt;
    wheelAngle += (target - wheelAngle).clamp(-maxStep, maxStep);

    // Quick 180 (specs/drive.md v3 step 3b): the gate, then the spin instead of steps 2–5.
    if (!isMicro(spec) && _uturnSpin(input, dt, speedF, v.x, v.y, fx, fy)) return;

    // Longitudinal: auto-throttle to cruise (or top with boost), brake, reverse.
    // v8: with a controller throttle the wanted speed follows the trigger.
    final pedal = input.pedal;
    final pedalThr = input.boost ? 1.0 : input.throttle.clamp(0.0, 1.0).toDouble();
    final wantSpeed = input.boost ? topSpeed : math.min(cruise * (pedal ? pedalThr : 1.0), topSpeed);
    var accel = 0.0;
    braking = false;
    reversing = false;
    if (input.brake > 0) {
      if (speedF > t.brakeMinMps) {
        accel = -spec.brake * input.brake * brakeScale;
        braking = true;
      } else {
        reversing = true;
        accel = speedF > -t.reverseMaxMps ? -spec.power * powerScale * t.reversePower : 0;
      }
    } else if (pedal) {
      // v8: throttle up to the wanted speed, engine braking above it; off the throttle it coasts.
      if (pedalThr <= 0) {
        accel = speedF > 0 ? -math.min(t.pedal.coastMps2, speedF / dt) : 0.0;
      } else if (speedF > wantSpeed + t.overspeedMps) {
        accel = -t.engineBrakeMps2;
      } else if (speedF < wantSpeed) {
        final k = 1 - math.pow((speedF / topSpeed).clamp(0.0, 1.0), 2).toDouble();
        accel = spec.power * powerScale * pedalThr * k;
      }
    } else if (!input.coast) {
      final auto = input.throttle <= 0;
      final thr = auto ? (speedF < wantSpeed ? 1.0 : 0.0) : input.throttle;
      final k = 1 - math.pow((speedF / topSpeed).clamp(0.0, 1.0), 2).toDouble();
      accel = spec.power * powerScale * thr * k;
      // Cruise hold (specs/drive.md v2): at or above the wanted speed the engine cancels the
      // downhill pull, so the car neither runs away nor needs the overspeed brake to settle.
      final hold = auto && !input.boost && !input.handbrake && speedF >= wantSpeed
          ? slopeF.clamp(0.0, t.cruiseHoldMps2).toDouble()
          : 0.0;
      if (hold > 0) accel = -hold;
      if (speedF > wantSpeed + t.overspeedMps) accel = -t.engineBrakeMps2 - hold;
    }
    if (input.handbrake) {
      accel = math.min(accel, speedF > t.brakeMinMps ? -t.handbrakeDecelMps2 : 0);
      // Kick the tail out: yaw acceleration towards the steer direction, stronger with speed.
      // Micro vehicles only slow down (specs/zones.md: handbrake_yaw x 0).
      if (speedF > t.handbrakeMinMps && !isMicro(spec)) {
        final k = (speedF / t.handbrakeYawRefMps).clamp(0.0, t.handbrakeYawMax);
        final yaw = t.handbrakeYaw * (d?.handbrakeYaw ?? 1);
        body.applyAngularImpulse(-input.steer * body.rotationalInertia * yaw * k * dt);
      }
    }
    this.accel = accel;
    final rearOff = -axleOffset;
    final full = fullThrottle(input, t);
    // v6 power yaw: full throttle on a driven rear axle kicks the tail towards the steer, like the
    // handbrake, until the slip angle into the turn reaches power_yaw_max_slip_rad.
    if (d != null &&
        d.powerYaw > 0 &&
        full &&
        accel > 0 &&
        !input.handbrake &&
        speedF > t.handbrakeMinMps &&
        input.steer * slip < t.drivetrain.powerYawMaxSlipRad) {
      final k = (speedF / t.handbrakeYawRefMps).clamp(0.0, 1.0) * math.min(1.0, accel / (spec.power * powerScale));
      body.applyAngularImpulse(-input.steer * body.rotationalInertia * d.powerYaw * k * dt);
    }
    body.applyForce(Vector2(fx * accel * m, fy * accel * m), point: Vector2(x + fx * rearOff, y + fy * rearOff));

    // Drag: rolling + air.
    final drag = m * (t.dragLinear + t.dragQuadratic * speed) * (1 + (art.dragScale - 1) * am);
    body.applyForce(Vector2(-v.x * drag, -v.y * drag));

    // Lateral tyre impulses.
    var frontGrip = spec.gripFront * gripScale;
    var rearGrip = (input.handbrake ? spec.gripRear * spec.driftBias : spec.gripRear) * gripScale;
    if (d != null) {
      // v6: load transfer and the friction circle of the driven tyres.
      (frontGrip, rearGrip) = axleGrips(t, d, accel, spec.power * powerScale, full, frontGrip, rearGrip);
    }
    frontSlip = _axle(axleOffset, wheelAngle, frontGrip, dt, fx, fy, v, w, m);
    rearSlip = _axle(rearOff, 0, rearGrip, dt, fx, fy, v, w, m);
    if (speed < t.stopSpeedMps && input.brake == 0 && input.steer == 0) {
      body.angularVelocity = w * t.stopSpinDamping;
    }
  }

  /// Steps the quick-180 gate and, while it spins, sets the body's velocity and spin (drive step
  /// 3b). Returns true when this step was a spin step (steps 2–5 are skipped).
  bool _uturnSpin(ControlInput input, double dt, double speedF, double vx, double vy, double fx, double fy) {
    final g = uturn, a = _uturnAct, u = t.uturn;
    final spinning = g.phase == 'spin' || g.phase == 'donut';
    final dvx = vx - _uturnVx, dvy = vy - _uturnVy;
    a
      ..handbrake = input.handbrake
      ..throttle = fullThrottle(input, t)
      ..steerPm = (input.steer.clamp(-1.0, 1.0) * 1000).round()
      ..speedCms = (speedF * 100).floor()
      ..rotMrad = spinning ? (_uturnRot * 1000).floor() : 0
      ..hit = spinning && (_uturnAway || math.sqrt(dvx * dvx + dvy * dvy) > u.abortMps);
    _uturnAway = false;
    uturnStep(_uturnCfg, g, a);
    if (g.last == 'start') {
      _uturnUx = fx;
      _uturnUy = fy;
      _uturnV0 = speedF;
      _uturnRot = 0;
    } else if (g.last == 'turn') {
      final k = u.keep * _uturnV0;
      body.linearVelocity = Vector2(fx * k, fy * k);
      body.angularVelocity = 0;
    } else if (g.last == 'donut') {
      _uturnRot = 0;
    } else if (g.last == 'donutEnd') {
      // v5: the car grips again and drives where it points.
      final k = t.donut.exitMps;
      body.linearVelocity = Vector2(fx * k, fy * k);
      body.angularVelocity = 0;
    }
    if (g.phase == 'donut') {
      _donutStep(fullThrottle(input, t), dt, fx, fy);
      return true;
    }
    if (g.phase != 'spin') return false;
    final w = g.dir * math.min(math.pi / (u.timeS * (drivetrain?.uturnTime ?? 1)), (math.pi - _uturnRot) / dt).toDouble();
    _uturnRot += w.abs() * dt;
    final p = _uturnRot / math.pi;
    // v4: the pivot ahead of the centre slides in the old axis; the body turns round it, so the
    // tail swings out and overtakes the nose (J-turn), velocity of the centre = vp + ω × (−d · nose).
    final k = _uturnV0 * ((1 - p) - p * u.keep);
    final vpx = _uturnUx * k, vpy = _uturnUy * k;
    final d = u.pivot * halfLength;
    _uturnVx = vpx + w * d * fy;
    _uturnVy = vpy - w * d * fx;
    body.linearVelocity = Vector2(_uturnVx, _uturnVy);
    body.angularVelocity = w;
    // Skid per axle: the velocity across the nose at the axle (the tail draws the wide arc).
    final lat = -vpx * fy + vpy * fx;
    frontSlip = (lat + w * (axleOffset - d)).abs();
    rearSlip = (lat + w * (-axleOffset - d)).abs();
    accel = 0;
    braking = false;
    reversing = false;
    return true;
  }

  /// Donut (specs/drive.md v5 step 3c): the tail spins round a pivot at the front that creeps nose
  /// first; the spin rate eases towards dir · yaw (× boost_yaw with boost).
  void _donutStep(bool boost, double dt, double fx, double fy) {
    final n = t.donut;
    final w0 = body.angularVelocity;
    final dv = drivetrain;
    final target = uturn.dir * n.yawRadS * (dv?.donutYaw ?? 1) * (boost ? dv?.donutBoostYaw ?? n.boostYaw : 1);
    final w = w0 + (target - w0).clamp(-n.yawAccel * dt, n.yawAccel * dt);
    _uturnRot += w.abs() * dt;
    final vpx = fx * n.crawlMps, vpy = fy * n.crawlMps;
    final d = n.pivot * halfLength;
    _uturnVx = vpx + w * d * fy;
    _uturnVy = vpy - w * d * fx;
    body.linearVelocity = Vector2(_uturnVx, _uturnVy);
    body.angularVelocity = w;
    final lat = -vpx * fy + vpy * fx;
    frontSlip = (lat + w * (axleOffset - d)).abs();
    rearSlip = (lat + w * (-axleOffset - d)).abs();
    accel = 0;
    braking = false;
    reversing = false;
  }

  /// Cancels lateral velocity at an axle up to its grip; returns the remaining slip (m/s).
  double _axle(double offset, double steerAngle, double grip, double dt, double fx, double fy, Vector2 v, double w,
      double m) {
    final rx = fx * offset, ry = fy * offset;
    final vpx = v.x - w * ry, vpy = v.y + w * rx;
    final c = math.cos(steerAngle), s = math.sin(steerAngle);
    final dx = fx * c - fy * s, dy = fx * s + fy * c; // wheel direction
    final nx = -dy, ny = dx; // wheel lateral
    final vlat = vpx * nx + vpy * ny;
    final mAxle = m / 2;
    var j = -vlat * mAxle;
    final maxJ = grip * mAxle * dt;
    var slip = 0.0;
    if (j.abs() > maxJ) {
      slip = (j.abs() - maxJ) / mAxle;
      j = j.sign * maxJ;
    }
    body.applyLinearImpulse(Vector2(nx * j, ny * j), point: Vector2(x + rx, y + ry));
    return slip;
  }

  void destroy() => body.destroy();
}
