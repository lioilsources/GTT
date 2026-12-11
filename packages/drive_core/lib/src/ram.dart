import 'dart:math' as math;

import 'package:forge2d/forge2d.dart';
import 'package:rules_core/rules_core.dart' show Prng;
import 'package:world_engine/core.dart';

import 'car.dart';
import 'parked.dart';
import 'traffic/traffic.dart';
import 'trams/trams.dart';

/// Tank (specs/ram.md v1): the player's car plows on, struck cars fly, bounce on and come back.
/// Port of web/src/drive/ram.ts.

/// Collision category of a flying car (specs/ram.md "Kategorie kolizí").
const int catFlying = 128;

/// Seconds a stray car takes to fade out before it is removed (specs/ram.md "Mizení").
const double ramFadeS = 0.4;

const int _m32 = 0xFFFFFFFF;

/// Flight style (specs/ram.md "Losování stylu letu").
enum RamStyle { ball, barrel, flip }

/// Result of the P0 draw: style, number of turns (1–3) and side (0/1).
typedef RamDraw = ({RamStyle style, int turns, int dir});

/// Seed of the draw: (imul(id, 2654435761) + tick) mod 2^32.
int ramSeed(int id, int tick) => (((id * 2654435761) & _m32) + tick) & _m32;

/// Id of a parked car for the draw: imul(floor(x0), 73856093) xor imul(floor(y0), 19349663).
int parkedRamId(double x0, double y0) => (((x0.floor() * 73856093) & _m32) ^ ((y0.floor() * 19349663) & _m32)) & _m32;

/// The P0 draw (specs/ram.md): weight, then turns, then side; always three draws.
RamDraw ramStyle(int id, int tick, List<int> weights) {
  final w = weights[0] + weights[1] + weights[2];
  if (w <= 0) throw ArgumentError.value(weights, 'weights', 'ram.styles must not all be 0');
  final r = Prng(ramSeed(id, tick));
  final x = r.nextInt(w);
  final style = x < weights[0]
      ? RamStyle.ball
      : x < weights[0] + weights[1]
      ? RamStyle.barrel
      : RamStyle.flip;
  final turns = 1 + r.nextInt(3);
  final dir = r.nextInt(2);
  return (style: style, turns: turns, dir: dir);
}

/// Weights of `ram.styles` in draw order.
List<int> ramWeights(TuningRam t) => [t.styles.ball, t.styles.barrel, t.styles.flip];

/// Tank mode of a car (specs/ram.md "Stav").
enum RamMode { none, woken, fly, land }

/// Per-car tank state: mode and the visual arc (P2).
class RamState {
  RamMode mode = RamMode.none;
  double wakeT = 0;
  double flyT = 0;
  RamStyle style = RamStyle.ball;
  int turns = 1;
  int dir = 0;

  /// Height (m) and vertical speed (m/s) of the visual arc.
  double z = 0, vz = 0;

  /// Turn about the long and the cross axis (rad), drawing only.
  double roll = 0, pitch = 0;
  int bounces = 0;
  double roofT = 0;
  bool stray = false;
  double strayT = 0;

  /// Transparency while vanishing: 0 shown … 1 gone.
  double fade = 0;
  bool _fading = false;

  // Arc bookkeeping.
  double _arcT = 0, _arcT0 = 0;
  bool _rotates = false, _down = false, _flipDone = false;
  double _flipT = 0;
  bool _hitSet = false;

  /// Overlap with the player in the last step (parked cars; traffic has its own flag).
  bool touching = false;

  /// Body velocity before the physics step (m/s).
  double preVx = 0, preVy = 0;

  /// Mass and damping to restore after the flight (parked cars keep theirs).
  double baseDensity = 0, baseLinDamp = 0, baseAngDamp = 0, baseRestitution = 0;

  bool get flying => mode == RamMode.fly;
  bool get airborne => mode == RamMode.fly || mode == RamMode.land;

  /// Upright on its wheels on the ground (specs/ram.md: the hit stop counts from here).
  bool get onWheels => z == 0 && vz == 0 && roll == 0 && pitch == 0;

  /// The drawing differs from a plain car (lifted, turned or fading).
  bool get shows => airborne && (z > 0 || roll != 0 || pitch != 0 || fade > 0);

  /// Underside towards the viewer (top-down drawing).
  bool get underside => math.cos(roll) * math.cos(pitch) < 0;

  void reset() {
    mode = RamMode.none;
    wakeT = flyT = z = vz = roll = pitch = roofT = strayT = fade = 0;
    bounces = 0;
    stray = _fading = _rotates = _down = _flipDone = _hitSet = false;
  }

  /// Starts the visual arc of a launch at [launchMps] (specs/ram.md "Podívaná").
  void startArc(RamDraw d, double launchMps, TuningRam t, double dt) {
    style = d.style;
    turns = d.turns;
    dir = d.dir;
    var v = t.launch.hopMps * math.min(2.0, launchMps / (20 * t.launch.speedFactor));
    if (style == RamStyle.ball) v *= t.ballHop;
    z = 0;
    vz = v;
    roll = pitch = roofT = 0;
    bounces = 0;
    _arcT = 0;
    _flipT = 0;
    _down = false;
    _flipDone = false;
    _arcT0 = t.gravityMps2 > 0 ? 2 * v / t.gravityMps2 : 0;
    _rotates = style != RamStyle.ball && _arcT0 >= 2 * dt;
  }

  /// One fixed step of the arc (P2).
  void stepArc(double dt, TuningRam t) {
    _arcT += dt;
    final sign = dir == 0 ? 1.0 : -1.0;
    if (z > 0 || vz > 0) {
      z += vz * dt;
      vz -= t.gravityMps2 * dt;
      if (z <= 0 && vz < 0) {
        z = 0;
        if (!_down) {
          _down = true;
          if (_rotates && style == RamStyle.barrel) roll = 0;
          if (_rotates && style == RamStyle.flip) pitch = sign * math.pi;
        }
        if (bounces < t.maxBounces && vz.abs() > 1) {
          vz = -vz * t.bounce;
          bounces++;
        } else {
          vz = 0;
        }
      }
    } else if (!_down) {
      _down = true;
      if (_rotates && style == RamStyle.flip) pitch = sign * math.pi;
      roll = 0;
    }
    if (!_rotates) return;
    if (!_down) {
      final f = _arcT0 > 0 ? math.min(1.0, _arcT / _arcT0) : 1.0;
      if (style == RamStyle.barrel) {
        roll = sign * turns * 2 * math.pi * f;
      } else {
        pitch = sign * math.pi * f;
      }
      return;
    }
    if (style == RamStyle.flip && !_flipDone) {
      roofT += dt;
      if (roofT >= t.roofS) {
        _flipT += dt;
        final f = t.flipBackS > 0 ? math.min(1.0, _flipT / t.flipBackS) : 1.0;
        pitch = sign * math.pi * (1 + f);
        if (f >= 1) {
          pitch = 0;
          _flipDone = true;
        }
      }
    }
  }
}

/// One parked car the tank may launch: its body and state (registered by the fleet).
class RamParked {
  RamParked(this.car, this.body, this.shape);
  final ParkedCar car;
  final Body body;
  final Shape shape;
  RamState get ram => car.ram;
}

/// Read-only view of a target for the shared rules.
class _Box {
  double x = 0, y = 0, heading = 0, hl = 0, hw = 0;
  int layer = 0;
}

/// The tank (specs/ram.md): wake before contact, launch, chain, flight, return and vanish, the
/// player's kept speed and the slide along a tram. DriveWorld calls [pre], [post] and [keep].
class Ram {
  Ram(this.tuning);

  final Tuning tuning;
  TuningRam get _t => tuning.ram;

  /// Parked cars (the fleet adds and removes them).
  final List<RamParked> parked = [];

  /// Called when a stray parked car vanished: the fleet forgets it.
  void Function(ParkedCar car)? onParkedVanish;

  /// Is (x, y) inside a building outline (stray test); set by DriveWorld.
  bool Function(double x, double y) inBuilding = (_, _) => false;

  /// Is (x, y) in water that sinks a car (stray test); set by DriveWorld.
  bool Function(double x, double y) inWater = (_, _) => false;

  /// Game time of the last heavy hit (camera shake, like a hard landing).
  double shakeAt = double.negativeInfinity;

  /// Impact sound amplitudes (0…1) since the client last drained them.
  final List<double> impacts = [];

  /// Counters for tests and the bench: launches by the player, by flying cars, most flying at once.
  int launches = 0, chains = 0, flyingMax = 0;

  /// Kept speed of the player after a hit.
  double keepT = 0, keepMps = 0;
  double _keepDx = 1, _keepDy = 0;
  int _keepStep = -1;
  double _lastSound = double.negativeInfinity;
  double time = 0;

  // Player state of this step.
  double _pvx = 0, _pvy = 0;
  final _Box _a = _Box(), _b = _Box();

  /// Cars in the air now (traffic and parked in `fly`).
  int flyingCount(Traffic? traffic) {
    var n = 0;
    if (traffic != null) {
      for (final c in traffic.cars) {
        if (c.ram.flying) n++;
      }
    }
    for (final p in parked) {
      if (p.ram.flying) n++;
    }
    return n;
  }

  /// Forget the kept speed (a move of the player: rescue, metro, spawn).
  void cancelKeep() => keepT = 0;

  // ---------- before the physics step

  /// Before `world.step` (after traffic and trams moved): pre-step velocities and the wake.
  void pre(double dt, Traffic? traffic, Car player, {required bool solid, required bool airborne}) {
    final pv = player.velocity;
    _pvx = pv.x;
    _pvy = pv.y;
    if (traffic != null) {
      for (final c in traffic.cars) {
        final v = c.body.linearVelocity;
        c.ram
          ..preVx = v.x
          ..preVy = v.y;
        if (c.ram.mode == RamMode.woken) {
          c.ram.wakeT -= dt;
          if (c.ram.wakeT <= 0) _unwakeTraffic(traffic, c, player);
        }
      }
    }
    for (final p in parked) {
      final v = p.body.linearVelocity;
      p.ram
        ..preVx = v.x
        ..preVy = v.y;
      if (p.ram.mode == RamMode.woken) {
        p.ram.wakeT -= dt;
        if (p.ram.wakeT <= 0) _unwakeParked(p);
      }
    }
    if (!solid || airborne) return;
    if (flyingCount(traffic) >= _t.maxFlying) return;
    final rd = tuning.drive.bodyRoundM;
    _a
      ..x = player.x
      ..y = player.y
      ..heading = player.heading
      ..hl = player.halfLength + rd
      ..hw = player.halfWidth + rd
      ..layer = player.layer;
    _wakeFrom(_a, _pvx, _pvy, traffic, player);
    // Before every flying car too, so a standing car never stops it (specs/ram.md 4).
    if (traffic != null) {
      for (final f in traffic.cars) {
        if (!f.ram.flying) continue;
        _a
          ..x = f.x
          ..y = f.y
          ..heading = f.heading
          ..hl = f.halfLength
          ..hw = f.halfWidth
          ..layer = f.layer;
        _wakeFrom(_a, f.ram.preVx, f.ram.preVy, traffic, player);
      }
    }
    for (final f in parked) {
      if (!f.ram.flying) continue;
      _a
        ..x = f.car.x
        ..y = f.car.y
        ..heading = f.car.heading
        ..hl = f.car.hl ?? 0
        ..hw = f.car.hw ?? 0
        ..layer = 0;
      _wakeFrom(_a, f.ram.preVx, f.ram.preVy, traffic, player);
    }
  }

  void _wakeFrom(_Box s, double vx, double vy, Traffic? traffic, Car player) {
    final speed = math.sqrt(vx * vx + vy * vy);
    final t = _t;
    if (speed < t.launchMinMps) return;
    final ux = vx / speed, uy = vy / speed;
    final dirA = math.atan2(uy, ux);
    final ap = _along(s.hl, s.hw, s.heading - dirA), ep = _across(s.hl, s.hw, s.heading - dirA);
    final margin = tuning.traffic.hitMarginM;
    bool ahead(double x, double y, double h, double hl, double hw, double cvx, double cvy) {
      final dx = x - s.x, dy = y - s.y;
      final lx = dx * ux + dy * uy, ly = -dx * uy + dy * ux;
      if (lx <= 0) return false;
      final th = h - dirA;
      if (lx - ap - _along(hl, hw, th) > t.wakeM) return false;
      if (ly.abs() >= ep + _across(hl, hw, th) + margin) return false;
      return (vx - cvx) * ux + (vy - cvy) * uy >= t.launchMinMps;
    }

    if (traffic != null) {
      for (final c in traffic.cars) {
        final r = c.ram;
        if (r.airborne || c.layer != s.layer) continue;
        if (!ahead(c.x, c.y, c.heading, c.halfLength, c.halfWidth, r.preVx, r.preVy)) continue;
        if (r.mode != RamMode.woken) {
          r.mode = RamMode.woken;
          r.baseDensity = c.shape.density;
          if (!c.loose) {
            final v = c.body.linearVelocity.clone(), w = c.body.angularVelocity;
            c.body
              ..type = BodyType.dynamic
              ..linearDamping = 0
              ..angularDamping = 0
              ..isAwake = true
              ..linearVelocity = v
              ..angularVelocity = w;
          }
          c.shape.density = _t.massRatio * player.body.mass / (4 * c.halfLength * c.halfWidth);
        }
        r.wakeT = t.wakeHoldS;
      }
    }
    if (s.layer != 0) return;
    for (final p in parked) {
      final r = p.ram, q = p.car;
      if (r.airborne) continue;
      final hl = q.hl ?? 0, hw = q.hw ?? 0;
      if (!ahead(q.x, q.y, q.heading, hl, hw, r.preVx, r.preVy)) continue;
      if (r.mode != RamMode.woken) {
        r
          ..mode = RamMode.woken
          ..baseDensity = p.shape.density;
        p.shape.density = _t.massRatio * player.body.mass / (4 * hl * hw);
        p.body.isAwake = true;
      }
      r.wakeT = t.wakeHoldS;
    }
  }

  void _unwakeTraffic(Traffic traffic, TrafficCar c, Car player) {
    c.ram.mode = RamMode.none;
    c.shape.density = c.ram.baseDensity;
    if (!c.loose) traffic.ramRelease(c);
  }

  void _unwakeParked(RamParked p) {
    p.ram.mode = RamMode.none;
    p.shape.density = p.ram.baseDensity;
  }

  // ---------- after the physics step

  /// After `world.step` and the traffic and tram post steps: launches, chain, flight, return.
  void post(double dt, Traffic? traffic, Car player, {required bool solid, required bool airborne}) {
    time += dt;
    final t = _t;
    final rd = tuning.drive.bodyRoundM;
    final margin = tuning.traffic.hitMarginM;
    final speed = math.sqrt(_pvx * _pvx + _pvy * _pvy);
    final ph = player.heading, pc = math.cos(ph), ps = math.sin(ph);
    final phl = player.halfLength + rd, phw = player.halfWidth + rd;
    // Launches by the player.
    if (traffic != null && solid && !airborne) {
      for (final c in traffic.cars) {
        if (c.layer != player.layer) continue;
        final rvx = _pvx - c.ram.preVx, rvy = _pvy - c.ram.preVy;
        final rel = math.sqrt(rvx * rvx + rvy * rvy);
        // Pushing through a car already in the air: no new launch or hit, but the player stays
        // heavy (specs/ram.md 3; it would otherwise lose speed to a light car in its path).
        if (c.ram.airborne) {
          if (c.touching && rel >= t.launchMinMps && speed > 1e-6) {
            _keep(speed, _pvx, _pvy, c.police ? t.keep.heavy : t.keep.light, traffic.stepCount);
          }
          continue;
        }
        if (!c.touchBegan) continue;
        if (rel < t.launchMinMps || speed < 1e-6 || flyingCount(traffic) >= t.maxFlying) continue;
        _setBox(_b, c.x, c.y, c.heading, c.halfLength, c.halfWidth, c.layer);
        _launchTraffic(traffic, c, player, _pvx, _pvy, phl, phw, ph, speed, 1.0, fromPlayer: true);
        _hitEffects(rel, c.police, chain: false);
      }
    }
    for (final p in parked) {
      final q = p.car, r = p.ram;
      final hl = q.hl ?? 0, hw = q.hw ?? 0;
      final touch =
          solid &&
          !airborne &&
          player.layer == 0 &&
          obbOverlap(
            player.x,
            player.y,
            pc,
            ps,
            phl,
            phw,
            q.x,
            q.y,
            math.cos(q.heading),
            math.sin(q.heading),
            hl,
            hw,
            margin,
          );
      final began = touch && !r.touching;
      r.touching = touch;
      final rvx = _pvx - r.preVx, rvy = _pvy - r.preVy;
      final rel = math.sqrt(rvx * rvx + rvy * rvy);
      if (r.airborne) {
        if (touch && rel >= t.launchMinMps && speed > 1e-6) {
          _keep(speed, _pvx, _pvy, t.keep.light, traffic?.stepCount ?? 0);
        }
        continue;
      }
      if (!began) continue;
      if (rel < t.launchMinMps || speed < 1e-6 || flyingCount(traffic) >= t.maxFlying) continue;
      _launchParked(p, player, _pvx, _pvy, phl, phw, ph, speed, 1.0, fromPlayer: true, traffic: traffic);
      _hitEffects(rel, false, chain: false);
    }
    // Chain: a flying car launches what it runs into.
    _chain(traffic, player);
    // Flight, landing, return and vanish.
    var flying = 0;
    if (traffic != null) {
      for (var i = traffic.cars.length - 1; i >= 0; i--) {
        if (i >= traffic.cars.length) continue;
        final c = traffic.cars[i];
        final r = c.ram;
        if (!r.airborne) continue;
        if (r.flying) flying++;
        _stepFlight(dt, r, c.body, c.x, c.y, c.layer, player, traffic: traffic, car: c);
      }
    }
    for (final p in parked.toList()) {
      final r = p.ram;
      if (!r.airborne) continue;
      if (r.flying) flying++;
      _stepFlight(dt, r, p.body, p.car.x, p.car.y, 0, player, parked: p);
    }
    if (flying > flyingMax) flyingMax = flying;
  }

  void _chain(Traffic? traffic, Car player) {
    final t = _t;
    final margin = tuning.traffic.hitMarginM;
    void from(double fx, double fy, double fh, double fhl, double fhw, int layer, RamState fr) {
      final vx = fr.preVx, vy = fr.preVy;
      final sp = math.sqrt(vx * vx + vy * vy);
      if (sp < t.launchMinMps) return;
      final fc = math.cos(fh), fs = math.sin(fh);
      if (traffic != null) {
        for (final c in traffic.cars) {
          if (c.ram.airborne || c.layer != layer) continue;
          if (flyingCount(traffic) >= t.maxFlying) return;
          if (!obbOverlap(
            fx,
            fy,
            fc,
            fs,
            fhl,
            fhw,
            c.x,
            c.y,
            math.cos(c.heading),
            math.sin(c.heading),
            c.halfLength,
            c.halfWidth,
            margin,
          )) {
            continue;
          }
          _setBox(_b, c.x, c.y, c.heading, c.halfLength, c.halfWidth, c.layer);
          _launchTraffic(
            traffic,
            c,
            player,
            vx,
            vy,
            fhl,
            fhw,
            fh,
            sp,
            t.chainFactor,
            fromPlayer: false,
            fx: fx,
            fy: fy,
          );
          chains++;
          _hitEffects(sp, false, chain: true);
        }
      }
      if (layer != 0) return;
      for (final p in parked) {
        final q = p.car;
        if (p.ram.airborne) continue;
        if (flyingCount(traffic) >= t.maxFlying) return;
        final hl = q.hl ?? 0, hw = q.hw ?? 0;
        if (!obbOverlap(fx, fy, fc, fs, fhl, fhw, q.x, q.y, math.cos(q.heading), math.sin(q.heading), hl, hw, margin)) {
          continue;
        }
        _launchParked(
          p,
          player,
          vx,
          vy,
          fhl,
          fhw,
          fh,
          sp,
          t.chainFactor,
          fromPlayer: false,
          fx: fx,
          fy: fy,
          traffic: traffic,
        );
        chains++;
        _hitEffects(sp, false, chain: true);
      }
    }

    if (traffic != null) {
      for (var i = 0; i < traffic.cars.length; i++) {
        final f = traffic.cars[i];
        if (!f.ram.flying) continue;
        from(f.x, f.y, f.heading, f.halfLength, f.halfWidth, f.layer, f.ram);
      }
    }
    for (var i = 0; i < parked.length; i++) {
      final f = parked[i];
      if (!f.ram.flying) continue;
      from(f.car.x, f.car.y, f.car.heading, f.car.hl ?? 0, f.car.hw ?? 0, 0, f.ram);
    }
  }

  void _setBox(_Box b, double x, double y, double h, double hl, double hw, int layer) {
    b
      ..x = x
      ..y = y
      ..heading = h
      ..hl = hl
      ..hw = hw
      ..layer = layer;
  }

  /// Launch velocity and spin (specs/ram.md 2) of target box [_b] from a source at (sx, sy) moving
  /// (vx, vy) with speed [sp], source box half sizes [shl], [shw] and heading [sh].
  (double, double, double) _launchVel(
    double sx,
    double sy,
    double vx,
    double vy,
    double sp,
    double shl,
    double shw,
    double sh,
    double factor,
    double k,
    int layer,
  ) {
    final t = _t;
    final ux = vx / sp, uy = vy / sp;
    final nx = -uy, ny = ux;
    final dx = _b.x - sx, dy = _b.y - sy;
    final ly = dx * nx + dy * ny;
    final side = ly >= 0 ? 1.0 : -1.0;
    final sb = layer != 0 ? 0.0 : t.launch.sideBias;
    var lx = (1 - sb) * ux + sb * side * nx, lyy = (1 - sb) * uy + sb * side * ny;
    final l = math.sqrt(lx * lx + lyy * lyy);
    lx /= l;
    lyy /= l;
    final vl = sp * factor * k;
    final dirA = math.atan2(uy, ux);
    final e = _across(shl, shw, sh - dirA) + _across(_b.hl, _b.hw, _b.heading - dirA);
    final w = t.launch.spinRadS * (sp / 20) * (e > 0 ? (ly / e).clamp(-1.0, 1.0) : 0.0);
    return (lx * vl, lyy * vl, w);
  }

  void _fly(
    RamState r,
    Body body,
    Shape shape,
    int id,
    double launchMps,
    Car player,
    double halfL,
    double halfW,
    Traffic? traffic,
  ) {
    final t = _t;
    if (r.mode != RamMode.woken) r.baseDensity = shape.density;
    r
      ..mode = RamMode.fly
      ..flyT = 0
      ..stray = false
      ..strayT = 0
      ..fade = 0
      .._fading = false
      .._hitSet = false
      ..baseLinDamp = body.linearDamping
      ..baseAngDamp = body.angularDamping
      ..baseRestitution = shape.restitution;
    body
      ..type = BodyType.dynamic
      ..linearDamping = t.flyLinearDamping
      ..angularDamping = t.flyLinearDamping
      ..isBullet = true
      ..isAwake = true;
    shape
      ..density = t.massRatio * player.body.mass / (4 * halfL * halfW)
      ..restitution = t.flyRestitution;
    final draw = ramStyle(id, traffic?.stepCount ?? 0, ramWeights(t));
    r.startArc(draw, launchMps, t, 1 / tuning.drive.stepHz);
  }

  void _launchTraffic(
    Traffic traffic,
    TrafficCar c,
    Car player,
    double vx,
    double vy,
    double shl,
    double shw,
    double sh,
    double sp,
    double factor, {
    required bool fromPlayer,
    double? fx,
    double? fy,
  }) {
    final cf = _t.classFactor;
    final k = c.police ? cf.police : cf.car;
    if (k <= 0) return;
    final (lvx, lvy, w) = _launchVel(fx ?? player.x, fy ?? player.y, vx, vy, sp, shl, shw, sh, factor, k, c.layer);
    traffic.ramLoosen(c);
    c
      ..speed = 0
      ..hitTimer = 0
      ..pushTimer = 0;
    if (!c.police) c.blocking = false;
    _fly(c.ram, c.body, c.shape, c.id, math.sqrt(lvx * lvx + lvy * lvy), player, c.halfLength, c.halfWidth, traffic);
    c.body
      ..linearVelocity = Vector2(lvx, lvy)
      ..angularVelocity = w;
    traffic.ramFilter(c);
    if (fromPlayer) {
      launches++;
      _keep(sp, vx, vy, c.police ? _t.keep.heavy : _t.keep.light, traffic.stepCount);
    }
  }

  void _launchParked(
    RamParked p,
    Car player,
    double vx,
    double vy,
    double shl,
    double shw,
    double sh,
    double sp,
    double factor, {
    required bool fromPlayer,
    double? fx,
    double? fy,
    Traffic? traffic,
  }) {
    final k = _t.classFactor.parked;
    if (k <= 0) return;
    final q = p.car;
    _setBox(_b, q.x, q.y, q.heading, q.hl ?? 0, q.hw ?? 0, 0);
    final (lvx, lvy, w) = _launchVel(fx ?? player.x, fy ?? player.y, vx, vy, sp, shl, shw, sh, factor, k, 0);
    _fly(
      p.ram,
      p.body,
      p.shape,
      parkedRamId(q.x0, q.y0),
      math.sqrt(lvx * lvx + lvy * lvy),
      player,
      q.hl ?? 1,
      q.hw ?? 1,
      traffic,
    );
    p.body
      ..linearVelocity = Vector2(lvx, lvy)
      ..angularVelocity = w;
    p.shape.filter = Filter(categoryBits: catFlying, maskBits: ramFlyMask(0, same: true));
    if (fromPlayer) {
      launches++;
      _keep(sp, vx, vy, _t.keep.light, traffic?.stepCount ?? 0);
    }
  }

  void _keep(double sp, double vx, double vy, double frac, int step) {
    final m = sp * frac;
    if (_keepStep == step && keepT > 0) {
      keepMps = math.min(keepMps, m);
    } else {
      keepMps = m;
    }
    _keepStep = step;
    keepT = _t.keepS;
    _keepDx = vx / sp;
    _keepDy = vy / sp;
  }

  void _hitEffects(double rel, bool heavy, {required bool chain}) {
    final t = _t;
    if (!chain && rel >= t.shakeMinMps) shakeAt = time;
    if (time - _lastSound < t.sound.minGapS) return;
    _lastSound = time;
    var a = t.sound.gain * math.min(1.0, rel / t.sound.fullMps);
    if (chain) a *= t.sound.chainGain;
    impacts.add(a);
  }

  /// A tram was hit by the player (specs/ram.md 6): sound only (the tram sways in Trams).
  void tramHit(double impact) => _hitEffects(impact, true, chain: false);

  void _stepFlight(
    double dt,
    RamState r,
    Body body,
    double x,
    double y,
    int layer,
    Car player, {
    Traffic? traffic,
    TrafficCar? car,
    RamParked? parked,
  }) {
    final t = _t;
    r.stepArc(dt, t);
    if (r.flying) {
      r.flyT += dt;
      // Off the deck of a bridge or out of a tunnel: stray (specs/ram.md 4).
      if (car != null && layer != 0 && _offDeck(traffic!, car)) r.stray = true;
      final v = body.linearVelocity;
      if (v.length < t.settleMps || r.flyT >= t.flyMaxS) {
        r.mode = RamMode.land;
        // Back to the push of specs/traffic.md step 7 (parked cars to their own numbers).
        if (car != null) {
          body
            ..linearDamping = tuning.traffic.pushLinearDamping
            ..angularDamping = tuning.traffic.pushAngularDamping;
          car.shape
            ..density = tuning.traffic.massKg / (4 * car.halfLength * car.halfWidth)
            ..restitution = r.baseRestitution;
        } else if (parked != null) {
          body
            ..linearDamping = r.baseLinDamp
            ..angularDamping = r.baseAngDamp;
          parked.shape
            ..density = r.baseDensity
            ..restitution = r.baseRestitution;
          parked.shape.filter = Filter(categoryBits: catParked, maskBits: parkedMask);
        }
        body.isBullet = false;
        if (car != null) traffic!.ramFilter(car);
        if (_strays(x, y, layer, traffic, car)) r.stray = true;
      }
      return;
    }
    // Landed.
    if (r.stray) {
      r.strayT += dt;
      final dx = x - player.x, dy = y - player.y;
      if (!r._fading && (dx * dx + dy * dy > t.vanishViewM * t.vanishViewM || r.strayT >= t.strayMaxS)) {
        r._fading = true;
      }
      if (r._fading) {
        r.fade = math.min(1.0, r.fade + dt / ramFadeS);
        if (r.fade >= 1) {
          if (car != null) {
            traffic!.removeCar(car);
          } else if (parked != null) {
            this.parked.remove(parked);
            onParkedVanish?.call(parked.car);
          }
        }
      }
      return;
    }
    if (!r.onWheels) return;
    if (car != null) {
      if (!r._hitSet) {
        r._hitSet = true;
        car.hitTimer = tuning.traffic.hitStopS;
        return;
      }
      if (car.hitTimer <= 0) r.reset();
    } else {
      r.reset();
    }
  }

  bool _offDeck(Traffic traffic, TrafficCar c) {
    final e = c.edge;
    return traffic.distToEdge(c) > e.width / 2;
  }

  bool _strays(double x, double y, int layer, Traffic? traffic, TrafficCar? car) {
    if (car != null && traffic != null) {
      if (traffic.distToEdge(car) > _t.despawnM) return true;
      if (layer != 0 && _offDeck(traffic, car)) return true;
    }
    if (layer == 0 && (inWater(x, y) || inBuilding(x, y))) return true;
    return false;
  }

  // ---------- after the wall response

  /// Kept speed of the player (specs/ram.md 3), after the wall response.
  void keep(double dt, Car player, {required bool active}) {
    if (keepT <= 0) return;
    if (!active) {
      keepT = 0;
      return;
    }
    keepT -= dt;
    final v = player.body.linearVelocity;
    final s = v.length;
    if (s >= keepMps) return;
    double dx, dy;
    if (s >= 0.1 * keepMps && s > 0) {
      dx = v.x / s;
      dy = v.y / s;
    } else {
      dx = _keepDx;
      dy = _keepDy;
    }
    player.body.linearVelocity = Vector2(dx * keepMps, dy * keepMps);
  }

  /// Slide along a tram (specs/ram.md 6): [normals] are the contact normals (tram → player) of this
  /// step, (vx, vy) the player's velocity before the step. Returns true when it set the velocity.
  bool tramSlide(double dt, Car player, List<double> normals, Iterable<TramCar> cars, double vx, double vy) {
    var nx = 0.0, ny = 0.0, best = double.infinity;
    for (var i = 0; i + 1 < normals.length; i += 2) {
      final vn = vx * normals[i] + vy * normals[i + 1];
      if (vn < best) {
        best = vn;
        nx = normals[i];
        ny = normals[i + 1];
      }
    }
    if (best >= 0) return false;
    // The article the player touches: the nearest overlapping one.
    TramCar? hit;
    var bd = double.infinity;
    final rd = tuning.drive.bodyRoundM + 0.5;
    final pc = math.cos(player.heading), ps = math.sin(player.heading);
    for (final c in cars) {
      if (c.layer != player.layer) continue;
      if (!obbOverlap(
        player.x,
        player.y,
        pc,
        ps,
        player.halfLength + rd,
        player.halfWidth + rd,
        c.x,
        c.y,
        math.cos(c.heading),
        math.sin(c.heading),
        c.halfLength,
        c.halfWidth,
        0,
      )) {
        continue;
      }
      final d = (c.x - player.x) * (c.x - player.x) + (c.y - player.y) * (c.y - player.y);
      if (d < bd) {
        bd = d;
        hit = c;
      }
    }
    if (hit == null) return false;
    var ax = math.cos(hit.heading), ay = math.sin(hit.heading);
    if (vx * ax + vy * ay < 0) {
      ax = -ax;
      ay = -ay;
    }
    final vn = vx * nx + vy * ny;
    final tx = vx - vn * nx, ty = vy - vn * ny;
    final speed = math.sqrt(vx * vx + vy * vy);
    final m = math.max(math.sqrt(tx * tx + ty * ty), _t.keep.heavy * speed);
    player.body.linearVelocity = Vector2(ax * m, ay * m);
    return true;
  }

  /// Mask of a parked car on the ground (cars, buildings, parked, traffic, trams, flying cars).
  static const int parkedMask = catCar | catBuildings | catParked | catTraffic | catTram | catFlying;
}

/// Extent of a box (half sizes [hl], [hw], turned by [th] from a direction) along that direction.
double _along(double hl, double hw, double th) => hl * math.cos(th).abs() + hw * math.sin(th).abs();

/// Extent of the box across that direction.
double _across(double hl, double hw, double th) => hw * math.cos(th).abs() + hl * math.sin(th).abs();

/// Mask of a flying car on [layer] (traffic uses it with the player bit for its own layer).
int ramFlyMask(int layer, {required bool same}) =>
    (same ? catCar : 0) | catTraffic | catFlying | catParked | catTram | (layer == 0 ? catBuildings : 0);
