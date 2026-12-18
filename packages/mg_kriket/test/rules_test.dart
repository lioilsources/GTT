import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_kriket/mg_kriket.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'level': 3,
  'maxBalls': 18,
  'maxWickets': 3,
  'binPct': [50, 55, 60, 65, 70],
  'flightMin': [950, 850, 750, 650, 560],
  'flightVar': [200, 250, 300, 350, 400],
  'perfectMs': 40,
  'goodMs': 80,
  'okMs': 130,
  'edgeMs': 200,
  'catchPct': [10, 15, 20, 25, 30],
  'tipRun': true,
  'runoutPct': [15, 20, 25, 30, 35],
  'firstBallSafe': true,
  'starRuns': [30, 18, 8],
};

void main() {
  KriketState bowl(KriketRules r, KriketState s, int line) => r.apply(s, KriketAction.bowl(line, 700));
  KriketState shot(KriketRules r, KriketState s, int dir, int errMs) => r.apply(s, KriketAction.shot(dir, errMs));

  /// A batter past the first ball, so outs count.
  (KriketRules, KriketState) set([Map<String, Object?> c = cfg, int seed = 1]) {
    final r = KriketRules();
    return (r, r.init(c, seed).copyWith(fresh: false));
  }

  test('init and bowl', () {
    final r = KriketRules();
    final s = r.init(cfg, 42);
    expect(s.toJson(), {
      'phase': 'bowl',
      'balls': 0,
      'wickets': 0,
      'runs': 0,
      'fours': 0,
      'fresh': true,
      'ball': {'line': 0, 'flightMs': 0},
      'last': '',
      'rng': Prng(42).state,
    });
    expect(r.legalActions(s), isEmpty);
    final b = bowl(r, s, 1);
    expect(
      [b.phase, b.ball.toJson(), b.last],
      [
        'bat',
        {'line': 1, 'flightMs': 700},
        '',
      ],
    );
    expect(r.legalActions(b).map((a) => a.op), ['leave', 'shot', 'shot', 'shot']);
  });

  test('grades shots by timing and direction', () {
    final (r, s) = set();
    final c = r.config;
    expect([0, 40, 80, 130, 200, 201].map((e) => c.grade(-e)), [3, 3, 2, 1, 0, -1]);
    final four = shot(r, bowl(r, s, 0), 0, 0);
    expect([four.last, four.runs, four.fours, four.balls, four.phase], ['four', 4, 1, 1, 'bowl']);
    expect(shot(r, bowl(r, s, 2), 1, 0).last, 'two');
    expect(shot(r, bowl(r, s, 1), 1, 80).last, 'two');
    expect(['one', 'caught'], contains(shot(r, bowl(r, s, 2), 0, 0).last));
    expect(['tip', 'runout'], contains(shot(r, bowl(r, s, 2), 0, 80).last));
    expect(shot(r, bowl(r, s, 2), 0, 130).last, 'miss');
    expect(shot(r, bowl(r, s, 0), 0, 201).last, 'miss');
    expect(shot(r, bowl(r, s, 1), 1, 201).last, 'bowled');
  });

  test('leave, first-ball reprieve and the end of the innings', () {
    final (r, s) = set();
    expect(r.apply(bowl(r, s, 2), const KriketAction.leave()).last, 'leave');
    final out = r.apply(bowl(r, s, 1), const KriketAction.leave());
    expect([out.last, out.wickets, out.fresh], ['bowled', 1, true]);
    final rep = r.apply(bowl(r, out, 1), const KriketAction.leave());
    expect([rep.last, rep.wickets, rep.fresh, rep.balls], ['reprieve', 1, false, 2]);
    final strict = KriketRules();
    final s2 = strict.init({...cfg, 'firstBallSafe': false}, 1);
    expect(strict.apply(bowl(strict, s2, 1), const KriketAction.leave()).last, 'bowled');
    final last = shot(r, bowl(r, s.copyWith(balls: 17), 0), 0, 0);
    expect(last.phase, 'over');
    expect(r.result(last)!.toJson(), {'winner': 'ai', 'stars': 0, 'score': 4, 'fours': 1, 'wickets': 0});
    final allOut = r.apply(bowl(r, s.copyWith(wickets: 2, runs: 18), 1), const KriketAction.leave());
    expect([allOut.phase, r.result(allOut)!.stars, r.result(allOut)!.winner], ['over', 2, 'player']);
    expect(r.apply(s, const KriketAction.timeout()).phase, 'over');
    expect(() => r.apply(s, const KriketAction.leave()), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(bowl(r, s, 1), const KriketAction.shot(3, 0)), throwsA(isA<IllegalAction>()));
  });

  test('weak hits roll the catch, edges the run out; no tip and run leaves the rng alone', () {
    final weak = <String>{}, edge = <String>{};
    for (var seed = 1; seed < 80; seed++) {
      final (r, s) = set(cfg, seed);
      weak.add(shot(r, bowl(r, s, 1), 1, 130).last);
      edge.add(shot(r, bowl(r, s, 1), 1, 200).last);
    }
    expect(weak, {'caught', 'one'});
    expect(edge, {'runout', 'tip'});
    final (r, s) = set({...cfg, 'tipRun': false});
    final e = shot(r, bowl(r, s, 1), 1, 200);
    expect([e.last, e.runs, e.rng], ['edge', 0, s.rng]);
  });

  test('the bowler draws bin, side and flight', () {
    final r = KriketRules();
    final s = r.init(cfg, 1);
    final ai = aiPrng(7);
    final lines = <int>{};
    for (var i = 0; i < 40; i++) {
      final a = r.aiAction(s, 2, ai);
      lines.add(a.line!);
      expect(a.flightMs, inInclusiveRange(850, 1100));
    }
    expect(lines, {0, 1, 2});
  });

  test('third by tap x, one bounce', () {
    expect([0.0, 99.0, 100.0, 299.0, 400.0].map((x) => kriketDirAt(x, 300)), [0, 0, 1, 2, 2]);
    final end = kriketBallAt(2, 1, 100, 200);
    expect([end.x, end.y, end.lift.round()], [80.0, 160.0, 7]);
    expect(kriketBallAt(1, 0.6, 100, 200).lift.round(), 0);
  });

  final vectors = File('$repoRoot/vectors/kriket.json').existsSync();
  test(
    'vectors/kriket.json',
    () => expect(checkVectors(KriketRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/kriket.json') ? 'pending in parity.yaml' : false,
  );
}
