import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/shogi.md, version 1: minishogi 5×5 with drops and automatic promotion.
/// Pure Dart: no Flutter imports here.
class ShogiConfig {
  const ShogiConfig({
    required this.aiDepth,
    required this.aiErrorPct,
    required this.maxPlies,
    required this.fastPlies,
  });

  factory ShogiConfig.fromTuning(TuningMinigamesShogi t) => ShogiConfig(
    aiDepth: List.unmodifiable(t.aiDepth),
    aiErrorPct: List.unmodifiable(t.aiErrorPct),
    maxPlies: t.maxPlies,
    fastPlies: t.fastPlies,
  );

  factory ShogiConfig.fromJson(Map<String, Object?> j) => ShogiConfig(
    aiDepth: List.unmodifiable((j['aiDepth'] as List).cast<int>()),
    aiErrorPct: List.unmodifiable((j['aiErrorPct'] as List).cast<int>()),
    maxPlies: j['maxPlies'] as int,
    fastPlies: j['fastPlies'] as int,
  );

  final List<int> aiDepth, aiErrorPct;
  final int maxPlies, fastPlies;

  ShogiConfig copyWith({int? maxPlies}) =>
      ShogiConfig(aiDepth: aiDepth, aiErrorPct: aiErrorPct, maxPlies: maxPlies ?? this.maxPlies, fastPlies: fastPlies);
}

class ShogiState {
  const ShogiState({
    required this.board,
    required this.hand,
    required this.aiHand,
    required this.turn,
    required this.plies,
    required this.over,
    required this.winner,
    required this.byCount,
    required this.rng,
  });

  /// 25 chars, row 0 on top: '.', upper case player, lower case AI.
  final String board;

  /// Pieces in hand, counts in the order [P, S, G, B, R].
  final List<int> hand, aiHand;

  /// 'player' or 'ai'.
  final String turn;
  final int plies;
  final bool over;

  /// '' while the game runs, then 'player', 'ai' or 'draw'.
  final String winner;
  final bool byCount;
  final int rng;

  ShogiState copyWith({
    String? board,
    List<int>? hand,
    List<int>? aiHand,
    String? turn,
    int? plies,
    bool? over,
    String? winner,
    bool? byCount,
  }) => ShogiState(
    board: board ?? this.board,
    hand: hand ?? this.hand,
    aiHand: aiHand ?? this.aiHand,
    turn: turn ?? this.turn,
    plies: plies ?? this.plies,
    over: over ?? this.over,
    winner: winner ?? this.winner,
    byCount: byCount ?? this.byCount,
    rng: rng,
  );

  Map<String, Object?> toJson() => {
    'board': board,
    'hand': hand,
    'aiHand': aiHand,
    'turn': turn,
    'plies': plies,
    'over': over,
    'winner': winner,
    'byCount': byCount,
    'rng': rng,
  };
}

/// {by, from, to} (board move), {by, drop, to} (drop from hand) or {by: timeout}.
class ShogiAction {
  const ShogiAction(this.by, this.from, this.to) : drop = -1;
  const ShogiAction.dropOf(this.by, this.drop, this.to) : from = -1;
  const ShogiAction.timeout() : by = 'timeout', from = -1, drop = -1, to = -1;

  final String by;

  /// Board square of a move, −1 for a drop.
  final int from;

  /// Hand index of a drop, −1 for a move.
  final int drop;
  final int to;

  bool get isDrop => drop >= 0;

  Map<String, Object?> toJson() => by == 'timeout'
      ? {'by': by}
      : isDrop
      ? {'by': by, 'drop': drop, 'to': to}
      : {'by': by, 'from': from, 'to': to};

  @override
  bool operator ==(Object other) =>
      other is ShogiAction && other.by == by && other.from == from && other.drop == drop && other.to == to;

  @override
  int get hashCode => Object.hash(by, from, drop, to);

  @override
  String toString() => toJson().toString();
}

class ShogiResult {
  const ShogiResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.byCount,
    required this.player,
    required this.ai,
    required this.plies,
  });

  final String winner;
  final int stars, score;
  final bool byCount;
  final int player, ai, plies;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'byCount': byCount,
    'player': player,
    'ai': ai,
    'plies': plies,
  };
}

const shogiStartBoard = 'rbsgk....p.....P....KGSBR';

/// Hand order: index = drop kind.
const shogiHand = ['p', 's', 'g', 'b', 'r'];
const _n = 5;
const _value = {'p': 1, 's': 5, 'g': 6, 'b': 8, 'r': 10, 't': 6, 'e': 6, 'h': 11, 'd': 13, 'k': 0};
const _base = {'t': 'p', 'e': 's', 'h': 'b', 'd': 'r'};
const _promote = {'p': 't', 's': 'e', 'b': 'h', 'r': 'd'};
const _orth = [(-1, 0), (1, 0), (0, -1), (0, 1)];
const _diag = [(-1, -1), (-1, 1), (1, -1), (1, 1)];
const _inf = 1 << 30;

/// +1 player piece, −1 AI piece, 0 empty.
int _owner(String ch) => ch == '.' ? 0 : (ch == ch.toUpperCase() ? 1 : -1);
int _sign(String side) => side == 'player' ? 1 : -1;
String _other(String s) => s == 'player' ? 'ai' : 'player';

/// The opponent's last row: promotion zone and no pawn drops there.
int _zone(int sg) => sg == 1 ? 0 : _n - 1;

/// Single steps (dr, dc) of a piece for side sg; forward is r − sg.
List<(int, int)> _steps(String p, int sg) {
  final f = -sg;
  switch (p) {
    case 'k':
      return [..._orth, ..._diag];
    case 'g':
    case 't':
    case 'e':
      return [(f, 0), (f, -1), (f, 1), (0, -1), (0, 1), (-f, 0)];
    case 's':
      return [(f, 0), (f, -1), (f, 1), (-f, -1), (-f, 1)];
    case 'p':
      return [(f, 0)];
    case 'h':
      return _orth;
    case 'd':
      return _diag;
    default:
      return const [];
  }
}

List<(int, int)> _slides(String p) => p == 'b' || p == 'h'
    ? _diag
    : p == 'r' || p == 'd'
    ? _orth
    : const [];

/// Target squares of the piece on i (unsorted).
List<int> _targets(List<String> b, int i) {
  final ch = b[i];
  final sg = _owner(ch);
  final p = ch.toLowerCase();
  final r0 = i ~/ _n, c0 = i % _n;
  final t = <int>[];
  for (final (dr, dc) in _steps(p, sg)) {
    final r = r0 + dr, c = c0 + dc;
    if (r < 0 || r >= _n || c < 0 || c >= _n) continue;
    final x = r * _n + c;
    if (_owner(b[x]) != sg) t.add(x);
  }
  for (final (dr, dc) in _slides(p)) {
    for (var r = r0 + dr, c = c0 + dc; r >= 0 && r < _n && c >= 0 && c < _n; r += dr, c += dc) {
      final x = r * _n + c;
      final o = _owner(b[x]);
      if (o == sg) break;
      t.add(x);
      if (o != 0) break;
    }
  }
  return t;
}

/// Pseudo-legal board moves of side sg as (from, to), ascending by from, then to.
List<(int, int)> _pseudo(List<String> b, int sg) {
  final out = <(int, int)>[];
  for (var i = 0; i < 25; i++) {
    if (_owner(b[i]) != sg) continue;
    final t = _targets(b, i)..sort();
    for (final x in t) {
      out.add((i, x));
    }
  }
  return out;
}

/// True when side sg's king is attacked (a missing king counts as attacked).
bool _inCheck(List<String> b, int sg) {
  final k = b.indexOf(sg == 1 ? 'K' : 'k');
  if (k < 0) return true;
  for (var i = 0; i < 25; i++) {
    if (_owner(b[i]) == -sg && _targets(b, i).contains(k)) return true;
  }
  return false;
}

/// A position: board plus both hands.
class _Pos {
  const _Pos(this.b, this.hand, this.aiHand);
  final List<String> b;
  final List<int> hand, aiHand;
}

/// Internal action: kind 0 board move (a = from), kind 1 drop (a = hand index).
typedef _Act = (int kind, int a, int to);

_Pos _play(_Pos pos, int sg, _Act m) {
  final (kind, a, to) = m;
  final b = [...pos.b];
  final hand = [...pos.hand], aiHand = [...pos.aiHand];
  final mine = sg == 1 ? hand : aiHand;
  if (kind == 1) {
    mine[a] -= 1;
    final p = shogiHand[a];
    b[to] = sg == 1 ? p.toUpperCase() : p;
  } else {
    final cap = b[to];
    if (cap != '.') {
      final lp = cap.toLowerCase();
      mine[shogiHand.indexOf(_base[lp] ?? lp)] += 1;
    }
    var p = b[a].toLowerCase();
    final z = _zone(sg);
    if (_promote.containsKey(p) && (a ~/ _n == z || to ~/ _n == z)) p = _promote[p]!;
    b[to] = sg == 1 ? p.toUpperCase() : p;
    b[a] = '.';
  }
  return _Pos(b, hand, aiHand);
}

/// Legal actions of side sg: board moves (from, to), then drops (kind, to).
List<_Act> _legal(_Pos pos, int sg) {
  final out = <_Act>[];
  for (final (f, t) in _pseudo(pos.b, sg)) {
    final n = _play(pos, sg, (0, f, t));
    if (!_inCheck(n.b, sg)) out.add((0, f, t));
  }
  final mine = sg == 1 ? pos.hand : pos.aiHand;
  // A drop only adds a piece, so it can uncover nothing: outside check every drop is safe.
  final checked = _inCheck(pos.b, sg);
  final ownPawn = sg == 1 ? 'P' : 'p';
  for (var k = 0; k < shogiHand.length; k++) {
    if (mine[k] <= 0) continue;
    for (var to = 0; to < 25; to++) {
      if (pos.b[to] != '.') continue;
      if (k == 0) {
        if (to ~/ _n == _zone(sg)) continue;
        final c = to % _n;
        var nifu = false;
        for (var r = 0; r < _n; r++) {
          if (pos.b[r * _n + c] == ownPawn) nifu = true;
        }
        if (nifu) continue;
      }
      if (checked && _inCheck(_play(pos, sg, (1, k, to)).b, sg)) continue;
      out.add((1, k, to));
    }
  }
  return out;
}

int _materialOf(_Pos pos, int sg) {
  var m = 0;
  for (final ch in pos.b) {
    if (_owner(ch) == sg) m += _value[ch.toLowerCase()]!;
  }
  final h = sg == 1 ? pos.hand : pos.aiHand;
  for (var k = 0; k < shogiHand.length; k++) {
    m += h[k] * _value[shogiHand[k]]!;
  }
  return m;
}

_Pos _posOf(ShogiState s) => _Pos(s.board.split(''), s.hand, s.aiHand);

/// Material of [side]: board and hand.
int shogiMaterial(ShogiState s, String side) => _materialOf(_posOf(s), _sign(side));

int _search(_Pos pos, int sg, int plies, int d, int maxPlies, int alpha, int beta) {
  final ms = _legal(pos, sg);
  if (ms.isEmpty) return -(100000 + d);
  if (plies >= maxPlies) return 0;
  if (d == 0) return (_materialOf(pos, sg) - _materialOf(pos, -sg)) * 100;
  var best = -_inf;
  for (final m in ms) {
    final v = -_search(_play(pos, sg, m), -sg, plies + 1, d - 1, maxPlies, -beta, -alpha);
    if (v > best) best = v;
    if (best > alpha) alpha = best;
    if (alpha >= beta) break;
  }
  return best;
}

ShogiAction _toAction(String side, _Act m) =>
    m.$1 == 0 ? ShogiAction(side, m.$2, m.$3) : ShogiAction.dropOf(side, m.$2, m.$3);

class ShogiRules extends MgRules<ShogiState, ShogiAction, ShogiResult> {
  ShogiConfig? _cfg;
  ShogiConfig get _c => _cfg ?? (throw StateError('shogi: init first'));

  @override
  String get id => 'shogi';

  @override
  int get specVersion => 1;

  @override
  ShogiState init(Map<String, Object?> config, int seed) => start(ShogiConfig.fromJson(config), seed);

  ShogiState start(ShogiConfig config, int seed) {
    _cfg = config;
    return ShogiState(
      board: shogiStartBoard,
      hand: const [0, 0, 0, 0, 0],
      aiHand: const [0, 0, 0, 0, 0],
      turn: 'player',
      plies: 0,
      over: false,
      winner: '',
      byCount: false,
      rng: Prng(seed).state,
    );
  }

  @override
  List<ShogiAction> legalActions(ShogiState s) {
    if (s.over) return const [];
    return [for (final m in _legal(_posOf(s), _sign(s.turn))) _toAction(s.turn, m)];
  }

  /// True when the side to move is in check.
  bool check(ShogiState s) => _inCheck(s.board.split(''), _sign(s.turn));

  @override
  ShogiState apply(ShogiState s, ShogiAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') {
      final p = shogiMaterial(s, 'player'), q = shogiMaterial(s, 'ai');
      return s.copyWith(
        over: true,
        byCount: true,
        winner: p > q
            ? 'player'
            : q > p
            ? 'ai'
            : 'draw',
      );
    }
    if (a.by != s.turn) throw IllegalAction(id, a);
    final pos = _posOf(s);
    final sg = _sign(s.turn);
    final want = a.isDrop ? (1, a.drop, a.to) : (0, a.from, a.to);
    if (!_legal(pos, sg).contains(want)) throw IllegalAction(id, a);
    final np = _play(pos, sg, want);
    final n = s.copyWith(
      board: np.b.join(),
      hand: List.unmodifiable(np.hand),
      aiHand: List.unmodifiable(np.aiHand),
      turn: _other(s.turn),
      plies: s.plies + 1,
    );
    if (_legal(np, -sg).isEmpty) return n.copyWith(over: true, winner: s.turn);
    if (n.plies >= _c.maxPlies) return n.copyWith(over: true, winner: 'draw');
    return n;
  }

  @override
  ShogiAction aiAction(ShogiState s, int level, Prng ai) {
    if (s.over) throw IllegalAction(id, {'by': s.turn});
    final c = _c;
    final lv = level.clamp(1, 5);
    final err = c.aiErrorPct[lv - 1];
    final depth = c.aiDepth[lv - 1] < 1 ? 1 : c.aiDepth[lv - 1];
    final pos = _posOf(s);
    final sg = _sign(s.turn);
    final ms = _legal(pos, sg);
    if (ai.nextInt(100) < err) return _toAction(s.turn, ms[ai.nextInt(ms.length)]);
    var best = -_inf, bestI = 0, alpha = -_inf;
    for (var i = 0; i < ms.length; i++) {
      final v = -_search(_play(pos, sg, ms[i]), -sg, s.plies + 1, depth - 1, c.maxPlies, -_inf, -alpha);
      if (v > best) {
        best = v;
        bestI = i;
      }
      if (v > alpha) alpha = v;
    }
    return _toAction(s.turn, ms[bestI]);
  }

  @override
  ShogiResult? result(ShogiState s) {
    if (!s.over) return null;
    final winner = s.winner == '' ? 'draw' : s.winner;
    final player = shogiMaterial(s, 'player'), ai = shogiMaterial(s, 'ai');
    final stars = winner != 'player'
        ? 0
        : s.byCount
        ? 1
        : s.plies <= _c.fastPlies
        ? 3
        : 2;
    return ShogiResult(
      winner: winner,
      stars: stars,
      score: player * 10,
      byCount: s.byCount,
      player: player,
      ai: ai,
      plies: s.plies,
    );
  }

  @override
  ShogiAction actionFromJson(Map<String, Object?> j) {
    final by = j['by'] as String;
    if (by == 'timeout') return const ShogiAction.timeout();
    if (j.containsKey('drop')) return ShogiAction.dropOf(by, j['drop'] as int, j['to'] as int);
    return ShogiAction(by, j['from'] as int, j['to'] as int);
  }

  @override
  Map<String, Object?> stateToJson(ShogiState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(ShogiResult r) => r.toJson();
}
