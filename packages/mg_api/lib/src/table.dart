import 'dart:async';

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'contract.dart';
import 'shell.dart';

/// The rules side of a seat at one table: the host plays `player`, the guest `ai`
/// (specs/minigames/README.md "Místo u stolu (v2)"). [name] is the wire value.
enum TableSide {
  player,
  ai;

  TableSide get other => this == player ? ai : player;

  static TableSide? fromName(Object? v) => v == 'player' ? player : (v == 'ai' ? ai : null);
}

/// How a table game ended for this seat (specs/coop.md "Výsledek u stolu"); [voided] is `void`.
enum TableOutcome {
  win,
  lose,
  draw,
  voided;

  /// The wire value: 'win', 'lose', 'draw', 'void'.
  String get id => this == voided ? 'void' : name;
}

/// The end of a table game as the seat reports it.
class TableEnd {
  const TableEnd({required this.outcome, required this.stars, this.note = ''});

  final TableOutcome outcome;
  final int stars;

  /// The line under the result title (forfeit, timeout, void …).
  final String note;
}

/// A seat at one table (contract v2, web `TableSeat` in web/src/minigames/api.ts): the game draws
/// from [side], takes input only on its turn and plays the other side's moves as they come; the
/// seat carries them over the network. Actions and states are the rules JSON (`toJson`,
/// `stateToJson`), so the seat can fingerprint them (specs/coop.md "Otisk stavu").
abstract class TableSeat {
  TableSide get side;

  /// The other person's name (status line).
  String get peer;

  /// Moves already played (both sides, in order): replayed from init before the first draw.
  List<Map<String, Object?>> get history;

  /// After an own move was applied: the move, the new state and whose turn it is (null = over).
  void played(Map<String, Object?> action, Map<String, Object?> state, TableSide? next);

  /// After a move of the other side was applied; [state] null = the rules refused it.
  void applied(Map<String, Object?>? state, TableSide? next);

  /// Set by the game: the other side's move, applied like a tap (illegal → `applied(null, null)`).
  abstract void Function(Map<String, Object?> action)? onMove;

  /// Set by the game: the whole game again (after a reconnect that missed moves).
  abstract void Function(List<Map<String, Object?>> history)? onReset;

  /// Set by the game: the server ended the game (timeout, forfeit, left, void).
  abstract void Function(TableEnd end)? onEnd;

  /// The rules ended the game with [winner] ('player', 'ai', 'draw'): this seat's outcome.
  TableEnd outcome(String winner);

  /// Give up (the pause sheet): the other wins.
  void leave();

  /// Seconds left for the move of the side to move, or null (no clock yet).
  double? moveLeftS();

  /// The game is gone (disposed).
  void close();
}

/// The move clock shows this long before the end of a move (specs/coop.md "Hodiny tahu", same as W).
const _moveWarnS = 30;

/// A table end as a shell outcome (its "player" is always the local player).
RulesOutcome tableEndOutcome(TableEnd end) => RulesOutcome(
  winner: switch (end.outcome) {
    TableOutcome.win => 'player',
    TableOutcome.lose => 'ai',
    _ => 'draw',
  },
  stars: end.stars,
  score: 0,
);

/// The other side of a board minigame (web `opponent()` in web/src/minigames/table.ts): the NPC
/// (solo: `aiAction` after [thinkS], waits while paused) or a person at one table (`env.table`:
/// own moves go to the seat, the other side's moves come from it, the server may end the game).
/// The six table games only check [myTurn] and call [after].
class BoardOpponent<S, A, R> {
  BoardOpponent({
    required this.shell,
    required this.env,
    required this.rules,
    required this.thinkS,
    required this.initial,
    required this.state,
    required this.encode,
    required this.outcome,
    required this.aiMove,
    required this.play,
    required this.reset,
  }) : table = env.table {
    final t = table;
    if (t == null) return;
    t.onMove = (j) {
      if (_ended) return;
      try {
        // Only the other side's moves come from the seat.
        if (TableSide.fromName(j['by']) != me.other) throw IllegalAction(rules.id, j);
        play(rules.actionFromJson(j));
      } catch (_) {
        t.applied(null, null); // the rules refused it: the fingerprints will differ
      }
    };
    t.onReset = (h) {
      if (_ended) return;
      reset(_replay(h));
      refresh();
    };
    t.onEnd = (end) {
      if (_ended) return;
      _ended = true;
      _timer?.cancel();
      refresh();
      shell.finish(tableEndOutcome(end), note: end.note, aborted: end.outcome == TableOutcome.voided);
    };
    _clock = Timer.periodic(const Duration(milliseconds: 500), (_) => refresh());
  }

  final ShellController shell;
  final MinigameEnv env;
  final MgRules<S, A, R> rules;
  final double thinkS;

  /// `init(config, seed)` of this game.
  final S Function() initial;

  /// The current state.
  final S Function() state;

  /// The action as rules JSON (`toJson`).
  final Map<String, Object?> Function(A action) encode;
  final RulesOutcome Function(R result) outcome;

  /// The AI move of the current state (solo only).
  final A Function() aiMove;

  /// Applies a move (any side) the way a tap does: apply (throws when illegal), redraw, then [after].
  final void Function(A action) play;

  /// Takes a state rebuilt from init + moves and redraws (at one table after a reconnect).
  final void Function(S state) reset;

  final TableSeat? table;
  Timer? _timer, _clock;
  bool _ended = false, _stopped = false;

  /// The rules side the local player moves.
  TableSide get me => table?.side ?? TableSide.player;

  bool get atTable => table != null;

  /// The first state: init with the seat's history replayed (contract v2).
  S start() => _replay(table?.history ?? const []);

  S _replay(List<Map<String, Object?>> history) {
    var s = initial();
    for (final a in history) {
      s = rules.apply(s, rules.actionFromJson(a));
    }
    return s;
  }

  ({String turn, bool over}) _now() {
    final j = rules.stateToJson(state());
    return (turn: j['turn'] as String? ?? '', over: j['over'] == true);
  }

  /// The local player may move now.
  bool myTurn() {
    final s = _now();
    return !_ended && !s.over && s.turn == me.name;
  }

  /// The status line: your turn, the opponent's, the other person's (with the move clock).
  String status() {
    final s = _now();
    if (s.over || _ended) return '';
    final t = table;
    if (s.turn != me.name) {
      return t != null ? env.t(MessageKey.coopTablePeerTurn, {'name': t.peer}) : env.t(MessageKey.opponentTurn);
    }
    final left = t?.moveLeftS();
    if (left != null && left <= _moveWarnS) {
      final secs = left <= 0 ? 0 : left.ceil();
      return '${env.t(MessageKey.yourTurn)} · ${env.t(MessageKey.coopTableMoveTime, {'seconds': secs})}';
    }
    return env.t(MessageKey.yourTurn);
  }

  /// Redraws the status line.
  void refresh() {
    if (!_stopped) shell.status(status());
  }

  /// Call after every applied move (own, AI, the other person's); true when the game ended.
  bool after(A action) {
    if (_stopped) return true;
    final t = table;
    final s = state();
    if (t != null) {
      final j = rules.stateToJson(s);
      final next = j['over'] == true ? null : TableSide.fromName(j['turn']);
      final a = encode(action);
      if (a['by'] == me.name) {
        t.played(a, j, next);
      } else {
        t.applied(j, next);
      }
    }
    refresh();
    final r = rules.result(s);
    if (r != null) {
      _ended = true;
      _timer?.cancel();
      final end = t?.outcome(outcome(r).winner);
      _timer = Timer(const Duration(milliseconds: 900), () {
        if (_stopped) return;
        if (end != null) {
          shell.finish(tableEndOutcome(end), note: end.note);
        } else {
          shell.finish(outcome(r));
        }
      });
      return true;
    }
    _schedule();
    return false;
  }

  void _schedule() {
    _timer?.cancel();
    final s = _now();
    if (_ended || table != null || s.over || s.turn == me.name) return;
    void tick() {
      if (_stopped || _ended) return;
      if (shell.paused) {
        _timer = Timer(const Duration(milliseconds: 200), tick);
        return;
      }
      play(aiMove());
    }

    _timer = Timer(Duration(milliseconds: (thinkS * 1000).round()), tick);
  }

  /// Stops the NPC (the time cap ran out); the game stays.
  void halt() {
    _ended = true;
    _timer?.cancel();
  }

  /// The game is gone: timers off, the seat closed.
  void stop() {
    if (_stopped) return;
    _stopped = true;
    _ended = true;
    _timer?.cancel();
    _clock?.cancel();
    table?.close();
  }
}
