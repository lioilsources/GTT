import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_futevolei/mg_futevolei.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart';

final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

void main() {
  final c = FutevoleiConfig.fromTuning(tuning.minigames.futevolei);
  final home = c.homeY;

  test('starts with both players in the middle of their halves', () {
    final s = FutevoleiRules().start(c, 5);
    expect([s.px, s.py, s.ax, s.ay, s.rally], [0, home, 0, home, 0]);
    expect(s.turn, 'player');
  });

  test('a serve scatters more than a rally hit', () {
    final r = FutevoleiRules();
    var maxServe = 0, maxRally = 0;
    for (var seed = 1; seed < 300; seed++) {
      final s0 = r.start(c, seed);
      final a = r.apply(s0, FutevoleiAction(0, home, 1));
      maxServe = [maxServe, a.lastShot.x.abs(), (a.lastShot.y - home).abs()].reduce((x, y) => x > y ? x : y);
      final b = r.apply(s0.copyWith(rally: 3), FutevoleiAction(0, home, 1));
      maxRally = [maxRally, b.lastShot.x.abs(), (b.lastShot.y - home).abs()].reduce((x, y) => x > y ? x : y);
    }
    expect(maxRally, lessThanOrEqualTo(c.scatter[0]));
    expect(maxServe, greaterThan(c.scatter[0]));
    expect(maxServe, lessThanOrEqualTo(c.scatter[0] + c.serveExtra));
  });

  test('the receiver stands where it played the ball and walks part of the way back', () {
    final r = FutevoleiRules();
    final s = r.apply(r.start(c, 2), FutevoleiAction(60, home - 40, 1));
    expect(s.lastShot.reached, isTrue);
    expect([s.ax, s.ay], [s.lastShot.x, s.lastShot.y]);
    expect(futevoleiRecover(c, 400, 100, 50), (x: 200, y: 100 + (home - 100) ~/ 2));
    expect(futevoleiRecover(c, -401, 899, 30), (x: -401 + 120, y: 899 + (home - 899) * 30 ~/ 100));
  });

  test('a long rally tires both down to reach_min', () {
    expect(futevoleiReach(c, 'player', 1, 3), c.playerReach - 3 * c.sandDrag);
    expect(futevoleiReach(c, 'ai', 5, 2), c.aiReach[4] - 2 * c.sandDrag);
    expect(futevoleiReach(c, 'ai', 1, 100), c.reachMin);
  });

  test('a point sends both back to the middle and the winner serves', () {
    final r = FutevoleiRules();
    final s = r.apply(r.start(c, 4), const FutevoleiAction(3000, 3000, 2));
    expect([s.lastShot.inCourt, s.aiPts, s.turn, s.server, s.rally], [false, 1, 'ai', 'ai', 0]);
    expect([s.px, s.py, s.ax, s.ay], [0, home, 0, home]);
  });

  test('the smart rival aims at the corner farthest from the player', () {
    final smart = FutevoleiConfig(
      halfWidth: c.halfWidth,
      depth: c.depth,
      winPoints: c.winPoints,
      winBy: c.winBy,
      maxPoints: c.maxPoints,
      scatter: c.scatter,
      serveExtra: c.serveExtra,
      aiScatter: c.aiScatter,
      aiReach: c.aiReach,
      playerReach: c.playerReach,
      reachMin: c.reachMin,
      sandDrag: c.sandDrag,
      recover: c.recover,
      aiRecover: c.aiRecover,
      aiMargin: c.aiMargin,
      aiSmart: const [100, 100, 100, 100, 100],
      starMargins: c.starMargins,
    );
    final r = FutevoleiRules();
    final s = r.start(smart, 1).copyWith(turn: 'ai', px: -300, py: 100);
    final far = futevoleiCorner(smart, 3, smart.aiMargin[4]);
    final ai = aiPrng(9);
    for (var i = 0; i < 20; i++) {
      expect(r.aiAction(s, 5, ai), FutevoleiAction(far.x, far.y, 5, by: 'ai'));
    }
  });

  test('rejects moves out of turn and play after the end', () {
    final r = FutevoleiRules();
    final s = r.start(c, 1);
    expect(() => r.apply(s, const FutevoleiAction(0, 0, 1, by: 'ai')), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s, const FutevoleiAction(0, 0, 6)), throwsA(isA<IllegalAction>()));
    final over = r.apply(s, const FutevoleiAction.timeout());
    expect(r.result(over)!.toJson(), {'winner': 'draw', 'stars': 0, 'score': 0, 'playerPts': 0, 'aiPts': 0});
    expect(() => r.apply(over, const FutevoleiAction(0, 0, 1)), throwsA(isA<IllegalAction>()));
  });

  final vectors = File('$repoRoot/vectors/futevolei.json').existsSync();
  test(
    'vectors/futevolei.json',
    () => expect(checkVectors(FutevoleiRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/futevolei.json') ? 'pending in parity.yaml' : false,
  );
}
