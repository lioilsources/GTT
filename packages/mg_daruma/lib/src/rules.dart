import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/daruma.md, version 1 (engine `flick`, an integer model of strike power, window
/// and wobble instead of physics). Pure Dart: no Flutter imports here.
class DarumaConfig {
  const DarumaConfig({
    required this.level,
    required this.towers,
    required this.blocks,
    required this.idealPower,
    required this.window,
    required this.perfectW,
    required this.goodW,
    required this.jitter,
    required this.settlePct,
    required this.wobStep,
    required this.weakWob,
    required this.strongWob,
    required this.strongStep,
    required this.wobMax,
    required this.perfectPts,
    required this.goodPts,
    required this.okPts,
    required this.clearBonus,
    required this.starPct,
  });

  factory DarumaConfig.fromTuning(TuningMinigamesDaruma t, int level) => DarumaConfig(
    level: level,
    towers: t.towers,
    blocks: t.blocks,
    idealPower: List.unmodifiable(t.idealPower),
    window: List.unmodifiable(t.window),
    perfectW: t.perfectW,
    goodW: t.goodW,
    jitter: List.unmodifiable(t.jitter),
    settlePct: t.settlePct,
    wobStep: t.wobStep,
    weakWob: t.weakWob,
    strongWob: t.strongWob,
    strongStep: t.strongStep,
    wobMax: t.wobMax,
    perfectPts: t.perfectPts,
    goodPts: t.goodPts,
    okPts: t.okPts,
    clearBonus: t.clearBonus,
    starPct: List.unmodifiable(t.starPct),
  );

  factory DarumaConfig.fromJson(Map<String, Object?> j) {
    List<int> ints(String k) => List.unmodifiable((j[k] as List).cast<int>());
    int i(String k) => j[k] as int;
    return DarumaConfig(
      level: i('level'),
      towers: i('towers'),
      blocks: i('blocks'),
      idealPower: ints('idealPower'),
      window: ints('window'),
      perfectW: i('perfectW'),
      goodW: i('goodW'),
      jitter: ints('jitter'),
      settlePct: i('settlePct'),
      wobStep: i('wobStep'),
      weakWob: i('weakWob'),
      strongWob: i('strongWob'),
      strongStep: i('strongStep'),
      wobMax: i('wobMax'),
      perfectPts: i('perfectPts'),
      goodPts: i('goodPts'),
      okPts: i('okPts'),
      clearBonus: i('clearBonus'),
      starPct: ints('starPct'),
    );
  }

  final int level, towers, blocks, perfectW, goodW, settlePct, wobStep, weakWob, strongWob, strongStep, wobMax;
  final int perfectPts, goodPts, okPts, clearBonus;
  final List<int> idealPower, window, jitter, starPct;

  /// Level index 0–4 (level clipped to 1–5).
  int get lvl => level.clamp(1, 5) - 1;

  /// All perfect, every tower cleared.
  int get maxScore => towers * (blocks * perfectPts + clearBonus);
}

/// Result of the last strike (state field `last`).
abstract final class DarumaLast {
  static const none = 0, perfect = 1, good = 2, ok = 3, weak = 4, strong = 5;
}

class DarumaState {
  const DarumaState({
    required this.tower,
    required this.blocks,
    required this.wob,
    required this.strikes,
    required this.knocked,
    required this.perfect,
    required this.good,
    required this.ok,
    required this.last,
    required this.cleared,
    required this.toppled,
    required this.score,
    required this.over,
    required this.rng,
  });

  final int tower;

  /// Weights of the remaining blocks from the bottom: 0 light, 1 medium, 2 heavy.
  final List<int> blocks;
  final int wob, strikes, knocked, perfect, good, ok, last, cleared, toppled, score;
  final bool over;
  final int rng;

  DarumaState copyWith({
    int? tower,
    List<int>? blocks,
    int? wob,
    int? strikes,
    int? knocked,
    int? perfect,
    int? good,
    int? ok,
    int? last,
    int? cleared,
    int? toppled,
    int? score,
    bool? over,
    int? rng,
  }) => DarumaState(
    tower: tower ?? this.tower,
    blocks: blocks ?? this.blocks,
    wob: wob ?? this.wob,
    strikes: strikes ?? this.strikes,
    knocked: knocked ?? this.knocked,
    perfect: perfect ?? this.perfect,
    good: good ?? this.good,
    ok: ok ?? this.ok,
    last: last ?? this.last,
    cleared: cleared ?? this.cleared,
    toppled: toppled ?? this.toppled,
    score: score ?? this.score,
    over: over ?? this.over,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'tower': tower,
    'blocks': blocks,
    'wob': wob,
    'strikes': strikes,
    'knocked': knocked,
    'perfect': perfect,
    'good': good,
    'ok': ok,
    'last': last,
    'cleared': cleared,
    'toppled': toppled,
    'score': score,
    'over': over,
    'rng': rng,
  };
}

/// {by: player, op: strike, power} or {by: timeout}. Fields stay as read so [DarumaRules.apply]
/// can reject malformed ones (power null = not an integer).
class DarumaAction {
  const DarumaAction._(this.by, this.op, this.power);
  const DarumaAction.strike(int power) : this._('player', 'strike', power);
  const DarumaAction.timeout() : this._('timeout', '', null);

  factory DarumaAction.fromJson(Map<String, Object?> j) {
    final p = j['power'];
    return DarumaAction._(j['by'] as String? ?? '', j['op'] as String? ?? '', p is int ? p : null);
  }

  final String by, op;
  final int? power;

  Map<String, Object?> toJson() => by == 'timeout' ? {'by': by} : {'by': by, 'op': op, 'power': power};

  @override
  String toString() => toJson().toString();
}

class DarumaResult {
  const DarumaResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.pct,
    required this.cleared,
    required this.toppled,
    required this.knocked,
  });

  final String winner;
  final int stars, score, pct, cleared, toppled, knocked;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'pct': pct,
    'cleared': cleared,
    'toppled': toppled,
    'knocked': knocked,
  };
}

/// A new tower's block weights, bottom first.
List<int> _newTower(DarumaConfig c, Prng r) => List.unmodifiable([for (var k = 0; k < c.blocks; k++) r.nextInt(3)]);

class DarumaRules extends MgRules<DarumaState, DarumaAction, DarumaResult> {
  DarumaConfig? _cfg;

  DarumaConfig get config => _cfg ?? (throw StateError('daruma: init first'));

  @override
  String get id => 'daruma';

  @override
  int get specVersion => 1;

  @override
  DarumaState init(Map<String, Object?> config, int seed) => start(DarumaConfig.fromJson(config), seed);

  DarumaState start(DarumaConfig c, int seed) {
    _cfg = c;
    final r = Prng(seed);
    final blocks = _newTower(c, r);
    return DarumaState(
      tower: 1,
      blocks: blocks,
      wob: 0,
      strikes: 0,
      knocked: 0,
      perfect: 0,
      good: 0,
      ok: 0,
      last: DarumaLast.none,
      cleared: 0,
      toppled: 0,
      score: 0,
      over: false,
      rng: r.state,
    );
  }

  @override
  List<DarumaAction> legalActions(DarumaState s) => const [];

  bool legal(DarumaState s, DarumaAction a) {
    final p = a.power;
    return !s.over && a.by == 'player' && a.op == 'strike' && p != null && p >= 1 && p <= 100;
  }

  @override
  DarumaState apply(DarumaState s, DarumaAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true);
    if (!legal(s, a)) throw IllegalAction(id, a);
    final c = config;
    final l = c.lvl;
    final r = Prng(s.rng);
    final j = c.jitter[l];
    final p = a.power! + r.nextInt(2 * j + 1) - j;
    final d = p - c.idealPower[s.blocks.first];
    final w = c.window[l];
    var wob = s.wob * c.settlePct ~/ 100;
    var score = s.score, perfect = s.perfect, good = s.good, ok = s.ok;
    int last;
    var out = true;
    if (d < -w) {
      wob += c.weakWob;
      last = DarumaLast.weak;
      out = false;
    } else if (d > w) {
      wob += c.strongWob + (d - w) * c.strongStep;
      last = DarumaLast.strong;
    } else {
      final e = d.abs();
      wob += e * c.wobStep;
      if (e <= c.perfectW) {
        score += c.perfectPts;
        perfect++;
        last = DarumaLast.perfect;
      } else if (e <= c.goodW) {
        score += c.goodPts;
        good++;
        last = DarumaLast.good;
      } else {
        score += c.okPts;
        ok++;
        last = DarumaLast.ok;
      }
    }
    var blocks = out ? List<int>.unmodifiable(s.blocks.sublist(1)) : s.blocks;
    final knocked = s.knocked + (out ? 1 : 0);
    var toppled = s.toppled, cleared = s.cleared, tower = s.tower;
    var over = false;
    var ended = false;
    if (wob >= c.wobMax) {
      toppled++;
      ended = true;
    } else if (blocks.isEmpty) {
      cleared++;
      score += c.clearBonus;
      ended = true;
    }
    if (ended) {
      tower++;
      if (tower > c.towers) {
        over = true;
      } else {
        blocks = _newTower(c, r);
        wob = 0;
      }
    }
    return DarumaState(
      tower: tower,
      blocks: blocks,
      wob: wob,
      strikes: s.strikes + 1,
      knocked: knocked,
      perfect: perfect,
      good: good,
      ok: ok,
      last: last,
      cleared: cleared,
      toppled: toppled,
      score: score,
      over: over,
      rng: r.state,
    );
  }

  /// Only for tests (the AI does not play): the ideal power for the bottom block.
  @override
  DarumaAction aiAction(DarumaState s, int level, Prng ai) {
    if (s.over) throw IllegalAction(id, {'by': 'ai'});
    return DarumaAction.strike(config.idealPower[s.blocks.first]);
  }

  @override
  DarumaResult? result(DarumaState s) {
    if (!s.over) return null;
    final c = config;
    final max = c.maxScore;
    final pct = max > 0 ? s.score * 100 ~/ max : 0;
    final stars = pct >= c.starPct[0]
        ? 3
        : pct >= c.starPct[1]
        ? 2
        : pct >= c.starPct[2]
        ? 1
        : 0;
    return DarumaResult(
      winner: stars >= 1 ? 'player' : 'ai',
      stars: stars,
      score: s.score,
      pct: pct,
      cleared: s.cleared,
      toppled: s.toppled,
      knocked: s.knocked,
    );
  }

  @override
  DarumaAction actionFromJson(Map<String, Object?> j) => DarumaAction.fromJson(j);

  @override
  Map<String, Object?> stateToJson(DarumaState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(DarumaResult r) => r.toJson();
}

/// Swipe → power 1–100: |dx| over `fullSwipe` ‰ of the play width (specs/minigames/daruma.md "UI").
int darumaSwipePower(double dx, double width, int fullSwipe) {
  final full = fullSwipe * width / 1000;
  if (full <= 0) return 1;
  return math.max(1, math.min(100, (dx.abs() * 100 / full).round()));
}
