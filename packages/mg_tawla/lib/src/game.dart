import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_nard/mg_nard.dart' show NardBoard, NardBoardPainter, NardDice, nardBar;
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Tawla 31: the nard board and controls with Cairo's rules (specs/minigames/tawla.md).
class TawlaGame implements Minigame {
  const TawlaGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.tawla]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) => MinigameShell(
    id: MinigameId.tawla,
    env: env,
    rules: const [MessageKey.tawlaRules1, MessageKey.tawlaRules2, MessageKey.tawlaRules3],
    timeCapS: env.tuning.minigames.tawla.timeCapS,
    onFinish: onFinish,
    body: (context, shell, hooks) => _TawlaBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
  );
}

class _TawlaBody extends StatefulWidget {
  const _TawlaBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_TawlaBody> createState() => _TawlaBodyState();
}

class _TawlaBodyState extends State<_TawlaBody> with DealTurns {
  final TawlaRules _rules = TawlaRules();
  late final TuningMinigamesTawla _tm = widget.env.tuning.minigames.tawla;
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late TawlaState _s = _rules.start(TawlaConfig.fromTuning(_tm), widget.ctx.seed);
  List<TawlaAction> _moves = const [];
  int _from = -1;

  /// Points (player's count) the rival's men reached in its last turn.
  List<int> _lastAi = const [];
  late String _message = t(MessageKey.tawlaOpening, {'you': _s.opening[0], 'rival': _s.opening[1]});

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  bool get _mine => !_s.over && _s.turn == 0;

  /// The lead man has not passed the rival's start yet and the others wait.
  bool get _waiting {
    final start = _s.men[0][tawlaStartK];
    return start > 0 && start < tawlaMen && _s.men[0].take(11).every((n) => n == 0);
  }

  @override
  ShellController get shell => widget.shell;
  @override
  double get thinkS => _tm.aiThinkS;
  @override
  bool get aiTurn => !_s.over && _s.turn == 1;
  @override
  bool get waiting => false;
  @override
  void aiMove() => _play(_rules.aiAction(_s, widget.ctx.difficulty, _ai));
  @override
  RulesOutcome? get outcome {
    final r = _rules.result(_s);
    return r == null ? null : RulesOutcome(winner: r.winner, stars: r.stars, score: r.score);
  }

  @override
  String get resultNote {
    final r = _rules.result(_s)!;
    return r.byPips
        ? t(MessageKey.tawlaByPips)
        : r.winner == 'player'
        ? t(MessageKey.tawlaMen, {'men': r.men})
        : '';
  }

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = _timeout;
    _refresh();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _status();
      after();
    });
  }

  void _status() {
    if (!mounted) return;
    shell.status(
      _s.over
          ? ''
          : _mine
          ? t(MessageKey.yourTurn)
          : t(MessageKey.opponentTurn),
    );
  }

  void _refresh() {
    _moves = [
      if (_mine)
        for (final a in _rules.legalActions(_s))
          if (a.op == 'move') a,
    ];
    final froms = {for (final m in _moves) m.from};
    _from = froms.length == 1 ? froms.first : -1;
  }

  void _timeout() {
    if (_s.over) return;
    stopTurns();
    setState(() {
      _s = _rules.apply(_s, const TawlaAction.timeout());
      _refresh();
    });
    shell.finish(outcome!, note: t(MessageKey.tawlaByPips));
  }

  void _play(TawlaAction a) {
    if (_s.over) return;
    final before = _s;
    setState(() {
      _s = _rules.apply(_s, a);
      _message = '';
      if (a.op == 'pass' && a.by == 'ai') {
        _message = t(MessageKey.tawlaRivalNoMove);
      } else if (a.op == 'move' && a.by == 'player' && _s.turn == 1 && before.left.length > 1 && _s.off[0] < tawlaMen) {
        _message = t(MessageKey.tawlaRestLost);
      }
      if (a.by == 'ai') {
        // The rival's point k is the player's point (k + 12) mod 24.
        if (a.op == 'move' && a.from >= a.die) _lastAi = [..._lastAi, tawlaAcross(a.from - a.die)];
      } else if (_s.turn == 1) {
        _lastAi = const [];
      }
      _refresh();
    });
    _status();
    after();
  }

  static int _target(TawlaAction m) => math.max(-1, m.from - m.die);

  void _tap(int p) {
    if (shell.paused || !_mine) return;
    final hits = [
      for (final m in _moves)
        if (m.from == _from && _target(m) == p) m,
    ];
    if (hits.isNotEmpty) {
      // Bearing off with either die: the lower one is enough.
      _play(hits.reduce((a, b) => b.die < a.die ? b : a));
      return;
    }
    if (!_moves.any((m) => m.from == p)) return;
    final many = {for (final m in _moves) m.from}.length > 1;
    setState(() => _from = p == _from && many ? -1 : p);
  }

  Widget _controls({required bool side}) {
    final dice = NardDice(dice: _s.dice, left: _s.left, rival: _s.turn == 1);
    final stuck = _mine && _moves.isEmpty;
    final note = stuck
        ? DealButton(
            key: const ValueKey('tawla-pass'),
            compact: true,
            onTap: () {
              if (!shell.paused && _mine) _play(const TawlaAction.pass('player'));
            },
            child: Text(t(MessageKey.tawlaNoMove)),
          )
        : Text(
            _message.isNotEmpty
                ? _message
                : _mine && _waiting
                ? t(MessageKey.tawlaRunner)
                : '',
            textAlign: TextAlign.center,
            maxLines: side ? 3 : 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(Tokens.colorUiNotice), fontSize: 15, fontWeight: FontWeight.w700),
          );
    return side
        ? Column(
            mainAxisSize: MainAxisSize.min,
            spacing: Tokens.spaceMd,
            children: [
              dice,
              SizedBox(
                width: double.infinity,
                height: 64,
                child: Center(child: note),
              ),
            ],
          )
        : SizedBox(
            height: 48,
            child: Row(
              spacing: Tokens.spaceSm,
              children: [
                dice,
                Expanded(child: Center(child: note)),
              ],
            ),
          );
  }

  @override
  Widget build(BuildContext context) {
    final info = Text(
      t(MessageKey.tawlaPips, {'you': tawlaPips(_s.men[0]), 'rival': tawlaPips(_s.men[1])}),
      textAlign: TextAlign.center,
      style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
    );
    final board = LayoutBuilder(
      builder: (context, c) {
        final b = NardBoard(c.biggest);
        return GestureDetector(
          key: const ValueKey('tawla-board'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final p = b.hit(d.localPosition);
            if (p != null && p != nardBar) _tap(p);
          },
          child: CustomPaint(
            size: Size.infinite,
            painter: NardBoardPainter(
              own: [..._s.men[0], 0],
              rival: [for (var p = 0; p <= nardBar; p++) p == nardBar ? 0 : _s.men[1][tawlaAcross(p)]],
              off: _s.off,
              bar: false,
              from: _from,
              movable: {for (final m in _moves) m.from},
              targets: {
                for (final m in _moves)
                  if (m.from == _from) _target(m),
              },
              last: _lastAi,
              font: DefaultTextStyle.of(context).style.fontFamily,
            ),
          ),
        );
      },
    );
    return LongTableLayout(
      info: info,
      board: board,
      controls: (side) => _controls(side: side),
    );
  }
}
