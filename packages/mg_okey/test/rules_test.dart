import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_okey/mg_okey.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

Map<String, Object?> cfg(int level) => {
  'aiErrorPct': [40, 25, 12, 5, 0],
  'aiPlan': [0, 0, 1, 1, 1],
  'takeGain': 8,
  'level': level,
};

/// Tile of colour c (0 red, 1 blue, 2 black, 3 yellow), number n, copy 0 or 1.
int tl(int c, int n, [int copy = 0]) => c * 13 + n - 1 + copy * 52;
const ok = 3 * 13 + 12; // yellow 13 is the okey in these hand tests
final w1 = tl(3, 13), w2 = tl(3, 13, 1);

void main() {
  test('deal 15 to the starter and 14 to the rest, 48 in the pile, the indicator sets the okey', () {
    for (final seed in [1, 2, 3, 99]) {
      final s = OkeyRules().init(cfg(3), seed);
      expect(s.racks[s.turn].length, 15);
      expect(s.racks.fold<int>(0, (a, r) => a + r.length), 57);
      expect(s.stock.length, 48);
      expect(okeyKind(s.indicator), isNot(okeyFake));
      expect(s.phase, 'discard');
      final all = [...s.racks.expand((r) => r), ...s.stock, s.indicator]..sort();
      expect(all, [for (var i = 0; i < 106; i++) i]);
    }
    expect(okeyOf(tl(0, 5)), tl(0, 6));
    expect(okeyOf(tl(2, 13, 1)), tl(2, 1));
  });

  test('runs, groups, wilds, false joker; 13 does not lead to 1; seven pairs', () {
    expect(okeyCover([tl(0, 1), tl(0, 2), tl(0, 3)], ok), 3);
    expect(okeyCover([tl(0, 12), tl(0, 13), tl(0, 1)], ok), 0);
    expect(okeyCover([tl(0, 7), tl(1, 7), tl(2, 7), tl(3, 7)], ok), 4);
    expect(okeyCover([tl(0, 7), tl(0, 7, 1), tl(2, 7)], ok), 0);
    expect(okeyCover([tl(0, 7), w1, tl(2, 7)], ok), 3);
    expect(okeyCover([tl(1, 4), w1, tl(1, 6), tl(1, 7)], ok), 4);
    expect(okeyCover([tl(3, 11), tl(3, 12), 104], ok), 3);
    expect(okeyCover([tl(0, 11), tl(0, 12), 104], ok), 0);
    final hand = [
      tl(0, 1), tl(0, 2), tl(0, 3), tl(0, 4), //
      tl(1, 9), tl(2, 9), tl(3, 9), tl(2, 10), tl(2, 11), tl(2, 12), tl(1, 5), tl(1, 6), w1, w2,
    ];
    expect(okeyWins(hand, ok), 'set');
    expect(okeyWins([...hand.sublist(0, 13), tl(3, 1)], ok), '');
    final p = [
      for (var n = 1; n <= 6; n++) ...[tl(0, n), tl(0, n, 1)],
    ];
    expect(okeyPairs([...p, tl(1, 1), w1], ok), isTrue);
    expect(okeyPairs([...p, tl(1, 1), tl(1, 2)], ok), isFalse);
  });

  test('take on the left, finish ends the game; an empty pile ends the round', () {
    final r = OkeyRules();
    final s0 = r.init(cfg(3), 7);
    final hand = [
      tl(0, 1), tl(0, 2), tl(0, 3), tl(0, 4), //
      tl(1, 9), tl(2, 9), tl(3, 9), tl(2, 10), tl(2, 11), tl(2, 12), tl(1, 5), tl(1, 6), tl(1, 7), tl(3, 1),
    ];
    final s = s0.copyWith(
      okey: ok,
      turn: 0,
      phase: 'draw',
      racks: [hand, const [], const [], const []],
      piles: [
        const [],
        const [],
        const [],
        [tl(1, 8)],
      ],
    );
    expect(r.legalActions(s), const [OkeyAction('player', 'draw'), OkeyAction('player', 'take')]);
    final took = r.apply(s, const OkeyAction('player', 'take'));
    final legal = r.legalActions(took);
    expect(legal.first, OkeyAction('player', 'finish', tl(3, 1)));
    final end = r.apply(took, legal.first);
    expect(r.result(end)!.toJson(), {
      'winner': 'player',
      'stars': 3,
      'score': 300,
      'seat': 0,
      'how': 'set',
      'cover': 14,
    });

    final last = s0.copyWith(turn: 0, phase: 'discard', stock: const []);
    final out = r.apply(last, OkeyAction('player', 'discard', last.racks[0].first));
    expect([out.over, out.how, out.winner, r.result(out)!.winner], [true, 'stock', -1, 'draw']);
  });

  test('games end at every level', () {
    for (final level in [1, 3, 5]) {
      final r = OkeyRules();
      var s = r.init(cfg(level), level * 11);
      final ai = aiPrng(level * 11);
      var n = 0;
      while (!s.over && n < 400) {
        s = r.apply(s, r.aiAction(s, s.turn == 0 ? 5 : level, ai));
        n++;
      }
      expect(s.over, isTrue);
    }
  });

  test('rack layout: keep, move by swap, sort runs and groups', () {
    final a = okeySyncSlots(const [], [5, 9, 20], 12);
    expect(a.sublist(0, 4), [5, 9, 20, -1]);
    final b = okeyMoveTile(a, 5, 13);
    expect([b[0], b[13]], [-1, 5]);
    expect(okeySyncSlots(b, [9, 20, 33], 12)[0], 33);
    final rack = [tl(1, 4), tl(0, 2), tl(0, 3), tl(0, 1), tl(1, 5), w1, tl(2, 4)];
    expect(okeySortSlots(rack, ok, runs: true, cols: 12).sublist(0, 10), [
      tl(0, 1), tl(0, 2), tl(0, 3), -1, tl(1, 4), tl(1, 5), -1, tl(2, 4), -1, w1, //
    ]);
    expect(okeySortSlots(rack, ok, runs: false, cols: 12).sublist(0, 9), [
      tl(1, 4), tl(2, 4), -1, tl(0, 1), tl(0, 2), tl(0, 3), tl(1, 5), -1, w1, //
    ]);
  });

  final vectors = File('$repoRoot/vectors/okey.json').existsSync();
  test(
    'vectors/okey.json',
    () => expect(checkVectors(OkeyRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/okey.json') ? 'pending in parity.yaml' : false,
  );
}
