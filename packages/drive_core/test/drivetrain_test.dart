import 'dart:io';
import 'dart:math' as math;

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:shared_gen/shared_gen.dart';

/// Drivetrain (specs/drive.md v6 "Pohon"); same cases as web/test/drivetrain.test.ts.
final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
CarSpec spec(String id) => parseCarSpec(File('../../content/cars/$id.json').readAsStringSync());
final ids = [
  for (final f in Directory('../../content/cars').listSync())
    if (f.path.endsWith('.json')) f.uri.pathSegments.last.replaceAll('.json', ''),
]..sort();

/// m0_coupe with the drivetrain swapped: the same car, only the drive differs.
CarSpec coupe(String d) => spec('m0_coupe')..drivetrain = d;

typedef Phase = ({double s, double steer, bool boost, bool hb, double brake});
Phase ph(double s, {double steer = 0, bool boost = false, bool hb = false, double brake = 0}) =>
    (s: s, steer: steer, boost: boost, hb: hb, brake: brake);

class Run {
  double maxSlip = 0, driftS = 0, spinS = 0, turnDeg = 0, turnS = 0;
  int laps = 0, turns = 0;
  String phase = '';
  @override
  String toString() =>
      'slip ${(maxSlip * 180 / math.pi).toStringAsFixed(0)}° drift ${driftS.toStringAsFixed(2)} s spin $spinS '
      'turn ${turnDeg.toStringAsFixed(0)}° laps $laps turns $turns ${turnS.toStringAsFixed(2)} s $phase';
}

void main() {
  setUpAll(() async => initializeForge2D());
  final t = tuning.drive;
  final dt = 1 / t.stepHz;

  /// Drives [phases] from [v0] m/s on open ground; slip = |β| of the centre's velocity (rad).
  Run run(CarSpec s, double v0, List<Phase> phases) {
    final w = World(gravity: Vector2.zero());
    final c = Car(w, s, t, x: 0, y: 0, heading: 0, scale: tuning.carScale);
    c.body.linearVelocity = Vector2(v0, 0);
    final inp = ControlInput();
    final r = Run();
    var prev = 0.0, time = 0.0, start = -1.0;
    for (final p in phases) {
      for (var i = 0; i < (p.s / dt).round(); i++) {
        inp
          ..steer = p.steer
          ..boost = p.boost
          ..handbrake = p.hb
          ..brake = p.brake;
        c.drive(inp, dt, cruise: tuning.speedMps.cruise, top: tuning.speedMps.topDefault);
        w.step(dt, subStepCount: t.substeps);
        time += dt;
        final v = c.body.linearVelocity, h = c.heading;
        final sp = v.length;
        final f = v.x * math.cos(h) + v.y * math.sin(h), l = -v.x * math.sin(h) + v.y * math.cos(h);
        final b = sp > 3 ? math.atan2(l, f.abs()).abs() : 0.0;
        r.maxSlip = math.max(r.maxSlip, b);
        if (b > 0.25 && sp > 4) r.driftS += dt;
        if (b > 1.2 && c.uturn.phase == 'drive') r.spinS += dt;
        r.turnDeg += math.atan2(math.sin(h - prev), math.cos(h - prev)).abs() * 180 / math.pi;
        prev = h;
        if (c.uturn.last == 'start') start = time;
        if (c.uturn.last == 'turn') {
          r.turns++;
          r.turnS = time - start;
        }
        if (c.uturn.last == 'lap') r.laps++;
      }
    }
    r.phase = c.uturn.phase;
    // Box2D keeps a fixed number of worlds alive; free this one so the per-car loops do not run out.
    w.destroy();
    return r;
  }

  final powerCorner = [ph(2.5, steer: 0.6, boost: true), ph(1.5)];
  final cityCorner = [ph(2.5, steer: 1), ph(1.5)];
  final cityBrake = [ph(0.8, steer: 0.8), ph(0.6, steer: 0.8, brake: 1), ph(1.5)];
  final hbBoost = [ph(0.4, steer: 0.45, hb: true), ph(2.5, steer: 0.45, boost: true)];
  final uturn = [ph(1.6, steer: 1, hb: true), ph(1)];
  final donut = [ph(3, steer: 1, hb: true)];
  final donutHold = [ph(1.5, steer: 1, hb: true), ph(1.5, steer: 1, boost: true)];

  test('every car but the micro vehicles has a drivetrain', () {
    for (final id in ids) {
      final s = spec(id);
      expect(s.drivetrain == null, s.class_ == 'micro', reason: id);
    }
    expect(drivetrainOf(t, null), isNull);
  });

  test('friction circle: full throttle takes lateral grip from the driven axle, braking moves load forward', () {
    const p = 10.0;
    var (f, r) = axleGrips(t, drivetrainOf(t, 'rwd')!, p, p, true, 20, 20);
    expect(r, lessThan(f));
    expect(r, greaterThanOrEqualTo(20 * t.drivetrain.minLateral));
    (f, r) = axleGrips(t, drivetrainOf(t, 'fwd')!, p, p, true, 20, 20);
    expect(f, lessThan(r));
    (f, r) = axleGrips(t, drivetrainOf(t, 'awd')!, p, p, true, 20, 20);
    expect((f - r).abs(), lessThan(4));
    (f, r) = axleGrips(t, drivetrainOf(t, 'rwd')!, p, p, false, 20, 20);
    expect(r, greaterThan(18));
    (f, r) = axleGrips(t, drivetrainOf(t, 'rwd')!, -15, p, true, 20, 20);
    expect(f, greaterThan(20));
    expect(r, lessThan(20));
  });

  test('city tempo without throttle: no car spins, slip stays small in a full-lock corner and when braking in it', () {
    for (final id in ids) {
      final a = run(spec(id), 14, cityCorner), b = run(spec(id), 14, cityBrake);
      expect(a.maxSlip, lessThan(0.45), reason: id);
      expect(b.maxSlip, lessThan(0.65), reason: id);
      expect(a.spinS + b.spinS, 0, reason: id);
    }
  });

  test('RWD power oversteer: throttle in a corner holds a drift without spinning; FWD runs wide, AWD stays neutral', () {
    final r = run(coupe('rwd'), 14, powerCorner), f = run(coupe('fwd'), 14, powerCorner);
    final a = run(coupe('awd'), 14, powerCorner);
    printOnFailure('rwd $r\nfwd $f\nawd $a');
    expect(r.maxSlip, greaterThan(0.45));
    expect(r.driftS, greaterThan(1));
    expect(r.spinS, 0);
    expect(f.maxSlip, lessThan(0.25));
    expect(a.maxSlip, lessThan(0.25));
    expect(f.turnDeg, lessThan(a.turnDeg));
    expect(a.turnDeg, lessThan(r.turnDeg));
  });

  test('handbrake then throttle: RWD keeps sliding, FWD and AWD straighten up', () {
    final r = run(coupe('rwd'), 20, hbBoost), f = run(coupe('fwd'), 20, hbBoost), a = run(coupe('awd'), 20, hbBoost);
    printOnFailure('rwd $r\nfwd $f\nawd $a');
    expect(r.driftS, greaterThan(0.8));
    expect(r.spinS, 0);
    expect(f.driftS, 0);
    expect(a.driftS, 0);
  });

  test('U-turn works for all three, RWD quickest, FWD slowest', () {
    final r = run(coupe('rwd'), 14, uturn), f = run(coupe('fwd'), 14, uturn), a = run(coupe('awd'), 14, uturn);
    for (final x in [r, f, a]) {
      expect(x.turns, 1);
    }
    expect(r.turnS, lessThan(a.turnS));
    expect(a.turnS, lessThan(f.turnS));
  });

  test('donut: RWD spins fastest and holds it on the throttle without the handbrake; FWD only with the handbrake', () {
    final r = run(coupe('rwd'), 0, donut), f = run(coupe('fwd'), 0, donut), a = run(coupe('awd'), 0, donut);
    expect(r.turnDeg, greaterThan(a.turnDeg));
    expect(a.turnDeg, greaterThan(f.turnDeg));
    expect(f.laps, greaterThanOrEqualTo(1));
    expect(run(coupe('rwd'), 0, donutHold).phase, 'donut');
    expect(run(coupe('fwd'), 0, donutHold).phase, 'drive');
    expect(run(coupe('awd'), 0, donutHold).phase, 'drive');
  });

  test('measurements (printed for the parity report)', () {
    for (final d in ['rwd', 'fwd', 'awd']) {
      // ignore: avoid_print
      print('$d power ${run(coupe(d), 14, powerCorner)} | hb+boost ${run(coupe(d), 20, hbBoost)} | '
          'uturn ${run(coupe(d), 14, uturn)} | donut ${run(coupe(d), 0, donut)}');
    }
  });
}
