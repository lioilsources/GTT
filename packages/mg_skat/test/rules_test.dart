import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_skat/mg_skat.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'deals': 6,
  'base': [9, 10, 11, 12, 24],
  'bidSuit': [54, 52, 50, 50, 50],
  'bidGrand': [80, 78, 76, 74, 74],
  'aiErrorPct': [50, 35, 22, 10, 0],
  'starMargins': [40, 15],
};

void main() {
  // Suits ♦ ♥ ♠ ♣ = 0–3, ranks 7 8 9 Q K 10 A J = 0–7.
  int k(int suit, int rank) => suit * 8 + rank;

  test('deal: 3 × 10 and two hidden cards, 120 points', () {
    final s = SkatRules().init(cfg, 1);
    expect([for (final h in s.hands) h.length, s.skat.length], [10, 10, 10, 2]);
    expect({for (final h in s.hands) ...h, ...s.skat}.length, 32);
    expect([for (var c = 0; c < 32; c++) pointsOf(c)].reduce((a, b) => a + b), 120);
  });

  test('jacks are the top trumps, the ten beats the king, other suits do not win', () {
    expect(beats(k(2, 7), k(1, 7), 1), isTrue);
    expect(beats(k(0, 7), k(1, 6), 1), isTrue);
    expect(beats(k(3, 5), k(3, 4), 1), isTrue);
    expect(beats(k(1, 0), k(3, 6), skatGrand), isFalse);
  });

  test('bids: only higher ones, grand ends it, all passes force the forehand', () {
    final r = SkatRules();
    final s = r.init(cfg, 1);
    final a = r.apply(s, const SkatAction.bid('player', 1));
    expect(r.legalActions(a), const [SkatAction.bid('ai', 0), SkatAction.bid('ai', 2)]);
    final g = r.apply(a, const SkatAction.bid('ai', 2));
    expect([g.solo, g.trump, g.phase, g.hands[1].length, g.forced], [1, skatGrand, 'discard', 12, false]);
    var f = s;
    for (final by in ['player', 'ai', 'ai']) {
      f = r.apply(f, SkatAction.bid(by, 0));
    }
    expect([f.solo, f.forced, f.phase], [0, true, 'trump']);
  });

  test('a suit must be followed and a jack belongs to the trumps', () {
    final r = SkatRules();
    final s = r
        .init(cfg, 1)
        .copyWith(
          phase: 'play',
          solo: 0,
          trump: 3,
          turn: 0,
          leader: 2,
          trick: [k(1, 0)],
          hands: [
            [k(1, 7), k(1, 6), k(2, 0)],
            const [],
            const [],
          ],
        );
    expect(r.legalCards(s), [k(1, 6)]);
    expect(r.legalCards(s.copyWith(trick: [k(3, 0)])), [k(1, 7)]);
    expect(r.legalCards(s.copyWith(trick: [k(0, 0)])).length, 3);
  });

  test('every deal of the AI has 120 card points', () {
    final r = SkatRules();
    for (var seed = 1; seed <= 8; seed++) {
      final ai = aiPrng(seed);
      var s = r.init(cfg, seed);
      while (!s.over) {
        if (s.phase == 'score') expect(s.points[0] + s.points[1], 120);
        s = r.apply(s, s.phase == 'score' ? const SkatAction.next() : r.choose(s, 4, ai));
      }
    }
  });

  final vectors = File('$repoRoot/vectors/skat.json').existsSync();
  test(
    'vectors/skat.json',
    () => expect(checkVectors(SkatRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/skat.json') ? 'pending in parity.yaml' : false,
  );
}
