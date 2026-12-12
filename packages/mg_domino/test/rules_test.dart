import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_domino/mg_domino.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'hand': 10,
  'target': 100,
  'maxDeals': 8,
  'aiErrorPct': [40, 25, 12, 5, 0],
  'partnerErrorPct': 5,
  'starMargins': [90, 45],
};

void main() {
  int t(int a, int b) => dominoTiles.indexWhere((x) => x[0] == (a < b ? a : b) && x[1] == (a < b ? b : a));

  test('deal: ten different tiles of the 55 to each seat', () {
    final s = DominoRules().init(cfg, 1);
    expect(dominoTiles.length, 55);
    expect([for (final h in s.hands) h.length], [10, 10, 10, 10]);
    expect({for (final h in s.hands) ...h}.length, 40);
    expect(s.turn, s.starter);
  });

  test('tiles join on either end; a pass only without a fitting tile', () {
    final r = DominoRules();
    final b = r.init(cfg, 1);
    final s = b.copyWith(
      turn: 0,
      line: [
        [5, 2],
      ],
      hands: [
        [t(3, 5), t(0, 1), t(2, 5)],
        [t(2, 9)],
        [t(1, 1)],
        [t(8, 8)],
      ],
    );
    expect(r.legalActions(s), [
      DominoAction.play('player', t(3, 5), 'l'),
      DominoAction.play('player', t(2, 5), 'l'),
      DominoAction.play('player', t(2, 5), 'r'),
    ]);
    expect(() => r.apply(s, const DominoAction.pass('player')), throwsA(isA<IllegalAction>()));
    final n = r.apply(s, DominoAction.play('player', t(3, 5), 'l'));
    expect(n.line, [
      [3, 5],
      [5, 2],
    ]);
    expect(
      [n.first, n.turn, r.ends(n)],
      [
        1,
        1,
        [3, 2],
      ],
    );
  });

  test('a blocked deal goes to the lightest hand, a tie between the pairs scores nothing', () {
    final r = DominoRules();
    final b = r.init(cfg, 1);
    DominoLast block(int second) => r
        .apply(
          b.copyWith(
            turn: 0,
            line: [
              [4, 2],
            ],
            hands: [
              [t(2, 4), second],
              [t(0, 1)],
              [t(7, 7)],
              [t(8, 8)],
            ],
          ),
          DominoAction.play('player', t(2, 4), 'r'),
        )
        .last;
    expect([block(t(9, 9)).how, block(t(9, 9)).team, block(t(9, 9)).points], ['block', 1, 32]);
    expect([block(t(0, 1)).team, block(t(0, 1)).points], [-1, 0]);
  });

  test('the line fits together and never overlaps', () {
    final r = DominoRules();
    for (var seed = 1; seed <= 8; seed++) {
      final ai = aiPrng(seed);
      var s = r.init(cfg, seed);
      while (s.phase != 'score') {
        s = r.apply(s, r.choose(s, 3, ai));
      }
      for (final w in [13, 18]) {
        final used = <(double, double)>{};
        final p = layoutLine(s.line, s.first, w);
        for (final x in p) {
          for (var i = 0.0; i < x.width; i += 0.5) {
            for (var j = 0.0; j < x.height; j += 0.5) {
              used.add((x.x + i, x.y + j));
            }
          }
        }
        expect(used.length, p.length * 8);
      }
    }
  });

  final vectors = File('$repoRoot/vectors/domino.json').existsSync();
  test(
    'vectors/domino.json',
    () => expect(checkVectors(DominoRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/domino.json') ? 'pending in parity.yaml' : false,
  );
}
