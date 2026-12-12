import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_scopa/mg_scopa.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'target': 11,
  'maxDeals': 9,
  'aiErrorPct': [40, 25, 12, 5, 0],
  'aiSamples': [4, 8, 16, 24, 32],
  'aiDepth': [1, 2, 2, 4, 6],
  'aiWeights': [6, 10, 80, 4, 100],
  'starMargins': [6, 3],
};

int k(int v, int suit) => suit * 10 + v - 1;

ScopaState at(ScopaState s, List<int> me, List<int> ai, List<int> table, {int turn = 0}) =>
    s.copyWith(hands: [me, ai], table: table, turn: turn, first: turn);

void main() {
  test('captures: a single card of the same value goes before sums', () {
    final table = [k(7, 0), k(3, 1), k(4, 2), k(2, 3), k(5, 0)];
    expect(captures(table, k(7, 3)), [
      [k(7, 0)],
    ]);
    expect(captures(table.sublist(1), k(7, 3)), [
      [k(3, 1), k(4, 2)],
      [k(2, 3), k(5, 0)],
    ]);
    expect(captures([k(9, 0)], k(8, 1)), isEmpty);
  });

  test('primiera needs all four suits', () {
    expect(primiera([k(7, 0), k(7, 1), k(7, 2), k(7, 3)]), 84);
    expect(primiera([k(7, 0), k(7, 1), k(7, 2), k(6, 2)]), 0);
  });

  test('the last card of the table is a scopa', () {
    final r = ScopaRules();
    final s = at(r.init(cfg, 1), [k(5, 0), k(1, 0), k(2, 0)], [k(1, 1), k(2, 1), k(3, 1)], [k(2, 3), k(3, 3)]);
    final n = r.apply(s, ScopaAction.play('player', k(5, 0), [k(2, 3), k(3, 3)]));
    expect(
      [n.move.scopa, n.scope, n.table, n.taker],
      [
        true,
        [1, 0],
        <int>[],
        0,
      ],
    );
  });

  test('the AI does not look into the hand of the player or the deck', () {
    final r = ScopaRules();
    final s = r.init(cfg, 1).copyWith(turn: 1, first: 1);
    final unseen = [...s.hands[0], ...s.deck].reversed.toList();
    final other = s.copyWith(hands: [unseen.sublist(0, 3), s.hands[1]], deck: unseen.sublist(3));
    for (var i = 1; i < 20; i++) {
      expect(r.aiAction(other, 5, aiPrng(i)), r.aiAction(s, 5, aiPrng(i)));
    }
  });

  final vectors = File('$repoRoot/vectors/scopa.json').existsSync();
  test(
    'vectors/scopa.json',
    () => expect(checkVectors(ScopaRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/scopa.json') ? 'pending in parity.yaml' : false,
  );
}
