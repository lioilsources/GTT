import 'dart:io';
import 'dart:math' as math;

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:world_engine/core.dart';

/// Donut (specs/drive.md v5 step 3c, gate v5); same cases as web/test/donut.test.ts.
final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
CarSpec spec(String id) => parseCarSpec(File('../../content/cars/$id.json').readAsStringSync());

void main() {
  setUpAll(() async => initializeForge2D());
  final t = tuning.drive;
  final dt = 1 / t.stepHz;

  ({World w, Car c, ControlInput inp}) rolling(String id, double v) {
    final w = World(gravity: Vector2.zero());
    final c = Car(w, spec(id), t, x: 0, y: 0, heading: 0, scale: tuning.carScale);
    c.body.linearVelocity = Vector2(v, 0);
    return (w: w, c: c, inp: ControlInput());
  }

  void step(World w, Car c, ControlInput inp) {
    c.drive(inp, dt, cruise: tuning.speedMps.cruise, top: tuning.speedMps.topDefault);
    w.step(dt, subStepCount: t.substeps);
  }

  test('gate spec version 5', () => expect(UturnRules().specVersion, 5));

  for (final steer in [1.0, -1.0]) {
    test('from a standstill, handbrake + full ${steer > 0 ? 'right' : 'left'} lock spins on the spot round the front', () {
      final (:w, :c, :inp) = rolling('m0_coupe', 0);
      inp
        ..handbrake = true
        ..steer = steer;
      var maxRear = 0.0, maxFront = 0.0, maxR = 0.0, toast = false;
      final lapS = 2 * math.pi / t.donut.yawRadS;
      for (var i = 0; i < (2.2 * lapS / dt).ceil(); i++) {
        step(w, c, inp);
        expect(c.uturn.phase, 'donut');
        maxRear = math.max(maxRear, c.rearSlip);
        maxFront = math.max(maxFront, c.frontSlip);
        maxR = math.max(maxR, math.sqrt(c.x * c.x + c.y * c.y));
        if (c.uturn.last == 'lap' && c.uturn.lap == 1) toast = true;
      }
      expect(c.uturn.donuts, 1);
      expect(c.uturn.laps, 2);
      expect(toast, isTrue);
      expect(c.body.angularVelocity.sign, -steer);
      expect(maxR, lessThan(2 * c.halfLength + 2));
      expect(maxRear, greaterThan(maxFront * 1.5));
      inp.handbrake = false;
      step(w, c, inp);
      expect(c.uturn.last, 'donutEnd');
      expect(c.uturn.phase, 'drive');
      expect(c.body.angularVelocity.abs(), lessThan(0.5));
      expect(c.forwardSpeed, greaterThan(t.donut.exitMps * 0.8));
      inp.reset();
      for (var i = 0; i < t.stepHz; i++) {
        step(w, c, inp);
      }
      expect(c.forwardSpeed, greaterThan(t.donut.exitMps));
      w.destroy();
    });
  }

  test('boost spins faster; a steer flip turns the donut the other way', () {
    double rot(bool boost) {
      final (:w, :c, :inp) = rolling('m0_coupe', 2);
      inp
        ..handbrake = true
        ..steer = 1
        ..boost = boost;
      var a = 0.0, prev = c.heading;
      for (var i = 0; i < 3 * t.stepHz; i++) {
        step(w, c, inp);
        a += math.atan2(math.sin(c.heading - prev), math.cos(c.heading - prev)).abs();
        prev = c.heading;
      }
      w.destroy();
      return a;
    }

    expect(rot(true), greaterThan(rot(false) * 1.2));
    final (:w, :c, :inp) = rolling('m0_coupe', 0);
    inp
      ..handbrake = true
      ..steer = 1;
    for (var i = 0; i < t.stepHz; i++) {
      step(w, c, inp);
    }
    expect(c.body.angularVelocity, lessThan(0));
    inp.steer = -1;
    for (var i = 0; i < t.stepHz; i++) {
      step(w, c, inp);
    }
    expect(c.uturn.phase, 'donut');
    expect(c.body.angularVelocity, greaterThan(0));
    w.destroy();
  });

  test('too fast for a donut: over donut.max_mps the handbrake + lock is no donut', () {
    final (:w, :c, :inp) = rolling('m0_coupe', t.donut.maxMps + 1);
    inp
      ..handbrake = true
      ..steer = 1;
    step(w, c, inp);
    expect(c.uturn.phase, isNot('donut'));
    w.destroy();
  });

  test('half lock is a plain handbrake turn; micro vehicles never donut', () {
    final a = rolling('m0_coupe', 0);
    a.inp
      ..handbrake = true
      ..steer = t.donut.minSteer - 0.1;
    for (var i = 0; i < 30; i++) {
      step(a.w, a.c, a.inp);
    }
    expect(a.c.uturn.donuts, 0);
    final b = rolling('kolo', 0);
    b.inp
      ..handbrake = true
      ..steer = 1;
    for (var i = 0; i < 30; i++) {
      step(b.w, b.c, b.inp);
    }
    expect(b.c.uturn.donuts, 0);
    a.w.destroy();
    b.w.destroy();
  });
}
