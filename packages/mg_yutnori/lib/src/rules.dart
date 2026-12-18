import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/yutnori.md, version 1. Pure Dart: no Flutter imports here.
class YutnoriConfig {
  const YutnoriConfig({
    required this.pieces,
    required this.flatPct,
    required this.maxTurns,
    required this.aiErrorPct,
    required this.aiDepth,
    required this.aiWary,
    required this.aiWeights,
    required this.starLead,
  });

  factory YutnoriConfig.fromTuning(TuningMinigamesYutnori t) => YutnoriConfig(
    pieces: t.pieces,
    flatPct: t.flatPct,
    maxTurns: t.maxTurns,
    aiErrorPct: List.unmodifiable(t.aiErrorPct),
    aiDepth: List.unmodifiable(t.aiDepth),
    aiWary: List.unmodifiable(t.aiWary),
    aiWeights: List.unmodifiable(t.aiWeights),
    starLead: List.unmodifiable(t.starLead),
  );

  factory YutnoriConfig.fromJson(Map<String, Object?> j) {
    List<int> ints(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return YutnoriConfig(
      pieces: j['pieces'] as int,
      flatPct: j['flatPct'] as int,
      maxTurns: j['maxTurns'] as int,
      aiErrorPct: ints('aiErrorPct'),
      aiDepth: ints('aiDepth'),
      aiWary: ints('aiWary'),
      aiWeights: ints('aiWeights'),
      starLead: ints('starLead'),
    );
  }

  final int pieces, flatPct, maxTurns;
  final List<int> aiErrorPct;

  /// Collected throws planned ahead.
  final List<int> aiDepth;

  /// 1 = weigh the danger of being caught.
  final List<int> aiWary;

  /// Worth of a step of the way, danger, a piece on a shortcut station, an extra throw.
  final List<int> aiWeights;
  final List<int> starLead;
}

/// A piece not on the board yet (or caught).
const yutHome = -1;

/// A piece past the goal.
const yutDone = 29;

/// Stations 0–28.
const yutStations = 29;

/// Stations where a stop turns the next move onto a shortcut.
const yutShortcuts = [5, 10, 22];

const _outer = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 0, yutDone];
const _routeA = [5, 20, 21, 22, 23, 24, 15, 16, 17, 18, 19, 0, yutDone];
const _routeB = [10, 25, 26, 22, 27, 28, 0, yutDone];
const _routeC = [22, 27, 28, 0, yutDone];

/// Back-do: one station back on a fixed map.
const yutBack = [
  19,
  0,
  1,
  2,
  3,
  4,
  5,
  6,
  7,
  8,
  9,
  10,
  11,
  12,
  13,
  14,
  15,
  16,
  17,
  18,
  5,
  20,
  21,
  22,
  23,
  10,
  25,
  22,
  27,
];

/// Shortest way left to the goal (stations 0–28), home 12, done 0.
const yutRem = [1, 11, 10, 9, 8, 7, 11, 10, 9, 8, 7, 10, 9, 8, 7, 6, 5, 4, 3, 2, 6, 5, 4, 8, 7, 6, 5, 3, 2];

int yutRemOf(int pos) => pos == yutHome
    ? 12
    : pos == yutDone
    ? 0
    : yutRem[pos];

/// Way left of a side: the sum over its pieces.
int yutLeft(List<int> pieces) => pieces.fold(0, (a, p) => a + yutRemOf(p));

/// Board position of a station in units 0–100 (x right, y down), shared with the web client.
(double, double) yutStationXY(int k) {
  if (k == 0) return (100, 100);
  if (k <= 5) return (100, 100 - 20.0 * k);
  if (k <= 10) return (100 - 20.0 * (k - 5), 0);
  if (k <= 15) return (0, 20.0 * (k - 10));
  if (k <= 19) return (20.0 * (k - 15), 100);
  const d = 100 / 6;
  if (k <= 24) {
    final i = k - 19;
    return (100 - i * d, i * d);
  }
  final i = k <= 26 ? k - 24 : k - 23;
  return (i * d, i * d);
}

List<int> _routeOf(int from) => switch (from) {
  5 || 20 || 21 || 23 || 24 => _routeA,
  10 || 25 || 26 || 27 || 28 => _routeB,
  22 => _routeC,
  _ => _outer,
};

/// Where a move of [steps] from [from] ends ([yutDone] past the goal).
int yutDest(int from, int steps) {
  if (steps < 0) return yutBack[from];
  final r = _routeOf(from);
  final i = (from == yutHome ? -1 : r.indexOf(from)) + steps;
  return i >= r.length ? yutDone : r[i];
}

/// The value of a throw from its four sticks (1 = flat side up; stick 0 is marked).
int yutThrowValue(List<int> sticks) {
  final n = sticks.fold(0, (a, b) => a + b);
  if (n == 0) return 5;
  if (n == 1) return sticks[0] == 1 ? -1 : 1;
  return n;
}

/// Probabilities of throws in units of 100⁴: [back-do, do, gae, geol, yut, mo].
List<int> yutThrowOdds(int f) {
  final g = 100 - f;
  return [f * g * g * g, 3 * f * g * g * g, 6 * f * f * g * g, 4 * f * f * f * g, f * f * f * f, g * g * g * g];
}

const _values = [-1, 1, 2, 3, 4, 5];
const _oddsOne = 100000000;
const _win = 100000;

String _byOf(int side) => side == 0 ? 'player' : 'ai';

class YutnoriState {
  const YutnoriState({
    required this.pieces,
    required this.turn,
    required this.phase,
    required this.throws,
    required this.sticks,
    required this.lost,
    required this.captured,
    required this.turns,
    required this.winner,
    required this.byRace,
    required this.over,
    required this.rng,
  });

  /// Per side the station of every piece: [yutHome], 0–28, [yutDone].
  final List<List<int>> pieces;
  final int turn;

  /// 'throw' or 'move'.
  final String phase;

  /// Collected throws not played yet, in the order thrown (−1 back-do, 1–5).
  final List<int> throws;

  /// The last throw, 1 = flat side up; stick 0 is the marked one.
  final List<int> sticks;
  final int lost, captured, turns, rng;
  final String winner;
  final bool byRace, over;

  YutnoriState copyWith({
    List<List<int>>? pieces,
    int? turn,
    String? phase,
    List<int>? throws,
    List<int>? sticks,
    int? lost,
    int? captured,
    int? turns,
    String? winner,
    bool? byRace,
    bool? over,
    int? rng,
  }) => YutnoriState(
    pieces: pieces ?? this.pieces,
    turn: turn ?? this.turn,
    phase: phase ?? this.phase,
    throws: throws ?? this.throws,
    sticks: sticks ?? this.sticks,
    lost: lost ?? this.lost,
    captured: captured ?? this.captured,
    turns: turns ?? this.turns,
    winner: winner ?? this.winner,
    byRace: byRace ?? this.byRace,
    over: over ?? this.over,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'pieces': [
      for (final p in pieces) [...p],
    ],
    'turn': turn,
    'phase': phase,
    'throws': [...throws],
    'sticks': [...sticks],
    'lost': lost,
    'captured': captured,
    'turns': turns,
    'winner': winner,
    'byRace': byRace,
    'over': over,
    'rng': rng,
  };
}

/// {by, op: throw}, {by, op: move, from, steps} or {by: timeout}.
class YutnoriAction {
  const YutnoriAction.throwSticks(this.by) : op = 'throw', from = 0, steps = 0;
  const YutnoriAction.move(this.by, this.from, this.steps) : op = 'move';
  const YutnoriAction.timeout() : by = 'timeout', op = '', from = 0, steps = 0;

  factory YutnoriAction.fromJson(Map<String, Object?> j) => j['by'] == 'timeout'
      ? const YutnoriAction.timeout()
      : j['op'] == 'throw'
      ? YutnoriAction.throwSticks(j['by'] as String)
      : YutnoriAction.move(j['by'] as String, j['from'] as int, j['steps'] as int);

  final String by, op;
  final int from, steps;

  Map<String, Object?> toJson() => {
    'by': by,
    if (op != '') 'op': op,
    if (op == 'move') ...{'from': from, 'steps': steps},
  };

  @override
  bool operator ==(Object other) =>
      other is YutnoriAction && other.by == by && other.op == op && other.from == from && other.steps == steps;

  @override
  int get hashCode => Object.hash(by, op, from, steps);

  @override
  String toString() => toJson().toString();
}

class YutnoriResult {
  const YutnoriResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.byRace,
    required this.turns,
  });

  final String winner;
  final int stars, score, turns;
  final bool byRace;

  Map<String, Object?> toJson() => {'winner': winner, 'stars': stars, 'score': score, 'byRace': byRace, 'turns': turns};
}

class YutnoriRules extends MgRules<YutnoriState, YutnoriAction, YutnoriResult> {
  YutnoriConfig? _cfg;

  YutnoriConfig get _c => _cfg ?? (throw StateError('yutnori: init first'));

  @override
  String get id => 'yutnori';

  @override
  int get specVersion => 1;

  @override
  YutnoriState init(Map<String, Object?> config, int seed) => start(YutnoriConfig.fromJson(config), seed);

  YutnoriState start(YutnoriConfig config, int seed) {
    _cfg = config;
    final r = Prng(seed);
    final turn = r.nextInt(2);
    final home = List.filled(config.pieces, yutHome);
    return YutnoriState(
      pieces: [List.unmodifiable(home), List.unmodifiable(home)],
      turn: turn,
      phase: 'throw',
      throws: const [],
      sticks: const [0, 0, 0, 0],
      lost: 0,
      captured: 0,
      turns: 1,
      winner: '',
      byRace: false,
      over: false,
      rng: r.state,
    );
  }

  /// Moves as (from, steps) in canonical order: values descending, home first, then stations ascending.
  List<(int, int)> moves(YutnoriState s) {
    final mine = s.pieces[s.turn];
    final values = s.throws.toSet().toList()..sort((a, b) => b - a);
    return [
      for (final v in values) ...[
        if (v > 0 && mine.contains(yutHome)) (yutHome, v),
        for (var k = 0; k < yutStations; k++)
          if (mine.contains(k)) (k, v),
      ],
    ];
  }

  @override
  List<YutnoriAction> legalActions(YutnoriState s) {
    if (s.over) return const [];
    final by = _byOf(s.turn);
    if (s.phase == 'throw') return [YutnoriAction.throwSticks(by)];
    return [for (final (f, v) in moves(s)) YutnoriAction.move(by, f, v)];
  }

  @override
  YutnoriState apply(YutnoriState s, YutnoriAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return _race(s.copyWith(lost: 0, captured: 0));
    if (a.by != _byOf(s.turn)) throw IllegalAction(id, a);
    if (a.op == 'throw') {
      if (s.phase != 'throw') throw IllegalAction(id, a);
      final r = Prng(s.rng);
      final sticks = [for (var i = 0; i < 4; i++) r.nextInt(100) < _c.flatPct ? 1 : 0];
      final v = yutThrowValue(sticks);
      final n = s.copyWith(sticks: sticks, throws: [...s.throws, v], lost: 0, captured: 0, rng: r.state);
      return v >= 4 ? n : _settle(n.copyWith(phase: 'move'));
    }
    if (s.phase != 'move' || !moves(s).contains((a.from, a.steps))) throw IllegalAction(id, a);
    final me = s.turn;
    final to = yutDest(a.from, a.steps);
    final mine = [...s.pieces[me]];
    if (a.from == yutHome) {
      mine[mine.indexOf(yutHome)] = to;
    } else {
      for (var i = 0; i < mine.length; i++) {
        if (mine[i] == a.from) mine[i] = to;
      }
    }
    var foe = s.pieces[1 - me];
    var captured = 0;
    if (to != yutDone) {
      captured = foe.where((p) => p == to).length;
      if (captured > 0) foe = [for (final p in foe) p == to ? yutHome : p];
    }
    final throws = [...s.throws]..remove(a.steps);
    final n = s.copyWith(pieces: me == 0 ? [mine, foe] : [foe, mine], throws: throws, lost: 0, captured: captured);
    if (mine.every((p) => p == yutDone)) return n.copyWith(over: true, winner: _byOf(me));
    if (captured > 0) return n.copyWith(phase: 'throw');
    return _settle(n);
  }

  /// Throws nothing can use are lost; with none left the other side is on turn.
  YutnoriState _settle(YutnoriState s) {
    var n = s;
    if (n.throws.isNotEmpty && moves(n).isEmpty) n = n.copyWith(lost: n.throws.length, throws: const []);
    if (n.throws.isNotEmpty) return n;
    if (n.turns >= _c.maxTurns) return _race(n);
    return n.copyWith(turn: 1 - n.turn, phase: 'throw', throws: const [], turns: n.turns + 1);
  }

  /// The end without a winner on the board: the shorter way left wins.
  YutnoriState _race(YutnoriState s) {
    final d = yutLeft(s.pieces[0]) - yutLeft(s.pieces[1]);
    return s.copyWith(
      over: true,
      byRace: true,
      winner: d < 0
          ? 'player'
          : d > 0
          ? 'ai'
          : 'draw',
    );
  }

  /// Chance (units of 100⁴, at most 100⁴) that a side with [pieces] lands on station [t] next throw.
  int threat(List<int> pieces, int t) {
    final odds = yutThrowOdds(_c.flatPct);
    final from = {
      for (final p in pieces)
        if (p != yutDone) p,
    };
    var sum = 0;
    for (final f in from) {
      for (var i = 0; i < _values.length; i++) {
        final v = _values[i];
        if (v < 0 && f == yutHome) continue;
        if (yutDest(f, v) == t) sum += odds[i];
      }
    }
    return sum < _oddsOne ? sum : _oddsOne;
  }

  /// Worth of a state for [me], the side that just moved.
  int evaluate(YutnoriState s, int me, int level) {
    if (s.over && s.winner == _byOf(me)) return _win;
    final w = _c.aiWeights;
    final mine = s.pieces[me], foe = s.pieces[1 - me];
    var v = (yutLeft(foe) - yutLeft(mine)) * w[0];
    if (_c.aiWary[level - 1] != 0) {
      for (final t in mine.toSet()) {
        if (t == yutHome || t == yutDone) continue;
        final n = mine.where((p) => p == t).length;
        v -= threat(foe, t) * n * (12 - yutRem[t]) * w[1] ~/ _oddsOne;
      }
    }
    v += mine.where(yutShortcuts.contains).length * w[2];
    if (!s.over && s.turn == me && s.phase == 'throw') v += w[3];
    return v;
  }

  int _plan(YutnoriState s, int me, int depth, int level) {
    if (depth > 0 && !s.over && s.turn == me && s.phase == 'move') {
      int? best;
      for (final a in legalActions(s)) {
        final v = _plan(apply(s, a), me, depth - 1, level);
        if (best == null || v > best) best = v;
      }
      return best!;
    }
    return evaluate(s, me, level);
  }

  @override
  YutnoriAction aiAction(YutnoriState s, int level, Prng ai) {
    if (s.over) throw IllegalAction(id, 'ai');
    final legal = legalActions(s);
    if (s.phase == 'throw') return legal[0];
    final l = level - 1;
    final err = ai.nextInt(100) < _c.aiErrorPct[l];
    if (legal.length == 1) return legal[0];
    if (err) return legal[ai.nextInt(legal.length)];
    var best = 0;
    int? top;
    for (var i = 0; i < legal.length; i++) {
      final v = _plan(apply(s, legal[i]), s.turn, _c.aiDepth[l] - 1, level);
      if (top == null || v > top) {
        top = v;
        best = i;
      }
    }
    return legal[best];
  }

  @override
  YutnoriResult? result(YutnoriState s) {
    if (!s.over) return null;
    final won = s.winner == 'player';
    final lead = yutLeft(s.pieces[1]) - yutLeft(s.pieces[0]);
    final m = _c.starLead;
    return YutnoriResult(
      winner: s.winner,
      stars: !won
          ? 0
          : s.byRace
          ? 1
          : lead >= m[0]
          ? 3
          : lead >= m[1]
          ? 2
          : 1,
      score: won ? lead : 0,
      byRace: s.byRace,
      turns: s.turns,
    );
  }

  @override
  YutnoriAction actionFromJson(Map<String, Object?> json) => YutnoriAction.fromJson(json);

  @override
  Map<String, Object?> stateToJson(YutnoriState state) => state.toJson();

  @override
  Map<String, Object?> resultToJson(YutnoriResult result) => result.toJson();
}
