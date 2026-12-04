import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/balik.md, version 1. Pure Dart: no Flutter imports here.
class BalikConfig {
  const BalikConfig({
    required this.level,
    required this.gameTicks,
    required this.halfW,
    required this.castMin,
    required this.castMax,
    required this.shoalR,
    required this.waitMin,
    required this.waitSpan,
    required this.farWait,
    required this.shoalBonus,
    required this.nibbleMax,
    required this.nibbleTicks,
    required this.biteTicks,
    required this.fishPct,
    required this.fishPoints,
    required this.fishPull,
    required this.fishSwim,
    required this.fishDist,
    required this.pullPct,
    required this.maxDist,
    required this.hookTension,
    required this.snapAt,
    required this.reelUp,
    required this.slackDown,
    required this.reelSpeed,
    required this.surgeEvery,
    required this.slackTicks,
    required this.starScores,
  });

  factory BalikConfig.fromTuning(TuningMinigamesBalik t, int level) => BalikConfig(
    level: level,
    gameTicks: t.gameTicks,
    halfW: t.halfW,
    castMin: t.castMin,
    castMax: t.castMax,
    shoalR: List.unmodifiable(t.shoalR),
    waitMin: t.waitMin,
    waitSpan: t.waitSpan,
    farWait: t.farWait,
    shoalBonus: t.shoalBonus,
    nibbleMax: List.unmodifiable(t.nibbleMax),
    nibbleTicks: t.nibbleTicks,
    biteTicks: List.unmodifiable(t.biteTicks),
    fishPct: List.unmodifiable(t.fishPct),
    fishPoints: List.unmodifiable(t.fishPoints),
    fishPull: List.unmodifiable(t.fishPull),
    fishSwim: List.unmodifiable(t.fishSwim),
    fishDist: List.unmodifiable(t.fishDist),
    pullPct: List.unmodifiable(t.pullPct),
    maxDist: t.maxDist,
    hookTension: t.hookTension,
    snapAt: t.snapAt,
    reelUp: t.reelUp,
    slackDown: t.slackDown,
    reelSpeed: t.reelSpeed,
    surgeEvery: t.surgeEvery,
    slackTicks: List.unmodifiable(t.slackTicks),
    starScores: List.unmodifiable(t.starScores),
  );

  factory BalikConfig.fromJson(Map<String, Object?> j) {
    int i(String k) => j[k] as int;
    List<int> l(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return BalikConfig(
      level: i('level'),
      gameTicks: i('gameTicks'),
      halfW: i('halfW'),
      castMin: i('castMin'),
      castMax: i('castMax'),
      shoalR: l('shoalR'),
      waitMin: i('waitMin'),
      waitSpan: i('waitSpan'),
      farWait: i('farWait'),
      shoalBonus: i('shoalBonus'),
      nibbleMax: l('nibbleMax'),
      nibbleTicks: i('nibbleTicks'),
      biteTicks: l('biteTicks'),
      fishPct: l('fishPct'),
      fishPoints: l('fishPoints'),
      fishPull: l('fishPull'),
      fishSwim: l('fishSwim'),
      fishDist: l('fishDist'),
      pullPct: l('pullPct'),
      maxDist: i('maxDist'),
      hookTension: i('hookTension'),
      snapAt: i('snapAt'),
      reelUp: i('reelUp'),
      slackDown: i('slackDown'),
      reelSpeed: i('reelSpeed'),
      surgeEvery: i('surgeEvery'),
      slackTicks: l('slackTicks'),
      starScores: l('starScores'),
    );
  }

  final int level, gameTicks, halfW, castMin, castMax, waitMin, waitSpan, farWait, shoalBonus, nibbleTicks;
  final int maxDist, hookTension, snapAt, reelUp, slackDown, reelSpeed, surgeEvery;
  final List<int> shoalR, nibbleMax, biteTicks, fishPct, fishPoints, fishPull, fishSwim, fishDist, pullPct;
  final List<int> slackTicks, starScores;
}

/// Where a cast lands: x = trunc(aim × halfW / 100), d = castMin + span × power div 100.
({int x, int d}) castPoint(BalikConfig c, int aim, int power) =>
    (x: (aim * c.halfW) ~/ 100, d: c.castMin + (c.castMax - c.castMin) * power ~/ 100);

/// True while a fake nibble shows on the float (phase wait).
bool nibbling(BalikConfig c, BalikState s) =>
    s.phase == 'wait' && s.nibbles.any((at) => s.timer <= at && s.timer > at - c.nibbleTicks);

class BalikState {
  const BalikState({
    required this.tick,
    required this.phase,
    required this.x,
    required this.d,
    required this.shoalX,
    required this.shoalD,
    required this.timer,
    required this.nibbles,
    required this.fish,
    required this.tension,
    required this.dist,
    required this.slack,
    required this.surge,
    required this.surgeIn,
    required this.hold,
    required this.score,
    required this.caught,
    required this.escaped,
    required this.snaps,
    required this.scared,
    required this.over,
    required this.rng,
  });

  /// 'aim', 'wait', 'bite' or 'fight'.
  final String phase;
  final int tick, x, d, shoalX, shoalD, timer, fish, tension, dist, slack, surge, surgeIn;
  final List<int> nibbles, caught;
  final bool hold, over;
  final int score, escaped, snaps, scared, rng;

  int get caughtTotal => caught.fold(0, (a, b) => a + b);

  Map<String, Object?> toJson() => {
    'tick': tick,
    'phase': phase,
    'x': x,
    'd': d,
    'shoalX': shoalX,
    'shoalD': shoalD,
    'timer': timer,
    'nibbles': nibbles,
    'fish': fish,
    'tension': tension,
    'dist': dist,
    'slack': slack,
    'surge': surge,
    'surgeIn': surgeIn,
    'hold': hold,
    'score': score,
    'caught': caught,
    'escaped': escaped,
    'snaps': snaps,
    'scared': scared,
    'over': over,
    'rng': rng,
  };
}

/// Working copy of a state while an action applies.
class _M {
  _M(BalikState s)
    : tick = s.tick,
      phase = s.phase,
      x = s.x,
      d = s.d,
      shoalX = s.shoalX,
      shoalD = s.shoalD,
      timer = s.timer,
      nibbles = [...s.nibbles],
      fish = s.fish,
      tension = s.tension,
      dist = s.dist,
      slack = s.slack,
      surge = s.surge,
      surgeIn = s.surgeIn,
      hold = s.hold,
      score = s.score,
      caught = [...s.caught],
      escaped = s.escaped,
      snaps = s.snaps,
      scared = s.scared,
      over = s.over,
      rng = s.rng;

  String phase;
  int tick, x, d, shoalX, shoalD, timer, fish, tension, dist, slack, surge, surgeIn;
  List<int> nibbles, caught;
  bool hold, over;
  int score, escaped, snaps, scared, rng;

  BalikState freeze() => BalikState(
    tick: tick,
    phase: phase,
    x: x,
    d: d,
    shoalX: shoalX,
    shoalD: shoalD,
    timer: timer,
    nibbles: List.unmodifiable(nibbles),
    fish: fish,
    tension: tension,
    dist: dist,
    slack: slack,
    surge: surge,
    surgeIn: surgeIn,
    hold: hold,
    score: score,
    caught: List.unmodifiable(caught),
    escaped: escaped,
    snaps: snaps,
    scared: scared,
    over: over,
    rng: rng,
  );

  void toAim() {
    phase = 'aim';
    timer = 0;
    nibbles = [];
    fish = -1;
    tension = 0;
    dist = 0;
    slack = 0;
    surge = 0;
    surgeIn = 0;
    hold = false;
  }
}

/// {by: player, op: cast, aim, power}, {op: strike}, {op: hold, on}, {op: tick, n} or {by: timeout}.
class BalikAction {
  const BalikAction.cast(this.aim, this.power) : by = 'player', op = 'cast', on = false, n = 0;
  const BalikAction.strike() : by = 'player', op = 'strike', aim = 0, power = 0, on = false, n = 0;
  const BalikAction.hold(this.on) : by = 'player', op = 'hold', aim = 0, power = 0, n = 0;
  const BalikAction.tick(this.n) : by = 'player', op = 'tick', aim = 0, power = 0, on = false;
  const BalikAction.timeout() : by = 'timeout', op = '', aim = 0, power = 0, on = false, n = 0;
  const BalikAction._(this.by, this.op, this.aim, this.power, this.on, this.n);

  final String by, op;
  final int aim, power, n;
  final bool on;

  Map<String, Object?> toJson() => switch ((by, op)) {
    ('timeout', _) => {'by': by},
    (_, 'cast') => {'by': by, 'op': op, 'aim': aim, 'power': power},
    (_, 'hold') => {'by': by, 'op': op, 'on': on},
    (_, 'tick') => {'by': by, 'op': op, 'n': n},
    _ => {'by': by, 'op': op},
  };

  @override
  bool operator ==(Object other) =>
      other is BalikAction &&
      other.by == by &&
      other.op == op &&
      other.aim == aim &&
      other.power == power &&
      other.on == on &&
      other.n == n;

  @override
  int get hashCode => Object.hash(by, op, aim, power, on, n);

  @override
  String toString() => toJson().toString();
}

class BalikResult {
  const BalikResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.caught,
    required this.escaped,
    required this.snaps,
    required this.scared,
  });

  final String winner;
  final int stars, score, caught, escaped, snaps, scared;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'caught': caught,
    'escaped': escaped,
    'snaps': snaps,
    'scared': scared,
  };
}

class BalikRules extends MgRules<BalikState, BalikAction, BalikResult> {
  BalikConfig? _cfg;

  BalikConfig get config => _cfg ?? (throw StateError('balik: init first'));

  @override
  String get id => 'balik';

  @override
  int get specVersion => 1;

  @override
  BalikState init(Map<String, Object?> config, int seed) => start(BalikConfig.fromJson(config), seed);

  BalikState start(BalikConfig config, int seed) {
    _cfg = config;
    final m = _M(
      BalikState(
        tick: 0,
        phase: 'aim',
        x: 0,
        d: 0,
        shoalX: 0,
        shoalD: 0,
        timer: 0,
        nibbles: const [],
        fish: -1,
        tension: 0,
        dist: 0,
        slack: 0,
        surge: 0,
        surgeIn: 0,
        hold: false,
        score: 0,
        caught: const [0, 0, 0, 0],
        escaped: 0,
        snaps: 0,
        scared: 0,
        over: false,
        rng: Prng(seed).state,
      ),
    );
    _newShoal(m);
    return m.freeze();
  }

  void _newShoal(_M m) {
    final c = config;
    final r = c.shoalR[c.level - 1];
    final p = Prng(m.rng);
    m.shoalX = p.nextInt(2 * (c.halfW - r) + 1) - (c.halfW - r);
    m.shoalD = c.castMin + r + p.nextInt(c.castMax - c.castMin - 2 * r + 1);
    m.rng = p.state;
  }

  @override
  List<BalikAction> legalActions(BalikState s) => const [];

  @override
  BalikState apply(BalikState s, BalikAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') {
      final m = _M(s)..over = true;
      return m.freeze();
    }
    if (a.by != 'player') throw IllegalAction(id, a);
    final c = config;
    final m = _M(s);
    switch (a.op) {
      case 'cast':
        if (s.phase != 'aim' || a.aim < -100 || a.aim > 100 || a.power < 0 || a.power > 100) {
          throw IllegalAction(id, a);
        }
        final p = castPoint(c, a.aim, a.power);
        m.x = p.x;
        m.d = p.d;
        final r = c.shoalR[c.level - 1];
        final inShoal = (m.x - m.shoalX).abs() <= r && (m.d - m.shoalD).abs() <= r;
        final g = Prng(m.rng);
        m.timer = c.waitMin + g.nextInt(c.waitSpan) + (inShoal ? 0 : c.farWait);
        final n = g.nextInt(c.nibbleMax[c.level - 1] + 1);
        m.nibbles = [for (var k = 0; k < n; k++) c.nibbleTicks + g.nextInt(m.timer - c.nibbleTicks)];
        final roll = math.min(99, g.nextInt(100) + (inShoal ? c.shoalBonus : 0));
        var sum = 0;
        m.fish = c.fishPct.length - 1;
        for (var f = 0; f < c.fishPct.length; f++) {
          sum += c.fishPct[f];
          if (sum > roll) {
            m.fish = f;
            break;
          }
        }
        m.rng = g.state;
        m.phase = 'wait';
      case 'strike':
        if (s.phase == 'wait') {
          m.scared += 1;
          m.toAim();
        } else if (s.phase == 'bite') {
          m
            ..phase = 'fight'
            ..tension = c.hookTension
            ..dist = c.fishDist[s.fish]
            ..slack = 0
            ..surge = 0
            ..surgeIn = 0
            ..hold = true
            ..timer = 0;
        } else {
          throw IllegalAction(id, a);
        }
      case 'hold':
        if (s.phase != 'fight') throw IllegalAction(id, a);
        m.hold = a.on;
      case 'tick':
        if (a.n < 1) throw IllegalAction(id, a);
        for (var k = 0; k < a.n && !m.over; k++) {
          _tick(m);
        }
      default:
        throw IllegalAction(id, a);
    }
    return m.freeze();
  }

  void _tick(_M m) {
    final c = config;
    final l = c.level - 1;
    m.tick += 1;
    switch (m.phase) {
      case 'wait':
        m.timer -= 1;
        if (m.timer == 0) {
          m.phase = 'bite';
          m.timer = c.biteTicks[l];
        }
      case 'bite':
        m.timer -= 1;
        if (m.timer == 0) {
          m.escaped += 1;
          m.toAim();
        }
      case 'fight':
        final f = m.fish;
        if (m.surgeIn == 0) {
          final g = Prng(m.rng);
          m.surge = g.nextInt(c.fishPull[f] * c.pullPct[l] ~/ 100 + 1);
          m.rng = g.state;
          m.surgeIn = c.surgeEvery;
        }
        m.surgeIn -= 1;
        if (m.hold) {
          m.tension += c.reelUp + m.surge;
          m.dist = math.max(0, m.dist - c.reelSpeed);
        } else {
          m.tension = math.max(0, m.tension - c.slackDown);
          m.dist = math.min(c.maxDist, m.dist + c.fishSwim[f]);
        }
        if (m.tension >= c.snapAt) {
          m.snaps += 1;
          m.toAim();
        } else if (m.dist == 0) {
          m.caught[f] += 1;
          m.score += c.fishPoints[f];
          _newShoal(m);
          m.toAim();
        } else if (m.tension == 0) {
          m.slack += 1;
          if (m.slack >= c.slackTicks[l]) {
            m.escaped += 1;
            m.toAim();
          }
        } else {
          m.slack = 0;
        }
    }
    if (m.tick >= c.gameTicks) m.over = true;
  }

  @override
  BalikAction aiAction(BalikState s, int level, Prng ai) => const BalikAction.tick(1);

  @override
  BalikResult? result(BalikState s) {
    if (!s.over) return null;
    final ss = config.starScores;
    final stars = s.score >= ss[0]
        ? 3
        : s.score >= ss[1]
        ? 2
        : s.score >= ss[2]
        ? 1
        : 0;
    return BalikResult(
      winner: stars >= 1 ? 'player' : 'ai',
      stars: stars,
      score: s.score,
      caught: s.caughtTotal,
      escaped: s.escaped,
      snaps: s.snaps,
      scared: s.scared,
    );
  }

  @override
  BalikAction actionFromJson(Map<String, Object?> j) {
    if (j['by'] == 'timeout') return const BalikAction.timeout();
    return BalikAction._(
      j['by'] as String,
      j['op'] as String,
      (j['aim'] as int?) ?? 0,
      (j['power'] as int?) ?? 0,
      (j['on'] as bool?) ?? false,
      (j['n'] as int?) ?? 0,
    );
  }

  @override
  Map<String, Object?> stateToJson(BalikState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(BalikResult r) => r.toJson();
}
