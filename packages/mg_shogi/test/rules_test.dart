import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_shogi/mg_shogi.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'aiDepth': [1, 1, 2, 2, 3],
  'aiErrorPct': [40, 25, 12, 5, 0],
  'maxPlies': 120,
  'fastPlies': 50,
};

void main() {
  final r = ShogiRules();
  final s0 = r.init(cfg, 1);
  ShogiState at(String board, [String turn = 'player', List<int> hand = const [0, 0, 0, 0, 0]]) =>
      s0.copyWith(board: board, turn: turn, hand: hand, aiHand: const [0, 0, 0, 0, 0]);
  List<String> keys(ShogiState s) =>
      r.legalActions(s).map((a) => a.isDrop ? 'd${a.drop}-${a.to}' : '${a.from}-${a.to}').toList();

  test('start: minishogi setup, moves only, ascending by from', () {
    expect(s0.board, shogiStartBoard);
    final ks = keys(s0);
    expect(ks, isNotEmpty);
    expect(ks.any((k) => k.startsWith('d')), isFalse);
    final froms = ks.map((k) => int.parse(k.split('-')[0])).toList();
    expect([...froms]..sort(), froms);
  });

  test('promotion on the last row, captures go to hand unpromoted', () {
    expect(r.apply(at('....k' 'S....' '.....' '.....' '....K'), const ShogiAction('player', 5, 0)).board[0], 'E');
    final cap = r.apply(at('d...k' '.....' '.....' 'R....' '....K'), const ShogiAction('player', 15, 0));
    expect(cap.board[0], 'D');
    expect(cap.hand, [0, 0, 0, 0, 1]);
  });

  test('drops: empty squares, no pawn on the last row or into an own pawn column', () {
    final s = at('....k' '.....' '.....' 'P....' '....K', 'player', const [1, 0, 0, 0, 0]);
    final drops = keys(s).where((k) => k.startsWith('d0-')).map((k) => int.parse(k.split('-')[1]));
    expect(drops, isNotEmpty);
    for (final to in drops) {
      expect(to ~/ 5, isNot(0));
      expect(to % 5, isNot(0));
    }
    final n = r.apply(s, const ShogiAction.dropOf('player', 0, 11));
    expect([n.board[11], n.hand], ['P', [0, 0, 0, 0, 0]]);
    expect(() => r.apply(s, const ShogiAction.dropOf('player', 0, 10)), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s, const ShogiAction.dropOf('player', 0, 1)), throwsA(isA<IllegalAction>()));
    expect(keys(at('....k' '.....' '.....' 'T....' '....K', 'player', const [1, 0, 0, 0, 0])), contains('d0-10'));
  });

  test('no legal action loses without check; timeout counts material', () {
    final s = r.apply(at('k....' '.....' 'P..R.' '.....' '....K'), const ShogiAction('player', 13, 11));
    expect([s.over, s.winner, r.result(s)!.stars, r.result(s)!.byCount], [true, 'player', 3, false]);
    expect(r.result(r.apply(s0, const ShogiAction.timeout()))!.toJson(), {
      'winner': 'draw',
      'stars': 0,
      'score': 300,
      'byCount': true,
      'player': 30,
      'ai': 30,
      'plies': 0,
    });
    final t2 = r.apply(at(shogiStartBoard, 'player', const [0, 0, 0, 0, 1]), const ShogiAction.timeout());
    expect([r.result(t2)!.winner, r.result(t2)!.stars], ['player', 1]);
  });

  test('max plies draw, the AI takes a hanging rook, illegal actions throw', () {
    final r2 = ShogiRules();
    final c = r2.init({...cfg, 'maxPlies': 1}, 1);
    final d = r2.apply(c, r2.legalActions(c).first);
    expect([d.over, d.winner], [true, 'draw']);
    expect(r.aiAction(at('k....' 'R....' '.....' '.....' '....K', 'ai'), 5, aiPrng(1)), const ShogiAction('ai', 0, 5));
    expect(() => r.apply(s0, const ShogiAction('player', 20, 15)), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s0, const ShogiAction('ai', 9, 14)), throwsA(isA<IllegalAction>()));
  });

  final vectors = File('$repoRoot/vectors/shogi.json').existsSync();
  test(
    'vectors/shogi.json',
    () => expect(checkVectors(ShogiRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/shogi.json') ? 'pending in parity.yaml' : false,
  );
}
