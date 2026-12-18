import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_carrom/mg_carrom.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  final tuning = Tuning.fromYaml(File('$repoRoot/content/tuning.yaml').readAsStringSync());
  final c = CarromConfig.fromTuning(tuning.minigames.carrom);
  final mid = c.mid;

  /// Keeps only the listed coins, at the given places.
  CarromState only(CarromState s, Map<int, (int, int)> at, {String queen = ''}) => s.copyWith(
    shots: 5,
    queen: queen,
    coins: [
      for (var i = 0; i < s.coins.length; i++)
        at.containsKey(i) ? Coin(at[i]!.$1, at[i]!.$2, true) : Coin(s.coins[i].x, s.coins[i].y, false),
    ],
  );

  // A coin on the line from the striker at (sx, base) to the bottom left pocket: a sure pot.
  const sx = 200000;
  (int, int) onLine(double t) => ((22250 + t * (sx - 22250)).round(), (22250 + t * (c.baseY - 22250)).round());
  CarromAction pot([String by = 'player', int power = 30]) {
    final p = onLine(0.3);
    return CarromAction.shot(by, sx, p.$1, p.$2, power);
  }

  final far = (mid, 600000), far2 = (mid + 100000, 600000);
  late CarromRules r;
  late CarromState s;
  setUp(() => s = (r = CarromRules()).start(c));

  test('racks the queen in the middle and nine coins a side around her', () {
    expect(s.coins.length, 19);
    expect(s.coins[0], Coin(mid, mid, true));
    expect([coinsLeft(s.coins, 'player'), coinsLeft(s.coins, 'ai')], [9, 9]);
    for (var i = 0; i < 19; i++) {
      for (var j = i + 1; j < 19; j++) {
        final a = s.coins[i], b = s.coins[j];
        expect((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y), greaterThanOrEqualTo(4 * c.coinR * c.coinR));
      }
    }
    expect(defaultPlace(c, s.coins, 'player'), mid);
  });

  test('an own coin keeps the turn, a rival coin alone passes it', () {
    final a = r.apply(only(s, {1: onLine(0.3), 2: far, 10: far2, 11: (mid - 100000, 600000)}), pot());
    expect([a.turn, a.last.pots, a.last.foul, coinsLeft(a.coins, 'player')], [
      'player',
      [1],
      false,
      1,
    ]);
    final b = r.apply(only(s, {10: onLine(0.3), 2: far, 11: far2}), pot());
    expect([b.turn, b.last.pots, b.last.foul, coinsLeft(b.coins, 'ai')], [
      'ai',
      [10],
      false,
      1,
    ]);
  });

  test('the queen waits for a cover: an own coin next covers her, else she goes back', () {
    final q = r.apply(only(s, {0: onLine(0.3), 1: far, 2: far2, 10: (mid, 500000)}), pot());
    expect([q.queen, q.turn, q.coins[0].on], ['pending', 'player', false]);
    final p = onLine(0.3);
    final cover = r.apply(
      q.copyWith(coins: [for (var i = 0; i < 19; i++) i == 1 ? Coin(p.$1, p.$2, true) : q.coins[i]]),
      pot(),
    );
    expect([cover.queen, cover.turn], ['player', 'player']);
    final miss = r.apply(q, CarromAction.shot('player', mid, mid, c.baseY + 1000, 5));
    expect([miss.queen, miss.turn, miss.coins[0]], ['', 'ai', Coin(mid, mid, true)]);
  });

  test('the queen with an own coin in one shot is covered at once', () {
    final a = r.apply(only(s, {0: onLine(0.12), 1: onLine(0.3), 2: far, 10: far2}), pot('player', 40));
    expect([...a.last.pots]..sort(), [0, 1]);
    expect([a.queen, a.turn], ['player', 'player']);
  });

  test('a pocketed striker is a foul: the shot comes back with a penalty coin', () {
    final a = r.apply(only(s, {2: onLine(0.3), 3: far, 10: far2, 11: (mid - 100000, 600000)}), pot('player', 60));
    expect([a.last.striker, a.last.foul, a.turn, a.coins[2].on, a.coins[1].on], [true, true, 'ai', true, true]);
    final e = r.apply(only(s, {3: far, 10: far2}), const CarromAction.shot('player', sx, 22250, 22250, 50));
    expect([e.last.striker, e.last.foul, e.turn, coinsLeft(e.coins, 'player')], [true, true, 'ai', 2]);
  });

  test('the last coin before the queen is covered is a foul; with the queen covered it wins', () {
    final early = r.apply(only(s, {0: (mid, mid), 1: onLine(0.3), 10: far2}), pot());
    expect([early.last.foul, early.over, early.turn, early.coins[1].on], [true, false, 'ai', true]);
    final won = r.apply(only(s, {1: onLine(0.3), 10: far2, 11: far}, queen: 'player'), pot());
    expect([won.over, won.winner], [true, 'player']);
    expect(r.result(won)!.toJson(), {
      'winner': 'player',
      'stars': 2,
      'score': 5,
      'playerCoins': 9,
      'aiCoins': 7,
      'queen': 'player',
    });
    final theirs = r.apply(only(s, {1: onLine(0.3), 10: far2, 11: far}, queen: 'ai'), pot());
    expect([r.result(theirs)!.stars, r.result(theirs)!.score], [1, 2]);
    final rival = r.apply(only(s, {10: onLine(0.3), 1: far2}, queen: 'player'), pot());
    expect([rival.last.foul, rival.over, rival.coins[10].on], [true, false, true]);
  });

  test('rejects illegal shots', () {
    Matcher illegal() => throwsA(isA<IllegalAction>());
    expect(() => r.apply(s, CarromAction.shot('ai', mid, mid, mid, 50)), illegal());
    expect(() => r.apply(s, CarromAction.shot('player', mid, mid, mid, 0)), illegal());
    expect(() => r.apply(s, CarromAction.shot('player', mid, mid, mid, 101)), illegal());
    expect(() => r.apply(s, CarromAction.shot('player', mid + c.baseHalf + 1, mid, mid, 50)), illegal());
    expect(() => r.apply(s, CarromAction.shot('player', mid, mid, c.baseY, 50)), illegal());
    final blocked = only(s, {1: (mid, c.baseY + c.coinR), 10: far});
    expect(() => r.apply(blocked, CarromAction.shot('player', mid, mid, mid, 50)), illegal());
    expect(defaultPlace(c, blocked.coins, 'player'), isNot(mid));
    expect(
      () => r.apply(r.apply(s, const CarromAction.timeout()), CarromAction.shot('player', mid, mid, mid, 50)),
      illegal(),
    );
  });

  test('time out goes by pocketed coins and the queen', () {
    final t = r.apply(only(s, {1: far, 10: far2, 11: (mid, 300000)}, queen: 'ai'), const CarromAction.timeout());
    expect(r.result(t)!.toJson(), {
      'winner': 'ai',
      'stars': 0,
      'score': 0,
      'playerCoins': 8,
      'aiCoins': 7,
      'queen': 'ai',
    });
  });

  test('whole boards end with AI on both sides', () {
    for (var seed = 1; seed <= 3; seed++) {
      final rng = aiPrng(seed);
      var st = r.start(c);
      while (!st.over) {
        st = r.apply(st, r.aiAction(st, seed + 1, rng));
        expect(st.coins.every((k) => !k.on || (k.x > 0 && k.y > 0 && k.x < c.board && k.y < c.board)), isTrue);
        expect(st.shots, lessThanOrEqualTo(c.maxShots));
      }
      expect(r.result(st), isNotNull);
    }
  });

  final vectors = File('$repoRoot/vectors/carrom.json').existsSync();
  test(
    'vectors/carrom.json',
    () => expect(checkVectors(CarromRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/carrom.json') ? 'pending in parity.yaml' : false,
  );
}
