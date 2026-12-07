import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_pipa/mg_pipa.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart';

final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

Map<String, Object?> cfgJson(PipaConfig c, [Map<String, Object?> over = const {}]) => {
  'level': c.level,
  'w': c.w,
  'baseP': c.baseP,
  'baseA': c.baseA,
  'startY': c.startY,
  'minY': c.minY,
  'maxY': c.maxY,
  'margin': c.margin,
  'speed': c.speed,
  'aiSpeed': c.aiSpeed,
  'climb': c.climb,
  'sink': c.sink,
  'stamMax': c.stamMax,
  'drain': c.drain,
  'regen': c.regen,
  'lineHp': c.lineHp,
  'pullPower': c.pullPower,
  'highBonus': c.highBonus,
  'windTicks': c.windTicks,
  'windMax': c.windMax,
  'crossGap': c.crossGap,
  'aiReact': c.aiReact,
  'aiJitter': c.aiJitter,
  'aiRest': c.aiRest,
  'aiPull': c.aiPull,
  'roundTicks': c.roundTicks,
  'winsNeeded': c.winsNeeded,
  'maxRounds': c.maxRounds,
  'cutPoints': c.cutPoints,
  'starScores': c.starScores,
  ...over,
};

void main() {
  final c = PipaConfig.fromTuning(tuning.minigames.pipa, 3);

  test('starts each kite beside its flyer with full arm and line', () {
    final s = PipaRules().start(c, 1);
    expect([s.px, s.py, s.ax, s.ay], [c.baseP - 50, c.startY, c.baseA + 50, c.startY]);
    expect([s.stam, s.astam, s.pLine, s.aLine], [c.stamMax, c.stamMax, c.lineHp, c.lineHp]);
    expect([s.round, s.rt, s.cross, s.last], [1, 0, false, '']);
  });

  test('steer clamps; pulling climbs and tires the arm, letting go sinks and rests it', () {
    final r = PipaRules();
    var s = r.init(cfgJson(c, {'windMax': 0}), 1);
    s = r.apply(s, const PipaAction.steer(-50));
    expect(s.tx, c.margin);
    s = r.apply(s, const PipaAction.pull(true));
    s = r.apply(s, const PipaAction.tick(10));
    expect(s.py, c.startY + 10 * c.climb);
    expect(s.stam, c.stamMax - 10 * c.drain);
    s = r.apply(s, const PipaAction.pull(false));
    s = r.apply(s, const PipaAction.tick(5));
    expect(s.py, c.startY + 10 * c.climb - 5 * c.sink);
    expect(s.stam, c.stamMax - 10 * c.drain + 5 * c.regen);
  });

  test('crossing is a strict intersection of the two lines', () {
    expect(pipaCrossed(c, 250, 500, 750, 500), isFalse);
    expect(pipaCrossed(c, 600, 500, 400, 500), isTrue);
    expect(pipaCrossed(c, 500, 500, 500, 500), isFalse);
  });

  test('an idle player loses; rounds without a cut are draws up to max_rounds', () {
    final r = PipaRules();
    var s = r.start(PipaConfig.fromTuning(tuning.minigames.pipa, 4), 31);
    while (!s.over) {
      s = r.apply(s, const PipaAction.tick(60));
    }
    expect(r.result(s)!.toJson(), {'winner': 'ai', 'stars': 0, 'score': 0, 'pWins': 0, 'aWins': c.winsNeeded});
    final r2 = PipaRules();
    var d = r2.init(cfgJson(c, {'roundTicks': 50, 'maxRounds': 3}), 2);
    while (!d.over) {
      d = r2.apply(d, const PipaAction.tick(7));
    }
    expect([d.round, d.last, d.pWins, d.aWins], [3, 'draw', 0, 0]);
    expect(r2.result(d)!.winner, 'draw');
    expect(() => r2.apply(d, const PipaAction.tick(1)), throwsA(isA<IllegalAction>()));
  });

  test('actions round-trip through JSON', () {
    final r = PipaRules();
    for (final a in const [PipaAction.steer(120), PipaAction.pull(true), PipaAction.tick(3), PipaAction.timeout()]) {
      expect(r.actionFromJson(a.toJson()), a);
    }
    expect(r.aiAction(r.start(c, 1), 3, Prng(1)), const PipaAction.tick(1));
  });

  final vectors = File('$repoRoot/vectors/pipa.json').existsSync();
  test(
    'vectors/pipa.json',
    () => expect(checkVectors(PipaRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/pipa.json') ? 'pending in parity.yaml' : false,
  );
}
