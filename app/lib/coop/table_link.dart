import 'package:coop_core/coop_core.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_ctyri/mg_ctyri.dart';
import 'package:mg_dama/mg_dama.dart';
import 'package:mg_mlyn/mg_mlyn.dart';
import 'package:mg_piskvorky/mg_piskvorky.dart';
import 'package:mg_reversi/mg_reversi.dart';
import 'package:mg_sachy/mg_sachy.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/coop_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';

/// Rules of one table game with the types erased: the link keeps its own authoritative state.
class TableRules {
  TableRules(this._init, this._apply, this._json, this._winner, this._legal);
  final List<Map<String, Object?>> Function(Object s) _legal;

  /// Legal actions of the state as rules JSON (debug and the smoke test).
  List<Map<String, Object?>> legal(Object s) => _legal(s);
  final Object Function(int seed) _init;
  final Object Function(Object s, Map<String, Object?> a) _apply;
  final Map<String, Object?> Function(Object s) _json;
  final String? Function(Object s) _winner;

  Object init(int seed) => _init(seed);
  Object apply(Object s, Map<String, Object?> a) => _apply(s, a);
  Map<String, Object?> json(Object s) => _json(s);

  /// The rules winner ('player', 'ai', 'draw') once over, else null.
  String? winner(Object s) => _winner(s);

  static TableRules of<S, A, R>(MgRules<S, A, R> r, S Function(int seed) start) => TableRules(
    (seed) => start(seed) as Object,
    (s, a) => r.apply(s as S, r.actionFromJson(a)) as Object,
    (s) => r.stateToJson(s as S),
    (s) {
      final res = r.result(s as S);
      return res == null ? null : r.resultToJson(res)['winner'] as String?;
    },
    (s) => [
      for (final a in r.legalActions(s as S))
        if ((a as dynamic).toJson() case final Map<String, Object?> j when j['by'] != 'timeout') j,
    ],
  );
}

/// The six table games of coop.table_games (specs/coop.md v6 "Krok 2").
TableRules? tableRules(String game, Tuning t) {
  final m = t.minigames;
  switch (game) {
    case 'piskvorky':
      final r = PiskvorkyRules();
      return TableRules.of(r, (s) => r.start(PiskvorkyConfig.fromTuning(m.piskvorky), s));
    case 'ctyri':
      final r = CtyriRules();
      return TableRules.of(r, (s) => r.start(CtyriConfig.fromTuning(m.ctyri), s));
    case 'reversi':
      final r = ReversiRules();
      return TableRules.of(r, (s) => r.start(ReversiConfig.fromTuning(m.reversi), s));
    case 'dama':
      final r = DamaRules();
      return TableRules.of(r, (s) => r.start(DamaConfig.fromTuning(m.dama), s));
    case 'mlyn':
      final r = MlynRules();
      return TableRules.of(r, (s) => r.start(MlynConfig.fromTuning(m.mlyn), s));
    case 'sachy':
      final r = SachyRules();
      return TableRules.of(r, (s) => r.start(SachyConfig.fromTuning(m.sachy), s));
  }
  return null;
}

bool isTableGame(String game, Tuning t) => t.coop.tableGames.contains(game) && tableRules(game, t) != null;

/// Match.moves (each move as its length then its numbers) as a list of moves.
List<List<int>> unflatten(List<int> flat) {
  final out = <List<int>>[];
  for (var i = 0; i < flat.length;) {
    final n = flat[i];
    if (n <= 0 || i + 1 + n > flat.length) break;
    out.add(flat.sublist(i + 1, i + 1 + n));
    i += 1 + n;
  }
  return out;
}

/// What the link sends and how it tells the time.
abstract interface class TableIo {
  void move(int ply, List<int> a, int fp, int next);
  void ack(int ply, int fp, int next);
  void leaveMatch();
  double? moveLeftS();
  String note(String end, TableOutcome outcome);
}

TableOutcome _outcome(String o) => switch (o) {
  'win' => TableOutcome.win,
  'lose' => TableOutcome.lose,
  'draw' => TableOutcome.draw,
  _ => TableOutcome.voided,
};

/// A seat at one table (contract v2), port of W `TableLink` (web/src/coop/duo.ts): the link keeps the
/// state from `init(config, seed)` and every move, sends Move / MoveAck with the fingerprint of its
/// state (specs/coop.md "Otisk stavu") and hands the other side's moves to the game UI (`onMove`).
class TableLink implements TableSeat {
  TableLink(this.game, this.seat, this.peer, this.seed, Tuning tuning, this.io, [List<List<int>> moves = const []])
    : _rules = tableRules(game, tuning)!,
      side = seat == 2 ? TableSide.ai : TableSide.player {
    _state = _rules.init(seed);
    _rebuild(moves);
  }

  final String game;
  final int seat, seed;
  @override
  final String peer;
  final TableIo io;
  final TableRules _rules;
  @override
  final TableSide side;
  @override
  void Function(Map<String, Object?> action)? onMove;
  @override
  void Function(List<Map<String, Object?>> history)? onReset;
  @override
  void Function(TableEnd end)? onEnd;

  /// The end of this table for this seat once known (rewards).
  TableEnd? finalEnd;
  late Object _state;
  List<List<int>> _nums = [];
  List<Map<String, Object?>> _acts = [];
  List<int> _fps = [], _nexts = [];
  int _lastFp = 0;
  bool _closed = false;
  ({int ply, double at})? _unconfirmed;
  double now = 0;

  int get otherSeat => seat == 1 ? 2 : 1;
  Map<String, Object?> get stateJson => _rules.json(_state);
  String get turn => stateJson['turn'] as String? ?? 'player';
  bool get over => stateJson['over'] == true || _rules.winner(_state) != null;

  /// Fingerprint of the initial state (MatchReady.fp).
  int initialFp() => fingerprint(_rules.json(_rules.init(seed))).fp;

  /// Fingerprint of the own state now.
  int get fp => _lastFp;
  int get plies => _nums.length;

  @override
  List<Map<String, Object?>> get history => _acts;

  int _nextFor(Object s) {
    final j = _rules.json(s);
    if (j['over'] == true || _rules.winner(s) != null) return 0;
    return j['turn'] == 'player' ? 1 : 2;
  }

  bool _rebuild(List<List<int>> moves) {
    var s = _rules.init(seed);
    final acts = <Map<String, Object?>>[];
    final fps = <int>[], nexts = <int>[];
    for (final a in moves) {
      final by = _rules.json(s)['turn'] == 'player' ? 1 : 2;
      final act = moveAction(game, a, by);
      if (act == null) return false;
      try {
        s = _rules.apply(s, act);
      } catch (_) {
        return false;
      }
      acts.add(act);
      fps.add(fingerprint(_rules.json(s)).fp);
      nexts.add(_nextFor(s));
    }
    _state = s;
    _nums = [for (final m in moves) [...m]];
    _acts = acts;
    _fps = fps;
    _nexts = nexts;
    _lastFp = fingerprint(_rules.json(s)).fp;
    return true;
  }

  void _record() {
    _lastFp = fingerprint(_rules.json(_state)).fp;
    _fps.add(_lastFp);
    _nexts.add(_nextFor(_state));
  }

  @override
  void played(Map<String, Object?> action, Map<String, Object?> state, TableSide? next) {
    if (_closed) return;
    final a = moveNumbers(game, action);
    if (a == null) return;
    try {
      _state = _rules.apply(_state, action);
    } catch (_) {
      return;
    }
    _nums.add(a);
    _acts.add(action);
    _record();
    io.move(_nums.length, a, _lastFp, _nextFor(_state));
    _unconfirmed = (ply: _nums.length, at: now);
  }

  /// The server confirmed the other's ack of the own move `ply` (PEER_PROGRESS).
  void confirmed(int ply) {
    final u = _unconfirmed;
    if (u != null && ply >= u.ply) _unconfirmed = null;
  }

  /// Every frame: an own move without confirmation goes again after [resendMs] (same ply).
  void tick(double nowMs, double resendMs) {
    now = nowMs;
    final u = _unconfirmed;
    if (u == null || _closed || nowMs - u.at < resendMs) return;
    if (u.ply != _nums.length) {
      _unconfirmed = null;
      return;
    }
    _unconfirmed = (ply: u.ply, at: nowMs);
    io.move(u.ply, _nums[u.ply - 1], _lastFp, _nextFor(_state));
  }

  @override
  void applied(Map<String, Object?>? state, TableSide? next) {}

  /// MoveIn: apply, acknowledge with the own fingerprint, then show it.
  void incoming(int ply, List<int> a) {
    if (ply >= 1 && ply <= _nums.length) {
      io.ack(ply, ply - 1 < _fps.length ? _fps[ply - 1] : 0, ply - 1 < _nexts.length ? _nexts[ply - 1] : 0);
      return;
    }
    if (ply != _nums.length + 1) return;
    _unconfirmed = null;
    final act = moveAction(game, a, otherSeat);
    var ok = false;
    if (act != null && turn == seatSide(otherSeat)) {
      try {
        _state = _rules.apply(_state, act);
        ok = true;
      } catch (_) {
        ok = false;
      }
    }
    _nums.add([...a]);
    if (!ok || act == null) {
      _fps.add(0);
      _nexts.add(0);
      io.ack(ply, 0, 0);
      return;
    }
    _acts.add(act);
    _record();
    io.ack(ply, _lastFp, _nextFor(_state));
    if (!_closed) onMove?.call(act);
  }

  /// Match again after a reconnect: the server's moves against the own ones.
  void resync(List<List<int>> server) {
    bool same(List<int> x, List<int> y) => x.length == y.length && Iterable.generate(x.length).every((i) => x[i] == y[i]);
    var prefix = server.length <= _nums.length;
    for (var i = 0; prefix && i < server.length; i++) {
      prefix = same(server[i], _nums[i]);
    }
    if (prefix && server.length == _nums.length) return;
    if (prefix && server.length == _nums.length - 1 && _acts.isNotEmpty && _acts.last['by'] == side.name) {
      io.move(_nums.length, _nums.last, _lastFp, _nextFor(_state));
      return;
    }
    if (_rebuild(server)) onReset?.call(_acts);
  }

  TableEnd _end(String name, String winner, int loser) {
    final o = tableOutcome(seat, name, winner, loser);
    final out = _outcome(o.outcome);
    return TableEnd(outcome: out, stars: o.stars, note: io.note(name, out));
  }

  @override
  TableEnd outcome(String winner) => finalEnd = _end('done', winner, 0);

  /// MatchEnd from the server. END_DONE: the rules result of the own state decides.
  TableEnd end(pb.EndReason reason, int loser) {
    final name = endName(reason);
    final end = name == 'done' ? _end('done', _rules.winner(_state) ?? 'draw', 0) : _end(name == 'void' ? 'mismatch' : name, '', loser);
    if (name != 'done' || finalEnd == null) finalEnd = end;
    if (!_closed && name != 'done') onEnd?.call(end);
    return finalEnd!;
  }

  @override
  void leave() {
    finalEnd ??= TableEnd(outcome: TableOutcome.lose, stars: 0, note: io.note('left', TableOutcome.lose));
    io.leaveMatch();
  }

  @override
  double? moveLeftS() => over ? null : io.moveLeftS();

  @override
  void close() {
    _closed = true;
    onMove = null;
    onReset = null;
    onEnd = null;
  }

  /// Legal moves of the own side now (debug, the smoke test).
  List<Map<String, Object?>> legal() => over || turn != side.name ? const [] : _rules.legal(_state);
}
