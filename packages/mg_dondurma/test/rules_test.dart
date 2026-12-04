import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_dondurma/mg_dondurma.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart';

final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

DondurmaState play(DondurmaRules r, DondurmaConfig c, int seed, bool Function(DondurmaState s) tapWhen) {
  var s = r.start(c, seed);
  while (!s.over) {
    if (tapWhen(s)) s = r.apply(s, const DondurmaAction.tap());
    if (!s.over) s = r.apply(s, const DondurmaAction.tick(1));
  }
  return s;
}

void main() {
  test('each round: a pause, the feints, then the real offer at the hand', () {
    for (var level = 1; level <= 5; level++) {
      final c = DondurmaConfig.fromTuning(tuning.minigames.dondurma, level);
      final s = DondurmaRules().start(c, level * 7);
      final n = s.segs.length;
      final feints = (n - 4) ~/ 3;
      expect((n - 4) % 3, 0);
      expect(feints, inInclusiveRange(c.feintMin[level - 1], c.feintMin[level - 1] + c.feintSpan[level - 1]));
      expect(s.segs[n - 2].toJson(), {
        'from': 100,
        'to': 100,
        'ticks': c.windowTicks[level - 1],
        'flip': false,
        'real': true,
      });
    }
  });

  test('a feint is never catchable; a perfect hand catches every cone', () {
    for (var level = 1; level <= 5; level++) {
      final c = DondurmaConfig.fromTuning(tuning.minigames.dondurma, level);
      final r = DondurmaRules();
      var s = r.start(c, 100 + level);
      while (s.round == 1) {
        if (catchable(c, s)) expect(s.seg, greaterThanOrEqualTo(s.segs.length - 3));
        s = r.apply(s, const DondurmaAction.tick(1));
      }
      expect(s.lost, 1);
      final best = play(r, c, level, (x) => catchable(c, x));
      expect(r.result(best)?.toJson(), {
        'winner': 'player',
        'stars': 3,
        'score': c.rounds * (c.catchPoints + c.perfectBonus),
        'caught': c.rounds,
        'misses': 0,
        'lost': 0,
      });
    }
  });

  test('a wrong tap costs and locks the hand; a locked tap does nothing', () {
    final c = DondurmaConfig.fromTuning(tuning.minigames.dondurma, 3);
    final r = DondurmaRules();
    final s = r.start(c, 4);
    final miss = r.apply(s, const DondurmaAction.tap());
    expect([miss.misses, miss.roundMiss, miss.score, miss.lock], [1, 1, 0, c.lockTicks]);
    expect(r.apply(miss, const DondurmaAction.tap()).toJson(), miss.toJson());
    expect(r.apply(miss, DondurmaAction.tick(c.lockTicks)).lock, 0);
    final end = r.apply(s, const DondurmaAction.timeout());
    expect(() => r.apply(end, const DondurmaAction.tap()), throwsA(isA<IllegalAction>()));
  });

  final vectors = File('$repoRoot/vectors/dondurma.json').existsSync();
  test(
    'vectors/dondurma.json',
    () => expect(checkVectors(DondurmaRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/dondurma.json') ? 'pending in parity.yaml' : false,
  );
}
