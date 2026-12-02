import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Čtyři v řadě: a tap anywhere in a column drops a disc there; the disc falls with a short
/// animation. The opponent answers after `ai_think_s`.
class CtyriGame implements Minigame {
  const CtyriGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.ctyri]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.ctyri;
    return MinigameShell(
      id: MinigameId.ctyri,
      env: env,
      rules: const [MessageKey.ctyriRules1, MessageKey.ctyriRules2, MessageKey.ctyriRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _CtyriBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _CtyriBody extends StatefulWidget {
  const _CtyriBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_CtyriBody> createState() => _CtyriBodyState();
}

class _CtyriBodyState extends State<_CtyriBody> with SingleTickerProviderStateMixin {
  final CtyriRules _rules = CtyriRules();
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final CtyriConfig _cfg = CtyriConfig.fromTuning(widget.env.tuning.minigames.ctyri);
  late final BoardOpponent<CtyriState, CtyriAction, CtyriResult> _op = BoardOpponent(
    shell: widget.shell,
    env: widget.env,
    rules: _rules,
    thinkS: widget.env.tuning.minigames.ctyri.aiThinkS,
    initial: () => _rules.start(_cfg, widget.ctx.seed),
    state: () => _s,
    encode: (a) => a.toJson(),
    outcome: (r) => RulesOutcome(winner: r.winner, stars: r.stars, score: r.score),
    // Exactly one draw from the AI stream per AI move.
    aiMove: () => _rules.aiAction(_s, widget.ctx.difficulty, _ai),
    play: _play,
    reset: (s) => setState(() {
      _s = s;
      _last = -1;
    }),
  );
  late CtyriState _s = _op.start();
  late final AnimationController _drop = AnimationController(vsync: this, duration: const Duration(milliseconds: 250))
    ..value = 1;
  int _last = -1;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = _timeout;
    WidgetsBinding.instance.addPostFrameCallback((_) => _op.refresh());
  }

  @override
  void dispose() {
    _op.stop();
    _drop.dispose();
    super.dispose();
  }

  void _tap(int col) {
    if (widget.shell.paused || !_op.myTurn() || _s.board[col] != '.') return;
    _play(CtyriAction(_op.me.name, col));
  }

  /// Applies a move of any side (throws when illegal), redraws, then tells the opponent helper.
  void _play(CtyriAction a) {
    if (_s.over) return;
    final n = _rules.apply(_s, a);
    final last = _rules.landingCell(_s, a.col);
    setState(() {
      _last = last;
      _s = n;
    });
    _drop.forward(from: 0);
    _op.after(a);
  }

  void _timeout() {
    if (_s.over || _op.atTable) return;
    _op.halt();
    setState(() => _s = _rules.apply(_s, const CtyriAction.timeout()));
    _op.refresh();
    final r = _rules.result(_s)!;
    widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
  }

  @override
  Widget build(BuildContext context) {
    final win = _s.over && _last >= 0 ? winningLine(_s.board, _last).toSet() : const <int>{};
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceMd),
      child: Center(
        child: AspectRatio(
          aspectRatio: cols / rows,
          child: LayoutBuilder(
            builder: (context, box) => GestureDetector(
              key: const ValueKey('ctyri-board'),
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final c = (d.localPosition.dx / (box.maxWidth / cols)).floor();
                if (c >= 0 && c < cols) _tap(c);
              },
              child: AnimatedBuilder(
                animation: _drop,
                builder: (context, _) => CustomPaint(
                  painter: _BoardPainter(_s.board, _last, win, _s.over ? 1 : _drop.value),
                  size: Size.infinite,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.board, this.last, this.win, this.drop);

  final String board;
  final int last;
  final Set<int> win;

  /// 0..1 progress of the last disc falling into place.
  final double drop;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / cols;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(cell * 0.2)),
      Paint()..color = Color(Tokens.colorWorldDayFacades[6]),
    );
    final hole = Paint()..color = const Color(Tokens.colorWorldDayLand);
    final player = Paint()..color = const Color(Tokens.colorUiNotice);
    final ai = Paint()..color = const Color(Tokens.colorWorldNightAsphalt);
    final ring = Paint()
      ..color = const Color(Tokens.colorBrandAccent)
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * 0.1;
    for (var i = 0; i < cols * rows; i++) {
      final r = i ~/ cols;
      final center = Offset((i % cols + 0.5) * cell, (r + 0.5) * cell);
      canvas.drawCircle(center, cell * 0.4, hole);
      final ch = board[i];
      if (ch == '.') continue;
      // The last disc falls from above the board.
      final at = i == last ? center - Offset(0, (1 - drop) * (r + 1) * cell) : center;
      canvas.drawCircle(at, cell * 0.4, ch == 'x' ? player : ai);
      if (win.contains(i)) canvas.drawCircle(at, cell * 0.4, ring);
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
