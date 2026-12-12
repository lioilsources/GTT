import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_nard/mg_nard.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'maxTurns': 200,
  'aiErrorPct': [40, 25, 12, 5, 0],
  'aiReplies': [0, 0, 0, 3, 5],
  'aiWeights': [4, 6, 10, 6, 12, 3, 8],
  'starPips': [60, 25],
};

void main() {
  test('the start: 167 pips each', () {
    final s = NardRules().init(cfg, 1);
    expect([pips(s.men[0]), pips(s.men[1])], [167, 167]);
  });

  test('a man on the bar enters first, a point of two rivals is closed', () {
    final r = NardRules();
    final base = r.init(cfg, 1);
    final me = List.filled(25, 0)..[nardBar] = 1;
    me[5] = 14;
    final foe = List.filled(25, 0)
      ..[5] = 2
      ..[0] = 13;
    // The rival's point 5 is the player's 18 = the bar − 6; its point 0 is the player's 23 = the bar − 1.
    NardState roll(int a, int b) => base.copyWith(men: [me, foe], turn: 0, dice: [a, b], left: [a, b]);
    expect(r.legalActions(roll(6, 1)), [const NardAction.pass('player')]);
    expect(r.legalActions(roll(6, 2)), [const NardAction.move('player', nardBar, 2)]);
  });

  test('a single rival man goes to the bar', () {
    final r = NardRules();
    final base = r.init(cfg, 1);
    final me = [...nardStart];
    final foe = [...nardStart]
      ..[23] = 1
      ..[22] = 1;
    final s = base.copyWith(men: [me, foe], turn: 0, dice: [5, 2], left: [5, 2]);
    final n = r.apply(s, const NardAction.move('player', 5, 5));
    expect([n.men[1][nardBar], n.men[1][23], n.men[0][0]], [1, 0, 1]);
  });

  final vectors = File('$repoRoot/vectors/nard.json').existsSync();
  test(
    'vectors/nard.json',
    () => expect(checkVectors(NardRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/nard.json') ? 'pending in parity.yaml' : false,
  );
}
