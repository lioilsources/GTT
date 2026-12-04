import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_kendama/mg_kendama.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'level': 3,
  'catches': 40,
  'introCatches': 3,
  'startGapMs': [900, 840, 780, 720, 660],
  'minGapMs': [700, 640, 580, 520, 470],
  'speedupEvery': 6,
  'speedupMs': 25,
  'spikeExtraMs': 250,
  'spikePct': [0, 15, 20, 25, 30],
  'perfectMs': 50,
  'goodMs': 100,
  'okMs': 150,
  'maxDrops': 3,
  'perfectPts': 100,
  'goodPts': 60,
  'okPts': 30,
  'spikeMult': 3,
  'comboStep': 8,
  'maxMult': 4,
  'starPct': [80, 60, 35],
};

Map<String, Object?> withCfg(Map<String, Object?> o) => {...cfg, ...o};

void main() {
  test('chart: intro catches in the cup, one generator draws per later catch', () {
    final r = KendamaRules();
    final s = r.init(cfg, 11);
    final p = Prng(11);
    final kinds = [for (var i = 0; i < 40; i++) i < 3 ? 0 : (p.nextInt(100) < 20 ? 1 : 0)];
    expect([s.kinds, s.rng, s.next, s.over], [kinds, p.state, 0, false]);
    // Level 1 has no spikes but still draws.
    final s1 = r.init(withCfg({'level': 1}), 11);
    final p1 = Prng(11);
    for (var i = 3; i < 40; i++) {
      p1.nextInt(100);
    }
    expect([s1.kinds.every((k) => k == 0), s1.rng], [true, p1.state]);
  });

  test('gaps speed up to the minimum, a spike adds its extra; catch times from the lead-in', () {
    final c = KendamaConfig.fromJson(cfg);
    final cups = List.filled(40, 0);
    expect(
      [c.gap(cups, 1), c.gap(cups, 5), c.gap(cups, 6), c.gap(cups, 12), c.gap(cups, 39)],
      [780, 780, 755, 730, 630],
    );
    final spikes = List.filled(40, 1);
    expect(c.gap(spikes, 1), 780 + 250);
    final fast = KendamaConfig.fromJson(withCfg({'level': 5}));
    expect(fast.gap(cups, 39), 510); // 660 - 6 * 25, above the minimum 470
    final t = c.catchTimes(cups, 1500);
    expect([t[0], t[1], t[6]], [1500, 2280, 1500 + 5 * 780 + 755]);
  });

  test('windows, multiplier after the combo, spike multiplier, drops end the game', () {
    final r = KendamaRules();
    var s = r.init(withCfg({'level': 1, 'comboStep': 2}), 1);
    s = r.apply(s, const KendamaAction.hit(0, 50));
    expect([s.score, s.perfect, s.combo], [100, 1, 1]);
    s = r.apply(s, const KendamaAction.hit(0, -100)); // combo 2 → mult 2
    expect([s.score, s.good, s.combo], [100 + 120, 1, 2]);
    s = r.apply(s, const KendamaAction.hit(0, 150));
    expect([s.score, s.ok], [220 + 60, 1]);
    s = r.apply(s, const KendamaAction.hit(0, 151));
    expect([s.score, s.drops, s.misses, s.combo, s.bestCombo, s.next], [280, 1, 1, 0, 3, 4]);
    s = r.apply(s, const KendamaAction.hit(1, 0)); // wrong input
    s = r.apply(s, const KendamaAction.miss());
    expect([s.drops, s.over], [3, true]);
    expect(r.result(s)!.toJson()['winner'], 'ai');
    expect(() => r.apply(s, const KendamaAction.miss()), throwsA(isA<IllegalAction>()));
    // A spike catch scores spikeMult times.
    final b = r.init(cfg, 5);
    final spiked = KendamaState(
      kinds: [1, ...b.kinds.skip(1)],
      next: 0,
      score: 0,
      combo: 0,
      bestCombo: 0,
      drops: 0,
      perfect: 0,
      good: 0,
      ok: 0,
      misses: 0,
      over: false,
      rng: b.rng,
    );
    expect(r.apply(spiked, const KendamaAction.hit(1, 0)).score, 300);
    expect(r.apply(spiked, const KendamaAction.hit(0, 0)).drops, 1);
  });

  test('illegal input, missing errMs; timeout only ends; no ai', () {
    final r = KendamaRules();
    final s = r.init(cfg, 2);
    for (final j in [
      {'by': 'player', 'op': 'hit', 'input': 2, 'errMs': 0},
      {'by': 'player', 'op': 'hit', 'input': 0},
      {'by': 'player', 'op': 'hit', 'input': 0, 'errMs': 1.5},
      {'by': 'player', 'op': 'catch'},
      {'by': 'ai', 'op': 'miss'},
    ]) {
      expect(() => r.apply(s, r.actionFromJson(j)), throwsA(isA<IllegalAction>()), reason: '$j');
    }
    final t = r.apply(s, const KendamaAction.timeout());
    expect(
      [t.over, t.next, r.result(t)!.toJson()],
      [
        true,
        0,
        {'winner': 'ai', 'stars': 0, 'score': 0, 'pct': 0, 'bestCombo': 0, 'misses': 0},
      ],
    );
    expect(r.legalActions(t), isEmpty);
    expect(r.legalActions(s).map((a) => a.toJson()), [
      {'by': 'player', 'op': 'hit', 'input': s.kinds[0], 'errMs': 0},
      {'by': 'player', 'op': 'miss'},
    ]);
    expect(() => r.aiAction(s, 1, aiPrng(2)), throwsStateError);
  });

  test('all perfect is 100 % and three stars; pct floors', () {
    final r = KendamaRules();
    var s = r.init(cfg, 3);
    while (!s.over) {
      s = r.apply(s, KendamaAction.hit(s.kinds[s.next], 0));
    }
    final res = r.result(s)!;
    expect([res.pct, res.stars, res.score, res.bestCombo], [100, 3, r.config.maxScore(s.kinds), 40]);
    final third = r.result(s.copyWith(score: res.score ~/ 3))!;
    expect(third.pct, res.score ~/ 3 * 100 ~/ res.score);
  });

  test('inputErr: from ok_ms before the catch, floored; flight apex at half the gap', () {
    expect(inputErr([1000, 1600], 0, 849.9, 150), isNull);
    expect(inputErr([1000, 1600], 0, 850, 150), -150);
    expect(inputErr([1000, 1600], 1, 1650.7, 150), 50);
    expect(inputErr([1000], 1, 5000, 150), isNull);
    expect([flightLift(0, 1000, 0), flightLift(0, 1000, 500), flightLift(0, 1000, 1000)], [0, 1, 0]);
  });

  final vectors = File('$repoRoot/vectors/kendama.json').existsSync();
  test(
    'vectors/kendama.json',
    () => expect(checkVectors(KendamaRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/kendama.json') ? 'pending in parity.yaml' : false,
  );
}
