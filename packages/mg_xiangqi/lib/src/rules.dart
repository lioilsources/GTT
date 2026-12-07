import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/xiangqi.md, version 1: Chinese chess, full rules, ply cap instead of
/// perpetual-check rules. Pure Dart: no Flutter imports here.
class XiangqiConfig {
  const XiangqiConfig({
    required this.aiDepth,
    required this.aiErrorPct,
    required this.maxPlies,
    required this.fastPlies,
  });

  factory XiangqiConfig.fromTuning(TuningMinigamesXiangqi t) => XiangqiConfig(
    aiDepth: List.unmodifiable(t.aiDepth),
    aiErrorPct: List.unmodifiable(t.aiErrorPct),
    maxPlies: t.maxPlies,
    fastPlies: t.fastPlies,
  );

  factory XiangqiConfig.fromJson(Map<String, Object?> j) => XiangqiConfig(
    aiDepth: List.unmodifiable((j['aiDepth'] as List).cast<int>()),
    aiErrorPct: List.unmodifiable((j['aiErrorPct'] as List).cast<int>()),
    maxPlies: j['maxPlies'] as int,
    fastPlies: j['fastPlies'] as int,
  );

  final List<int> aiDepth, aiErrorPct;
  final int maxPlies, fastPlies;

  XiangqiConfig copyWith({int? maxPlies}) => XiangqiConfig(
    aiDepth: aiDepth,
    aiErrorPct: aiErrorPct,
    maxPlies: maxPlies ?? this.maxPlies,
    fastPlies: fastPlies,
  );
}

class XiangqiState {
  const XiangqiState({
    required this.board,
    required this.turn,
    required this.plies,
    required this.over,
    required this.winner,
    required this.byCount,
    required this.rng,
  });

  /// 90 chars (10 rows × 9 columns), row 0 on top: '.', upper case player (red), lower case AI (black).
  final String board;

  /// 'player' or 'ai'.
  final String turn;
  final int plies;
  final bool over;

  /// '' while the game runs, then 'player', 'ai' or 'draw'.
  final String winner;
  final bool byCount;
  final int rng;

  XiangqiState copyWith({String? board, String? turn, int? plies, bool? over, String? winner, bool? byCount}) =>
      XiangqiState(
        board: board ?? this.board,
        turn: turn ?? this.turn,
        plies: plies ?? this.plies,
        over: over ?? this.over,
        winner: winner ?? this.winner,
        byCount: byCount ?? this.byCount,
        rng: rng,
      );

  Map<String, Object?> toJson() => {
    'board': board,
    'turn': turn,
    'plies': plies,
    'over': over,
    'winner': winner,
    'byCount': byCount,
    'rng': rng,
  };
}

/// {by, from, to} (a move) or {by: timeout}.
class XiangqiAction {
  const XiangqiAction(this.by, this.from, this.to);
  const XiangqiAction.timeout() : by = 'timeout', from = -1, to = -1;

  final String by;
  final int from, to;

  bool get isTimeout => by == 'timeout';

  Map<String, Object?> toJson() => isTimeout ? {'by': by} : {'by': by, 'from': from, 'to': to};

  @override
  bool operator ==(Object other) => other is XiangqiAction && other.by == by && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(by, from, to);

  @override
  String toString() => toJson().toString();
}

class XiangqiResult {
  const XiangqiResult({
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

const xiangqiRows = 10;
const xiangqiCols = 9;
const xiangqiStartBoard =
    'rheakaehr'
    '.........'
    '.c.....c.'
    'p.p.p.p.p'
    '.........'
    '.........'
    'P.P.P.P.P'
    '.C.....C.'
    '.........'
    'RHEAKAEHR';

const _rows = xiangqiRows;
const _cols = xiangqiCols;
const _value = {'k': 0, 'a': 2, 'e': 2, 'h': 4, 'r': 9, 'c': 4, 'p': 1};
const _orth = [(-1, 0), (1, 0), (0, -1), (0, 1)];
const _diag = [(-1, -1), (-1, 1), (1, -1), (1, 1)];
const _inf = 1 << 30;

/// +1 player piece, −1 AI piece, 0 empty.
int _owner(String ch) => ch == '.' ? 0 : (ch == ch.toUpperCase() ? 1 : -1);
int _sign(String side) => side == 'player' ? 1 : -1;
String _other(String s) => s == 'player' ? 'ai' : 'player';
bool _onBoard(int r, int c) => r >= 0 && r < _rows && c >= 0 && c < _cols;

/// Own half of the board: player rows 5–9, AI rows 0–4.
bool _ownHalf(int r, int sg) => sg == 1 ? r >= 5 : r <= 4;
bool _inPalace(int r, int c, int sg) => c >= 3 && c <= 5 && (sg == 1 ? r >= 7 : r <= 2);

/// Target squares of the piece on i (unsorted).
List<int> _targets(List<String> b, int i) {
  final ch = b[i];
  final sg = _owner(ch);
  final p = ch.toLowerCase();
  final r0 = i ~/ _cols, c0 = i % _cols;
  final t = <int>[];
  void add(int r, int c) {
    if (!_onBoard(r, c)) return;
    final x = r * _cols + c;
    if (_owner(b[x]) != sg) t.add(x);
  }

  bool empty(int r, int c) => b[r * _cols + c] == '.';
  switch (p) {
    case 'k':
      for (final (dr, dc) in _orth) {
        if (_inPalace(r0 + dr, c0 + dc, sg)) add(r0 + dr, c0 + dc);
      }
    case 'a':
      for (final (dr, dc) in _diag) {
        if (_inPalace(r0 + dr, c0 + dc, sg)) add(r0 + dr, c0 + dc);
      }
    case 'e':
      for (final (dr, dc) in _diag) {
        final r = r0 + 2 * dr, c = c0 + 2 * dc;
        if (_onBoard(r, c) && _ownHalf(r, sg) && empty(r0 + dr, c0 + dc)) add(r, c);
      }
    case 'h':
      for (final (dr, dc) in _orth) {
        if (!_onBoard(r0 + dr, c0 + dc) || !empty(r0 + dr, c0 + dc)) continue;
        if (dr != 0) {
          add(r0 + 2 * dr, c0 - 1);
          add(r0 + 2 * dr, c0 + 1);
        } else {
          add(r0 - 1, c0 + 2 * dc);
          add(r0 + 1, c0 + 2 * dc);
        }
      }
    case 'r':
      for (final (dr, dc) in _orth) {
        for (var r = r0 + dr, c = c0 + dc; _onBoard(r, c); r += dr, c += dc) {
          final o = _owner(b[r * _cols + c]);
          if (o == sg) break;
          t.add(r * _cols + c);
          if (o != 0) break;
        }
      }
    case 'c':
      for (final (dr, dc) in _orth) {
        var r = r0 + dr, c = c0 + dc;
        for (; _onBoard(r, c) && empty(r, c); r += dr, c += dc) {
          t.add(r * _cols + c);
        }
        // (r, c) is the screen; the first piece beyond it is captured when it is the opponent's.
        r += dr;
        c += dc;
        for (; _onBoard(r, c); r += dr, c += dc) {
          if (empty(r, c)) continue;
          if (_owner(b[r * _cols + c]) == -sg) t.add(r * _cols + c);
          break;
        }
      }
    case 'p':
      add(r0 - sg, c0);
      if (!_ownHalf(r0, sg)) {
        add(r0, c0 - 1);
        add(r0, c0 + 1);
      }
  }
  return t;
}

/// True when side sg's general is attacked or faces the other general (a missing general counts
/// as attacked).
bool _inCheck(List<String> b, int sg) {
  final k = b.indexOf(sg == 1 ? 'K' : 'k');
  final ok = b.indexOf(sg == 1 ? 'k' : 'K');
  if (k < 0) return true;
  if (ok >= 0 && ok % _cols == k % _cols) {
    final lo = k < ok ? k : ok, hi = k < ok ? ok : k;
    var open = true;
    for (var x = lo + _cols; x < hi; x += _cols) {
      if (b[x] != '.') open = false;
    }
    if (open) return true;
  }
  for (var i = 0; i < b.length; i++) {
    if (_owner(b[i]) == -sg && _targets(b, i).contains(k)) return true;
  }
  return false;
}

List<String> _play(List<String> b, int from, int to) {
  final n = [...b];
  n[to] = n[from];
  n[from] = '.';
  return n;
}

/// Legal moves of side sg as (from, to), ascending by from, then to.
List<(int, int)> _legal(List<String> b, int sg) {
  final out = <(int, int)>[];
  for (var i = 0; i < b.length; i++) {
    if (_owner(b[i]) != sg) continue;
    for (final x in (_targets(b, i)..sort())) {
      if (!_inCheck(_play(b, i, x), sg)) out.add((i, x));
    }
  }
  return out;
}

/// Material of side sg: a soldier across the river counts 2.
int _materialOf(List<String> b, int sg) {
  var m = 0;
  for (var i = 0; i < b.length; i++) {
    final ch = b[i];
    if (_owner(ch) != sg) continue;
    final p = ch.toLowerCase();
    m += p == 'p' && !_ownHalf(i ~/ _cols, sg) ? 2 : _value[p]!;
  }
  return m;
}

/// Material of [side] on the board.
int xiangqiMaterial(XiangqiState s, String side) => _materialOf(s.board.split(''), _sign(side));

int _search(List<String> b, int sg, int plies, int d, int maxPlies, int alpha, int beta) {
  final ms = _legal(b, sg);
  if (ms.isEmpty) return -(100000 + d);
  if (plies >= maxPlies) return 0;
  if (d == 0) return (_materialOf(b, sg) - _materialOf(b, -sg)) * 100;
  var best = -_inf;
  for (final (f, t) in ms) {
    final v = -_search(_play(b, f, t), -sg, plies + 1, d - 1, maxPlies, -beta, -alpha);
    if (v > best) best = v;
    if (best > alpha) alpha = best;
    if (alpha >= beta) break;
  }
  return best;
}

class XiangqiRules extends MgRules<XiangqiState, XiangqiAction, XiangqiResult> {
  XiangqiConfig? _cfg;
  XiangqiConfig get _c => _cfg ?? (throw StateError('xiangqi: init first'));

  @override
  String get id => 'xiangqi';

  @override
  int get specVersion => 1;

  @override
  XiangqiState init(Map<String, Object?> config, int seed) => start(XiangqiConfig.fromJson(config), seed);

  XiangqiState start(XiangqiConfig config, int seed) {
    _cfg = config;
    return XiangqiState(
      board: xiangqiStartBoard,
      turn: 'player',
      plies: 0,
      over: false,
      winner: '',
      byCount: false,
      rng: Prng(seed).state,
    );
  }

  @override
  List<XiangqiAction> legalActions(XiangqiState s) {
    if (s.over) return const [];
    return [for (final (f, t) in _legal(s.board.split(''), _sign(s.turn))) XiangqiAction(s.turn, f, t)];
  }

  /// True when the side to move is in check.
  bool check(XiangqiState s) => _inCheck(s.board.split(''), _sign(s.turn));

  @override
  XiangqiState apply(XiangqiState s, XiangqiAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.isTimeout) {
      final p = xiangqiMaterial(s, 'player'), q = xiangqiMaterial(s, 'ai');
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
    final b = s.board.split('');
    final sg = _sign(s.turn);
    if (!_legal(b, sg).contains((a.from, a.to))) throw IllegalAction(id, a);
    final nb = _play(b, a.from, a.to);
    final n = s.copyWith(board: nb.join(), turn: _other(s.turn), plies: s.plies + 1);
    if (_legal(nb, -sg).isEmpty) return n.copyWith(over: true, winner: s.turn);
    if (n.plies >= _c.maxPlies) return n.copyWith(over: true, winner: 'draw');
    return n;
  }

  @override
  XiangqiAction aiAction(XiangqiState s, int level, Prng ai) {
    if (s.over) throw IllegalAction(id, {'by': s.turn});
    final c = _c;
    final lv = level.clamp(1, 5);
    final err = lv - 1 < c.aiErrorPct.length ? c.aiErrorPct[lv - 1] : 0;
    final rawDepth = lv - 1 < c.aiDepth.length ? c.aiDepth[lv - 1] : 1;
    final depth = rawDepth < 1 ? 1 : rawDepth;
    final b = s.board.split('');
    final sg = _sign(s.turn);
    final ms = _legal(b, sg);
    if (ai.nextInt(100) < err) {
      final (f, t) = ms[ai.nextInt(ms.length)];
      return XiangqiAction(s.turn, f, t);
    }
    var best = -_inf, bestI = 0, alpha = -_inf;
    for (var i = 0; i < ms.length; i++) {
      final (f, t) = ms[i];
      final v = -_search(_play(b, f, t), -sg, s.plies + 1, depth - 1, c.maxPlies, -_inf, -alpha);
      if (v > best) {
        best = v;
        bestI = i;
      }
      if (v > alpha) alpha = v;
    }
    final (f, t) = ms[bestI];
    return XiangqiAction(s.turn, f, t);
  }

  @override
  XiangqiResult? result(XiangqiState s) {
    if (!s.over) return null;
    final winner = s.winner == '' ? 'draw' : s.winner;
    final player = xiangqiMaterial(s, 'player'), ai = xiangqiMaterial(s, 'ai');
    final stars = winner != 'player'
        ? 0
        : s.byCount
        ? 1
        : s.plies <= _c.fastPlies
        ? 3
        : 2;
    return XiangqiResult(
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
  XiangqiAction actionFromJson(Map<String, Object?> j) {
    final by = j['by'] as String;
    if (by == 'timeout') return const XiangqiAction.timeout();
    return XiangqiAction(by, j['from'] as int, j['to'] as int);
  }

  @override
  Map<String, Object?> stateToJson(XiangqiState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(XiangqiResult r) => r.toJson();
}
