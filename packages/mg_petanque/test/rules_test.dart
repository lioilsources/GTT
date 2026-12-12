import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_petanque/mg_petanque.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  final tuning = Tuning.fromYaml(File('$repoRoot/content/tuning.yaml').readAsStringSync());
  final c = PetanqueConfig.fromTuning(tuning.minigames.petanque);
  const jack = Pt(1200000, 3000000);
  Boule b(String by, int dx, int dy, {bool on = true}) => Boule(by, jack.x + dx, jack.y + dy, on);
  PetanqueAction ai(int x, int y) => PetanqueAction.toss('ai', 'roll', x, y);

  test('places the jack in its zone, the same for the same seed', () {
    for (var seed = 1; seed <= 50; seed++) {
      final s = PetanqueRules().start(c, seed);
      expect((s.jack.x - c.laneW ~/ 2).abs(), lessThanOrEqualTo(c.jackDx));
      expect(s.jack.y, inInclusiveRange(c.jackY0, c.jackY1));
      expect(PetanqueRules().start(c, seed).toJson(), s.toJson());
    }
  });

  test('a roll is stopped by a boule in the way, a lob flies over it', () {
    final boules = [b('ai', 0, -900000), b('ai', 0, -150000)];
    final roll = simulateThrow(c, jack, boules, 'player', 'roll', jack.x, jack.y - 100000);
    expect(roll.boules[0].y, greaterThan(boules[0].y));
    final lob = simulateThrow(c, jack, boules, 'player', 'lob', jack.x, boules[1].y - c.bouleR);
    expect(lob.boules[0].toJson(), boules[0].toJson());
    expect(lob.boules[1].y, greaterThan(boules[1].y + c.bouleR));
  });

  test('counts the boules closer than the rival best; dead boules and ties do not count', () {
    expect(standing(jack, const []), (winner: '', pts: 0));
    expect(
      standing(jack, [b('player', 100000, 0), b('player', 0, 200000), b('ai', 300000, 0), b('player', 0, 400000)]),
      (winner: 'player', pts: 2),
    );
    expect(standing(jack, [b('player', 100000, 0, on: false), b('ai', 300000, 0)]), (winner: 'ai', pts: 1));
    expect(standing(jack, [b('player', 100000, 0), b('ai', -100000, 0)]), (winner: '', pts: 0));
  });

  test('the side farther from the jack throws next, until it runs out of boules', () {
    final r = PetanqueRules();
    final at = r
        .start(c, 1)
        .copyWith(jack: jack, boules: [b('player', 0, -100000)], left: const Pair(2, 3), turn: 'ai');
    expect(r.apply(at, ai(400000, 2000000)).turn, 'ai');
    final far = at.copyWith(boules: [b('player', 0, -900000)]);
    expect(r.apply(far, ai(jack.x + 200000, jack.y)).turn, 'player');
    final out = r.apply(at.copyWith(left: const Pair(2, 1)), ai(400000, 2000000));
    expect([out.turn, out.left.player, out.left.ai], ['player', 2, 0]);
  });

  test('scores an end, the winner starts the next one; the target ends the game', () {
    final r = PetanqueRules();
    final last = r
        .start(c, 1)
        .copyWith(
          jack: jack,
          turn: 'ai',
          left: const Pair(0, 1),
          boules: [
            b('player', 0, -150000),
            b('player', 200000, 0),
            b('player', -800000, 0),
            b('ai', 0, 700000),
            b('ai', 700000, 0),
          ],
        );
    final n = r.apply(last, ai(300000, 1500000));
    expect(n.scores.toJson(), {'player': 2, 'ai': 0});
    expect(n.lastEnd.toJson(), {'winner': 'player', 'pts': 2, 'void': false});
    expect([n.end, n.turn, n.starter, n.boules.length], [2, 'player', 'player', 0]);
    final won = r.apply(last.copyWith(scores: Pair(c.target - 1, 3)), ai(300000, 1500000));
    expect(r.result(won)!.toJson(), {
      'winner': 'player',
      'stars': 3,
      'score': c.target + 1,
      'playerPts': c.target + 1,
      'aiPts': 3,
    });
  });

  test('a jack off the lane voids the end unless only one side still has boules', () {
    final r = PetanqueRules();
    final at = r.start(c, 1).copyWith(jack: const Pt(60000, 3000000), turn: 'ai', left: const Pair(1, 3));
    expect(r.apply(at, ai(0, 3300000)).lastEnd.toJson(), {'winner': '', 'pts': 0, 'void': true});
    final all = r.apply(at.copyWith(left: const Pair(0, 3)), ai(0, 3300000));
    expect(all.lastEnd.toJson(), {'winner': 'ai', 'pts': 2, 'void': true});
  });

  test('rejects illegal throws', () {
    final r = PetanqueRules();
    final s = r.start(c, 1);
    const ok = PetanqueAction.toss('player', 'roll', 1200000, 3000000, level: 3);
    expect(r.apply(s, ok).left.player, c.boules - 1);
    for (final bad in [
      const PetanqueAction.toss('ai', 'roll', 1200000, 3000000),
      const PetanqueAction.toss('player', 'roll', 1200000, 3000000),
      const PetanqueAction.toss('player', 'roll', 1200000, 3000000, level: 6),
      PetanqueAction.toss('player', 'roll', 1200000, c.circle.y, level: 3),
      const PetanqueAction.toss('player', 'spin', 1200000, 3000000, level: 3),
    ]) {
      expect(() => r.apply(s, bad), throwsA(isA<IllegalAction>()), reason: '$bad');
    }
    expect(() => r.apply(r.apply(s, const PetanqueAction.timeout()), ok), throwsA(isA<IllegalAction>()));
  });

  test('whole games end and the scores add up', () {
    for (var seed = 1; seed <= 5; seed++) {
      final r = PetanqueRules();
      var s = r.start(c, seed);
      final rng = aiPrng(seed);
      for (var n = 1; !s.over; n++) {
        final before = s;
        s = r.apply(
          s,
          s.turn == 'ai'
              ? r.aiAction(s, seed, rng)
              : PetanqueAction.toss('player', n % 5 == 4 ? 'lob' : 'roll', s.jack.x, s.jack.y - 80000, level: seed),
        );
        final ended = s.over || s.end > before.end;
        expect(s.scores.player + s.scores.ai, before.scores.player + before.scores.ai + (ended ? s.lastEnd.pts : 0));
        expect(s.boules.every((q) => !q.on || c.inside(q.x, q.y)), isTrue);
        expect(n, lessThanOrEqualTo(c.maxEnds * 2 * c.boules));
      }
      expect(r.result(s), isNotNull);
    }
  });

  final vectors = File('$repoRoot/vectors/petanque.json').existsSync();
  test(
    'vectors/petanque.json',
    () => expect(checkVectors(PetanqueRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/petanque.json') ? 'pending in parity.yaml' : false,
  );
}
