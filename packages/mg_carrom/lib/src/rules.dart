import 'package:mg_physics/mg_physics.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/carrom.md, version 1 (physics: specs/minigames/fyzika.md v1). Pure Dart.
class CarromConfig {
  const CarromConfig({
    required this.board,
    required this.coinR,
    required this.strikerR,
    required this.strikerM,
    required this.pockets,
    required this.rack,
    required this.baseY,
    required this.baseHalf,
    required this.maxSpeed,
    required this.dec,
    required this.eCoin,
    required this.eCushion,
    required this.maxSteps,
    required this.maxShots,
    required this.queenPts,
    required this.aiCandidates,
    required this.aiContacts,
    required this.aiScatter,
    required this.aiPowerBase,
    required this.aiPowerPerM,
    required this.aiSafePower,
    required this.aiCaution,
    required this.starPoints,
  });

  factory CarromConfig.fromTuning(TuningMinigamesCarrom t) => CarromConfig(
    board: t.board,
    coinR: t.coinR,
    strikerR: t.strikerR,
    strikerM: t.strikerM,
    pockets: List.unmodifiable(t.pockets),
    rack: List.unmodifiable(t.rack),
    baseY: t.baseY,
    baseHalf: t.baseHalf,
    maxSpeed: t.maxSpeed,
    dec: t.dec,
    eCoin: t.eCoin,
    eCushion: t.eCushion,
    maxSteps: t.maxSteps,
    maxShots: t.maxShots,
    queenPts: t.queenPts,
    aiCandidates: List.unmodifiable(t.aiCandidates),
    aiContacts: List.unmodifiable(t.aiContacts),
    aiScatter: List.unmodifiable(t.aiScatter),
    aiPowerBase: t.aiPowerBase,
    aiPowerPerM: t.aiPowerPerM,
    aiSafePower: t.aiSafePower,
    aiCaution: List.unmodifiable(t.aiCaution),
    starPoints: List.unmodifiable(t.starPoints),
  );

  factory CarromConfig.fromJson(Map<String, Object?> j) {
    int i(String k) => j[k] as int;
    List<int> l(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return CarromConfig(
      board: i('board'),
      coinR: i('coinR'),
      strikerR: i('strikerR'),
      strikerM: i('strikerM'),
      pockets: l('pockets'),
      rack: l('rack'),
      baseY: i('baseY'),
      baseHalf: i('baseHalf'),
      maxSpeed: i('maxSpeed'),
      dec: i('dec'),
      eCoin: i('eCoin'),
      eCushion: i('eCushion'),
      maxSteps: i('maxSteps'),
      maxShots: i('maxShots'),
      queenPts: i('queenPts'),
      aiCandidates: l('aiCandidates'),
      aiContacts: l('aiContacts'),
      aiScatter: l('aiScatter'),
      aiPowerBase: i('aiPowerBase'),
      aiPowerPerM: i('aiPowerPerM'),
      aiSafePower: i('aiSafePower'),
      aiCaution: l('aiCaution'),
      starPoints: l('starPoints'),
    );
  }

  final int board,
      coinR,
      strikerR,
      strikerM,
      baseY,
      baseHalf,
      maxSpeed,
      dec,
      eCoin,
      eCushion,
      maxSteps,
      maxShots,
      queenPts,
      aiPowerBase,
      aiPowerPerM,
      aiSafePower;
  final List<int> pockets, rack, aiCandidates, aiContacts, aiScatter, aiCaution, starPoints;

  int get mid => board ~/ 2;

  /// The y of a side's baseline (striker centre).
  int baseOf(String side) => side == 'player' ? baseY : board - baseY;

  /// Pocket p (0–3): centre and capture radius.
  ({int x, int y, int r}) pocket(int p) => (x: pockets[3 * p], y: pockets[3 * p + 1], r: pockets[3 * p + 2]);
}

/// Coins per side.
const coinsPerSide = 9;

int _dist2(int ax, int ay, int bx, int by) => (ax - bx) * (ax - bx) + (ay - by) * (ay - by);

String opp(String side) => side == 'player' ? 'ai' : 'player';

/// Owner of coin i: '' for the queen, 'player' for 1–9, 'ai' for 10–18.
String ownerOf(int i) => i == 0
    ? ''
    : i <= coinsPerSide
    ? 'player'
    : 'ai';

/// Coins of a side: 1–9 player, 10–18 rival.
List<int> ownCoins(String side) => [for (var k = 0; k < coinsPerSide; k++) (side == 'player' ? 1 : 1 + coinsPerSide) + k];

/// Coins of a side still on the board.
int coinsLeft(List<Coin> coins, String side) => ownCoins(side).where((i) => coins[i].on).length;

class Coin {
  const Coin(this.x, this.y, this.on);

  final int x, y;
  final bool on;

  Map<String, Object?> toJson() => {'x': x, 'y': y, 'on': on};

  @override
  bool operator ==(Object other) => other is Coin && other.x == x && other.y == y && other.on == on;

  @override
  int get hashCode => Object.hash(x, y, on);

  @override
  String toString() => 'Coin($x, $y, $on)';
}

class LastShot {
  const LastShot({required this.by, required this.pots, required this.striker, required this.foul});

  static const none = LastShot(by: '', pots: [], striker: false, foul: false);

  final String by;

  /// Coins pocketed by the shot, in the order they dropped.
  final List<int> pots;
  final bool striker, foul;

  Map<String, Object?> toJson() => {'by': by, 'pots': pots, 'striker': striker, 'foul': foul};
}

class CarromState {
  const CarromState({
    required this.coins,
    required this.turn,
    required this.queen,
    required this.shots,
    required this.last,
    required this.winner,
    required this.over,
  });

  /// 0 the queen, 1–9 white (player), 10–18 black (rival).
  final List<Coin> coins;
  final String turn;

  /// '' on the board, 'pending' pocketed by the side on turn and not covered yet, else covered by that side.
  final String queen;
  final int shots;
  final LastShot last;
  final String winner;
  final bool over;

  CarromState copyWith({
    List<Coin>? coins,
    String? turn,
    String? queen,
    int? shots,
    LastShot? last,
    String? winner,
    bool? over,
  }) => CarromState(
    coins: coins ?? this.coins,
    turn: turn ?? this.turn,
    queen: queen ?? this.queen,
    shots: shots ?? this.shots,
    last: last ?? this.last,
    winner: winner ?? this.winner,
    over: over ?? this.over,
  );

  Map<String, Object?> toJson() => {
    'coins': [for (final k in coins) k.toJson()],
    'turn': turn,
    'queen': queen,
    'shots': shots,
    'last': last.toJson(),
    'winner': winner,
    'over': over,
  };
}

/// {by, op: shot, sx, x, y, power} or {by: timeout}.
class CarromAction {
  const CarromAction.shot(this.by, this.sx, this.x, this.y, this.power) : op = 'shot';
  const CarromAction.timeout() : by = 'timeout', op = '', sx = 0, x = 0, y = 0, power = 0;

  final String by, op;
  final int sx, x, y, power;

  Map<String, Object?> toJson() =>
      by == 'timeout' ? {'by': by} : {'by': by, 'op': op, 'sx': sx, 'x': x, 'y': y, 'power': power};

  @override
  String toString() => toJson().toString();
}

class CarromResult {
  const CarromResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.playerCoins,
    required this.aiCoins,
    required this.queen,
  });

  final String winner, queen;
  final int stars, score, playerCoins, aiCoins;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'playerCoins': playerCoins,
    'aiCoins': aiCoins,
    'queen': queen,
  };
}

/// Whether the striker of [side] may sit at x: on the baseline and touching no coin.
bool canPlace(CarromConfig c, List<Coin> coins, String side, int x) {
  final y = c.baseOf(side), r = c.coinR + c.strikerR;
  if ((x - c.mid).abs() > c.baseHalf) return false;
  for (final k in coins) {
    if (k.on && _dist2(k.x, k.y, x, y) < r * r) return false;
  }
  return true;
}

/// Baseline positions in the fixed order the default place and the AI try them.
List<int> places(CarromConfig c) {
  final q = trunc(c.baseHalf, 4);
  return [for (final i in const [0, 2, -2, 4, -4, 1, -1, 3, -3]) c.mid + i * q];
}

/// The first free baseline position of the list; else the first free one going out from the middle by
/// coinR (right before left); the middle when none is free.
int defaultPlace(CarromConfig c, List<Coin> coins, String side) {
  for (final x in places(c)) {
    if (canPlace(c, coins, side, x)) return x;
  }
  for (var d = c.coinR; d <= c.baseHalf; d += c.coinR) {
    if (canPlace(c, coins, side, c.mid + d)) return c.mid + d;
    if (canPlace(c, coins, side, c.mid - d)) return c.mid - d;
  }
  return c.mid;
}

List<Coin> rackCoins(CarromConfig c) {
  final m = c.mid;
  return List.unmodifiable([
    Coin(m, m, true),
    for (var i = 0; i < 2 * coinsPerSide; i++) Coin(m + c.rack[2 * i], m + c.rack[2 * i + 1], true),
  ]);
}

/// What one shot did, before the rules are applied.
typedef ShotOutcome = ({List<Coin> coins, List<int> pots, bool striker});

/// Thickness of the frame rectangles.
const _t = 200000;

/// Builds the world of a shot (body 0 the striker, body 1 + i coin i) and simulates it; [onStep] (UI)
/// sees the bodies after every step.
ShotOutcome simulateShot(
  CarromConfig c,
  List<Coin> coins,
  String by,
  int sx,
  int ax,
  int ay,
  int power, {
  void Function(List<Body> bodies)? onStep,
}) {
  final b = c.board, e = c.eCushion, sy = c.baseOf(by);
  final bodies = [
    Body(x: sx, y: sy, r: c.strikerR, m: c.strikerM),
    for (final k in coins) Body(x: k.x, y: k.y, r: c.coinR, on: k.on),
  ];
  final v = shotVelocity(sx, sy, ax, ay, trunc(power * c.maxSpeed, 100))!;
  bodies[0]
    ..vx = v.vx
    ..vy = v.vy;
  final pots = <int>[];
  var striker = false;
  final world = World(
    bodies: bodies,
    statics: [
      RectStatic(-_t, -_t, 0, b + _t, e),
      RectStatic(b, -_t, b + _t, b + _t, e),
      RectStatic(0, -_t, b, 0, e),
      RectStatic(0, b, b, b + _t, e),
    ],
    eBody: c.eCoin,
    dec: (_, _) => c.dec,
    capture: (wd) {
      for (var i = 0; i < wd.bodies.length; i++) {
        final body = wd.bodies[i];
        if (!body.on) continue;
        for (var p = 0; p < 4; p++) {
          final pk = c.pocket(p);
          if (_dist2(body.x, body.y, pk.x, pk.y) <= pk.r * pk.r) {
            off(body);
            if (i == 0) {
              striker = true;
            } else {
              pots.add(i - 1);
            }
            break;
          }
        }
      }
      return false;
    },
  );
  simulate(world, c.maxSteps, onStep: onStep == null ? null : (wd) => onStep(wd.bodies));
  return (coins: [for (final k in bodies.skip(1)) Coin(k.x, k.y, k.on)], pots: pots, striker: striker);
}

/// Puts coin i back on the board (spec "Návrat na střed").
void respot(CarromConfig c, List<Coin> coins, int i) {
  final m = c.mid, r2 = 4 * c.coinR * c.coinR;
  bool put(int x, int y) {
    for (var j = 0; j < coins.length; j++) {
      final k = coins[j];
      if (j != i && k.on && _dist2(k.x, k.y, x, y) < r2) return false;
    }
    coins[i] = Coin(x, y, true);
    return true;
  }

  if (put(m, m)) return;
  final step = trunc(c.coinR, 10);
  for (var y = m + step; y <= c.board - c.coinR; y += step) {
    if (put(m, y)) return;
  }
  for (var y = m - step; y >= c.coinR; y -= step) {
    if (put(m, y)) return;
  }
  coins[i] = Coin(m, m, true);
}

/// Board value of a side: its pocketed coins plus the queen when it covered her.
int tally(CarromConfig c, List<Coin> coins, String queen, String side) =>
    coinsPerSide - coinsLeft(coins, side) + (queen == side ? c.queenPts : 0);

String _capWinner(CarromConfig c, List<Coin> coins, String queen) {
  final p = tally(c, coins, queen, 'player'), a = tally(c, coins, queen, 'ai');
  return p > a
      ? 'player'
      : a > p
      ? 'ai'
      : 'draw';
}

/// A whole shot (simulation and rules) by [by], whoever's turn it is.
CarromState playShot(CarromConfig c, CarromState s, String by, int sx, int ax, int ay, int power) {
  final out = simulateShot(c, s.coins, by, sx, ax, ay, power);
  final pots = out.pots;
  final other = opp(by);
  final mine = pots.any((i) => ownerOf(i) == by);
  final queenIn = pots.contains(0);
  var queen = s.queen;
  if (queenIn) {
    queen = mine ? by : 'pending';
  } else if (s.queen == 'pending') {
    queen = mine ? by : '';
  }
  final coins = [...out.coins];
  final byLeft = coinsLeft(coins, by), otherLeft = coinsLeft(coins, other);
  final covered = queen == 'player' || queen == 'ai';
  final foul = out.striker || (byLeft == 0 && !covered) || (otherLeft == 0 && byLeft > 0);
  var turn = by;
  if (foul) {
    // Everything pocketed by the shot comes back, the queen first, then one coin of the striker's side.
    queen = s.queen == 'pending' ? '' : s.queen;
    if (s.queen == 'pending' || queenIn) respot(c, coins, 0);
    for (final i in [...pots]..sort()) {
      if (i != 0) respot(c, coins, i);
    }
    for (final i in ownCoins(by)) {
      if (!coins[i].on) {
        respot(c, coins, i);
        break;
      }
    }
    turn = other;
  } else {
    if (queen == '' && s.queen == 'pending') respot(c, coins, 0);
    if (!mine && !queenIn) turn = other;
  }
  final shots = s.shots + 1;
  var winner = '';
  if (!foul && coinsLeft(coins, by) == 0) {
    winner = by;
  } else if (shots >= c.maxShots) {
    winner = _capWinner(c, coins, queen);
  }
  return CarromState(
    coins: List.unmodifiable(coins),
    turn: turn,
    queen: queen,
    shots: shots,
    last: LastShot(by: by, pots: List.unmodifiable(pots), striker: out.striker, foul: foul),
    winner: winner,
    over: winner != '',
  );
}

/// Board points of the winner (spec "Výsledek a hvězdy").
int boardPoints(CarromConfig c, CarromState s) {
  if (s.winner == '' || s.winner == 'draw') return 0;
  final w = s.winner, l = opp(w);
  if (coinsLeft(s.coins, w) == 0) return coinsLeft(s.coins, l) + (s.queen == w ? c.queenPts : 0);
  return tally(c, s.coins, s.queen, w) - tally(c, s.coins, s.queen, l);
}

/// [ease]: effective length of the shot (u); 0 for plain hits.
typedef _Candidate = ({int sx, int x, int y, int power, int ease});

class CarromRules extends MgRules<CarromState, CarromAction, CarromResult> {
  CarromConfig? _cfg;

  CarromConfig get config => _cfg ?? (throw StateError('carrom: init first'));

  @override
  String get id => 'carrom';

  @override
  int get specVersion => 1;

  @override
  CarromState init(Map<String, Object?> config, int seed) => start(CarromConfig.fromJson(config));

  CarromState start(CarromConfig config) {
    _cfg = config;
    return CarromState(
      coins: rackCoins(config),
      turn: 'player',
      queen: '',
      shots: 0,
      last: LastShot.none,
      winner: '',
      over: false,
    );
  }

  @override
  List<CarromAction> legalActions(CarromState s) => const [];

  @override
  CarromState apply(CarromState s, CarromAction a) {
    if (s.over) throw IllegalAction(id, a);
    final c = config;
    if (a.by == 'timeout') return s.copyWith(over: true, winner: _capWinner(c, s.coins, s.queen));
    if (a.by != s.turn ||
        a.op != 'shot' ||
        a.power < 1 ||
        a.power > 100 ||
        !canPlace(c, s.coins, a.by, a.sx) ||
        (a.x == a.sx && a.y == c.baseOf(a.by))) {
      throw IllegalAction(id, a);
    }
    return playShot(c, s, a.by, a.sx, a.x, a.y, a.power);
  }

  /// Coins the side on turn wants to pocket: its own, and the queen while she is on the board.
  List<int> targets(CarromState s) => [
    if (s.queen == '' && s.coins[0].on) 0,
    for (final i in ownCoins(s.turn))
      if (s.coins[i].on) i,
  ];

  /// Cut shots of a target into a pocket from each free baseline place (spec "AI" 2), easiest first.
  List<_Candidate> _potCandidates(CarromState s) {
    final c = config, d = c.coinR + c.strikerR, sy = c.baseOf(s.turn);
    final list = <_Candidate>[];
    for (final sx in places(c)) {
      if (!canPlace(c, s.coins, s.turn, sx)) continue;
      for (final i in targets(s)) {
        final t = s.coins[i];
        for (var p = 0; p < 4; p++) {
          final pk = c.pocket(p);
          final l = isqrt(_dist2(pk.x, pk.y, t.x, t.y));
          if (l == 0) continue;
          final gx = t.x - trunc((pk.x - t.x) * d, l), gy = t.y - trunc((pk.y - t.y) * d, l);
          final lc = isqrt(_dist2(gx, gy, sx, sy));
          if (lc == 0) continue;
          final dot = (gx - sx) * (pk.x - t.x) + (gy - sy) * (pk.y - t.y);
          final cos = trunc(trunc(dot, l) * 1000, lc);
          if (cos < 200) continue;
          final ease = trunc((lc + l) * 1000, cos);
          final power = clampInt(c.aiPowerBase + trunc(ease * c.aiPowerPerM, 1000000), 15, 100);
          list.add((sx: sx, x: gx, y: gy, power: power, ease: ease));
        }
      }
    }
    // Stable sort by ease (Dart's List.sort is not stable: index breaks ties).
    final idx = List.generate(list.length, (i) => i)
      ..sort((a, b) {
        final k = list[a].ease - list[b].ease;
        return k != 0 ? k : a - b;
      });
    return [for (final i in idx) list[i]];
  }

  /// Value of a simulated shot for the side on turn (spec "AI" 4).
  int _value(CarromState s, CarromState after, int ease, int caution) {
    final me = s.turn;
    if (after.over) {
      return after.winner == me
          ? 1000000
          : after.winner == 'draw'
          ? 0
          : -1000000;
    }
    if (after.last.foul) return -5000;
    final mine = after.last.pots.where((i) => ownerOf(i) == me).length;
    final theirs = after.last.pots.where((i) => ownerOf(i) == opp(me)).length;
    var v = 1000 * (mine - theirs);
    if (after.queen == me && s.queen != me) v += 2000;
    if (after.queen == 'pending') v += 1000;
    if (after.turn == me) v += 200;
    return v - trunc(ease * caution, 1000000);
  }

  @override
  CarromAction aiAction(CarromState s, int level, Prng ai) {
    final c = config, sy = c.baseOf(s.turn);
    final caution = c.aiCaution[level - 1];
    _Candidate? best;
    int? bestV;
    void consider(_Candidate k) {
      if (k.x == k.sx && k.y == sy) return;
      final v = _value(s, playShot(c, s, s.turn, k.sx, k.x, k.y, k.power), k.ease, caution);
      if (bestV == null || v > bestV!) {
        bestV = v;
        best = k;
      }
    }

    _potCandidates(s).take(c.aiCandidates[level - 1]).forEach(consider);
    if (bestV == null || bestV! < 0) {
      // Plain hits: straight at the nearest targets from the first free places.
      final free = places(c).where((x) => canPlace(c, s.coins, s.turn, x)).take(c.aiContacts[level - 1]);
      for (final sx in free) {
        int d(int i) => _dist2(s.coins[i].x, s.coins[i].y, sx, sy);
        final near = targets(s)
          ..sort((a, b) {
            final k = d(a).compareTo(d(b));
            return k != 0 ? k : a - b;
          });
        for (final i in near.take(3)) {
          final t = s.coins[i];
          final l = isqrt(_dist2(t.x, t.y, sx, sy));
          consider((
            sx: sx,
            x: t.x,
            y: t.y,
            power: clampInt(c.aiSafePower + trunc(l * c.aiPowerPerM, 1000000), 15, 100),
            ease: 0,
          ));
        }
      }
    }
    final k = best ?? (sx: defaultPlace(c, s.coins, s.turn), x: c.mid, y: c.mid, power: c.aiSafePower, ease: 0);
    final sc = c.aiScatter[level - 1];
    final n = normalizedAim(k.sx, sy, k.x, k.y)!;
    final ex = ai.nextInt(2 * sc + 1) - sc;
    final ey = ai.nextInt(2 * sc + 1) - sc;
    return CarromAction.shot(s.turn, k.sx, n.x + ex, n.y + ey, k.power);
  }

  @override
  CarromResult? result(CarromState s) {
    if (!s.over) return null;
    final c = config;
    final pts = boardPoints(c, s);
    final winner = s.winner == '' ? 'draw' : s.winner;
    final m = c.starPoints;
    final stars = winner != 'player'
        ? 0
        : pts >= m[0]
        ? 3
        : pts >= m[1]
        ? 2
        : 1;
    return CarromResult(
      winner: winner,
      stars: stars,
      score: winner == 'player' ? pts : 0,
      playerCoins: coinsPerSide - coinsLeft(s.coins, 'player'),
      aiCoins: coinsPerSide - coinsLeft(s.coins, 'ai'),
      queen: s.queen == 'player' || s.queen == 'ai' ? s.queen : '',
    );
  }

  @override
  CarromAction actionFromJson(Map<String, Object?> j) => switch (j) {
    {'by': 'timeout'} => const CarromAction.timeout(),
    _ => CarromAction.shot(
      j['by'] as String,
      j['sx'] as int,
      j['x'] as int,
      j['y'] as int,
      j['power'] as int,
    ),
  };

  @override
  Map<String, Object?> stateToJson(CarromState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(CarromResult r) => r.toJson();
}
