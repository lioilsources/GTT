import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_yutnori/mg_yutnori.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'pieces': 4,
  'flatPct': 50,
  'maxTurns': 120,
  'aiErrorPct': [40, 25, 12, 5, 0],
  'aiDepth': [1, 1, 1, 2, 3],
  'aiWary': [0, 0, 1, 1, 1],
  'aiWeights': [10, 10, 6, 20],
  'starLead': [24, 12],
};

const h = yutHome, d = yutDone;

void main() {
  final r = YutnoriRules();
  final s0 = r.init(cfg, 1);
  YutnoriState at(List<int> me, List<int> foe, List<int> throws, {String phase = 'move'}) =>
      s0.copyWith(pieces: [me, foe], turn: 0, phase: phase, throws: throws);
  List<(int, int)> moves(YutnoriState s) => [
    for (final a in r.legalActions(s))
      if (a.op == 'move') (a.from, a.steps),
  ];

  test('starts with every piece at home and a throw', () {
    expect(s0.pieces, [
      [h, h, h, h],
      [h, h, h, h],
    ]);
    expect(s0.phase, 'throw');
    expect(s0.turns, 1);
    expect(r.legalActions(s0), [YutnoriAction.throwSticks(s0.turn == 1 ? 'ai' : 'player')]);
  });

  test('reads the sticks: flat ones count, none is mo, the marked one alone is back-do', () {
    expect(
      [
        [0, 1, 0, 0],
        [1, 0, 0, 0],
        [1, 1, 0, 0],
        [0, 1, 1, 1],
        [1, 1, 1, 1],
        [0, 0, 0, 0],
      ].map(yutThrowValue),
      [1, -1, 2, 3, 4, 5],
    );
    expect(yutThrowOdds(50).reduce((a, b) => a + b), 100000000);
  });

  test('routes: a stop on a corner takes the diagonal, a stop in the centre the short way home', () {
    expect(
      [yutDest(h, 5), yutDest(3, 4), yutDest(5, 3), yutDest(5, 4), yutDest(10, 3), yutDest(22, 3), yutDest(22, 4)],
      [5, 7, 22, 23, 22, 0, d],
    );
    expect([yutDest(19, 1), yutDest(0, 1)], [0, d]);
    expect([yutDest(1, -1), yutDest(0, -1), yutDest(22, -1), yutDest(25, -1), yutDest(27, -1)], [0, 19, 21, 10, 22]);
    expect(
      [yutStationXY(0), yutStationXY(5), yutStationXY(10), yutStationXY(15), yutStationXY(22)],
      [(100, 100), (100, 0), (0, 0), (0, 100), (50, 50)],
    );
    expect(yutRem.length, 29);
  });

  test('lists moves by value, home first; back-do never leaves home', () {
    expect(moves(at([h, 3, 3, d], [h, h, h, h], [2, -1])), [(h, 2), (3, 2), (3, -1)]);
  });

  test('pieces on one station move together and a landing sends the rival home with a throw more', () {
    final s = r.apply(at([3, 3, h, h], [5, 5, h, 1], [2, 1]), const YutnoriAction.move('player', 3, 2));
    expect(s.pieces, [
      [5, 5, h, h],
      [h, h, h, 1],
    ]);
    expect(
      [s.phase, s.throws, s.captured],
      [
        'throw',
        [1],
        2,
      ],
    );
  });

  test('a back-do with a piece on the board waits; the last piece home wins', () {
    final s = r.apply(at([h, h, h, h], [3, h, h, h], [1, -1]), const YutnoriAction.move('player', h, 1));
    expect(
      [s.pieces[0], s.throws, s.turn],
      [
        [1, h, h, h],
        [-1],
        0,
      ],
    );
    final w = r.apply(at([d, d, d, 19], [h, 4, h, h], [3]), const YutnoriAction.move('player', 19, 3));
    expect(
      [w.over, r.result(w)!.winner, r.result(w)!.score],
      [
        true,
        'player',
        yutLeft([h, 4, h, h]),
      ],
    );
  });

  test('whole games end with the pieces accounted for', () {
    for (var seed = 1; seed <= 12; seed++) {
      var s = r.init(cfg, seed);
      final ai = aiPrng(seed), me = aiPrng(seed + 99);
      for (var i = 0; !s.over; i++) {
        expect(i, lessThan(120 * 12));
        final a = r.aiAction(s, s.turn == 0 ? 2 : 4, s.turn == 0 ? me : ai);
        s = r.apply(
          s,
          s.turn == 0 && a.by == 'ai'
              ? (a.op == 'throw'
                    ? const YutnoriAction.throwSticks('player')
                    : YutnoriAction.move('player', a.from, a.steps))
              : a,
        );
      }
      expect(r.result(s), isNotNull);
    }
  });

  final vectors = File('$repoRoot/vectors/yutnori.json').existsSync();
  test(
    'vectors/yutnori.json',
    () => expect(checkVectors(YutnoriRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/yutnori.json') ? 'pending in parity.yaml' : false,
  );
}
