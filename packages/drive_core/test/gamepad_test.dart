import 'dart:io';

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rules_core/rules_core.dart' show IllegalAction;
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart' show Tuning;

/// Game controller (specs/gamepad.md v2); the same cases as the web module.
final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

void main() {
  test('vectors/gamepad.json', () {
    expect(GamepadRules().specVersion, 2);
    expect(checkVectors(GamepadRules()), isEmpty);
  });

  test('config from tuning: 16 valid actions per mode', () {
    final c = gamepadConfig(tuning);
    final g = tuning.gamepad;
    expect(c.deadPm, g.stickDeadPm);
    expect(c.navFirstMs, g.navRepeatFirstMs);
    for (final mode in gamepadModes) {
      expect(c.map[mode], hasLength(16));
      for (final a in c.map[mode]!) {
        expect(
          a == 'none' || gamepadHeld[mode]!.contains(a) || gamepadEdge[mode]!.contains(a),
          isTrue,
          reason: '$mode $a',
        );
      }
    }
    expect(c.map['drive']![0], g.map.drive.a);
    expect(c.map['drive']![15], g.map.drive.right);
    // The round trip through JSON gives the same config.
    expect(GamepadConfig.fromJson(c.toJson()).toJson(), c.toJson());
  });

  test('bad config and illegal actions', () {
    final j = gamepadConfig(tuning).toJson();
    expect(() => GamepadConfig.fromJson({...j, 'deadPm': 1000}), throwsArgumentError);
    expect(() => GamepadConfig.fromJson({...j, 'offPm': 400}), throwsArgumentError);
    final m = Map<String, Object?>.of(j['map']! as Map<String, Object?>);
    m['drive'] = ['nav', ...(m['drive']! as List).skip(1)];
    expect(() => GamepadConfig.fromJson({...j, 'map': m}), throwsArgumentError);
    final r = GamepadRules();
    final s = r.init(j, 1);
    expect(() => r.apply(s, const GamepadAction(mode: 'walk')), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s, const GamepadAction(axes: [0, 0, 0])), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s, const GamepadAction(dtMs: -1)), throwsA(isA<IllegalAction>()));
  });

  test('safety latch: A held while a card closes does not fire the context action until released', () {
    final r = GamepadRules();
    var s = r.initWith(gamepadConfig(tuning));
    final a = List.filled(16, 0)..[0] = 1000;
    s = r.apply(s, const GamepadAction(mode: 'overlay'));
    s = r.apply(s, GamepadAction(mode: 'overlay', buttons: a));
    expect(s.actions, ['confirm']);
    s = r.apply(s, GamepadAction(buttons: a));
    expect(s.actions, isEmpty);
    s = r.apply(s, const GamepadAction());
    s = r.apply(s, GamepadAction(buttons: a));
    expect(s.actions, ['ctx1']);
  });
}
