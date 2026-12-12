import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/congklak.md, version 1. Pure Dart: no Flutter imports here.
class CongklakConfig {
  const CongklakConfig({
    required this.shells,
    required this.turnMoves,
    required this.firstMoves,
    required this.aiDepth,
    required this.aiErrorPct,
    required this.aiNodes,
    required this.starMargins,
  });

  factory CongklakConfig.fromTuning(TuningMinigamesCongklak t) => CongklakConfig(
    shells: t.shells,
    turnMoves: t.turnMoves,
    firstMoves: t.firstMoves,
    aiDepth: List.unmodifiable(t.aiDepth),
    aiErrorPct: List.unmodifiable(t.aiErrorPct),
    aiNodes: t.aiNodes,
    starMargins: List.unmodifiable(t.starMargins),
  );

  factory CongklakConfig.fromJson(Map<String, Object?> j) {
    List<int> ints(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return CongklakConfig(
      shells: j['shells'] as int,
      turnMoves: j['turnMoves'] as int,
      firstMoves: j['firstMoves'] as int,
      aiDepth: ints('aiDepth'),
      aiErrorPct: ints('aiErrorPct'),
      aiNodes: j['aiNodes'] as int,
      starMargins: ints('starMargins'),
    );
  }

  /// [turnMoves]: most moves of one turn (a move into the own store gives another); [firstMoves]: of
  /// the very first turn.
  final int shells, turnMoves, firstMoves, aiNodes;
  final List<int> aiDepth, aiErrorPct, starMargins;
}

/// Holes of each side.
const congklakHoles = 7;
const _store = 7;

/// Flat board: side · 8 + k, k = 7 is the store of the side.
int congklakCell(int side, int k) => side * 8 + k;

String _byOf(int side) => side == 0 ? 'player' : 'ai';

/// How the last move went: hole, laps (pick-ups), how it ended and the shells captured.
class CongklakMove {
  const CongklakMove({
    required this.by,
    required this.hole,
    required this.laps,
    required this.end,
    required this.taken,
  });

  static const none = CongklakMove(by: -1, hole: -1, laps: 0, end: '', taken: 0);

  final int by, hole, laps, taken;
  final String end;

  Map<String, Object?> toJson() => {'by': by, 'hole': hole, 'laps': laps, 'end': end, 'taken': taken};
}

class CongklakState {
  const CongklakState({
    required this.holes,
    required this.store,
    required this.turn,
    required this.left,
    required this.plies,
    required this.move,
    required this.over,
    required this.rng,
  });

  /// Per side 7 holes; index k = the hole is k + 1 steps from the own store.
  final List<List<int>> holes;
  final List<int> store;

  /// [left]: moves left in this turn, this one included.
  final int turn, left, plies, rng;
  final CongklakMove move;
  final bool over;

  /// The flat board, see [congklakCell].
  List<int> get board => [...holes[0], store[0], ...holes[1], store[1]];

  CongklakState copyWith({
    List<List<int>>? holes,
    List<int>? store,
    int? turn,
    int? left,
    int? plies,
    CongklakMove? move,
    bool? over,
  }) => CongklakState(
    holes: holes ?? this.holes,
    store: store ?? this.store,
    turn: turn ?? this.turn,
    left: left ?? this.left,
    plies: plies ?? this.plies,
    move: move ?? this.move,
    over: over ?? this.over,
    rng: rng,
  );

  Map<String, Object?> toJson() => {
    'holes': [
      for (final h in holes) [...h],
    ],
    'store': [...store],
    'turn': turn,
    'left': left,
    'plies': plies,
    'move': move.toJson(),
    'over': over,
    'rng': rng,
  };
}

/// {by, hole} or {by: timeout}.
class CongklakAction {
  const CongklakAction(this.by, this.hole);
  const CongklakAction.timeout() : by = 'timeout', hole = -1;

  factory CongklakAction.fromJson(Map<String, Object?> j) =>
      j['by'] == 'timeout' ? const CongklakAction.timeout() : CongklakAction(j['by'] as String, j['hole'] as int);

  final String by;
  final int hole;

  Map<String, Object?> toJson() => {'by': by, if (by != 'timeout') 'hole': hole};

  @override
  bool operator ==(Object other) => other is CongklakAction && other.by == by && other.hole == hole;

  @override
  int get hashCode => Object.hash(by, hole);

  @override
  String toString() => toJson().toString();
}

class CongklakResult {
  const CongklakResult({required this.winner, required this.stars, required this.score, required this.stores});

  final String winner;
  final int stars, score;
  final List<int> stores;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'stores': [...stores],
  };
}

/// The cell after [c] when [side] sows: own holes 6 … 0, own store, rival holes 6 … 0, own hole 6.
int _after(int c, int side) {
  final k = c % 8;
  if (k == _store) return congklakCell(1 - side, 6);
  if (k > 0) return c - 1;
  return c ~/ 8 == side ? congklakCell(side, _store) : congklakCell(side, 6);
}

/// Sows hole [k] of [side] on the flat board [b] in place, lap after lap. [seen] (UI) is called after
/// every shell with the cell and the shells still in the hand, and after every pick-up with the
/// emptied cell.
({int laps, String end, int taken}) congklakSow(
  List<int> b,
  int side,
  int k, [
  void Function(int cell, int hand)? seen,
]) {
  var c = congklakCell(side, k);
  var hand = b[c];
  var laps = 1;
  b[c] = 0;
  seen?.call(c, hand);
  while (true) {
    while (hand > 0) {
      c = _after(c, side);
      b[c]++;
      hand--;
      seen?.call(c, hand);
    }
    if (c % 8 == _store) return (laps: laps, end: 'store', taken: 0);
    if (b[c] > 1) {
      hand = b[c];
      b[c] = 0;
      laps++;
      seen?.call(c, hand);
      continue;
    }
    final foe = congklakCell(1 - side, 6 - c % 8);
    if (c ~/ 8 != side || b[foe] == 0) return (laps: laps, end: 'empty', taken: 0);
    final taken = b[foe] + 1;
    b[foe] = 0;
    b[c] = 0;
    b[congklakCell(side, _store)] += taken;
    return (laps: laps, end: 'take', taken: taken);
  }
}

int _rest(List<int> b, int side) {
  var n = 0;
  for (var k = 0; k < congklakHoles; k++) {
    n += b[congklakCell(side, k)];
  }
  return n;
}

const _inf = 1 << 30;

class CongklakRules extends MgRules<CongklakState, CongklakAction, CongklakResult> {
  CongklakConfig? _cfg;
  int _nodes = 0;

  CongklakConfig get _c => _cfg ?? (throw StateError('congklak: init first'));

  @override
  String get id => 'congklak';

  @override
  int get specVersion => 1;

  @override
  CongklakState init(Map<String, Object?> config, int seed) => start(CongklakConfig.fromJson(config), seed);

  CongklakState start(CongklakConfig config, int seed) {
    _cfg = config;
    final r = Prng(seed);
    final turn = r.nextInt(2);
    return CongklakState(
      holes: [for (var i = 0; i < 2; i++) List.filled(congklakHoles, config.shells)],
      store: const [0, 0],
      turn: turn,
      left: config.firstMoves,
      plies: 0,
      move: CongklakMove.none,
      over: false,
      rng: r.state,
    );
  }

  @override
  List<CongklakAction> legalActions(CongklakState s) => [
    if (!s.over)
      for (var k = 0; k < congklakHoles; k++)
        if (s.holes[s.turn][k] > 0) CongklakAction(_byOf(s.turn), k),
  ];

  @override
  CongklakState apply(CongklakState s, CongklakAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true);
    if (!legalActions(s).contains(a)) throw IllegalAction(id, a);
    final me = s.turn;
    final b = s.board;
    final m = congklakSow(b, me, a.hole);
    final again = m.end == 'store' && s.left > 1;
    final turn = again ? me : 1 - me;
    final over = _rest(b, turn) == 0;
    if (over) {
      // Nothing to sow: shells left in the holes go to the store of their side.
      for (var side = 0; side < 2; side++) {
        b[congklakCell(side, _store)] += _rest(b, side);
        b.fillRange(congklakCell(side, 0), congklakCell(side, _store), 0);
      }
    }
    return s.copyWith(
      holes: [b.sublist(0, 7), b.sublist(8, 15)],
      store: [b[7], b[15]],
      turn: turn,
      left: again ? s.left - 1 : _c.turnMoves,
      plies: s.plies + 1,
      move: CongklakMove(by: me, hole: a.hole, laps: m.laps, end: m.end, taken: m.taken),
      over: over,
    );
  }

  /// Negamax over moves: after a move into the own store the same side may go on.
  int _search(List<int> b, int side, int left, int depth, int alpha, int beta) {
    _nodes++;
    final diff = b[congklakCell(side, _store)] - b[congklakCell(1 - side, _store)];
    if (_rest(b, side) == 0) return diff - _rest(b, 1 - side);
    if (depth == 0 || _nodes > _c.aiNodes) return diff;
    var best = -_inf;
    for (var k = 0; k < congklakHoles; k++) {
      if (b[congklakCell(side, k)] == 0) continue;
      final n = [...b];
      final again = congklakSow(n, side, k).end == 'store' && left > 1;
      final v = again
          ? _search(n, side, left - 1, depth - 1, alpha, beta)
          : -_search(n, 1 - side, _c.turnMoves, depth - 1, -beta, -alpha);
      if (v > best) best = v;
      if (v > alpha) alpha = v;
      if (alpha >= beta) break;
    }
    return best;
  }

  CongklakAction choose(CongklakState s, int level, Prng ai) {
    final me = s.turn;
    final legal = legalActions(s);
    if (ai.nextInt(100) < _c.aiErrorPct[level - 1]) return legal[ai.nextInt(legal.length)];
    _nodes = 0;
    final depth = _c.aiDepth[level - 1];
    var alpha = -_inf;
    var best = legal[0];
    for (final a in legal) {
      final n = s.board;
      final again = congklakSow(n, me, a.hole).end == 'store' && s.left > 1;
      final v = again
          ? _search(n, me, s.left - 1, depth - 1, alpha, _inf)
          : -_search(n, 1 - me, _c.turnMoves, depth - 1, -_inf, -alpha);
      if (v > alpha) {
        alpha = v;
        best = a;
      }
    }
    return best;
  }

  @override
  CongklakAction aiAction(CongklakState s, int level, Prng ai) {
    if (s.over) throw IllegalAction(id, 'ai');
    return choose(s, level, ai);
  }

  @override
  CongklakResult? result(CongklakState s) {
    if (!s.over) return null;
    final d = s.store[0] - s.store[1];
    final m = _c.starMargins;
    return CongklakResult(
      winner: d > 0
          ? 'player'
          : d == 0
          ? 'draw'
          : 'ai',
      stars: d <= 0
          ? 0
          : d >= m[0]
          ? 3
          : d >= m[1]
          ? 2
          : 1,
      score: s.store[0],
      stores: [...s.store],
    );
  }

  @override
  CongklakAction actionFromJson(Map<String, Object?> json) => CongklakAction.fromJson(json);

  @override
  Map<String, Object?> stateToJson(CongklakState state) => state.toJson();

  @override
  Map<String, Object?> resultToJson(CongklakResult result) => result.toJson();
}
