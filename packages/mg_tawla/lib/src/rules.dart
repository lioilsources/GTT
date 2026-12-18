import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/tawla.md, version 1: Egyptian tawla 31 (wahed w talateen), one game.
/// Pure Dart: no Flutter imports here.
class TawlaConfig {
  const TawlaConfig({
    required this.maxTurns,
    required this.aiErrorPct,
    required this.aiReplies,
    required this.aiWeights,
    required this.starMen,
  });

  factory TawlaConfig.fromTuning(TuningMinigamesTawla t) => TawlaConfig(
    maxTurns: t.maxTurns,
    aiErrorPct: List.unmodifiable(t.aiErrorPct),
    aiReplies: List.unmodifiable(t.aiReplies),
    aiWeights: List.unmodifiable(t.aiWeights),
    starMen: List.unmodifiable(t.starMen),
  );

  factory TawlaConfig.fromJson(Map<String, Object?> j) {
    List<int> ints(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return TawlaConfig(
      maxTurns: j['maxTurns'] as int,
      aiErrorPct: ints('aiErrorPct'),
      aiReplies: ints('aiReplies'),
      aiWeights: ints('aiWeights'),
      starMen: ints('starMen'),
    );
  }

  final int maxTurns;
  final List<int> aiErrorPct;

  /// Best positions of a turn checked against every answering roll (0 = none).
  final List<int> aiReplies;

  /// Worth of a pip, a point in the rival's way, a block of two or more such points, a stacked man.
  final List<int> aiWeights;

  /// Rival men still on the board for 3 and 2 stars.
  final List<int> starMen;
}

/// Men of each side.
const tawlaMen = 15;

/// Every man starts on the point farthest from home.
const tawlaStartK = 23;

/// Point [k] of one side is point `(k + 12) % 24` of the other: both go round the same way.
int tawlaAcross(int k) => (k + 12) % 24;

String _byOf(int side) => side == 0 ? 'player' : 'ai';

/// Pips to bear off every man counted in [men].
int tawlaPips(List<int> men) {
  var n = 0;
  for (var k = 0; k < 24; k++) {
    n += men[k] * (k + 1);
  }
  return n;
}

class TawlaState {
  const TawlaState({
    required this.men,
    required this.off,
    required this.turn,
    required this.dice,
    required this.left,
    required this.opening,
    required this.turns,
    required this.winner,
    required this.byPips,
    required this.over,
    required this.rng,
  });

  /// Per side 24 counts: index k = the man is k + 1 pips from bearing off.
  final List<List<int>> men;
  final List<int> off;
  final int turn;

  /// The roll of this turn and the dice still to play.
  final List<int> dice, left;

  /// The opening throw (player, opponent); the higher one starts.
  final List<int> opening;
  final int turns, rng;
  final String winner;
  final bool byPips, over;

  TawlaState copyWith({
    List<List<int>>? men,
    List<int>? off,
    int? turn,
    List<int>? dice,
    List<int>? left,
    int? turns,
    String? winner,
    bool? byPips,
    bool? over,
    int? rng,
  }) => TawlaState(
    men: men ?? this.men,
    off: off ?? this.off,
    turn: turn ?? this.turn,
    dice: dice ?? this.dice,
    left: left ?? this.left,
    opening: opening,
    turns: turns ?? this.turns,
    winner: winner ?? this.winner,
    byPips: byPips ?? this.byPips,
    over: over ?? this.over,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'men': [
      for (final m in men) [...m],
    ],
    'off': [...off],
    'turn': turn,
    'dice': [...dice],
    'left': [...left],
    'opening': [...opening],
    'turns': turns,
    'winner': winner,
    'byPips': byPips,
    'over': over,
    'rng': rng,
  };
}

/// {by, op: move, from, die}, {by, op: pass} or {by: timeout}.
class TawlaAction {
  const TawlaAction.move(this.by, this.from, this.die) : op = 'move';
  const TawlaAction.pass(this.by) : op = 'pass', from = -1, die = 0;
  const TawlaAction.timeout() : by = 'timeout', op = '', from = -1, die = 0;

  factory TawlaAction.fromJson(Map<String, Object?> j) => j['by'] == 'timeout'
      ? const TawlaAction.timeout()
      : j['op'] == 'pass'
      ? TawlaAction.pass(j['by'] as String)
      : TawlaAction.move(j['by'] as String, j['from'] as int, j['die'] as int);

  final String by, op;
  final int from, die;

  Map<String, Object?> toJson() => {
    'by': by,
    if (op != '') 'op': op,
    if (op == 'move') ...{'from': from, 'die': die},
  };

  @override
  bool operator ==(Object other) =>
      other is TawlaAction && other.by == by && other.op == op && other.from == from && other.die == die;

  @override
  int get hashCode => Object.hash(by, op, from, die);

  @override
  String toString() => toJson().toString();
}

class TawlaResult {
  const TawlaResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.men,
    required this.byPips,
    required this.turns,
  });

  final String winner;

  /// Rival men still on the board when the player won (the café count).
  final int stars, score, men, turns;
  final bool byPips;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'men': men,
    'byPips': byPips,
    'turns': turns,
  };
}

typedef TawlaStep = ({int from, int die});
typedef _Turn = ({List<int> p, TawlaStep? first});

// A position is flat: side · 24 + k.
int _at(int side, int k) => side * 24 + k;

/// Highest index with a man, −1 when all are off.
int _rear(List<int> p, int side) {
  for (var k = 23; k >= 0; k--) {
    if (p[_at(side, k)] > 0) return k;
  }
  return -1;
}

/// Whether [side] holds six points in a row (in the rival's count) with a rival man still behind them.
bool _walls(List<int> p, int side) {
  final foe = 1 - side;
  final behind = _rear(p, foe);
  var run = 0;
  for (var q = 0; q < 24; q++) {
    run = p[_at(side, tawlaAcross(q))] > 0 ? run + 1 : 0;
    if (run >= 6 && behind > q) return true;
  }
  return false;
}

/// Whether a man of [side] may go from [from] with [die] (one step, without the "use both dice" rule).
bool _canStep(List<int> p, int side, int from, int die, int back) {
  if (p[_at(side, from)] == 0) return false;
  // Until the first man has passed the rival's start, no second man leaves the own start.
  if (from == tawlaStartK && p[_at(side, tawlaStartK)] < tawlaMen) {
    var gone = false;
    for (var k = 0; k <= 10 && !gone; k++) {
      gone = p[_at(side, k)] > 0;
    }
    if (!gone) return false;
  }
  final to = from - die;
  if (to >= 0) {
    if (p[_at(1 - side, tawlaAcross(to))] > 0) return false;
    final n = [...p];
    n[_at(side, from)]--;
    n[_at(side, to)]++;
    return !_walls(n, side);
  }
  return back < 6 && (to == -1 || from == back);
}

/// The position after one step.
List<int> _step(List<int> p, int side, int from, int die) {
  final n = [...p];
  n[_at(side, from)]--;
  final to = from - die;
  if (to >= 0) n[_at(side, to)]++;
  return n;
}

/// Steps in canonical order: from the rear man forwards, the higher die first.
List<TawlaStep> _steps(List<int> p, int side, List<int> left) {
  final back = _rear(p, side);
  final dice = left.length > 1 && left[0] != left[1]
      ? [math.max(left[0], left[1]), math.min(left[0], left[1])]
      : left.take(1).toList();
  return [
    for (var from = back; from >= 0; from--)
      for (final die in dice)
        if (_canStep(p, side, from, die, back)) (from: from, die: die),
  ];
}

List<int> _without(List<int> left, int die) => [...left]..remove(die);

/// How many of the dice in [left] can be played at most.
int _most(List<int> p, int side, List<int> left) {
  var best = 0;
  if (left.isEmpty) return 0;
  for (final s in _steps(p, side, left)) {
    best = math.max(best, 1 + _most(_step(p, side, s.from, s.die), side, _without(left, s.die)));
    if (best == left.length) break;
  }
  return best;
}

/// Steps allowed now: the turn must use as many dice as possible, and the higher one when only one
/// can be.
List<TawlaStep> _legalSteps(List<int> p, int side, List<int> left) {
  final all = _steps(p, side, left);
  if (left.length < 2) return all;
  final most = _most(p, side, left);
  final ok = [
    for (final s in all)
      if (1 + _most(_step(p, side, s.from, s.die), side, _without(left, s.die)) == most) s,
  ];
  final high = left.reduce(math.max);
  if (most != 1 || !ok.any((s) => s.die == high)) return ok;
  return [
    for (final s in ok)
      if (s.die == high) s,
  ];
}

/// Every position the rest of the turn can end in (longest turns only), with the first step that
/// leads there.
List<_Turn> _turnsOf(List<int> p, int side, List<int> left) {
  var best = 0;
  var out = <_Turn>[(p: p, first: null)];
  final seen = <String>{};
  void go(List<int> q, List<int> rest, TawlaStep? first, int used) {
    final key = String.fromCharCodes([rest.length, ...q, if (rest.length == 1) rest[0]]);
    if (!seen.add(key)) return;
    final next = rest.isEmpty ? const <TawlaStep>[] : _steps(q, side, rest);
    if (next.isEmpty) {
      if (used > best) {
        best = used;
        out = [];
      }
      if (used == best && used > 0) out.add((p: q, first: first));
      return;
    }
    for (final s in next) {
      go(_step(q, side, s.from, s.die), _without(rest, s.die), first ?? s, used + 1);
    }
  }

  go(p, left, null, 0);
  return out;
}

const _win = 100000;

class TawlaRules extends MgRules<TawlaState, TawlaAction, TawlaResult> {
  TawlaConfig? _cfg;

  TawlaConfig get _c => _cfg ?? (throw StateError('tawla: init first'));

  @override
  String get id => 'tawla';

  @override
  int get specVersion => 1;

  @override
  TawlaState init(Map<String, Object?> config, int seed) => start(TawlaConfig.fromJson(config), seed);

  TawlaState start(TawlaConfig config, int seed) {
    _cfg = config;
    final r = Prng(seed);
    int a, b;
    do {
      a = 1 + r.nextInt(6);
      b = 1 + r.nextInt(6);
    } while (a == b);
    final start = List.unmodifiable([for (var k = 0; k < 24; k++) k == tawlaStartK ? tawlaMen : 0]);
    return _roll(
      TawlaState(
        men: [List<int>.from(start), List<int>.from(start)],
        off: const [0, 0],
        turn: a > b ? 0 : 1,
        dice: const [],
        left: const [],
        opening: [a, b],
        turns: 0,
        winner: '',
        byPips: false,
        over: false,
        rng: r.state,
      ),
    );
  }

  static List<int> _flat(TawlaState s) => [...s.men[0], ...s.men[1]];

  /// Throws the dice for the side on turn; a double is played four times.
  TawlaState _roll(TawlaState s) {
    final r = Prng(s.rng);
    final a = 1 + r.nextInt(6);
    final b = 1 + r.nextInt(6);
    return s.copyWith(dice: [a, b], left: a == b ? [a, a, a, a] : [a, b], turns: s.turns + 1, rng: r.state);
  }

  @override
  List<TawlaAction> legalActions(TawlaState s) {
    if (s.over) return const [];
    final by = _byOf(s.turn);
    final list = _legalSteps(_flat(s), s.turn, s.left);
    return list.isEmpty ? [TawlaAction.pass(by)] : [for (final x in list) TawlaAction.move(by, x.from, x.die)];
  }

  @override
  TawlaState apply(TawlaState s, TawlaAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return _count(s);
    if (!legalActions(s).contains(a)) throw IllegalAction(id, a);
    if (a.op == 'pass') return _next(s);
    final me = s.turn;
    final p = _step(_flat(s), me, a.from, a.die);
    final off = [for (var i = 0; i < 2; i++) s.off[i] + (i == me && a.from < a.die ? 1 : 0)];
    final n = s.copyWith(men: [p.sublist(0, 24), p.sublist(24)], off: off, left: _without(s.left, a.die));
    if (off[me] == tawlaMen) return n.copyWith(over: true, winner: _byOf(me));
    // Dice that cannot be played any more end the turn by themselves.
    return n.left.isNotEmpty && _steps(p, me, n.left).isNotEmpty ? n : _next(n);
  }

  TawlaState _next(TawlaState s) {
    if (s.turns >= _c.maxTurns) return _count(s.copyWith(left: const []));
    return _roll(s.copyWith(turn: 1 - s.turn));
  }

  /// The end without a winner on the board: fewer pips to go wins.
  TawlaState _count(TawlaState s) {
    final d = tawlaPips(s.men[0]) - tawlaPips(s.men[1]);
    return s.copyWith(
      over: true,
      byPips: true,
      winner: d < 0
          ? 'player'
          : d > 0
          ? 'ai'
          : 'draw',
    );
  }

  /// Points of [side] in the rival's way, blocks of them, stacks.
  int _shape(List<int> p, int side) {
    final w = _c.aiWeights;
    final behind = _rear(p, 1 - side);
    var v = 0, run = 0;
    for (var q = 0; q < 24; q++) {
      final k = tawlaAcross(q);
      final n = p[_at(side, k)];
      if (n > 0 && q < behind) {
        v += w[1];
        run++;
        if (run > 1) v += w[2];
      } else {
        run = 0;
      }
      if (k != tawlaStartK && n > 4) v -= w[3] * (n - 4);
    }
    return v;
  }

  /// Worth of a flat position for [side] after its turn (the rival rolls next).
  int _evaluate(List<int> p, int side) {
    final foe = 1 - side;
    var mine = 0, his = 0, myPips = 0, hisPips = 0;
    for (var k = 0; k < 24; k++) {
      final m = p[_at(side, k)], h = p[_at(foe, k)];
      mine += m;
      his += h;
      myPips += m * (k + 1);
      hisPips += h * (k + 1);
    }
    if (mine == 0) return _win + his * 1000;
    return (hisPips - myPips) * _c.aiWeights[0] + _shape(p, side) - _shape(p, foe);
  }

  /// The rest of the turn that ends best, as its first step.
  TawlaAction choose(TawlaState s, int level, Prng ai) {
    final me = s.turn;
    final by = _byOf(me);
    final p = _flat(s);
    final legal = _legalSteps(p, me, s.left);
    TawlaAction move(TawlaStep x) => TawlaAction.move(by, x.from, x.die);
    final err = ai.nextInt(100) < _c.aiErrorPct[level - 1];
    if (legal.isEmpty) return TawlaAction.pass(by);
    if (err) return move(legal[ai.nextInt(legal.length)]);
    if (legal.length == 1) return move(legal[0]);
    final turns = [
      for (final t in _turnsOf(p, me, s.left))
        if (legal.contains(t.first)) t,
    ];
    final value = [for (final t in turns) _evaluate(t.p, me)];
    final order = [for (var i = 0; i < turns.length; i++) i]
      ..sort((x, y) => value[x] != value[y] ? value[y] - value[x] : x - y);
    final top = order.take(_c.aiReplies[level - 1]).toList();
    var best = order[0];
    if (top.length > 1 && value[best] < _win) {
      int? min;
      for (final i in top) {
        final v = _answers(turns[i].p, 1 - me);
        if (min == null || v < min) {
          min = v;
          best = i;
        }
      }
    }
    return move(turns[best].first!);
  }

  /// Sum over all 36 rolls of the best position [side] can reach from [p].
  int _answers(List<int> p, int side) {
    var sum = 0;
    for (var a = 1; a <= 6; a++) {
      for (var b = 1; b <= a; b++) {
        var top = -3 * _win;
        for (final t in _turnsOf(p, side, a == b ? [a, a, a, a] : [a, b])) {
          top = math.max(top, _evaluate(t.p, side));
        }
        sum += top * (a == b ? 1 : 2);
      }
    }
    return sum;
  }

  @override
  TawlaAction aiAction(TawlaState s, int level, Prng ai) {
    if (s.over) throw IllegalAction(id, 'ai');
    return choose(s, level, ai);
  }

  @override
  TawlaResult? result(TawlaState s) {
    if (!s.over) return null;
    final won = s.winner == 'player';
    final men = won ? tawlaMen - s.off[1] : 0;
    final m = _c.starMen;
    return TawlaResult(
      winner: s.winner,
      stars: !won
          ? 0
          : s.byPips
          ? 1
          : men >= m[0]
          ? 3
          : men >= m[1]
          ? 2
          : 1,
      score: men,
      men: men,
      byPips: s.byPips,
      turns: s.turns,
    );
  }

  @override
  TawlaAction actionFromJson(Map<String, Object?> json) => TawlaAction.fromJson(json);

  @override
  Map<String, Object?> stateToJson(TawlaState state) => state.toJson();

  @override
  Map<String, Object?> resultToJson(TawlaResult result) => result.toJson();
}
