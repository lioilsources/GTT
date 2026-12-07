import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_dragonboat/mg_dragonboat.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'level': 3,
  'course': 480,
  'maxStrokes': 90,
  'startGapMs': [760, 700, 640, 590, 540],
  'minGapMs': [560, 520, 480, 440, 400],
  'speedupEvery': 6,
  'speedupMs': 20,
  'perfectMs': 50,
  'goodMs': 100,
  'okMs': 150,
  'perfectGain': 10,
  'goodGain': 9,
  'okGain': 7,
  'missGain': 2,
  'comboStep': 8,
  'maxBonus': 3,
  'maxStamina': 100,
  'powerCost': 25,
  'regen': 5,
  'powerPct': 150,
  'npcBase': [5, 6, 7, 8, 9],
  'npcSkill': [-1, 0, 1],
  'npcJitter': 2,
  'perfectPts': 100,
  'goodPts': 60,
  'okPts': 30,
  'powerMult': 2,
};

Map<String, Object?> withCfg(Map<String, Object?> o) => {...cfg, ...o};

void main() {
  test('init draws nothing; rivals move by the state rng after every stroke', () {
    final r = DragonboatRules();
    var s = r.init(cfg, 11);
    expect(
      [s.rng, s.npc, s.stamina, s.over],
      [
        Prng(11).state,
        [0, 0, 0],
        100,
        false,
      ],
    );
    s = r.apply(s, const DragonboatAction.hit(0, -50));
    s = r.apply(s, const DragonboatAction.hit(0, 100));
    s = r.apply(s, const DragonboatAction.hit(0, 150));
    final p = Prng(11);
    final npc = [0, 0, 0];
    for (var b = 0; b < 3; b++) {
      for (var k = 0; k < 3; k++) {
        npc[k] += 7 + [-1, 0, 1][k] + p.nextInt(3);
      }
    }
    expect([s.npc, s.rng, s.next], [npc, p.state, 3]);
    expect([s.perfect, s.good, s.ok, s.score, s.dist, s.stamina], [1, 1, 1, 190, 26, 100]);
    final late = r.apply(s, const DragonboatAction.hit(0, 151));
    expect([late.misses, late.combo, late.dist, late.stamina, late.bestCombo], [1, 0, 28, 100, 3]);
  });

  test('combo bonus, power stroke, tired swipe is a normal stroke', () {
    final r = DragonboatRules();
    final s0 = r.init(withCfg({'comboStep': 2}), 1);
    var s = r.apply(s0, const DragonboatAction.hit(0, 0));
    s = r.apply(s, const DragonboatAction.hit(0, 0)); // combo 2 → +1
    expect(s.dist, 21);
    final p = r.apply(s0, const DragonboatAction.hit(1, 0));
    expect([p.powers, p.stamina, p.dist, p.score], [1, 75, 15, 200]);
    final tired = r.apply(s0.copyWith(stamina: 24), const DragonboatAction.hit(1, 0));
    expect([tired.powers, tired.stamina, tired.dist, tired.score], [0, 29, 10, 100]);
  });

  test('finish, places and stars; illegal actions; timeout', () {
    final r = DragonboatRules();
    var s = r.init(cfg, 3);
    while (!s.over) {
      s = r.apply(s, DragonboatAction.hit(s.stamina >= 25 ? 1 : 0, 0));
    }
    expect(r.result(s)!.toJson(), containsPair('place', 1));
    expect(r.result(s)!.stars, 3);
    var m = r.init(cfg, 3);
    while (!m.over) {
      m = r.apply(m, const DragonboatAction.miss());
    }
    expect([r.result(m)!.place, r.result(m)!.stars, r.result(m)!.winner], [4, 0, 'ai']);
    expect(() => r.apply(m, const DragonboatAction.miss()), throwsA(isA<IllegalAction>()));
    final f = r.init(cfg, 2);
    for (final j in [
      {'by': 'player', 'op': 'hit', 'input': 2, 'errMs': 0},
      {'by': 'player', 'op': 'hit', 'input': 0},
      {'by': 'player', 'op': 'hit', 'input': 0, 'errMs': 1.5},
      {'by': 'player', 'op': 'row'},
      {'by': 'ai', 'op': 'miss'},
    ]) {
      expect(() => r.apply(f, r.actionFromJson(j)), throwsA(isA<IllegalAction>()), reason: '$j');
    }
    final t = r.apply(f, const DragonboatAction.timeout());
    expect([t.over, t.rng, r.legalActions(t), r.result(t)!.place], [true, f.rng, isEmpty, 1]);
    expect(r.legalActions(f).length, 3);
    expect(() => r.aiAction(f, 1, aiPrng(2)), throwsStateError);
  });

  test('beat gaps speed up to the minimum; inputErr; UI helpers', () {
    final c = DragonboatConfig.fromJson(cfg);
    expect([c.gap(1), c.gap(6), c.gap(1000)], [640, 620, 480]);
    final t = c.beatTimes(2000);
    expect([t.length, t[0], t[1]], [90, 2000, 2640]);
    expect(inputErr([1000, 1600], 0, 849.9, 150), isNull);
    expect(inputErr([1000, 1600], 1, 1650.7, 150), 50);
    expect(glide(0, 10, 0), 0);
    expect(paddleSwing(0, -1), -1);
    expect(paddleSwing(0, 260), 1);
  });

  final vectors = File('$repoRoot/vectors/dragonboat.json').existsSync();
  test(
    'vectors/dragonboat.json',
    () => expect(checkVectors(DragonboatRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/dragonboat.json') ? 'pending in parity.yaml' : false,
  );
}
