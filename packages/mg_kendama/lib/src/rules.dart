import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/kendama.md, version 1 (engine `rhythm`). Pure Dart: no Flutter imports here.
class KendamaConfig {
  const KendamaConfig({
    required this.level,
    required this.catches,
    required this.introCatches,
    required this.startGapMs,
    required this.minGapMs,
    required this.speedupEvery,
    required this.speedupMs,
    required this.spikeExtraMs,
    required this.spikePct,
    required this.perfectMs,
    required this.goodMs,
    required this.okMs,
    required this.maxDrops,
    required this.perfectPts,
    required this.goodPts,
    required this.okPts,
    required this.spikeMult,
    required this.comboStep,
    required this.maxMult,
    required this.starPct,
  });

  factory KendamaConfig.fromTuning(TuningMinigamesKendama t, int level) => KendamaConfig(
    level: level,
    catches: t.catches,
    introCatches: t.introCatches,
    startGapMs: List.unmodifiable(t.startGapMs),
    minGapMs: List.unmodifiable(t.minGapMs),
    speedupEvery: t.speedupEvery,
    speedupMs: t.speedupMs,
    spikeExtraMs: t.spikeExtraMs,
    spikePct: List.unmodifiable(t.spikePct),
    perfectMs: t.perfectMs,
    goodMs: t.goodMs,
    okMs: t.okMs,
    maxDrops: t.maxDrops,
    perfectPts: t.perfectPts,
    goodPts: t.goodPts,
    okPts: t.okPts,
    spikeMult: t.spikeMult,
    comboStep: t.comboStep,
    maxMult: t.maxMult,
    starPct: List.unmodifiable(t.starPct),
  );

  factory KendamaConfig.fromJson(Map<String, Object?> j) {
    List<int> ints(String k) => List.unmodifiable((j[k] as List).cast<int>());
    int i(String k) => j[k] as int;
    return KendamaConfig(
      level: i('level'),
      catches: i('catches'),
      introCatches: i('introCatches'),
      startGapMs: ints('startGapMs'),
      minGapMs: ints('minGapMs'),
      speedupEvery: i('speedupEvery'),
      speedupMs: i('speedupMs'),
      spikeExtraMs: i('spikeExtraMs'),
      spikePct: ints('spikePct'),
      perfectMs: i('perfectMs'),
      goodMs: i('goodMs'),
      okMs: i('okMs'),
      maxDrops: i('maxDrops'),
      perfectPts: i('perfectPts'),
      goodPts: i('goodPts'),
      okPts: i('okPts'),
      spikeMult: i('spikeMult'),
      comboStep: i('comboStep'),
      maxMult: i('maxMult'),
      starPct: ints('starPct'),
    );
  }

  final int level, catches, introCatches, speedupEvery, speedupMs, spikeExtraMs, perfectMs, goodMs, okMs, maxDrops;
  final int perfectPts, goodPts, okPts, spikeMult, comboStep, maxMult;
  final List<int> startGapMs, minGapMs, spikePct, starPct;

  /// Gap (ms) from catch i − 1 to catch i ≥ 1 (spec "Rozestupy"); a spike flies higher.
  int gap(List<int> kinds, int i) =>
      math.max(minGapMs[level - 1], startGapMs[level - 1] - (i ~/ speedupEvery) * speedupMs) +
      (kinds[i] == 1 ? spikeExtraMs : 0);

  /// Catch times (ms from the start), the first catch at [leadInMs].
  List<int> catchTimes(List<int> kinds, int leadInMs) {
    final out = <int>[];
    for (var i = 0; i < catches; i++) {
      out.add(i == 0 ? leadInMs : out[i - 1] + gap(kinds, i));
    }
    return out;
  }

  /// Combo multiplier for a combo count.
  int mult(int combo) => 1 + math.min(combo ~/ comboStep, maxMult - 1);

  /// All perfect with an unbroken combo.
  int maxScore(List<int> kinds) {
    var m = 0;
    for (var i = 0; i < catches; i++) {
      m += perfectPts * (kinds[i] == 1 ? spikeMult : 1) * mult(i + 1);
    }
    return m;
  }
}

class KendamaState {
  const KendamaState({
    required this.kinds,
    required this.next,
    required this.score,
    required this.combo,
    required this.bestCombo,
    required this.drops,
    required this.perfect,
    required this.good,
    required this.ok,
    required this.misses,
    required this.over,
    required this.rng,
  });

  /// 0 cup (tap), 1 spike (swipe up) per catch.
  final List<int> kinds;
  final int next, score, combo, bestCombo, drops, perfect, good, ok, misses;
  final bool over;
  final int rng;

  KendamaState copyWith({
    int? next,
    int? score,
    int? combo,
    int? bestCombo,
    int? drops,
    int? perfect,
    int? good,
    int? ok,
    int? misses,
    bool? over,
  }) => KendamaState(
    kinds: kinds,
    next: next ?? this.next,
    score: score ?? this.score,
    combo: combo ?? this.combo,
    bestCombo: bestCombo ?? this.bestCombo,
    drops: drops ?? this.drops,
    perfect: perfect ?? this.perfect,
    good: good ?? this.good,
    ok: ok ?? this.ok,
    misses: misses ?? this.misses,
    over: over ?? this.over,
    rng: rng,
  );

  Map<String, Object?> toJson() => {
    'kinds': kinds,
    'next': next,
    'score': score,
    'combo': combo,
    'bestCombo': bestCombo,
    'drops': drops,
    'perfect': perfect,
    'good': good,
    'ok': ok,
    'misses': misses,
    'over': over,
    'rng': rng,
  };
}

/// {by: player, op: hit, input, errMs}, {by: player, op: miss} or {by: timeout}. Fields stay as
/// read so [KendamaRules.apply] can reject malformed ones.
class KendamaAction {
  const KendamaAction._(this.by, this.op, this.input, this.errMs);
  const KendamaAction.hit(int input, int errMs) : this._('player', 'hit', input, errMs);
  const KendamaAction.miss() : this._('player', 'miss', null, null);
  const KendamaAction.timeout() : this._('timeout', '', null, null);

  factory KendamaAction.fromJson(Map<String, Object?> j) {
    final input = j['input'], err = j['errMs'];
    return KendamaAction._(
      j['by'] as String? ?? '',
      j['op'] as String? ?? '',
      input is int ? input : (input == null ? null : -1),
      err is int ? err : null,
    );
  }

  final String by, op;
  final int? input, errMs;

  Map<String, Object?> toJson() => switch ((by, op)) {
    ('timeout', _) => {'by': by},
    (_, 'hit') => {'by': by, 'op': op, 'input': input, 'errMs': errMs},
    _ => {'by': by, 'op': op},
  };

  @override
  String toString() => toJson().toString();
}

class KendamaResult {
  const KendamaResult(this.winner, this.stars, this.score, this.pct, this.bestCombo, this.misses);
  final String winner;
  final int stars, score, pct, bestCombo, misses;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'pct': pct,
    'bestCombo': bestCombo,
    'misses': misses,
  };
}

class KendamaRules extends MgRules<KendamaState, KendamaAction, KendamaResult> {
  KendamaConfig? _cfg;

  KendamaConfig get config => _cfg ?? (throw StateError('kendama: init first'));

  @override
  String get id => 'kendama';

  @override
  int get specVersion => 1;

  @override
  KendamaState init(Map<String, Object?> config, int seed) => start(KendamaConfig.fromJson(config), seed);

  /// One generator; it draws only for catches from introCatches on, in catch order.
  KendamaState start(KendamaConfig c, int seed) {
    _cfg = c;
    final r = Prng(seed);
    final pct = c.spikePct[c.level - 1];
    final kinds = <int>[
      for (var i = 0; i < c.catches; i++)
        if (i < c.introCatches) 0 else (r.nextInt(100) < pct ? 1 : 0),
    ];
    return KendamaState(
      kinds: List.unmodifiable(kinds),
      next: 0,
      score: 0,
      combo: 0,
      bestCombo: 0,
      drops: 0,
      perfect: 0,
      good: 0,
      ok: 0,
      misses: 0,
      over: false,
      rng: r.state,
    );
  }

  @override
  List<KendamaAction> legalActions(KendamaState s) =>
      s.over ? const [] : [KendamaAction.hit(s.kinds[s.next], 0), const KendamaAction.miss()];

  @override
  KendamaState apply(KendamaState s, KendamaAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true);
    if (a.by != 'player') throw IllegalAction(id, a);
    final c = config;
    final kind = s.kinds[s.next];
    var n = s;
    bool missed;
    if (a.op == 'miss') {
      missed = true;
    } else if (a.op == 'hit') {
      final input = a.input, err = a.errMs;
      if ((input != 0 && input != 1) || err == null) throw IllegalAction(id, a);
      final e = err.abs();
      missed = input != kind || e > c.okMs;
      if (!missed) {
        final combo = s.combo + 1;
        final mult = c.mult(combo);
        final perfect = e <= c.perfectMs, good = !perfect && e <= c.goodMs, ok = !perfect && !good;
        final base = perfect ? c.perfectPts : (good ? c.goodPts : c.okPts);
        n = s.copyWith(
          combo: combo,
          bestCombo: math.max(s.bestCombo, combo),
          perfect: s.perfect + (perfect ? 1 : 0),
          good: s.good + (good ? 1 : 0),
          ok: s.ok + (ok ? 1 : 0),
          score: s.score + base * (kind == 1 ? c.spikeMult : 1) * mult,
        );
      }
    } else {
      throw IllegalAction(id, a);
    }
    if (missed) n = n.copyWith(misses: n.misses + 1, drops: n.drops + 1, combo: 0);
    final next = n.next + 1;
    return n.copyWith(next: next, over: next == c.catches || n.drops == c.maxDrops);
  }

  @override
  KendamaAction aiAction(KendamaState s, int level, Prng ai) => throw StateError('kendama: no opponent');

  @override
  KendamaResult? result(KendamaState s) {
    if (!s.over) return null;
    final c = config;
    final max = c.maxScore(s.kinds);
    final pct = max > 0 ? s.score * 100 ~/ max : 0;
    final stars = pct >= c.starPct[0]
        ? 3
        : pct >= c.starPct[1]
        ? 2
        : pct >= c.starPct[2]
        ? 1
        : 0;
    return KendamaResult(stars >= 1 ? 'player' : 'ai', stars, s.score, pct, s.bestCombo, s.misses);
  }

  @override
  KendamaAction actionFromJson(Map<String, Object?> j) => KendamaAction.fromJson(j);

  @override
  Map<String, Object?> stateToJson(KendamaState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(KendamaResult r) => r.toJson();
}

/// Which catch an input at [atMs] belongs to: `next` when it comes at most okMs before its time
/// or later; null (ignored) when earlier. Returns floor(atMs − catch time).
int? inputErr(List<int> times, int next, double atMs, int okMs) {
  if (next >= times.length || atMs < times[next] - okMs) return null;
  return (atMs - times[next]).floor();
}
