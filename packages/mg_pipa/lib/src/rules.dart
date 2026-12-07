import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/pipa.md, version 1. Pure Dart: no Flutter imports here.
class PipaConfig {
  const PipaConfig({
    required this.level,
    required this.w,
    required this.baseP,
    required this.baseA,
    required this.startY,
    required this.minY,
    required this.maxY,
    required this.margin,
    required this.speed,
    required this.aiSpeed,
    required this.climb,
    required this.sink,
    required this.stamMax,
    required this.drain,
    required this.regen,
    required this.lineHp,
    required this.pullPower,
    required this.highBonus,
    required this.windTicks,
    required this.windMax,
    required this.crossGap,
    required this.aiReact,
    required this.aiJitter,
    required this.aiRest,
    required this.aiPull,
    required this.roundTicks,
    required this.winsNeeded,
    required this.maxRounds,
    required this.cutPoints,
    required this.starScores,
  });

  factory PipaConfig.fromTuning(TuningMinigamesPipa t, int level) => PipaConfig(
    level: level,
    w: t.w,
    baseP: t.baseP,
    baseA: t.baseA,
    startY: t.startY,
    minY: t.minY,
    maxY: t.maxY,
    margin: t.margin,
    speed: t.speed,
    aiSpeed: List.unmodifiable(t.aiSpeed),
    climb: t.climb,
    sink: t.sink,
    stamMax: t.stamMax,
    drain: t.drain,
    regen: t.regen,
    lineHp: t.lineHp,
    pullPower: t.pullPower,
    highBonus: t.highBonus,
    windTicks: t.windTicks,
    windMax: t.windMax,
    crossGap: t.crossGap,
    aiReact: List.unmodifiable(t.aiReact),
    aiJitter: List.unmodifiable(t.aiJitter),
    aiRest: List.unmodifiable(t.aiRest),
    aiPull: List.unmodifiable(t.aiPull),
    roundTicks: t.roundTicks,
    winsNeeded: t.winsNeeded,
    maxRounds: t.maxRounds,
    cutPoints: t.cutPoints,
    starScores: List.unmodifiable(t.starScores),
  );

  factory PipaConfig.fromJson(Map<String, Object?> j) {
    int i(String k) => j[k] as int;
    List<int> l(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return PipaConfig(
      level: i('level'),
      w: i('w'),
      baseP: i('baseP'),
      baseA: i('baseA'),
      startY: i('startY'),
      minY: i('minY'),
      maxY: i('maxY'),
      margin: i('margin'),
      speed: i('speed'),
      aiSpeed: l('aiSpeed'),
      climb: i('climb'),
      sink: i('sink'),
      stamMax: i('stamMax'),
      drain: i('drain'),
      regen: i('regen'),
      lineHp: i('lineHp'),
      pullPower: i('pullPower'),
      highBonus: i('highBonus'),
      windTicks: i('windTicks'),
      windMax: i('windMax'),
      crossGap: i('crossGap'),
      aiReact: l('aiReact'),
      aiJitter: l('aiJitter'),
      aiRest: l('aiRest'),
      aiPull: l('aiPull'),
      roundTicks: i('roundTicks'),
      winsNeeded: i('winsNeeded'),
      maxRounds: i('maxRounds'),
      cutPoints: i('cutPoints'),
      starScores: l('starScores'),
    );
  }

  final int level, w, baseP, baseA, startY, minY, maxY, margin, speed, climb, sink, stamMax, drain, regen;
  final int lineHp, pullPower, highBonus, windTicks, windMax, crossGap, roundTicks, winsNeeded, maxRounds, cutPoints;
  final List<int> aiSpeed, aiReact, aiJitter, aiRest, aiPull, starScores;
}

class PipaState {
  const PipaState({
    required this.tick,
    required this.round,
    required this.rt,
    required this.px,
    required this.py,
    required this.tx,
    required this.pull,
    required this.stam,
    required this.ax,
    required this.ay,
    required this.atx,
    required this.apull,
    required this.astam,
    required this.pLine,
    required this.aLine,
    required this.cross,
    required this.wind,
    required this.pWins,
    required this.aWins,
    required this.score,
    required this.last,
    required this.over,
    required this.rng,
  });

  final int tick, round, rt, px, py, tx, stam, ax, ay, atx, astam, pLine, aLine, wind, pWins, aWins, score, rng;
  final bool pull, apull, cross, over;

  /// How the last round ended: '', 'cut', 'lost' or 'draw'.
  final String last;

  Map<String, Object?> toJson() => {
    'tick': tick,
    'round': round,
    'rt': rt,
    'px': px,
    'py': py,
    'tx': tx,
    'pull': pull,
    'stam': stam,
    'ax': ax,
    'ay': ay,
    'atx': atx,
    'apull': apull,
    'astam': astam,
    'pLine': pLine,
    'aLine': aLine,
    'cross': cross,
    'wind': wind,
    'pWins': pWins,
    'aWins': aWins,
    'score': score,
    'last': last,
    'over': over,
    'rng': rng,
  };
}

class _M {
  _M(PipaState s)
    : tick = s.tick,
      round = s.round,
      rt = s.rt,
      px = s.px,
      py = s.py,
      tx = s.tx,
      pull = s.pull,
      stam = s.stam,
      ax = s.ax,
      ay = s.ay,
      atx = s.atx,
      apull = s.apull,
      astam = s.astam,
      pLine = s.pLine,
      aLine = s.aLine,
      cross = s.cross,
      wind = s.wind,
      pWins = s.pWins,
      aWins = s.aWins,
      score = s.score,
      last = s.last,
      over = s.over,
      rng = s.rng;

  int tick, round, rt, px, py, tx, stam, ax, ay, atx, astam, pLine, aLine, wind, pWins, aWins, score, rng;
  bool pull, apull, cross, over;
  String last;

  PipaState freeze() => PipaState(
    tick: tick,
    round: round,
    rt: rt,
    px: px,
    py: py,
    tx: tx,
    pull: pull,
    stam: stam,
    ax: ax,
    ay: ay,
    atx: atx,
    apull: apull,
    astam: astam,
    pLine: pLine,
    aLine: aLine,
    cross: cross,
    wind: wind,
    pWins: pWins,
    aWins: aWins,
    score: score,
    last: last,
    over: over,
    rng: rng,
  );
}

/// {by: player, op: steer, x}, {by: player, op: pull, on}, {by: player, op: tick, n} or {by: timeout}.
class PipaAction {
  const PipaAction.steer(this.x) : by = 'player', op = 'steer', on = false, n = 0;
  const PipaAction.pull(this.on) : by = 'player', op = 'pull', x = 0, n = 0;
  const PipaAction.tick(this.n) : by = 'player', op = 'tick', x = 0, on = false;
  const PipaAction.timeout() : by = 'timeout', op = '', x = 0, on = false, n = 0;
  const PipaAction._(this.by, this.op, this.x, this.on, this.n);

  final String by, op;
  final int x, n;
  final bool on;

  Map<String, Object?> toJson() => switch (op) {
    _ when by != 'player' => {'by': by},
    'steer' => {'by': by, 'op': op, 'x': x},
    'pull' => {'by': by, 'op': op, 'on': on},
    _ => {'by': by, 'op': op, 'n': n},
  };

  @override
  bool operator ==(Object other) =>
      other is PipaAction && other.by == by && other.op == op && other.x == x && other.on == on && other.n == n;

  @override
  int get hashCode => Object.hash(by, op, x, on, n);

  @override
  String toString() => toJson().toString();
}

class PipaResult {
  const PipaResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.pWins,
    required this.aWins,
  });

  final String winner;
  final int stars, score, pWins, aWins;

  Map<String, Object?> toJson() => {'winner': winner, 'stars': stars, 'score': score, 'pWins': pWins, 'aWins': aWins};
}

int _clamp(int v, int a, int b) => math.min(b, math.max(a, v));
int _toward(int v, int t, int k) => (t - v).abs() <= k ? t : v + k * (t - v).sign;
int _orient(int ax, int ay, int bx, int by, int cx, int cy) => (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);

/// The two lines (person on the roof → kite) cross strictly.
bool pipaCrossed(PipaConfig c, int px, int py, int ax, int ay) {
  final o1 = _orient(c.baseP, 0, px, py, c.baseA, 0);
  final o2 = _orient(c.baseP, 0, px, py, ax, ay);
  final o3 = _orient(c.baseA, 0, ax, ay, c.baseP, 0);
  final o4 = _orient(c.baseA, 0, ax, ay, px, py);
  return o1 * o2 < 0 && o3 * o4 < 0;
}

class PipaRules extends MgRules<PipaState, PipaAction, PipaResult> {
  PipaConfig? _cfg;

  PipaConfig get config => _cfg ?? (throw StateError('pipa: init first'));

  @override
  String get id => 'pipa';

  @override
  int get specVersion => 1;

  @override
  PipaState init(Map<String, Object?> config, int seed) => start(PipaConfig.fromJson(config), seed);

  PipaState start(PipaConfig config, int seed) {
    _cfg = config;
    final m = _M(
      PipaState(
        tick: 0,
        round: 1,
        rt: 0,
        px: 0,
        py: 0,
        tx: 0,
        pull: false,
        stam: 0,
        ax: 0,
        ay: 0,
        atx: 0,
        apull: false,
        astam: 0,
        pLine: 0,
        aLine: 0,
        cross: false,
        wind: 0,
        pWins: 0,
        aWins: 0,
        score: 0,
        last: '',
        over: false,
        rng: Prng(seed).state,
      ),
    );
    _newRound(m);
    return m.freeze();
  }

  void _newRound(_M m) {
    final c = config;
    m
      ..rt = 0
      ..px = c.baseP - 50
      ..tx = c.baseP - 50
      ..ax = c.baseA + 50
      ..atx = c.baseA + 50
      ..py = c.startY
      ..ay = c.startY
      ..pull = false
      ..apull = false
      ..stam = c.stamMax
      ..astam = c.stamMax
      ..pLine = c.lineHp
      ..aLine = c.lineHp
      ..cross = false
      ..wind = 0;
  }

  @override
  List<PipaAction> legalActions(PipaState s) => const [];

  @override
  PipaState apply(PipaState s, PipaAction a) {
    if (s.over) throw IllegalAction(id, a);
    final m = _M(s);
    if (a.by == 'timeout') return (m..over = true).freeze();
    if (a.by != 'player') throw IllegalAction(id, a);
    final c = config;
    switch (a.op) {
      case 'steer':
        m.tx = _clamp(a.x, c.margin, c.w - c.margin);
      case 'pull':
        m.pull = a.on;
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
    final g = Prng(m.rng);
    m.tick += 1;
    m.rt += 1;
    if ((m.rt - 1) % c.windTicks == 0) m.wind = g.nextInt(2 * c.windMax + 1) - c.windMax;
    if ((m.rt - 1) % c.aiReact[l] == 0) {
      final j = g.nextInt(2 * c.aiJitter[l] + 1) - c.aiJitter[l];
      m.atx = _clamp(m.px - c.crossGap + j, c.margin, c.w - c.margin);
      final roll = g.nextInt(100);
      m.apull = m.astam > c.aiRest[l] && (m.cross || m.ay <= m.py) && roll < c.aiPull[l];
    }
    m.rng = g.state;
    // Kites: the player's, then the rival's.
    final pEff = m.pull && m.stam > 0;
    m.px = _clamp(_toward(m.px, m.tx, c.speed) + m.wind, c.margin, c.w - c.margin);
    if (pEff) {
      m.py = math.min(c.maxY, m.py + c.climb);
      m.stam = math.max(0, m.stam - c.drain);
    } else {
      m.py = math.max(c.minY, m.py - c.sink);
      m.stam = math.min(c.stamMax, m.stam + c.regen);
    }
    final aEff = m.apull && m.astam > 0;
    m.ax = _clamp(_toward(m.ax, m.atx, c.aiSpeed[l]) + m.wind, c.margin, c.w - c.margin);
    if (aEff) {
      m.ay = math.min(c.maxY, m.ay + c.climb);
      m.astam = math.max(0, m.astam - c.drain);
    } else {
      m.ay = math.max(c.minY, m.ay - c.sink);
      m.astam = math.min(c.stamMax, m.astam + c.regen);
    }
    m.cross = pipaCrossed(c, m.px, m.py, m.ax, m.ay);
    if (m.cross) {
      final fp = (pEff ? c.pullPower : 0) + (m.py > m.ay ? c.highBonus : 0);
      final fa = (aEff ? c.pullPower : 0) + (m.ay > m.py ? c.highBonus : 0);
      if (fp > fa) {
        m.aLine = math.max(0, m.aLine - (fp - fa));
      } else if (fa > fp) {
        m.pLine = math.max(0, m.pLine - (fa - fp));
      }
    }
    var ended = false;
    if (m.aLine == 0) {
      m
        ..pWins += 1
        ..score += c.cutPoints + m.pLine
        ..last = 'cut';
      ended = true;
    } else if (m.pLine == 0) {
      m
        ..aWins += 1
        ..last = 'lost';
      ended = true;
    } else if (m.rt == c.roundTicks) {
      m.last = 'draw';
      ended = true;
    }
    if (!ended) return;
    if (m.pWins == c.winsNeeded || m.aWins == c.winsNeeded || m.round == c.maxRounds) {
      m.over = true;
      return;
    }
    m.round += 1;
    _newRound(m);
  }

  @override
  PipaAction aiAction(PipaState s, int level, Prng ai) => const PipaAction.tick(1);

  @override
  PipaResult? result(PipaState s) {
    if (!s.over) return null;
    final winner = s.pWins > s.aWins
        ? 'player'
        : s.aWins > s.pWins
        ? 'ai'
        : 'draw';
    final ss = config.starScores;
    final stars = winner != 'player'
        ? 0
        : s.score >= ss[0]
        ? 3
        : s.score >= ss[1]
        ? 2
        : 1;
    return PipaResult(winner: winner, stars: stars, score: s.score, pWins: s.pWins, aWins: s.aWins);
  }

  @override
  PipaAction actionFromJson(Map<String, Object?> j) {
    if (j['by'] != 'player') return PipaAction._(j['by'] as String, '', 0, false, 0);
    return PipaAction._(
      'player',
      j['op'] as String,
      (j['x'] as int?) ?? 0,
      (j['on'] as bool?) ?? false,
      (j['n'] as int?) ?? 0,
    );
  }

  @override
  Map<String, Object?> stateToJson(PipaState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(PipaResult r) => r.toJson();
}
