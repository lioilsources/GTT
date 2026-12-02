import 'dart:io';
import 'dart:math' as math;

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:rules_core/rules_core.dart' show IllegalAction;
import 'package:rules_core/vector_test_support.dart';
import 'package:world_engine/core.dart';

/// Quick 180 (specs/drive.md v3 step 3b and "Brána otočky"); same cases as web/test/uturn.test.ts.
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

  group('quick 180 gate (P0, vectors/drive.json)', () {
    test('config from tuning: seconds become fixed steps', () {
      final c = UturnConfig.fromTuning(t);
      expect(c.minSpeedCms, (t.uturn.minMps * 100).round());
      expect(c.windowSteps, (t.uturn.windowS * t.stepHz).round());
      expect(c.maxSteps, (t.uturn.maxS * t.stepHz).round());
      expect(UturnRules().specVersion, 3);
    });

    test('illegal steer is rejected', () {
      final r = UturnRules();
      final s = r.init(const {'minSpeedCms': 1600, 'minSteerPm': 800, 'windowSteps': 2, 'maxSteps': 5, 'turnMrad': 3130, 'cooldownSteps': 2}, 1);
      expect(() => r.apply(s, UturnAction(steerPm: 1001)), throwsA(isA<IllegalAction>()));
      expect(() => r.actionFromJson(const {'by': 'player', 'op': 'tick'}), throwsA(isA<IllegalAction>()));
    });

    test(
      'vectors/drive.json',
      () => expect(checkVectors(UturnRules()), isEmpty),
      skip: !flutterDone('vectors/drive.json') ? 'pending in parity.yaml' : false,
    );
  });

  group('quick 180 physics (step 3b)', () {
    for (final steer in [1.0, -1.0]) {
      test('handbrake + full steer ${steer > 0 ? 'right' : 'left'} at 20 m/s: half a turn, then on the other way', () {
        final (:w, :c, :inp) = rolling('m0_coupe', 20);
        var turnAt = -1, starts = 0;
        for (var i = 0; i < 3 * t.stepHz && turnAt < 0; i++) {
          inp
            ..handbrake = true
            ..steer = steer;
          step(w, c, inp);
          if (c.uturn.last == 'start') starts++;
          if (c.uturn.last == 'turn') turnAt = i;
        }
        expect(starts, 1);
        expect(turnAt * dt, greaterThan(t.uturn.timeS - 0.05));
        expect(turnAt * dt, lessThan(t.uturn.timeS + 0.1));
        expect(math.cos(c.heading), lessThan(-0.99));
        expect(c.heading.sign, -steer);
        expect(c.forwardSpeed, greaterThan(t.uturn.keep * 20 * 0.95));
        expect(c.velocity.x, lessThan(0));
        inp.reset();
        for (var i = 0; i < 2 * t.stepHz; i++) {
          step(w, c, inp);
        }
        expect(c.forwardSpeed, greaterThan(t.uturn.keep * 20));
        expect(math.cos(c.heading), lessThan(-0.95));
        expect(c.uturn.turns, 1);
        w.destroy();
      });
    }

    test('city cruise is too slow: a plain handbrake drift, no turn', () {
      final (:w, :c, :inp) = rolling('m0_coupe', tuning.speedMps.cruise);
      for (var i = 0; i < 2 * t.stepHz; i++) {
        inp
          ..handbrake = true
          ..steer = 1;
        step(w, c, inp);
        expect(c.uturn.phase, 'drive');
      }
      w.destroy();
    });

    test('micro vehicles never spin', () {
      final (:w, :c, :inp) = rolling('kolo', 20);
      for (var i = 0; i < t.stepHz; i++) {
        inp
          ..handbrake = true
          ..steer = 1;
        step(w, c, inp);
        expect(c.uturn.phase, 'drive');
      }
      w.destroy();
    });

    test('a wall in the slide calls the spin off', () {
      final (:w, :c, :inp) = rolling('m0_coupe', 20);
      w.createBody(BodyDef(type: BodyType.static, position: Vector2(10, 0))).createShape(
        Polygon.box(1, 20),
        ShapeDef(filter: Filter(categoryBits: catBuildings, maskBits: catCar)),
      );
      var aborted = false;
      for (var i = 0; i < 2 * t.stepHz && !aborted; i++) {
        inp
          ..handbrake = true
          ..steer = 1;
        step(w, c, inp);
        aborted = c.uturn.last == 'abort';
      }
      expect(aborted, isTrue);
      expect(c.uturn.turns, 0);
      w.destroy();
    });
  });
}
