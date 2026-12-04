import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_daruma/mg_daruma.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'level': 1,
  'towers': 3,
  'blocks': 5,
  'idealPower': [30, 50, 70],
  'window': [20, 16, 13, 10, 8],
  'perfectW': 3,
  'goodW': 7,
  'jitter': [0, 1, 2, 3, 4],
  'settlePct': 60,
  'wobStep': 3,
  'weakWob': 45,
  'strongWob': 50,
  'strongStep': 4,
  'wobMax': 100,
  'perfectPts': 100,
  'goodPts': 60,
  'okPts': 30,
  'clearBonus': 200,
  'starPct': [80, 55, 30],
};

Map<String, Object?> withCfg(Map<String, Object?> o) => {...cfg, ...o};

void main() {
  final r = DarumaRules();
  final s0 = r.init(cfg, 7);
  int ideal(DarumaState s) => r.config.idealPower[s.blocks.first];
  DarumaState strike(DarumaState s, int p) => r.apply(s, DarumaAction.strike(p));

  test('init: one generator draws the tower bottom first', () {
    final p = Prng(7);
    final blocks = [for (var k = 0; k < 5; k++) p.nextInt(3)];
    expect([s0.tower, s0.blocks, s0.wob, s0.score, s0.last, s0.over, s0.rng], [1, blocks, 0, 0, 0, false, p.state]);
    expect(r.legalActions(s0), isEmpty);
  });

  test('a perfect strike knocks the bottom block out and scores', () {
    final s = strike(s0, ideal(s0));
    expect([s.last, s.blocks, s.knocked, s.perfect, s.strikes, s.score, s.wob], [
      DarumaLast.perfect,
      s0.blocks.sublist(1),
      1,
      1,
      1,
      100,
      0,
    ]);
  });

  test('good and ok strikes wobble by the error', () {
    final g = strike(s0, ideal(s0) + 7);
    expect([g.last, g.wob, g.score], [DarumaLast.good, 21, 60]);
    final o = strike(s0, ideal(s0) - 20);
    expect([o.last, o.score], [DarumaLast.ok, 30]);
  });

  test('weak leaves the block, strong knocks it with no points', () {
    final heavy = s0.copyWith(blocks: [2, ...s0.blocks.sublist(1)]);
    final a = strike(heavy, 70 - 21);
    expect([a.last, a.blocks, a.wob, a.knocked], [DarumaLast.weak, heavy.blocks, 45, 0]);
    final light = s0.copyWith(blocks: [0, ...s0.blocks.sublist(1)]);
    final b = strike(light, 30 + 22);
    expect([b.last, b.knocked, b.score, b.wob], [DarumaLast.strong, 1, 0, 58]);
  });

  test('wobble settles between strikes; five weak strikes topple the tower', () {
    var s = s0.copyWith(blocks: [2, 2, 2, 2, 2]);
    final wobs = <int>[];
    var n = 0;
    while (s.tower == 1) {
      s = strike(s, 1);
      wobs.add(s.wob);
      n++;
    }
    expect(n, 5);
    expect(wobs.sublist(0, 4), [45, 72, 88, 97]);
    expect([s.toppled, s.tower, s.wob, s.knocked, s.blocks.length], [1, 2, 0, 0, 5]);
  });

  test('three perfect towers: full marks, 3 stars', () {
    var s = s0;
    while (!s.over) {
      s = r.apply(s, r.aiAction(s, 1, aiPrng(7)));
    }
    final res = r.result(s)!;
    expect(res.toJson(), {
      'winner': 'player',
      'stars': 3,
      'score': r.config.maxScore,
      'pct': 100,
      'cleared': 3,
      'toppled': 0,
      'knocked': 15,
    });
    expect(s.tower, 4);
    expect(() => r.aiAction(s, 1, aiPrng(7)), throwsA(isA<IllegalAction>()));
  });

  test('jitter draws from the state rng even at zero jitter', () {
    final r5 = DarumaRules();
    final a = r5.init(withCfg({'level': 5}), 3);
    final p = Prng(a.rng);
    final j = p.nextInt(9) - 4;
    final b = r5.apply(a, const DarumaAction.strike(50));
    expect(b.rng, isNot(a.rng));
    expect(b.strikes, 1);
    expect(j, inInclusiveRange(-4, 4));
    expect(strike(s0, 50).rng, isNot(s0.rng));
  });

  test('timeout ends; malformed or late strikes throw', () {
    final t = r.apply(s0, const DarumaAction.timeout());
    expect(t.over, isTrue);
    expect(r.result(t)!.toJson(), {
      'winner': 'ai',
      'stars': 0,
      'score': 0,
      'pct': 0,
      'cleared': 0,
      'toppled': 0,
      'knocked': 0,
    });
    expect(() => strike(t, 50), throwsA(isA<IllegalAction>()));
    expect(() => strike(s0, 0), throwsA(isA<IllegalAction>()));
    expect(() => strike(s0, 101), throwsA(isA<IllegalAction>()));
    expect(
      () => r.apply(s0, r.actionFromJson({'by': 'player', 'op': 'strike', 'power': 2.5})),
      throwsA(isA<IllegalAction>()),
    );
    expect(
      () => r.apply(s0, r.actionFromJson({'by': 'ai', 'op': 'strike', 'power': 50})),
      throwsA(isA<IllegalAction>()),
    );
  });

  test('swipe power maps the swipe length to 1–100', () {
    expect(darumaSwipePower(300, 1000, 600), 50);
    expect(darumaSwipePower(-600, 1000, 600), 100);
    expect(darumaSwipePower(5000, 1000, 600), 100);
    expect(darumaSwipePower(1, 1000, 600), 1);
  });

  final vectors = File('$repoRoot/vectors/daruma.json').existsSync();
  test(
    'vectors/daruma.json',
    () => expect(checkVectors(DarumaRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/daruma.json') ? 'pending in parity.yaml' : false,
  );
}
