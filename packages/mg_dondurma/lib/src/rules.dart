import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/dondurma.md, version 1. Pure Dart: no Flutter imports here.
class DondurmaConfig {
  const DondurmaConfig({
    required this.level,
    required this.rounds,
    required this.catchAt,
    required this.nearTop,
    required this.flipAt,
    required this.moveTicks,
    required this.windowTicks,
    required this.pauseTicks,
    required this.jitter,
    required this.feintMin,
    required this.feintSpan,
    required this.lockTicks,
    required this.catchPoints,
    required this.perfectBonus,
    required this.missPenalty,
    required this.starScores,
  });

  factory DondurmaConfig.fromTuning(TuningMinigamesDondurma t, int level) => DondurmaConfig(
    level: level,
    rounds: t.rounds,
    catchAt: t.catchAt,
    nearTop: List.unmodifiable(t.nearTop),
    flipAt: List.unmodifiable(t.flipAt),
    moveTicks: List.unmodifiable(t.moveTicks),
    windowTicks: List.unmodifiable(t.windowTicks),
    pauseTicks: List.unmodifiable(t.pauseTicks),
    jitter: t.jitter,
    feintMin: List.unmodifiable(t.feintMin),
    feintSpan: List.unmodifiable(t.feintSpan),
    lockTicks: t.lockTicks,
    catchPoints: t.catchPoints,
    perfectBonus: t.perfectBonus,
    missPenalty: t.missPenalty,
    starScores: List.unmodifiable(t.starScores),
  );

  factory DondurmaConfig.fromJson(Map<String, Object?> j) {
    int i(String k) => j[k] as int;
    List<int> l(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return DondurmaConfig(
      level: i('level'),
      rounds: i('rounds'),
      catchAt: i('catchAt'),
      nearTop: l('nearTop'),
      flipAt: l('flipAt'),
      moveTicks: l('moveTicks'),
      windowTicks: l('windowTicks'),
      pauseTicks: l('pauseTicks'),
      jitter: i('jitter'),
      feintMin: l('feintMin'),
      feintSpan: l('feintSpan'),
      lockTicks: i('lockTicks'),
      catchPoints: i('catchPoints'),
      perfectBonus: i('perfectBonus'),
      missPenalty: i('missPenalty'),
      starScores: l('starScores'),
    );
  }

  final int level, rounds, catchAt, jitter, lockTicks, catchPoints, perfectBonus, missPenalty;
  final List<int> nearTop, flipAt, moveTicks, windowTicks, pauseTicks, feintMin, feintSpan, starScores;
}

/// One stretch of the cone's path: from → to over [ticks]; [real] = the true offer at the hand.
class DondurmaSeg {
  const DondurmaSeg(this.from, this.to, this.ticks, {this.flip = false, this.real = false});

  final int from, to, ticks;
  final bool flip, real;

  Map<String, Object?> toJson() => {'from': from, 'to': to, 'ticks': ticks, 'flip': flip, 'real': real};
}

class DondurmaState {
  const DondurmaState({
    required this.tick,
    required this.round,
    required this.segs,
    required this.seg,
    required this.t,
    required this.p,
    required this.flip,
    required this.lock,
    required this.roundMiss,
    required this.score,
    required this.caught,
    required this.misses,
    required this.lost,
    required this.over,
    required this.rng,
  });

  final int tick, round, seg, t, p, lock, roundMiss, score, caught, misses, lost, rng;
  final List<DondurmaSeg> segs;
  final bool flip, over;

  Map<String, Object?> toJson() => {
    'tick': tick,
    'round': round,
    'segs': [for (final u in segs) u.toJson()],
    'seg': seg,
    't': t,
    'p': p,
    'flip': flip,
    'lock': lock,
    'roundMiss': roundMiss,
    'score': score,
    'caught': caught,
    'misses': misses,
    'lost': lost,
    'over': over,
    'rng': rng,
  };
}

/// The cone can be caught now: upright and at the hand.
bool catchable(DondurmaConfig c, DondurmaState s) => !s.flip && s.p >= c.catchAt;

class _M {
  _M(DondurmaState s)
    : tick = s.tick,
      round = s.round,
      segs = s.segs,
      seg = s.seg,
      t = s.t,
      p = s.p,
      flip = s.flip,
      lock = s.lock,
      roundMiss = s.roundMiss,
      score = s.score,
      caught = s.caught,
      misses = s.misses,
      lost = s.lost,
      over = s.over,
      rng = s.rng;

  int tick, round, seg, t, p, lock, roundMiss, score, caught, misses, lost, rng;
  List<DondurmaSeg> segs;
  bool flip, over;

  DondurmaState freeze() => DondurmaState(
    tick: tick,
    round: round,
    segs: segs,
    seg: seg,
    t: t,
    p: p,
    flip: flip,
    lock: lock,
    roundMiss: roundMiss,
    score: score,
    caught: caught,
    misses: misses,
    lost: lost,
    over: over,
    rng: rng,
  );
}

/// {by: player, op: tap}, {by: player, op: tick, n} or {by: timeout}.
class DondurmaAction {
  const DondurmaAction.tap() : by = 'player', op = 'tap', n = 0;
  const DondurmaAction.tick(this.n) : by = 'player', op = 'tick';
  const DondurmaAction.timeout() : by = 'timeout', op = '', n = 0;
  const DondurmaAction._(this.by, this.op, this.n);

  final String by, op;
  final int n;

  Map<String, Object?> toJson() => by == 'timeout'
      ? {'by': by}
      : op == 'tick'
      ? {'by': by, 'op': op, 'n': n}
      : {'by': by, 'op': op};

  @override
  bool operator ==(Object other) => other is DondurmaAction && other.by == by && other.op == op && other.n == n;

  @override
  int get hashCode => Object.hash(by, op, n);

  @override
  String toString() => toJson().toString();
}

class DondurmaResult {
  const DondurmaResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.caught,
    required this.misses,
    required this.lost,
  });

  final String winner;
  final int stars, score, caught, misses, lost;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'caught': caught,
    'misses': misses,
    'lost': lost,
  };
}

class DondurmaRules extends MgRules<DondurmaState, DondurmaAction, DondurmaResult> {
  DondurmaConfig? _cfg;

  DondurmaConfig get config => _cfg ?? (throw StateError('dondurma: init first'));

  @override
  String get id => 'dondurma';

  @override
  int get specVersion => 1;

  @override
  DondurmaState init(Map<String, Object?> config, int seed) => start(DondurmaConfig.fromJson(config), seed);

  DondurmaState start(DondurmaConfig config, int seed) {
    _cfg = config;
    final m = _M(
      DondurmaState(
        tick: 0,
        round: 1,
        segs: const [],
        seg: 0,
        t: 0,
        p: 0,
        flip: false,
        lock: 0,
        roundMiss: 0,
        score: 0,
        caught: 0,
        misses: 0,
        lost: 0,
        over: false,
        rng: Prng(seed).state,
      ),
    );
    _script(m);
    return m.freeze();
  }

  /// A new round's script (rng calls in spec order) and the cone back at the vendor.
  void _script(_M m) {
    final c = config;
    final l = c.level - 1;
    final g = Prng(m.rng);
    DondurmaSeg pause() => DondurmaSeg(0, 0, c.pauseTicks[l] + g.nextInt(c.jitter + 1));
    final segs = <DondurmaSeg>[];
    final feints = c.feintMin[l] + g.nextInt(c.feintSpan[l] + 1);
    segs.add(pause());
    for (var k = 0; k < feints; k++) {
      final kind = g.nextInt(2);
      final mt = c.moveTicks[l] + g.nextInt(c.jitter + 1);
      final top = kind == 0 ? c.nearTop[l] : 100;
      final flip = kind == 1;
      segs
        ..add(DondurmaSeg(0, top, mt, flip: flip))
        ..add(DondurmaSeg(top, 0, c.moveTicks[l], flip: flip))
        ..add(pause());
    }
    final mt = c.moveTicks[l] + g.nextInt(c.jitter + 1);
    segs
      ..add(DondurmaSeg(0, 100, mt))
      ..add(DondurmaSeg(100, 100, c.windowTicks[l], real: true))
      ..add(DondurmaSeg(100, 0, c.moveTicks[l]));
    m
      ..rng = g.state
      ..segs = List.unmodifiable(segs)
      ..seg = 0
      ..t = 0
      ..p = 0
      ..flip = false
      ..roundMiss = 0;
  }

  void _nextRound(_M m) {
    if (m.round >= config.rounds) {
      m.over = true;
      return;
    }
    m.round += 1;
    _script(m);
  }

  @override
  List<DondurmaAction> legalActions(DondurmaState s) => const [];

  @override
  DondurmaState apply(DondurmaState s, DondurmaAction a) {
    if (s.over) throw IllegalAction(id, a);
    final m = _M(s);
    if (a.by == 'timeout') return (m..over = true).freeze();
    if (a.by != 'player') throw IllegalAction(id, a);
    final c = config;
    if (a.op == 'tap') {
      if (s.lock > 0) return s;
      if (catchable(c, s)) {
        m.caught += 1;
        m.score += c.catchPoints + (s.roundMiss == 0 ? c.perfectBonus : 0);
        _nextRound(m);
      } else {
        m.misses += 1;
        m.roundMiss += 1;
        m.score = math.max(0, m.score - c.missPenalty);
        m.lock = c.lockTicks;
      }
      return m.freeze();
    }
    if (a.op != 'tick' || a.n < 1) throw IllegalAction(id, a);
    for (var k = 0; k < a.n && !m.over; k++) {
      _tick(m);
    }
    return m.freeze();
  }

  void _tick(_M m) {
    final c = config;
    m.tick += 1;
    if (m.lock > 0) m.lock -= 1;
    m.t += 1;
    final u = m.segs[m.seg];
    m.p = u.from + (u.to - u.from) * m.t ~/ u.ticks;
    m.flip = u.flip && m.p >= c.flipAt[c.level - 1];
    if (m.t == u.ticks) {
      m.seg += 1;
      m.t = 0;
      if (m.seg == m.segs.length) {
        m.lost += 1;
        _nextRound(m);
      }
    }
  }

  @override
  DondurmaAction aiAction(DondurmaState s, int level, Prng ai) => const DondurmaAction.tick(1);

  @override
  DondurmaResult? result(DondurmaState s) {
    if (!s.over) return null;
    final ss = config.starScores;
    final stars = s.score >= ss[0]
        ? 3
        : s.score >= ss[1]
        ? 2
        : s.score >= ss[2]
        ? 1
        : 0;
    return DondurmaResult(
      winner: stars >= 1 ? 'player' : 'ai',
      stars: stars,
      score: s.score,
      caught: s.caught,
      misses: s.misses,
      lost: s.lost,
    );
  }

  @override
  DondurmaAction actionFromJson(Map<String, Object?> j) {
    if (j['by'] == 'timeout') return const DondurmaAction.timeout();
    return DondurmaAction._(j['by'] as String, j['op'] as String, (j['n'] as int?) ?? 0);
  }

  @override
  Map<String, Object?> stateToJson(DondurmaState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(DondurmaResult r) => r.toJson();
}
