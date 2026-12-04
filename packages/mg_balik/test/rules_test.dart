import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_balik/mg_balik.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart';

final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

BalikAction aimAtShoal(BalikConfig c, BalikState s) => BalikAction.cast(
  (s.shoalX * 100 / c.halfW).round(),
  ((s.shoalD - c.castMin) * 100 / (c.castMax - c.castMin)).round(),
);

void main() {
  final c = BalikConfig.fromTuning(tuning.minigames.balik, 3);

  test('starts aiming with the shoal inside the water', () {
    final r = BalikRules();
    for (var seed = 1; seed < 40; seed++) {
      final s = r.start(c, seed);
      final sr = c.shoalR[2];
      expect(s.phase, 'aim');
      expect(s.shoalX.abs(), lessThanOrEqualTo(c.halfW - sr));
      expect(s.shoalD - sr, greaterThanOrEqualTo(c.castMin));
      expect(s.shoalD + sr, lessThanOrEqualTo(c.castMax));
    }
  });

  test('a cast truncates toward zero and waits longer outside the shoal', () {
    expect(castPoint(c, -33, 50), (x: -330, d: c.castMin + (c.castMax - c.castMin) ~/ 2));
    final r = BalikRules();
    final s = r.start(c, 5);
    final near = r.apply(s, aimAtShoal(c, s));
    expect(near.timer, inInclusiveRange(c.waitMin, c.waitMin + c.waitSpan - 1));
    final far = r.apply(s, BalikAction.cast(s.shoalX > 0 ? -100 : 100, 0));
    expect(far.timer, greaterThanOrEqualTo(c.waitMin + c.farWait));
  });

  test('early strike scares, a missed bite escapes, a strike hooks', () {
    final r = BalikRules();
    var s = r.apply(r.start(c, 9), const BalikAction.cast(0, 50));
    final early = r.apply(s, const BalikAction.strike());
    expect([early.phase, early.scared, early.fish], ['aim', 1, -1]);
    s = r.apply(s, BalikAction.tick(s.timer));
    expect(s.phase, 'bite');
    expect(r.apply(s, BalikAction.tick(s.timer)).escaped, 1);
    final f = r.apply(s, const BalikAction.strike());
    expect([f.phase, f.tension, f.dist, f.hold], ['fight', c.hookTension, c.fishDist[s.fish], true]);
    var loose = r.apply(f, const BalikAction.hold(false));
    while (loose.phase == 'fight') {
      loose = r.apply(loose, const BalikAction.tick(1));
    }
    expect([loose.escaped, loose.snaps], [1, 0]);
  });

  test('rejects actions out of phase or range and anything after the end', () {
    final r = BalikRules();
    final s = r.start(c, 2);
    expect(() => r.apply(s, const BalikAction.strike()), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s, const BalikAction.hold(true)), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s, const BalikAction.cast(101, 50)), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s, const BalikAction.tick(0)), throwsA(isA<IllegalAction>()));
    final end = r.apply(s, const BalikAction.timeout());
    expect(r.result(end)?.toJson(), {
      'winner': 'ai',
      'stars': 0,
      'score': 0,
      'caught': 0,
      'escaped': 0,
      'snaps': 0,
      'scared': 0,
    });
    expect(() => r.apply(end, const BalikAction.tick(1)), throwsA(isA<IllegalAction>()));
  });

  test('a steady angler earns stars at every level', () {
    for (var level = 1; level <= 5; level++) {
      final cfg = BalikConfig.fromTuning(tuning.minigames.balik, level);
      final r = BalikRules();
      var s = r.start(cfg, level);
      while (!s.over) {
        if (s.phase == 'aim') {
          s = r.apply(s, aimAtShoal(cfg, s));
        } else if (s.phase == 'bite') {
          s = r.apply(s, const BalikAction.strike());
        } else if (s.phase == 'fight' && (s.tension < 700) != s.hold) {
          s = r.apply(s, BalikAction.hold(s.tension < 700));
        }
        if (!s.over) s = r.apply(s, const BalikAction.tick(1));
      }
      expect(r.result(s)!.stars, greaterThanOrEqualTo(1));
    }
  });

  final vectors = File('$repoRoot/vectors/balik.json').existsSync();
  test(
    'vectors/balik.json',
    () => expect(checkVectors(BalikRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/balik.json') ? 'pending in parity.yaml' : false,
  );
}
