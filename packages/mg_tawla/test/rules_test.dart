import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_tawla/mg_tawla.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'maxTurns': 240,
  'aiErrorPct': [40, 25, 12, 5, 0],
  'aiReplies': [0, 0, 0, 3, 5],
  'aiWeights': [4, 10, 12, 3],
  'starMen': [10, 5],
};

void main() {
  List<int> men(Map<int, int> m) => [for (var k = 0; k < 24; k++) m[k] ?? 0];

  test('the start: all fifteen men on the far point, 360 pips each', () {
    final s = TawlaRules().init(cfg, 1);
    expect([tawlaPips(s.men[0]), tawlaPips(s.men[1]), s.men[0][23], tawlaAcross(23)], [360, 360, 15, 11]);
  });

  test('the second man leaves the start only after the first has passed the rival start', () {
    final r = TawlaRules();
    final base = r.init(cfg, 1);
    TawlaState at(List<int> me) => base.copyWith(
      men: [
        me,
        men({23: 15}),
      ],
      turn: 0,
      dice: [5, 2],
      left: [5, 2],
    );
    expect(r.legalActions(at(men({23: 14, 14: 1}))), [
      const TawlaAction.move('player', 14, 5),
      const TawlaAction.move('player', 14, 2),
    ]);
    expect(r.legalActions(at(men({23: 14, 9: 1}))).length, 4);
  });

  test('one rival man holds a point; a sixth point in a row may not wall a man in', () {
    final r = TawlaRules();
    final base = r.init(cfg, 1);
    final held = base.copyWith(
      men: [
        men({23: 1, 0: 14}),
        men({5: 1, 0: 14}),
      ],
      turn: 0,
      dice: [6, 1],
      left: [6, 1],
    );
    expect(r.legalActions(held), [const TawlaAction.move('player', 23, 1)]);
    final me = men({5: 2, 6: 2, 7: 2, 8: 2, 9: 2, 12: 1, 0: 4});
    TawlaState wall(List<int> foe) => base.copyWith(men: [me, foe], turn: 0, dice: [2, 2], left: [2]);
    expect(r.legalActions(wall(men({23: 1, 1: 14}))).contains(const TawlaAction.move('player', 12, 2)), isFalse);
    expect(r.legalActions(wall(men({1: 15}))).contains(const TawlaAction.move('player', 12, 2)), isTrue);
  });

  final vectors = File('$repoRoot/vectors/tawla.json').existsSync();
  test(
    'vectors/tawla.json',
    () => expect(checkVectors(TawlaRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/tawla.json') ? 'pending in parity.yaml' : false,
  );
}
