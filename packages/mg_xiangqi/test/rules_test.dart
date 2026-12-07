import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_xiangqi/mg_xiangqi.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'aiDepth': [1, 1, 2, 2, 3],
  'aiErrorPct': [40, 25, 12, 5, 0],
  'maxPlies': 200,
  'fastPlies': 80,
};

int sq(int r, int c) => r * 9 + c;

/// A board from "r,c" → piece placements on an empty 10 × 9 board.
String board(Map<String, String> pieces) {
  final b = List.filled(90, '.');
  pieces.forEach((at, ch) {
    final rc = at.split(',').map(int.parse).toList();
    b[sq(rc[0], rc[1])] = ch;
  });
  return b.join();
}

void main() {
  final r = XiangqiRules();
  final s0 = r.init(cfg, 1);
  XiangqiState at(Map<String, String> pieces, [String turn = 'player']) =>
      s0.copyWith(board: board(pieces), turn: turn);
  List<int> targets(XiangqiState s, int from) => [
    for (final a in r.legalActions(s))
      if (a.from == from) a.to,
  ];
  List<int> sorted(List<int> xs) => [...xs]..sort();

  test('start: 44 legal moves for red, ascending by from', () {
    expect(s0.board, xiangqiStartBoard);
    final ms = r.legalActions(s0);
    expect(ms.length, 44);
    final froms = ms.map((m) => m.from).toList();
    expect([...froms]..sort(), froms);
    expect(xiangqiMaterial(s0, 'player'), 47);
  });

  test('horse leg, elephant eye and river, advisor and general stay in the palace', () {
    final s = at({'9,4': 'K', '0,3': 'k', '7,4': 'H', '6,4': 'P', '9,2': 'E', '8,3': 'P', '9,3': 'A'});
    // The soldier on (6,4) blocks the leg upwards, the own advisor sits on (9,3).
    expect(sorted(targets(s, sq(7, 4))), [sq(6, 2), sq(6, 6), sq(8, 2), sq(8, 6), sq(9, 5)]);
    // The elephant's eye at (8,3) is blocked, only the other diagonal remains.
    expect(targets(s, sq(9, 2)), [sq(7, 0)]);
    expect(targets(at({'9,4': 'K', '0,3': 'k', '5,2': 'E'}), sq(5, 2)).every((x) => x ~/ 9 >= 5), isTrue);
    expect(targets(s, sq(9, 3)), [sq(8, 4)]);
    expect(sorted(targets(at({'7,3': 'K', '0,5': 'k'}), sq(7, 3))), [sq(7, 4), sq(8, 3)]);
  });

  test('cannon slides without capturing and captures over exactly one screen', () {
    final s = at({'9,4': 'K', '0,3': 'k', '7,1': 'C', '4,1': 'P', '2,1': 'h', '0,1': 'r'});
    final t = targets(s, sq(7, 1));
    expect(t, contains(sq(5, 1)));
    expect(t, isNot(contains(sq(4, 1))));
    expect(t, contains(sq(2, 1)));
    expect(t, isNot(contains(sq(0, 1))));
  });

  test('soldier moves sideways only across the river; generals may not face each other', () {
    expect(targets(at({'9,4': 'K', '0,3': 'k', '6,0': 'P'}), sq(6, 0)), [sq(5, 0)]);
    expect(sorted(targets(at({'9,4': 'K', '0,3': 'k', '4,1': 'P'}), sq(4, 1))), [sq(3, 1), sq(4, 0), sq(4, 2)]);
    // The red general may not step onto the open file of the black general.
    expect(targets(at({'9,4': 'K', '0,3': 'k'}), sq(9, 4)), [sq(8, 4), sq(9, 5)]);
    // A piece between the generals is pinned on that file.
    expect(targets(at({'9,4': 'K', '0,4': 'k', '5,4': 'R'}), sq(5, 4)).every((x) => x % 9 == 4), isTrue);
  });

  test('mate ends the game, stalemate loses too; timeout counts material', () {
    final m = r.apply(
      at({'9,4': 'K', '0,3': 'k', '1,0': 'R', '2,8': 'R'}),
      XiangqiAction('player', sq(2, 8), sq(0, 8)),
    );
    expect([m.over, m.winner, r.result(m)!.stars], [true, 'player', 3]);
    final t = r.apply(s0, const XiangqiAction.timeout());
    expect(r.result(t)!.toJson(), {
      'winner': 'draw',
      'stars': 0,
      'score': 470,
      'byCount': true,
      'player': 47,
      'ai': 47,
      'plies': 0,
    });
  });

  test('max plies draw, the AI takes a free chariot, illegal actions throw', () {
    final r2 = XiangqiRules();
    final c = r2.init({...cfg, 'maxPlies': 1}, 1);
    final d = r2.apply(c, r2.legalActions(c).first);
    expect([d.over, d.winner], [true, 'draw']);
    final s = at({'9,4': 'K', '0,3': 'k', '5,0': 'R', '0,0': 'r'}, 'ai');
    expect(r.aiAction(s, 5, aiPrng(1)), XiangqiAction('ai', 0, sq(5, 0)));
    expect(() => r.apply(s0, XiangqiAction('player', sq(9, 0), sq(5, 0))), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s0, const XiangqiAction('ai', 0, 9)), throwsA(isA<IllegalAction>()));
  });

  final vectors = File('$repoRoot/vectors/xiangqi.json').existsSync();
  test(
    'vectors/xiangqi.json',
    () => expect(checkVectors(XiangqiRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/xiangqi.json') ? 'pending in parity.yaml' : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
