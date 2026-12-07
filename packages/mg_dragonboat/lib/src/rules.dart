import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/dragonboat.md, version 1 (engine `rhythm`). Pure Dart: no Flutter imports here.
class DragonboatConfig {
  const DragonboatConfig({
    required this.level,
    required this.course,
    required this.maxStrokes,
    required this.startGapMs,
    required this.minGapMs,
    required this.speedupEvery,
    required this.speedupMs,
    required this.perfectMs,
    required this.goodMs,
    required this.okMs,
    required this.perfectGain,
    required this.goodGain,
    required this.okGain,
    required this.missGain,
    required this.comboStep,
    required this.maxBonus,
    required this.maxStamina,
    required this.powerCost,
    required this.regen,
    required this.powerPct,
    required this.npcBase,
    required this.npcSkill,
    required this.npcJitter,
    required this.perfectPts,
    required this.goodPts,
    required this.okPts,
    required this.powerMult,
  });

  factory DragonboatConfig.fromTuning(TuningMinigamesDragonboat t, int level) => DragonboatConfig(
    level: level,
    course: t.course,
    maxStrokes: t.maxStrokes,
    startGapMs: List.unmodifiable(t.startGapMs),
    minGapMs: List.unmodifiable(t.minGapMs),
    speedupEvery: t.speedupEvery,
    speedupMs: t.speedupMs,
    perfectMs: t.perfectMs,
    goodMs: t.goodMs,
    okMs: t.okMs,
    perfectGain: t.perfectGain,
    goodGain: t.goodGain,
    okGain: t.okGain,
    missGain: t.missGain,
    comboStep: t.comboStep,
    maxBonus: t.maxBonus,
    maxStamina: t.maxStamina,
    powerCost: t.powerCost,
    regen: t.regen,
    powerPct: t.powerPct,
    npcBase: List.unmodifiable(t.npcBase),
    npcSkill: List.unmodifiable(t.npcSkill),
    npcJitter: t.npcJitter,
    perfectPts: t.perfectPts,
    goodPts: t.goodPts,
    okPts: t.okPts,
    powerMult: t.powerMult,
  );

  factory DragonboatConfig.fromJson(Map<String, Object?> j) {
    List<int> ints(String k) => List.unmodifiable((j[k] as List).cast<int>());
    int i(String k) => j[k] as int;
    return DragonboatConfig(
      level: i('level'),
      course: i('course'),
      maxStrokes: i('maxStrokes'),
      startGapMs: ints('startGapMs'),
      minGapMs: ints('minGapMs'),
      speedupEvery: i('speedupEvery'),
      speedupMs: i('speedupMs'),
      perfectMs: i('perfectMs'),
      goodMs: i('goodMs'),
      okMs: i('okMs'),
      perfectGain: i('perfectGain'),
      goodGain: i('goodGain'),
      okGain: i('okGain'),
      missGain: i('missGain'),
      comboStep: i('comboStep'),
      maxBonus: i('maxBonus'),
      maxStamina: i('maxStamina'),
      powerCost: i('powerCost'),
      regen: i('regen'),
      powerPct: i('powerPct'),
      npcBase: ints('npcBase'),
      npcSkill: ints('npcSkill'),
      npcJitter: i('npcJitter'),
      perfectPts: i('perfectPts'),
      goodPts: i('goodPts'),
      okPts: i('okPts'),
      powerMult: i('powerMult'),
    );
  }

  final int level, course, maxStrokes, speedupEvery, speedupMs, perfectMs, goodMs, okMs;
  final int perfectGain, goodGain, okGain, missGain, comboStep, maxBonus;
  final int maxStamina, powerCost, regen, powerPct, npcJitter, perfectPts, goodPts, okPts, powerMult;
  final List<int> startGapMs, minGapMs, npcBase, npcSkill;

  /// Gap (ms) from beat i − 1 to beat i ≥ 1 (spec "Rozestupy úderů").
  int gap(int i) => math.max(minGapMs[level - 1], startGapMs[level - 1] - (i ~/ speedupEvery) * speedupMs);

  /// Beat times (ms from the start) of all [maxStrokes] beats, the first at [leadInMs].
  List<int> beatTimes(int leadInMs) {
    final out = <int>[];
    for (var i = 0; i < maxStrokes; i++) {
      out.add(i == 0 ? leadInMs : out[i - 1] + gap(i));
    }
    return out;
  }
}

class DragonboatState {
  const DragonboatState({
    required this.next,
    required this.dist,
    required this.npc,
    required this.stamina,
    required this.combo,
    required this.bestCombo,
    required this.score,
    required this.perfect,
    required this.good,
    required this.ok,
    required this.misses,
    required this.powers,
    required this.over,
    required this.rng,
  });

  final int next, dist;

  /// Distance of each rival boat.
  final List<int> npc;
  final int stamina, combo, bestCombo, score, perfect, good, ok, misses, powers;
  final bool over;
  final int rng;

  /// 1 + rivals strictly ahead of the player (a tie goes to the player).
  int get place => 1 + npc.where((d) => d > dist).length;

  DragonboatState copyWith({
    int? next,
    int? dist,
    List<int>? npc,
    int? stamina,
    int? combo,
    int? bestCombo,
    int? score,
    int? perfect,
    int? good,
    int? ok,
    int? misses,
    int? powers,
    bool? over,
    int? rng,
  }) => DragonboatState(
    next: next ?? this.next,
    dist: dist ?? this.dist,
    npc: npc ?? this.npc,
    stamina: stamina ?? this.stamina,
    combo: combo ?? this.combo,
    bestCombo: bestCombo ?? this.bestCombo,
    score: score ?? this.score,
    perfect: perfect ?? this.perfect,
    good: good ?? this.good,
    ok: ok ?? this.ok,
    misses: misses ?? this.misses,
    powers: powers ?? this.powers,
    over: over ?? this.over,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'next': next,
    'dist': dist,
    'npc': npc,
    'stamina': stamina,
    'combo': combo,
    'bestCombo': bestCombo,
    'score': score,
    'perfect': perfect,
    'good': good,
    'ok': ok,
    'misses': misses,
    'powers': powers,
    'over': over,
    'rng': rng,
  };
}

/// {by: player, op: hit, input, errMs}, {by: player, op: miss} or {by: timeout}. Fields stay as
/// read so [DragonboatRules.apply] can reject malformed ones.
class DragonboatAction {
  const DragonboatAction._(this.by, this.op, this.input, this.errMs);
  const DragonboatAction.hit(int input, int errMs) : this._('player', 'hit', input, errMs);
  const DragonboatAction.miss() : this._('player', 'miss', null, null);
  const DragonboatAction.timeout() : this._('timeout', '', null, null);

  factory DragonboatAction.fromJson(Map<String, Object?> j) {
    final input = j['input'], err = j['errMs'];
    return DragonboatAction._(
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

class DragonboatResult {
  const DragonboatResult(this.winner, this.stars, this.score, this.place, this.dist, this.bestCombo, this.misses);
  final String winner;
  final int stars, score, place, dist, bestCombo, misses;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'place': place,
    'dist': dist,
    'bestCombo': bestCombo,
    'misses': misses,
  };
}

class DragonboatRules extends MgRules<DragonboatState, DragonboatAction, DragonboatResult> {
  DragonboatConfig? _cfg;

  DragonboatConfig get config => _cfg ?? (throw StateError('dragonboat: init first'));

  @override
  String get id => 'dragonboat';

  @override
  int get specVersion => 1;

  @override
  DragonboatState init(Map<String, Object?> config, int seed) => start(DragonboatConfig.fromJson(config), seed);

  /// No draws at init; the generator moves the rivals after every stroke.
  DragonboatState start(DragonboatConfig c, int seed) {
    _cfg = c;
    return DragonboatState(
      next: 0,
      dist: 0,
      npc: List.unmodifiable(List.filled(c.npcSkill.length, 0)),
      stamina: c.maxStamina,
      combo: 0,
      bestCombo: 0,
      score: 0,
      perfect: 0,
      good: 0,
      ok: 0,
      misses: 0,
      powers: 0,
      over: false,
      rng: Prng(seed).state,
    );
  }

  @override
  List<DragonboatAction> legalActions(DragonboatState s) =>
      s.over ? const [] : const [DragonboatAction.hit(0, 0), DragonboatAction.hit(1, 0), DragonboatAction.miss()];

  @override
  DragonboatState apply(DragonboatState s, DragonboatAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true);
    if (a.by != 'player') throw IllegalAction(id, a);
    final c = config;
    var n = s;
    bool missed;
    if (a.op == 'miss') {
      missed = true;
    } else if (a.op == 'hit') {
      final input = a.input, err = a.errMs;
      if ((input != 0 && input != 1) || err == null) throw IllegalAction(id, a);
      final e = err.abs();
      missed = e > c.okMs;
      if (!missed) {
        final combo = s.combo + 1;
        final perfect = e <= c.perfectMs, good = !perfect && e <= c.goodMs, ok = !perfect && !good;
        var gain = perfect ? c.perfectGain : (good ? c.goodGain : c.okGain);
        final pts = perfect ? c.perfectPts : (good ? c.goodPts : c.okPts);
        gain += math.min(combo ~/ c.comboStep, c.maxBonus);
        final power = input == 1 && s.stamina >= c.powerCost;
        if (power) gain = gain * c.powerPct ~/ 100;
        n = s.copyWith(
          combo: combo,
          bestCombo: math.max(s.bestCombo, combo),
          perfect: s.perfect + (perfect ? 1 : 0),
          good: s.good + (good ? 1 : 0),
          ok: s.ok + (ok ? 1 : 0),
          stamina: power ? s.stamina - c.powerCost : math.min(c.maxStamina, s.stamina + c.regen),
          powers: s.powers + (power ? 1 : 0),
          score: s.score + (power ? pts * c.powerMult : pts),
          dist: s.dist + gain,
        );
      }
    } else {
      throw IllegalAction(id, a);
    }
    if (missed) n = n.copyWith(misses: n.misses + 1, combo: 0, dist: n.dist + c.missGain);
    final r = Prng(n.rng);
    final base = c.npcBase[c.level - 1];
    final npc = List<int>.unmodifiable([
      for (var k = 0; k < n.npc.length; k++) n.npc[k] + base + c.npcSkill[k] + r.nextInt(c.npcJitter + 1),
    ]);
    final next = n.next + 1;
    return n.copyWith(
      npc: npc,
      rng: r.state,
      next: next,
      over: n.dist >= c.course || npc.any((d) => d >= c.course) || next == c.maxStrokes,
    );
  }

  @override
  DragonboatAction aiAction(DragonboatState s, int level, Prng ai) =>
      throw StateError('dragonboat: no opponent on turn');

  @override
  DragonboatResult? result(DragonboatState s) {
    if (!s.over) return null;
    final place = s.place;
    final stars = place <= 3 ? 4 - place : 0;
    return DragonboatResult(place == 1 ? 'player' : 'ai', stars, s.score, place, s.dist, s.bestCombo, s.misses);
  }

  @override
  DragonboatAction actionFromJson(Map<String, Object?> j) => DragonboatAction.fromJson(j);

  @override
  Map<String, Object?> stateToJson(DragonboatState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(DragonboatResult r) => r.toJson();
}

/// Which beat an input at [atMs] belongs to: `next` when it comes at most okMs before its time or
/// later; null (ignored) when earlier. Returns floor(atMs − beat time).
int? inputErr(List<int> times, int next, double atMs, int okMs) {
  if (next >= times.length || atMs < times[next] - okMs) return null;
  return (atMs - times[next]).floor();
}
