import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/makruk.md, version 1: Thai chess, full moves, simplified counting rules.
/// Pure Dart: no Flutter imports here.
class MakrukConfig {
  const MakrukConfig({
    required this.aiDepth,
    required this.aiErrorPct,
    required this.quietLimit,
    required this.barePlies,
    required this.maxPlies,
    required this.fastPlies,
  });

  factory MakrukConfig.fromTuning(TuningMinigamesMakruk t) => MakrukConfig(
    aiDepth: List.unmodifiable(t.aiDepth),
    aiErrorPct: List.unmodifiable(t.aiErrorPct),
    quietLimit: t.quietLimit,
    barePlies: t.barePlies,
    maxPlies: t.maxPlies,
    fastPlies: t.fastPlies,
  );

  factory MakrukConfig.fromJson(Map<String, Object?> j) => MakrukConfig(
    aiDepth: List.unmodifiable((j['aiDepth'] as List).cast<int>()),
    aiErrorPct: List.unmodifiable((j['aiErrorPct'] as List).cast<int>()),
    quietLimit: j['quietLimit'] as int,
    barePlies: j['barePlies'] as int,
    maxPlies: j['maxPlies'] as int,
    fastPlies: j['fastPlies'] as int,
  );

  final List<int> aiDepth, aiErrorPct;
  final int quietLimit, barePlies, maxPlies, fastPlies;
}

class MakrukState {
  const MakrukState({
    required this.board,
    required this.turn,
    required this.plies,
    required this.quiet,
    required this.bare,
    required this.over,
    required this.winner,
    required this.byCount,
    required this.rng,
  });

  /// 64 chars (8 × 8), row 0 on top: '.', upper case player (light), lower case AI (dark).
  final String board;

  /// 'player' or 'ai'.
  final String turn;
  final int plies;

  /// Plies since the last capture or pawn (bia) move.
  final int quiet;

  /// Plies counted while exactly one side has a bare khun, else 0.
  final int bare;
  final bool over;

  /// '' while the game runs, then 'player', 'ai' or 'draw'.
  final String winner;
  final bool byCount;
  final int rng;

  MakrukState copyWith({
    String? board,
    String? turn,
    int? plies,
    int? quiet,
    int? bare,
    bool? over,
    String? winner,
    bool? byCount,
  }) => MakrukState(
    board: board ?? this.board,
    turn: turn ?? this.turn,
    plies: plies ?? this.plies,
    quiet: quiet ?? this.quiet,
    bare: bare ?? this.bare,
    over: over ?? this.over,
    winner: winner ?? this.winner,
    byCount: byCount ?? this.byCount,
    rng: rng,
  );

  Map<String, Object?> toJson() => {
    'board': board,
    'turn': turn,
    'plies': plies,
    'quiet': quiet,
    'bare': bare,
    'over': over,
    'winner': winner,
    'byCount': byCount,
    'rng': rng,
  };
}

/// {by, from, to} (a move) or {by: timeout}.
class MakrukAction {
  const MakrukAction(this.by, this.from, this.to);
  const MakrukAction.timeout() : by = 'timeout', from = -1, to = -1;

  final String by;
  final int from, to;

  bool get isTimeout => by == 'timeout';

  Map<String, Object?> toJson() => isTimeout ? {'by': by} : {'by': by, 'from': from, 'to': to};

  @override
  bool operator ==(Object other) => other is MakrukAction && other.by == by && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(by, from, to);

  @override
  String toString() => toJson().toString();
}

class MakrukResult {
  const MakrukResult({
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

const makrukSize = 8;
const makrukStartBoard =
    'rnskmsnr'
    '........'
    'pppppppp'
    '........'
    '........'
    'PPPPPPPP'
    '........'
    'RNSMKSNR';

const _n = makrukSize;
const _value = {'k': 0, 'm': 2, 's': 3, 'n': 3, 'r': 5, 'p': 1};
const _king = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)];
const _diag = [(-1, -1), (-1, 1), (1, -1), (1, 1)];
const _orth = [(-1, 0), (1, 0), (0, -1), (0, 1)];
const _knight = [(-2, -1), (-2, 1), (-1, -2), (-1, 2), (1, -2), (1, 2), (2, -1), (2, 1)];
const _inf = 1 << 30;

/// +1 player piece, −1 AI piece, 0 empty.
int makrukOwner(String ch) => ch == '.' ? 0 : (ch == ch.toUpperCase() ? 1 : -1);
int _sign(String side) => side == 'player' ? 1 : -1;
String _other(String s) => s == 'player' ? 'ai' : 'player';
bool _onBoard(int r, int c) => r >= 0 && r < _n && c >= 0 && c < _n;

/// Promotion row of side sg: the third row from the far side.
int makrukPromoRow(int sg) => sg == 1 ? 2 : 5;

/// Target squares of the piece on i (unsorted).
List<int> _targets(List<String> b, int i) {
  final ch = b[i];
  final sg = makrukOwner(ch);
  final r0 = i ~/ _n, c0 = i % _n;
  final f = -sg;
  final t = <int>[];
  void add(int r, int c) {
    if (!_onBoard(r, c)) return;
    final x = r * _n + c;
    if (makrukOwner(b[x]) != sg) t.add(x);
  }

  switch (ch.toLowerCase()) {
    case 'k':
      for (final (dr, dc) in _king) {
        add(r0 + dr, c0 + dc);
      }
    case 'm':
      for (final (dr, dc) in _diag) {
        add(r0 + dr, c0 + dc);
      }
    case 's':
      for (final (dr, dc) in _diag) {
        add(r0 + dr, c0 + dc);
      }
      add(r0 + f, c0);
    case 'n':
      for (final (dr, dc) in _knight) {
        add(r0 + dr, c0 + dc);
      }
    case 'r':
      for (final (dr, dc) in _orth) {
        for (var r = r0 + dr, c = c0 + dc; _onBoard(r, c); r += dr, c += dc) {
          final o = makrukOwner(b[r * _n + c]);
          if (o == sg) break;
          t.add(r * _n + c);
          if (o != 0) break;
        }
      }
    case 'p':
      if (_onBoard(r0 + f, c0) && b[(r0 + f) * _n + c0] == '.') t.add((r0 + f) * _n + c0);
      for (final dc in const [-1, 1]) {
        if (_onBoard(r0 + f, c0 + dc) && makrukOwner(b[(r0 + f) * _n + c0 + dc]) == -sg) {
          t.add((r0 + f) * _n + c0 + dc);
        }
      }
  }
  return t;
}

/// True when side sg's khun is attacked (a missing khun counts as attacked).
bool _inCheck(List<String> b, int sg) {
  final k = b.indexOf(sg == 1 ? 'K' : 'k');
  if (k < 0) return true;
  for (var i = 0; i < b.length; i++) {
    if (makrukOwner(b[i]) == -sg && _targets(b, i).contains(k)) return true;
  }
  return false;
}

/// The move on a copy; a bia reaching its promotion row becomes a met.
List<String> _play(List<String> b, int from, int to) {
  final n = [...b];
  var ch = n[from];
  final sg = makrukOwner(ch);
  if (ch.toLowerCase() == 'p' && to ~/ _n == makrukPromoRow(sg)) ch = sg == 1 ? 'M' : 'm';
  n[to] = ch;
  n[from] = '.';
  return n;
}

/// Legal moves of side sg as (from, to), ascending by from, then to.
List<(int, int)> _legal(List<String> b, int sg) {
  final out = <(int, int)>[];
  for (var i = 0; i < b.length; i++) {
    if (makrukOwner(b[i]) != sg) continue;
    for (final x in (_targets(b, i)..sort())) {
      if (!_inCheck(_play(b, i, x), sg)) out.add((i, x));
    }
  }
  return out;
}

int _materialOf(List<String> b, int sg) {
  var m = 0;
  for (final ch in b) {
    if (makrukOwner(ch) == sg) m += _value[ch.toLowerCase()]!;
  }
  return m;
}

/// Pieces of side sg besides the khun.
int _others(List<String> b, int sg) {
  var n = 0;
  for (final ch in b) {
    if (makrukOwner(ch) == sg && ch.toLowerCase() != 'k') n++;
  }
  return n;
}

/// quiet and bare after the move from → to on b (nb = the board after it).
(int, int) _counters(List<String> b, List<String> nb, int from, int to, int quiet, int bare) {
  final q = b[to] != '.' || b[from].toLowerCase() == 'p' ? 0 : quiet + 1;
  final p = _others(nb, 1), a = _others(nb, -1);
  return (q, (p == 0) != (a == 0) ? bare + 1 : 0);
}

bool _twoKings(List<String> b) => _others(b, 1) == 0 && _others(b, -1) == 0;

int _evaluate(List<String> b, int sg) {
  var v = 0;
  for (var i = 0; i < b.length; i++) {
    final ch = b[i];
    final o = makrukOwner(ch);
    if (o == 0) continue;
    final r = i ~/ _n;
    final adv = ch == 'P'
        ? 5 - r
        : ch == 'p'
        ? r - 2
        : 0;
    v += o * sg * (_value[ch.toLowerCase()]! * 100 + adv * 10);
  }
  return v;
}

/// Material of [side] on the board.
int makrukMaterial(MakrukState s, String side) => _materialOf(s.board.split(''), _sign(side));

class MakrukRules extends MgRules<MakrukState, MakrukAction, MakrukResult> {
  MakrukConfig? _cfg;
  MakrukConfig get _c => _cfg ?? (throw StateError('makruk: init first'));

  @override
  String get id => 'makruk';

  @override
  int get specVersion => 1;

  @override
  MakrukState init(Map<String, Object?> config, int seed) => start(MakrukConfig.fromJson(config), seed);

  MakrukState start(MakrukConfig config, int seed) {
    _cfg = config;
    return MakrukState(
      board: makrukStartBoard,
      turn: 'player',
      plies: 0,
      quiet: 0,
      bare: 0,
      over: false,
      winner: '',
      byCount: false,
      rng: Prng(seed).state,
    );
  }

  @override
  List<MakrukAction> legalActions(MakrukState s) {
    if (s.over) return const [];
    return [for (final (f, t) in _legal(s.board.split(''), _sign(s.turn))) MakrukAction(s.turn, f, t)];
  }

  /// True when the side to move is in check.
  bool check(MakrukState s) => _inCheck(s.board.split(''), _sign(s.turn));

  bool _drawn(List<String> b, int plies, int quiet, int bare) =>
      _twoKings(b) || bare >= _c.barePlies || quiet >= _c.quietLimit || plies >= _c.maxPlies;

  @override
  MakrukState apply(MakrukState s, MakrukAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.isTimeout) {
      final p = makrukMaterial(s, 'player'), q = makrukMaterial(s, 'ai');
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
    final (quiet, bare) = _counters(b, nb, a.from, a.to, s.quiet, s.bare);
    final n = s.copyWith(board: nb.join(), turn: _other(s.turn), plies: s.plies + 1, quiet: quiet, bare: bare);
    if (_legal(nb, -sg).isEmpty) return n.copyWith(over: true, winner: _inCheck(nb, -sg) ? s.turn : 'draw');
    if (_drawn(nb, n.plies, quiet, bare)) return n.copyWith(over: true, winner: 'draw');
    return n;
  }

  int _search(List<String> b, int sg, int plies, int quiet, int bare, int d, int alpha, int beta) {
    final ms = _legal(b, sg);
    if (ms.isEmpty) return _inCheck(b, sg) ? -(100000 + d) : 0;
    if (_drawn(b, plies, quiet, bare)) return 0;
    if (d == 0) return _evaluate(b, sg);
    var best = -_inf;
    for (final (f, t) in ms) {
      final nb = _play(b, f, t);
      final (q, br) = _counters(b, nb, f, t, quiet, bare);
      final v = -_search(nb, -sg, plies + 1, q, br, d - 1, -beta, -alpha);
      if (v > best) best = v;
      if (best > alpha) alpha = best;
      if (alpha >= beta) break;
    }
    return best;
  }

  @override
  MakrukAction aiAction(MakrukState s, int level, Prng ai) {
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
      return MakrukAction(s.turn, f, t);
    }
    var best = -_inf, bestI = 0, alpha = -_inf;
    for (var i = 0; i < ms.length; i++) {
      final (f, t) = ms[i];
      final nb = _play(b, f, t);
      final (q, br) = _counters(b, nb, f, t, s.quiet, s.bare);
      final v = -_search(nb, -sg, s.plies + 1, q, br, depth - 1, -_inf, -alpha);
      if (v > best) {
        best = v;
        bestI = i;
      }
      if (v > alpha) alpha = v;
    }
    final (f, t) = ms[bestI];
    return MakrukAction(s.turn, f, t);
  }

  @override
  MakrukResult? result(MakrukState s) {
    if (!s.over) return null;
    final winner = s.winner == '' ? 'draw' : s.winner;
    final player = makrukMaterial(s, 'player'), ai = makrukMaterial(s, 'ai');
    final stars = winner != 'player'
        ? 0
        : s.byCount
        ? 1
        : s.plies <= _c.fastPlies
        ? 3
        : 2;
    return MakrukResult(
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
  MakrukAction actionFromJson(Map<String, Object?> j) {
    final by = j['by'] as String;
    if (by == 'timeout') return const MakrukAction.timeout();
    return MakrukAction(by, j['from'] as int, j['to'] as int);
  }

  @override
  Map<String, Object?> stateToJson(MakrukState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(MakrukResult r) => r.toJson();
}
