import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_loteria/mg_loteria.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = LoteriaConfig(rivals: 3, rounds: 3, aiMissPct: [40, 25, 14, 7, 3], starWins: 3);

void main() {
  final r = LoteriaRules();
  final s0 = r.start(cfg, 7);

  test('deals 16 different cards to every seat and calls the first card', () {
    expect(s0.boards.length, 4);
    for (final b in s0.boards) {
      expect(b.toSet().length, 16);
    }
    expect([...s0.deck]..sort(), List.generate(54, (i) => i));
    expect([s0.called, s0.round, s0.phase, s0.winner], [1, 1, 'play', -1]);
  });

  test('shapes: rows, columns, diagonals, corners, middle and corner squares', () {
    int m(List<int> c) => c.fold(0, (a, i) => a | (1 << i));
    expect(loteriaShapes.length, 16);
    expect(shapeOf(m([0, 1, 2, 3])), 0);
    expect(shapeOf(m([3, 6, 9, 12])), 9);
    expect(shapeOf(m([0, 3, 12, 15])), 10);
    expect(shapeOf(m([5, 6, 9, 10])), 11);
    expect(shapeOf(m([10, 11, 14, 15])), 15);
    expect(shapeOf(m([0, 1, 2, 7])), -1);
  });

  test('a bean only on the caller\'s card; a wrong cell is a mistake, an old card nothing', () {
    final wrong = s0.boards[0].indexWhere((c) => c != s0.current);
    final f = r.apply(s0, LoteriaAction.mark(wrong));
    expect([f.fouls, f.marks[0]], [1, 0]);
    final card = s0.boards[0][0];
    final old = s0.copyWith(deck: [card, ...s0.deck.where((c) => c != card)], called: 2);
    expect(r.apply(old, const LoteriaAction.mark(0)).toJson(), old.toJson());
    final now = s0.copyWith(deck: [card, ...s0.deck.where((c) => c != card)]);
    final b = r.apply(now, const LoteriaAction.mark(0));
    expect([b.marks[0], b.beans], [1, 1]);
  });

  test('¡Lotería! with a full shape wins the round, else it is a mistake; the lowest NPC wins ties', () {
    expect(r.apply(s0, const LoteriaAction.loteria()).fouls, 1);
    final w = r.apply(s0.copyWith(marks: [15, 0, 0, 0]), const LoteriaAction.loteria());
    expect(
      [w.phase, w.winner, w.shape, w.wins],
      [
        'score',
        0,
        0,
        [1, 0, 0, 0],
      ],
    );
    final card = s0.current;
    final boards = [
      s0.boards[0],
      for (final b in s0.boards.skip(1)) [card, ...b.where((c) => c != card)].sublist(0, 16),
    ];
    final n = r.apply(s0.copyWith(boards: boards, marks: [0, 14, 14, 0]), const LoteriaAction.call([true, true, true]));
    expect(
      [n.winner, n.wins],
      [
        1,
        [0, 1, 0, 0],
      ],
    );
    final next = r.apply(n, const LoteriaAction.next());
    expect(
      [next.round, next.phase, next.marks, next.called],
      [
        2,
        'play',
        [0, 0, 0, 0],
        1,
      ],
    );
  });

  test('stars: a sweep 3, a win 2, a shared top with a round 1', () {
    final end = s0.copyWith(over: true);
    expect(r.result(end.copyWith(wins: [3, 0, 0, 0], beans: 9))!.toJson(), {
      'winner': 'player',
      'stars': 3,
      'score': 39,
      'wins': [3, 0, 0, 0],
    });
    expect(r.result(end.copyWith(wins: [2, 1, 0, 0]))!.stars, 2);
    expect(r.result(end.copyWith(wins: [1, 1, 1, 0]))!.stars, 1);
    expect(r.result(end.copyWith(wins: [0, 2, 1, 0]))!.winner, 'ai');
  });

  test('the AI does not look at the board of the player', () {
    final other = s0.copyWith(boards: [s0.boards[0].reversed.toList(), ...s0.boards.skip(1)], marks: [5, 0, 0, 0]);
    for (var i = 1; i < 30; i++) {
      expect(r.aiAction(other, 3, aiPrng(i)), r.aiAction(s0, 3, aiPrng(i)));
    }
  });

  final vectors = File('$repoRoot/vectors/loteria.json').existsSync();
  test(
    'vectors/loteria.json',
    () => expect(checkVectors(LoteriaRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/loteria.json') ? 'pending in parity.yaml' : false,
  );
}
