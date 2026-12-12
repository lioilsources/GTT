import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/nard.md, version 1. Pure Dart: no Flutter imports here.
class NardConfig {
  const NardConfig({
    required this.maxTurns,
    required this.aiErrorPct,
    required this.aiReplies,
    required this.aiWeights,
    required this.starPips,
  });

  factory NardConfig.fromTuning(TuningMinigamesNard t) => NardConfig(
    maxTurns: t.maxTurns,
    aiErrorPct: List.unmodifiable(t.aiErrorPct),
    aiReplies: List.unmodifiable(t.aiReplies),
    aiWeights: List.unmodifiable(t.aiWeights),
    starPips: List.unmodifiable(t.starPips),
  );

  factory NardConfig.fromJson(Map<String, Object?> j) {
    List<int> ints(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return NardConfig(
      maxTurns: j['maxTurns'] as int,
      aiErrorPct: ints('aiErrorPct'),
      aiReplies: ints('aiReplies'),
      aiWeights: ints('aiWeights'),
      starPips: ints('starPips'),
    );
  }

  final int maxTurns;
  final List<int> aiErrorPct;

  /// Best positions of a turn checked against every answering roll (0 = none).
  final List<int> aiReplies;

  /// Worth of a pip, a blot in danger, a home point, a prime, an anchor, a stacked man, a man on the bar.
  final List<int> aiWeights;
  final List<int> starPips;
}

/// Index of the bar in the counts of a side.
const nardBar = 24;

/// Men of each side.
const nardMen = 15;

/// Both sides start like this, each counted from its own end.
final List<int> nardStart = List.unmodifiable([
  for (var k = 0; k < 25; k++)
    switch (k) {
      23 => 2,
      12 || 5 => 5,
      7 => 3,
      _ => 0,
    },
]);

String _byOf(int side) => side == 0 ? 'player' : 'ai';

/// Pips to bear off every man counted in [men].
int pips(List<int> men) {
  var n = 0;
  for (var k = 0; k < 25; k++) {
    n += men[k] * (k + 1);
  }
  return n;
}

class NardState {
  const NardState({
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

  /// Per side 25 counts: index k = the man is k + 1 pips from bearing off, 24 = the bar.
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

  NardState copyWith({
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
  }) => NardState(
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
class NardAction {
  const NardAction.move(this.by, this.from, this.die) : op = 'move';
  const NardAction.pass(this.by) : op = 'pass', from = -1, die = 0;
  const NardAction.timeout() : by = 'timeout', op = '', from = -1, die = 0;

  factory NardAction.fromJson(Map<String, Object?> j) => j['by'] == 'timeout'
      ? const NardAction.timeout()
      : j['op'] == 'pass'
      ? NardAction.pass(j['by'] as String)
      : NardAction.move(j['by'] as String, j['from'] as int, j['die'] as int);

  final String by, op;
  final int from, die;

  Map<String, Object?> toJson() => {
    'by': by,
    if (op != '') 'op': op,
    if (op == 'move') ...{'from': from, 'die': die},
  };

  @override
  bool operator ==(Object other) =>
      other is NardAction && other.by == by && other.op == op && other.from == from && other.die == die;

  @override
  int get hashCode => Object.hash(by, op, from, die);

  @override
  String toString() => toJson().toString();
}

class NardResult {
  const NardResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.mars,
    required this.byPips,
    required this.turns,
  });

  final String winner;
  final int stars, score, turns;
  final bool mars, byPips;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'mars': mars,
    'byPips': byPips,
    'turns': turns,
  };
}

typedef NardStep = ({int from, int die});
typedef _Turn = ({List<int> p, NardStep? first});

// A position is flat: side · 25 + k.
int _at(int side, int k) => side * 25 + k;

/// Highest index with a man, −1 when all are off.
int _rear(List<int> p, int side) {
  for (var k = nardBar; k >= 0; k--) {
    if (p[_at(side, k)] > 0) return k;
  }
  return -1;
}

bool _canStep(List<int> p, int side, int from, int die, int back) {
  if (p[_at(side, from)] == 0 || (back == nardBar && from != nardBar)) return false;
  final to = from - die;
  if (to >= 0) return p[_at(1 - side, 23 - to)] < 2;
  return back < 6 && (to == -1 || from == back);
}

/// The position after one step; a single rival man on the target goes to the bar.
List<int> _step(List<int> p, int side, int from, int die) {
  final n = [...p];
  n[_at(side, from)]--;
  final to = from - die;
  if (to >= 0) {
    n[_at(side, to)]++;
    final foe = _at(1 - side, 23 - to);
    if (n[foe] == 1) {
      n[foe] = 0;
      n[_at(1 - side, nardBar)]++;
    }
  }
  return n;
}

/// Steps in canonical order: from the rear man forwards, the higher die first.
List<NardStep> _steps(List<int> p, int side, List<int> left) {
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
List<NardStep> _legalSteps(List<int> p, int side, List<int> left) {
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
  void go(List<int> q, List<int> rest, NardStep? first, int used) {
    final key = String.fromCharCodes([rest.length, ...q, if (rest.length == 1) rest[0]]);
    if (!seen.add(key)) return;
    final next = rest.isEmpty ? const <NardStep>[] : _steps(q, side, rest);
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

/// Rolls out of 36 that hit a man at this distance on an open board (index = pips).
const _hits = [0, 11, 12, 14, 15, 15, 17, 6, 6, 5, 3, 2, 3, 0, 0, 1, 1, 0, 1, 0, 1, 0, 0, 0, 1];
const _win = 100000;

class NardRules extends MgRules<NardState, NardAction, NardResult> {
  NardConfig? _cfg;

  NardConfig get _c => _cfg ?? (throw StateError('nard: init first'));

  @override
  String get id => 'nard';

  @override
  int get specVersion => 1;

  @override
  NardState init(Map<String, Object?> config, int seed) => start(NardConfig.fromJson(config), seed);

  NardState start(NardConfig config, int seed) {
    _cfg = config;
    final r = Prng(seed);
    int a, b;
    do {
      a = 1 + r.nextInt(6);
      b = 1 + r.nextInt(6);
    } while (a == b);
    return _roll(
      NardState(
        men: [nardStart, nardStart],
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

  static List<int> _flat(NardState s) => [...s.men[0], ...s.men[1]];

  /// Throws the dice for the side on turn; a double is played four times.
  NardState _roll(NardState s) {
    final r = Prng(s.rng);
    final a = 1 + r.nextInt(6);
    final b = 1 + r.nextInt(6);
    return s.copyWith(dice: [a, b], left: a == b ? [a, a, a, a] : [a, b], turns: s.turns + 1, rng: r.state);
  }

  @override
  List<NardAction> legalActions(NardState s) {
    if (s.over) return const [];
    final by = _byOf(s.turn);
    final list = _legalSteps(_flat(s), s.turn, s.left);
    return list.isEmpty ? [NardAction.pass(by)] : [for (final x in list) NardAction.move(by, x.from, x.die)];
  }

  @override
  NardState apply(NardState s, NardAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return _count(s);
    if (!legalActions(s).contains(a)) throw IllegalAction(id, a);
    if (a.op == 'pass') return _next(s);
    final me = s.turn;
    final p = _step(_flat(s), me, a.from, a.die);
    final off = [for (var i = 0; i < 2; i++) s.off[i] + (i == me && a.from < a.die ? 1 : 0)];
    final n = s.copyWith(men: [p.sublist(0, 25), p.sublist(25)], off: off, left: _without(s.left, a.die));
    if (off[me] == nardMen) return n.copyWith(over: true, winner: _byOf(me));
    // Dice that cannot be played any more end the turn by themselves.
    return n.left.isNotEmpty && _steps(p, me, n.left).isNotEmpty ? n : _next(n);
  }

  NardState _next(NardState s) {
    if (s.turns >= _c.maxTurns) return _count(s.copyWith(left: const []));
    return _roll(s.copyWith(turn: 1 - s.turn));
  }

  /// The end without a winner on the board: fewer pips to go wins.
  NardState _count(NardState s) {
    final d = pips(s.men[0]) - pips(s.men[1]);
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

  /// Points of [side] alone: made points, primes, anchors, stacks, rival men on the bar.
  int _shape(List<int> p, int side) {
    final w = _c.aiWeights;
    var v = 0, run = 0, made = 0;
    for (var k = 0; k < 24; k++) {
      final n = p[_at(side, k)];
      if (n >= 2) {
        run++;
        if (k < 6) made++;
        if (k < 12 && run > 2) v += w[3] * (run - 2);
        if (k >= 18 && k <= 20) v += w[4];
      } else {
        run = 0;
      }
      if (n > 4) v -= w[5] * (n - 4);
    }
    return v + made * w[2] + p[_at(1 - side, nardBar)] * made * w[6];
  }

  /// How much the single men of [side] risk: hitting rolls × the pips a hit costs.
  static int _danger(List<int> p, int side) {
    var v = 0;
    for (var k = 0; k < 24; k++) {
      if (p[_at(side, k)] != 1) continue;
      var shots = 0;
      for (var j = 24 - k; j < 25; j++) {
        if (p[_at(1 - side, j)] > 0) shots += _hits[j + k - 23];
      }
      v += math.min(shots, 36) * (24 - k + 8);
    }
    return v;
  }

  /// Worth of a flat position for [side] after its turn (the rival rolls next).
  int _evaluate(List<int> p, int side) {
    final foe = 1 - side;
    final a = _rear(p, side), b = _rear(p, foe);
    final w = _c.aiWeights;
    var mine = 0, his = 0, myPips = 0, hisPips = 0;
    for (var k = 0; k < 25; k++) {
      final m = p[_at(side, k)], h = p[_at(foe, k)];
      mine += m;
      his += h;
      myPips += m * (k + 1);
      hisPips += h * (k + 1);
    }
    if (a < 0) return _win + (his == nardMen ? _win : 0);
    final race = (hisPips - myPips) * w[0];
    // No contact: pips, and men already off against wasted ones.
    if (a + b < 23) return race + (his - mine) * w[0] * 2;
    return race - _danger(p, side) * w[1] ~/ 36 + _danger(p, foe) * w[1] ~/ 144 + _shape(p, side) - _shape(p, foe);
  }

  /// The rest of the turn that ends best, as its first step.
  NardAction choose(NardState s, int level, Prng ai) {
    final me = s.turn;
    final by = _byOf(me);
    final p = _flat(s);
    final legal = _legalSteps(p, me, s.left);
    NardAction move(NardStep x) => NardAction.move(by, x.from, x.die);
    final err = ai.nextInt(100) < _c.aiErrorPct[level - 1];
    if (legal.isEmpty) return NardAction.pass(by);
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
  NardAction aiAction(NardState s, int level, Prng ai) {
    if (s.over) throw IllegalAction(id, 'ai');
    return choose(s, level, ai);
  }

  @override
  NardResult? result(NardState s) {
    if (!s.over) return null;
    final won = s.winner == 'player';
    final mars = !s.byPips && s.winner != 'draw' && s.off[won ? 1 : 0] == 0;
    final lead = pips(s.men[1]) - pips(s.men[0]);
    final m = _c.starPips;
    return NardResult(
      winner: s.winner,
      stars: !won
          ? 0
          : s.byPips
          ? 1
          : mars || lead >= m[0]
          ? 3
          : lead >= m[1]
          ? 2
          : 1,
      score: won ? lead * (mars ? 2 : 1) : 0,
      mars: mars,
      byPips: s.byPips,
      turns: s.turns,
    );
  }

  @override
  NardAction actionFromJson(Map<String, Object?> json) => NardAction.fromJson(json);

  @override
  Map<String, Object?> stateToJson(NardState state) => state.toJson();

  @override
  Map<String, Object?> resultToJson(NardResult result) => result.toJson();
}
