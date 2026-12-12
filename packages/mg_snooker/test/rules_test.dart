import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_snooker/mg_snooker.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  final tuning = Tuning.fromYaml(File('$repoRoot/content/tuning.yaml').readAsStringSync());
  final c = SnookerConfig.fromTuning(tuning.minigames.snooker);
  final h = c.tableH, mid = c.mid;
  int col(int v) => c.colourIndex(v);
  Ball spotBall(int v) => Ball(c.spot(v).x, c.spot(v).y, true);

  /// Keeps only the listed balls, at the given places.
  SnookerState only(SnookerState s, Map<int, (int, int)> at) => s.copyWith(
    shots: 5,
    inHand: false,
    balls: [
      for (var i = 0; i < s.balls.length; i++)
        at.containsKey(i) ? Ball(at[i]!.$1, at[i]!.$2, true) : Ball(s.balls[i].x, s.balls[i].y, false),
    ],
  );
  SnookerAction shot(int x, int y, int power) => SnookerAction.shot('player', x, y, power);

  // Ball by the top left pocket, the cue right behind it: a certain pot along the diagonal.
  final near = (120000, h - 120000), behind = (300000, h - 300000);
  late SnookerRules r;
  late SnookerState s;
  setUp(() => s = (r = SnookerRules()).start(c));

  test('racks six reds, the colours on their spots and the white in the D', () {
    expect(s.balls.length, 13);
    expect(redsLeft(c, s.balls), 6);
    expect(coloursLeft(c, s.balls), 27);
    for (var v = 2; v <= 7; v++) {
      expect(s.balls[col(v)], spotBall(v));
    }
    expect(canPlace(c, s.balls, s.balls[0].x, s.balls[0].y), isTrue);
  });

  test('a red scores 1 and puts any colour on; the colour scores its value and comes back', () {
    final a = r.apply(only(s, {0: behind, 1: near, 2: (mid, 900000), col(7): (mid, 1945000)}), shot(0, h, 35));
    expect([a.turn, a.on, a.run, a.scores.player, a.last.pts, a.last.foul], ['player', 0, 1, 1, 1, 0]);
    final b = r.apply(
      only(s, {0: behind, 2: (mid, 900000), col(5): near}).copyWith(on: 0, run: 1, scores: const Pair(1, 0)),
      shot(0, h, 35),
    );
    expect([b.turn, b.on, b.run, b.scores.player, b.best.player], ['player', 1, 6, 6, 6]);
    expect(b.balls[col(5)], spotBall(5));
  });

  test('without reds the colours go in order and stay down', () {
    final b = r.apply(
      only(s, {0: behind, col(2): near, col(3): (360000, 442000), col(7): (mid, 1000000)}).copyWith(on: 2),
      shot(0, h, 35),
    );
    expect([b.on, b.turn, b.last.pts, b.balls[col(2)].on], [3, 'player', 2, false]);
  });

  test('fouls give the rival 4 to 7 points', () {
    int foul(SnookerState st, SnookerAction a) {
      final n = r.apply(st, a);
      expect([n.scores.ai, n.scores.player, n.turn], [n.last.foul, 0, 'ai']);
      return n.last.foul;
    }

    expect(foul(only(s, {0: (mid, 300000), 1: (100000, 1500000)}), shot(mid, 200000, 5)), 4);
    final black = only(s, {0: (mid, 300000), 1: (100000, 1500000), col(7): (mid, 600000)});
    expect(foul(black, shot(mid, 600000, 30)), 7);
    expect(foul(only(s, {0: behind, 1: (100000, 1000000), col(6): near}), shot(0, h, 35)), 6);
    final inOff = r.apply(only(s, {0: near, 1: (mid, 900000)}), shot(0, h, 40));
    expect([inOff.inHand, inOff.on, inOff.last.foul], [true, 1, 4]);
    expect(canPlace(c, inOff.balls, inOff.balls[0].x, inOff.balls[0].y), isTrue);
  });

  test('a colour whose spot is taken goes to the highest free spot', () {
    final blue = c.spot(5), top = c.spot(7);
    final at = only(s, {
      0: behind,
      col(5): near,
      2: (blue.x + c.ballR, blue.y),
      col(7): (top.x, top.y),
    }).copyWith(on: 0);
    expect(r.apply(at, shot(0, h, 35)).balls[col(5)], spotBall(6));
  });

  test('places the white only in hand, inside the D and clear of the balls', () {
    final p = r.apply(s, SnookerAction.place('player', mid, c.baulkY - 100000));
    expect(p.balls[0], Ball(mid, c.baulkY - 100000, true));
    expect([p.inHand, p.turn, p.shots], [true, 'player', 0]);
    for (final y in [c.baulkY + 1, c.baulkY - c.dR - 1, c.baulkY - c.ballR]) {
      expect(() => r.apply(s, SnookerAction.place('player', mid, y)), throwsA(isA<IllegalAction>()));
    }
    expect(
      () => r.apply(s.copyWith(inHand: false), SnookerAction.place('player', mid, 342000)),
      throwsA(isA<IllegalAction>()),
    );
  });

  test('ends on the black, or earlier when the colours cannot catch up; level scores respot the black', () {
    final black = only(s, {0: behind, col(7): near}).copyWith(on: 7);
    final won = r.apply(black.copyWith(scores: const Pair(20, 22)), shot(0, h, 35));
    expect(r.result(won)!.toJson(), {
      'winner': 'player',
      'stars': 1,
      'score': 27,
      'playerPts': 27,
      'aiPts': 22,
      'bestRun': 7,
    });
    final tie = r.apply(black.copyWith(scores: const Pair(15, 22)), shot(0, h, 35));
    expect([tie.over, tie.on, tie.turn, tie.inHand], [false, 7, 'ai', true]);
    expect(tie.balls.where((b) => b.on).length, 2);
    final early = r.apply(
      only(s, {0: behind, col(6): near, col(7): (mid, 900000)}).copyWith(on: 6, scores: const Pair(30, 20)),
      shot(0, h, 35),
    );
    expect([early.over, early.winner], [true, 'player']);
  });

  test('rejects illegal shots', () {
    final q = s.balls[0];
    expect(() => r.apply(s, SnookerAction.shot('ai', mid, h, 50)), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s, shot(mid, h, 0)), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(s, shot(q.x, q.y, 50)), throwsA(isA<IllegalAction>()));
    expect(() => r.apply(r.apply(s, const SnookerAction.timeout()), shot(mid, h, 50)), throwsA(isA<IllegalAction>()));
  });

  test('whole frames end and the score adds up', () {
    for (var seed = 1; seed <= 3; seed++) {
      final rng = aiPrng(seed);
      var st = r.start(c);
      while (!st.over) {
        final before = st;
        // Both sides by the AI: the position has no sides, only the scores do.
        final a = r.aiAction(st, seed + 1, rng);
        st = r.apply(st, SnookerAction.shot(st.turn, a.x, a.y, a.power));
        expect(st.scores.player + st.scores.ai, before.scores.player + before.scores.ai + st.last.pts + st.last.foul);
        expect(st.balls.every((b) => !b.on || (b.x > 0 && b.y > 0 && b.x < c.tableW && b.y < h)), isTrue);
        expect(st.shots, lessThanOrEqualTo(c.maxShots));
      }
      expect(r.result(st), isNotNull);
    }
  });

  final vectors = File('$repoRoot/vectors/snooker.json').existsSync();
  test(
    'vectors/snooker.json',
    () => expect(checkVectors(SnookerRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/snooker.json') ? 'pending in parity.yaml' : false,
  );
}
