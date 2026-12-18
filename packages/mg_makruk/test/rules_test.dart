import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_makruk/mg_makruk.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'aiDepth': [1, 1, 2, 2, 3],
  'aiErrorPct': [40, 25, 12, 5, 0],
  'quietLimit': 64,
  'barePlies': 32,
  'maxPlies': 200,
  'fastPlies': 70,
};

int sq(int r, int c) => r * 8 + c;

/// A board from "r,c" → piece placements on an empty 8 × 8 board.
String board(Map<String, String> pieces) {
  final b = List.filled(64, '.');
  pieces.forEach((at, ch) {
    final rc = at.split(',').map(int.parse).toList();
    b[sq(rc[0], rc[1])] = ch;
  });
  return b.join();
}

void main() {
  final r = MakrukRules();
  final s0 = r.init(cfg, 1);
  MakrukState at(Map<String, String> pieces, [String turn = 'player', int quiet = 0, int bare = 0]) =>
      s0.copyWith(board: board(pieces), turn: turn, quiet: quiet, bare: bare);
  List<int> targets(MakrukState s, int from) => [
    for (final a in r.legalActions(s))
      if (a.from == from) a.to,
  ]..sort();

  test('start: 23 legal moves, ascending by from; material 32 each', () {
    expect(s0.board, makrukStartBoard);
    final ms = r.legalActions(s0);
    expect(ms.length, 23);
    final froms = ms.map((m) => m.from).toList();
    expect([...froms]..sort(), froms);
    expect(makrukMaterial(s0, 'player'), 32);
    expect(makrukMaterial(s0, 'ai'), 32);
  });

  test('khon, met and ma move as in makruk', () {
    final s = at({'7,4': 'K', '0,3': 'k', '4,4': 'S', '4,1': 'M', '5,6': 'N'});
    expect(targets(s, sq(4, 4)), [sq(3, 3), sq(3, 4), sq(3, 5), sq(5, 3), sq(5, 5)]);
    expect(targets(s, sq(4, 1)), [sq(3, 0), sq(3, 2), sq(5, 0), sq(5, 2)]);
    expect(targets(s, sq(5, 6)), [sq(3, 5), sq(3, 7), sq(6, 4), sq(7, 5), sq(7, 7)]);
    expect(targets(at({'7,4': 'K', '0,3': 'k', '3,3': 's'}, 'ai'), sq(3, 3)), [
      sq(2, 2),
      sq(2, 4),
      sq(4, 2),
      sq(4, 3),
      sq(4, 4),
    ]);
  });

  test('bia captures diagonally, promotes to met on the third row, quiet resets', () {
    final s = at({'7,7': 'K', '0,0': 'k', '3,3': 'P', '2,4': 'r'}, 'player', 9);
    expect(targets(s, sq(3, 3)), [sq(2, 3), sq(2, 4)]);
    final n = r.apply(s, MakrukAction('player', sq(3, 3), sq(2, 4)));
    expect(n.board[sq(2, 4)], 'M');
    expect(n.quiet, 0);
    final a = r.apply(at({'7,7': 'K', '0,0': 'k', '4,2': 'p'}, 'ai'), MakrukAction('ai', sq(4, 2), sq(5, 2)));
    expect(a.board[sq(5, 2)], 'm');
  });

  test('mate wins, stalemate is a draw, two khuns draw', () {
    final m = r.apply(at({'2,1': 'K', '0,0': 'k', '5,7': 'R'}), MakrukAction('player', sq(5, 7), sq(0, 7)));
    expect([m.over, m.winner, r.result(m)!.stars], [true, 'player', 3]);
    final st = r.apply(at({'1,2': 'K', '0,0': 'k', '3,0': 'M'}), MakrukAction('player', sq(3, 0), sq(2, 1)));
    expect([st.over, st.winner], [true, 'draw']);
    final kk = r.apply(at({'7,4': 'K', '6,4': 'r', '0,0': 'k'}), MakrukAction('player', sq(7, 4), sq(6, 4)));
    expect([kk.over, kk.winner], [true, 'draw']);
  });

  test('a bare khun counts plies and survives bare_plies', () {
    final s = at({'7,4': 'K', '7,0': 'R', '0,0': 'k'}, 'player', 0, 30);
    final a = r.apply(s, MakrukAction('player', sq(7, 0), sq(6, 0)));
    expect([a.bare, a.over], [31, false]);
    final b = r.apply(a, MakrukAction('ai', sq(0, 0), sq(0, 1)));
    expect([b.bare, b.over, b.winner], [32, true, 'draw']);
  });

  test('timeout counts material; the AI takes a free rua and illegal moves throw', () {
    final t = r.apply(s0, const MakrukAction.timeout());
    expect(r.result(t)!.toJson(), {
      'winner': 'draw',
      'stars': 0,
      'score': 320,
      'byCount': true,
      'player': 32,
      'ai': 32,
      'plies': 0,
    });
    final s = at({'7,4': 'K', '0,3': 'k', '4,0': 'R', '0,0': 'r'}, 'ai');
    expect(r.aiAction(s, 5, aiPrng(1)), MakrukAction('ai', 0, sq(4, 0)));
    expect(() => r.apply(s0, MakrukAction('player', sq(5, 0), sq(3, 0))), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s0, MakrukAction('ai', sq(2, 0), sq(3, 0))), throwsA(isA<IllegalAction>()));
  });

  final vectors = File('$repoRoot/vectors/makruk.json').existsSync();
  test(
    'vectors/makruk.json',
    () => expect(checkVectors(MakrukRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/makruk.json') ? 'pending in parity.yaml' : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
