import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_mahjong/mg_mahjong.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

Map<String, Object?> cfg({List<int> err = const [40, 25, 12, 5, 0]}) => {
  'aiErrorPct': err,
  'claimGain': 8,
  'bigFan': 3,
};

/// Tile of kind k, copy 0–3. Kinds: 0–8 dots, 9–17 bamboo, 18–26 characters, 27–30 winds, 31–33 dragons.
int tl(int k, [int copy = 0]) => k * 4 + copy;
List<int> run(int k) => [tl(k), tl(k + 1), tl(k + 2)];
List<int> three(int k) => [tl(k), tl(k, 1), tl(k, 2)];
List<int> pair(int k) => [tl(k), tl(k, 1)];
List<int> srt(List<int> x) => List<int>.of(x)..sort();

void main() {
  final r = MahjongRules();
  final s0 = r.init(cfg(), 1);
  MahjongState empty() => s0.copyWith(
    hands: [const [], const [], const [], const []],
    melds: [const [], const [], const [], const []],
    discards: [const [], const [], const [], const []],
    asked: const [],
    last: -1,
    from: -1,
  );

  test('deals 14 to the dealer and 13 to the rest, 83 in the wall', () {
    for (final seed in [1, 2, 3, 99]) {
      final s = r.init(cfg(), seed);
      expect(s.hands[s.dealer].length, 14);
      expect(s.hands.fold<int>(0, (a, h) => a + h.length), 53);
      expect(s.wall.length, 83);
      expect([s.turn, s.phase, s.fresh], [s.dealer, 'discard', true]);
      final all = [...s.hands.expand((h) => h), ...s.wall]..sort();
      expect(all, [for (var i = 0; i < 136; i++) i]);
    }
  });

  test('shape and winning hands: four sets and a pair, seven pairs, 9 does not lead to 1', () {
    final h = srt([...run(0), ...run(10), ...three(20), ...three(31), ...pair(27)]);
    expect(mahjongShape(h), 14);
    expect(mahjongWins(h, 0), isTrue);
    expect(mahjongWins(srt([...run(0), ...three(20), ...pair(27)]), 2), isTrue);
    final seven = srt([
      for (final k in [0, 3, 9, 12, 20, 27, 33]) ...pair(k),
    ]);
    expect(mahjongWins(seven, 0), isTrue);
    expect(mahjongWins(seven, 1), isFalse);
    // 8-9-1 of dots is no run.
    expect(mahjongShape([tl(7), tl(8), tl(9)]), 0);
    expect(mahjongShape(srt([...run(6), tl(8, 1), tl(8, 2)])), 5);
    // Honours never make runs.
    expect(mahjongShape([tl(27), tl(28), tl(29)]), 0);
  });

  test('fan: self-drawn, concealed, all pungs, flushes, dragons and winds', () {
    // Pure dots, chows: 1 + self + concealed + 6.
    final pure = srt([...run(0), ...run(3), ...run(6), ...three(1), ...pair(4)]);
    expect(mahjongWins(pure, 0), isTrue);
    expect(mahjongFan(pure, const [], 0, 0, true), 1 + 1 + 1 + 6);
    // Half flush with pungs of red dragon and east, dealer seat 0 sits east.
    final half = srt([...three(9), ...three(12), ...three(31), ...three(27), ...pair(15)]);
    expect(mahjongFan(half, const [], 0, 0, false), 1 + 1 + 3 + 3 + 1 + 1 + 1);
    // An exposed chow costs the concealed and all-pungs fan.
    expect(
      mahjongFan(
        srt([...three(12), ...three(31), ...three(27), ...pair(15)]),
        [MahjongMeld('chow', run(9))],
        0,
        0,
        false,
      ),
      1 + 3 + 1 + 1 + 1,
    );
    final seven = srt([
      for (final k in [0, 3, 9, 12, 20, 27, 33]) ...pair(k),
    ]);
    expect(mahjongFan(seven, const [], 1, 0, true), 1 + 1 + 1 + 4);
  });

  test('a discard asks the win first, then pung, then the chow of the next seat; pass draws for the next seat', () {
    final s = empty().copyWith(
      turn: 0,
      phase: 'discard',
      fresh: false,
      hands: [
        srt([tl(2, 3), tl(30), tl(30, 1), tl(30, 2)]),
        srt([tl(0), tl(1), tl(9), tl(9, 1), tl(9, 2)]),
        srt([tl(2), tl(2, 1), tl(20)]),
        srt([...run(3), ...run(12), ...three(20), ...three(31), tl(2, 2)]),
      ],
      wall: [tl(33), tl(33, 1)],
    );
    final n = r.apply(s, MahjongAction('player', 'discard', tile: tl(2, 3)));
    expect(
      [n.phase, n.asked, n.last, n.from],
      [
        'claim',
        [3, 2, 1],
        tl(2, 3),
        0,
      ],
    );
    expect(r.legalActions(n), const [MahjongAction('ai', 'win'), MahjongAction('ai', 'pass')]);
    final p = r.apply(n, const MahjongAction('ai', 'pass'));
    expect(r.legalActions(p).map((a) => a.op), ['pung', 'pass']);
    final q = r.apply(p, const MahjongAction('ai', 'pass'));
    expect(r.legalActions(q), const [MahjongAction('ai', 'chow', low: 0), MahjongAction('ai', 'pass')]);
    final c = r.apply(q, const MahjongAction('ai', 'chow', low: 0));
    expect(
      [c.turn, c.phase, c.fresh, c.melds[1], c.discards[0]],
      [
        1,
        'discard',
        false,
        [
          MahjongMeld('chow', [tl(0), tl(1), tl(2, 3)]),
        ],
        <int>[],
      ],
    );
    final d = r.apply(q, const MahjongAction('ai', 'pass'));
    expect([d.turn, d.phase, d.fresh, d.hands[1].contains(tl(33)), d.wall.length], [1, 'discard', true, true, 1]);
    final w = r.apply(n, const MahjongAction('ai', 'win'));
    expect([w.over, w.winner, w.how, r.result(w)!.winner], [true, 3, 'discard', 'ai']);
  });

  test('kongs: concealed and added take a replacement from the wall; no kong on an empty wall', () {
    final s = empty().copyWith(
      turn: 0,
      phase: 'discard',
      fresh: true,
      hands: [
        srt([...three(5), tl(5, 3), tl(9, 3), tl(20)]),
        const [],
        const [],
        const [],
      ],
      melds: [
        [MahjongMeld('pung', three(9))],
        const [],
        const [],
        const [],
      ],
      wall: [tl(33), tl(32)],
    );
    final ops = r.legalActions(s).where((a) => a.op == 'kong').toList();
    expect(ops, [MahjongAction('player', 'kong', tile: tl(5)), MahjongAction('player', 'kong', tile: tl(9, 3))]);
    final c = r.apply(s, ops[0]);
    expect(
      [c.melds[0][1], c.hands[0], c.fresh],
      [
        MahjongMeld('ckong', [...three(5), tl(5, 3)]),
        srt([tl(9, 3), tl(20), tl(33)]),
        true,
      ],
    );
    final a = r.apply(c, MahjongAction('player', 'kong', tile: tl(9, 3)));
    expect(
      [a.melds[0][0], a.hands[0], a.wall],
      [
        MahjongMeld('kong', [...three(9), tl(9, 3)]),
        srt([tl(20), tl(33), tl(32)]),
        <int>[],
      ],
    );
    expect(r.legalActions(a).any((x) => x.op == 'kong'), isFalse);
  });

  test('the wall running out ends in a draw; timeout compares shapes', () {
    final s = empty().copyWith(
      turn: 1,
      phase: 'discard',
      fresh: false,
      hands: [
        three(0),
        [tl(30)],
        const [],
        const [],
      ],
      wall: const [],
    );
    final n = r.apply(s, MahjongAction('ai', 'discard', tile: tl(30)));
    expect([n.over, n.how, r.result(n)!.winner, r.result(n)!.stars], [true, 'wall', 'draw', 1]);
    final t = r.apply(s, const MahjongAction.timeout());
    expect([r.result(t)!.winner, r.result(t)!.stars, r.result(t)!.shape], ['player', 1, 3]);
  });

  test('AI: discards the least useful tile', () {
    final s = empty().copyWith(
      turn: 1,
      phase: 'discard',
      fresh: true,
      hands: [
        const [],
        srt([...run(0), ...run(10), ...three(20), ...three(31), tl(27), tl(33)]),
        const [],
        const [],
      ],
      wall: [tl(5)],
    );
    final ar = MahjongRules()..init(cfg(err: const [0, 0, 0, 0, 0]), 1);
    expect(ar.aiAction(s, 3, aiPrng(1)), MahjongAction('ai', 'discard', tile: tl(27)));
    expect(
      mahjongHandValue([
        for (final x in s.hands[1])
          if (x != tl(27)) x,
      ], 0),
      greaterThan(
        mahjongHandValue([
          for (final x in s.hands[1])
            if (x != tl(0)) x,
        ], 0),
      ),
    );
  });

  test('actions round-trip through JSON; a claim kong has no tile', () {
    for (final a in [
      const MahjongAction('ai', 'kong'),
      const MahjongAction('player', 'kong', tile: 20),
      const MahjongAction('player', 'discard', tile: 7),
      const MahjongAction('ai', 'chow', low: 3),
      const MahjongAction('player', 'pass'),
      const MahjongAction.timeout(),
    ]) {
      expect(r.actionFromJson(a.toJson()), a);
    }
    expect(const MahjongAction('ai', 'kong').toJson(), {'by': 'ai', 'op': 'kong'});
  });

  test('games end at every level', () {
    for (final level in [1, 3, 5]) {
      final g = MahjongRules();
      var s = g.init(cfg(), level * 11);
      final ai = aiPrng(level * 11);
      var n = 0;
      while (!s.over && n < 2000) {
        s = g.apply(s, g.aiAction(s, g.actor(s) == 0 ? 5 : level, ai));
        n++;
      }
      expect(s.over, isTrue);
      expect(g.result(s), isNotNull);
    }
  });

  final vectors = File('$repoRoot/vectors/mahjong.json').existsSync();
  test(
    'vectors/mahjong.json',
    () => expect(checkVectors(MahjongRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/mahjong.json') ? 'pending in parity.yaml' : false,
  );
}
