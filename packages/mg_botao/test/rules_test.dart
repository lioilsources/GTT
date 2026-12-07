import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_botao/mg_botao.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  final tuning = Tuning.fromYaml(File('$repoRoot/content/tuning.yaml').readAsStringSync());
  final cfg = BotaoConfig.fromTuning(tuning.minigames.botao);

  test('lines up mirrored teams with the ball on the centre spot', () {
    final s = BotaoRules().start(cfg);
    expect(s.ball, Pt(cfg.w ~/ 2, cfg.h ~/ 2));
    expect(s.player.length, cfg.teamSize);
    for (var i = 0; i < cfg.teamSize; i++) {
      expect(s.ai[i], Pt(cfg.w - s.player[i].x, cfg.h - s.player[i].y));
    }
    expect(s.toJson()['last'], {'by': '', 'b': -1, 'goal': ''});
    expect(s.turn, 'player');
  });

  test('rejects illegal flicks', () {
    final r = BotaoRules();
    final s = r.start(cfg);
    final p = s.player[3];
    expect(() => r.apply(s, const BotaoAction.flick('ai', 0, 0, 0, 50)), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s, const BotaoAction.flick('player', 5, 0, 0, 50)), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s, BotaoAction.flick('player', 3, p.x, p.y + 1, 0)), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s, BotaoAction.flick('player', 3, p.x, p.y, 50)), throwsA(isA<IllegalAction>()));
    final over = r.apply(s, const BotaoAction.timeout());
    expect(over.over, isTrue);
    expect(() => r.apply(over, const BotaoAction.flick('player', 0, 0, 0, 50)), throwsA(isA<IllegalAction>()));
  });

  test('a button driven into its own goal mouth goes back home', () {
    final r = BotaoRules();
    final n = r.apply(r.start(cfg), BotaoAction.flick('player', 0, cfg.formation[0], -1000, 30));
    expect(n.player[0], cfg.home('player', 0));
    expect(n.turn, 'ai');
  });

  test('a goal scores, lines everyone up and the conceding side kicks off', () {
    final s0 = BotaoRules().start(cfg);
    final mid = cfg.w ~/ 2;
    final set = s0.copyWith(
      ball: Pt(mid, cfg.h - 3000),
      player: [for (var i = 0; i < cfg.teamSize; i++) i == 3 ? Pt(mid, cfg.h - 8000) : s0.player[i]],
      ai: [for (final p in s0.ai) Pt(p.x, p.y - 20000)],
    );
    final n = playFlick(cfg, set, 'player', 3, mid, cfg.h, 60);
    expect([n.playerGoals, n.last.goal, n.turn], [1, 'player', 'ai']);
    expect(n.ball, s0.ball);
    expect(n.player, s0.player);
  });

  test('stars by goal margin', () {
    final r = BotaoRules();
    final s = r.start(cfg).copyWith(over: true);
    expect(r.result(s)!.toJson(), {'winner': 'draw', 'stars': 0, 'score': 0, 'playerGoals': 0, 'aiGoals': 0});
    expect(r.result(s.copyWith(playerGoals: 3))!.stars, 3);
    expect(r.result(s.copyWith(playerGoals: 2))!.stars, 2);
    expect(r.result(s.copyWith(playerGoals: 2, aiGoals: 1))!.stars, 1);
    expect(r.result(s.copyWith(aiGoals: 1))!.winner, 'ai');
  });

  test('the AI always draws two scatter numbers', () {
    final r = BotaoRules();
    final s = r.apply(r.start(cfg), const BotaoAction.flick('player', 1, 0, 18000, 5));
    final ai = aiPrng(7), copy = aiPrng(7);
    final a = r.aiAction(s, 5, ai);
    final sc = cfg.aiScatter[4];
    copy
      ..nextInt(2 * sc + 1)
      ..nextInt(2 * sc + 1);
    expect(ai.state, copy.state);
    expect([a.by, a.op], ['ai', 'flick']);
  });

  final vectors = File('$repoRoot/vectors/botao.json').existsSync();
  test(
    'vectors/botao.json',
    () => expect(checkVectors(BotaoRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/botao.json') ? 'pending in parity.yaml' : false,
  );
}
