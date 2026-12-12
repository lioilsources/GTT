import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_truco/mg_truco.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'target': 15,
  'aiErrorPct': [40, 25, 12, 5, 0],
  'aiSamples': [8, 16, 32, 48, 64],
  'aiBluffPct': [0, 4, 6, 8, 10],
  'callPct': 60,
  'acceptPct': 34,
  'raisePct': 82,
  'envidoCall': [27, 30, 32],
  'envidoAccept': [25, 28, 31],
  'starMargins': [8, 4],
};

void main() {
  int k(int n, int suit) => suit * 10 + (n < 8 ? n - 1 : n - 3);

  test('card ranks and the envido count', () {
    expect(
      [
        k(1, trucoSwords),
        k(1, trucoClubs),
        k(7, trucoSwords),
        k(7, trucoCoins),
        for (final n in [3, 2, 1, 12, 11, 10, 7, 6, 5, 4]) k(n, trucoCups),
      ].map(strengthOf),
      [for (var i = 14; i > 0; i--) i],
    );
    expect(envidoOf([k(7, trucoCups), k(6, trucoCups), k(1, trucoSwords)]), 33);
    expect(envidoOf([k(12, trucoCups), k(5, trucoCoins), k(7, trucoSwords)]), 7);
  });

  test('best of three tricks with ties', () {
    expect(handWinner([0, 1], 1), -2);
    expect(handWinner([0, 1, -1], 1), 0);
    expect(handWinner([-1, 1], 0), 1);
    expect(handWinner([-1, -1, -1], 1), 1);
  });

  test('truco bets and envido: answers, refusals and the points', () {
    final r = TrucoRules();
    final s = r
        .init(cfg, 1)
        .copyWith(
          mano: 0,
          lead: 0,
          turn: 0,
          hands: [
            [k(1, trucoSwords), k(7, trucoSwords), k(4, trucoCups)],
            [k(3, trucoCoins), k(12, trucoCups), k(5, trucoClubs)],
          ],
        );
    TrucoState go(List<String> ops) =>
        ops.fold(s, (x, op) => r.apply(x, TrucoAction(x.turn == 0 ? 'player' : 'ai', op)));
    expect(go(['truco', 'accept']).truco.toJson(), {'value': 2, 'owner': 1, 'ask': 0, 'by': 0});
    expect(go(['truco', 'truco', 'truco', 'decline']).scores, [3, 0]);
    expect(go(['envido', 'real', 'accept']).scores, [5, 0]);
    expect(go(['envido', 'real', 'decline']).scores, [0, 2]);
    final both = go(['truco', 'envido', 'accept']);
    expect([both.truco.ask, both.turn, both.envido.winner], [2, 1, 0]);
  });

  test('the AI does not look into the hand of the player', () {
    final r = TrucoRules();
    final s = r.init(cfg, 1).copyWith(turn: 1, lead: 1, mano: 1);
    final own = s.hands[1];
    final other = s.copyWith(
      hands: [
        [
          for (var c = 0; c < 40; c++)
            if (!own.contains(c)) c,
        ].sublist(0, 3),
        own,
      ],
    );
    for (var i = 1; i < 30; i++) {
      expect(r.aiAction(other, 5, aiPrng(i)), r.aiAction(s, 5, aiPrng(i)));
    }
  });

  final vectors = File('$repoRoot/vectors/truco.json').existsSync();
  test(
    'vectors/truco.json',
    () => expect(checkVectors(TrucoRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/truco.json') ? 'pending in parity.yaml' : false,
  );
}
