import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Reversi: legal squares carry small dots, a tap plays. Without a legal move the UI passes on the
/// player's behalf after a short toast. The opponent answers after `ai_think_s`.
class ReversiGame implements Minigame {
  const ReversiGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.reversi]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.reversi;
    return MinigameShell(
      id: MinigameId.reversi,
      env: env,
      rules: const [MessageKey.reversiRules1, MessageKey.reversiRules2, MessageKey.reversiRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _ReversiBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _ReversiBody extends StatefulWidget {
  const _ReversiBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_ReversiBody> createState() => _ReversiBodyState();
}

class _ReversiBodyState extends State<_ReversiBody> {
  final ReversiRules _rules = ReversiRules();
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final ReversiConfig _cfg = ReversiConfig.fromTuning(widget.env.tuning.minigames.reversi);
  late final BoardOpponent<ReversiState, ReversiAction, ReversiResult> _op = BoardOpponent(
    shell: widget.shell,
    env: widget.env,
    rules: _rules,
    thinkS: widget.env.tuning.minigames.reversi.aiThinkS,
    initial: () => _rules.start(_cfg, widget.ctx.seed),
    state: () => _s,
    encode: (a) => a.toJson(),
    outcome: (r) => RulesOutcome(winner: r.winner, stars: r.stars, score: r.score),
    aiMove: () => _rules.aiAction(_s, widget.ctx.difficulty, _ai),
    play: _play,
    reset: (s) => setState(() {
      _s = s;
      _last = -1;
      _refresh();
    }),
  );
  late ReversiState _s = _op.start();
  Set<int> _legal = const {};
  int _last = -1;
  bool _passNote = false;
  Timer? _passTimer;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  String get _me => _op.me.name;

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = _timeout;
    _refresh();
    WidgetsBinding.instance.addPostFrameCallback((_) => _op.refresh());
  }

  @override
  void dispose() {
    _op.stop();
    _passTimer?.cancel();
    super.dispose();
  }

  void _refresh() {
    _legal = _s.turn == _me && !_s.over ? {for (final a in _rules.legalActions(_s)) a.cell} : const {};
  }

  void _tap(int i) {
    if (widget.shell.paused || !_op.myTurn() || i < 0 || !_legal.contains(i)) return;
    _play(ReversiAction(_me, i));
  }

  /// Applies a move of any side (throws when illegal), redraws, then tells the opponent helper.
  void _play(ReversiAction a) {
    if (_s.over) return;
    final n = _rules.apply(_s, a);
    setState(() {
      _s = n;
      if (a.cell >= 0) _last = a.cell;
      _refresh();
    });
    if (_op.after(a)) return;
    if (_s.turn == _me && _legal.length == 1 && _legal.first == -1) {
      // The player has only the pass: show the toast, then pass on their behalf.
      setState(() => _passNote = true);
      _passTimer?.cancel();
      void tick() {
        if (!mounted) return;
        if (widget.shell.paused) {
          _passTimer = Timer(const Duration(milliseconds: 200), tick);
          return;
        }
        setState(() => _passNote = false);
        if (_op.myTurn()) _play(ReversiAction(_me, -1));
      }

      _passTimer = Timer(const Duration(milliseconds: 1200), tick);
    }
  }

  void _timeout() {
    if (_s.over || _op.atTable) return;
    _op.halt();
    _passTimer?.cancel();
    setState(() {
      _s = _rules.apply(_s, const ReversiAction.timeout());
      _refresh();
    });
    _op.refresh();
    final r = _rules.result(_s)!;
    widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
  }

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(color: Color(Tokens.colorUiTextMuted));
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceMd),
      child: Column(
        children: [
          Text(
            t(MessageKey.reversiCount, {'player': discs(_s.board, _me), 'ai': discs(_s.board, _op.me.other.name)}),
            style: muted,
          ),
          const SizedBox(height: Tokens.spaceSm),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, box) => GestureDetector(
                    key: const ValueKey('reversi-board'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      final cell = box.maxWidth / 8;
                      final r = (d.localPosition.dy / cell).floor(), c = (d.localPosition.dx / cell).floor();
                      if (r >= 0 && r < 8 && c >= 0 && c < 8) _tap(r * 8 + c);
                    },
                    child: CustomPaint(painter: _BoardPainter(_s.board, _legal, _last), size: Size.infinite),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: Tokens.spaceSm),
          Text(
            _passNote && !_s.over ? t(MessageKey.reversiPass) : '',
            style: const TextStyle(color: Color(Tokens.colorUiNotice), fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// 8×8 felt with discs; legal squares as small dots, the last move ringed.
class _BoardPainter extends CustomPainter {
  _BoardPainter(this.board, this.legal, this.last);

  final String board;
  final Set<int> legal;
  final int last;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 8;
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(Tokens.colorWorldDayPark));
    final line = Paint()
      ..color = const Color(Tokens.colorWorldNightPark)
      ..strokeWidth = 1;
    for (var k = 0; k <= 8; k++) {
      canvas.drawLine(Offset(k * cell, 0), Offset(k * cell, size.height), line);
      canvas.drawLine(Offset(0, k * cell), Offset(size.width, k * cell), line);
    }
    final dot = Paint()..color = const Color(Tokens.colorBrandAccent);
    for (var i = 0; i < 64; i++) {
      final center = Offset(((i & 7) + 0.5) * cell, ((i >> 3) + 0.5) * cell);
      final ch = board[i];
      if (ch != '.') {
        canvas.drawCircle(
          center,
          cell * 0.4,
          Paint()..color = Color(ch == 'x' ? Tokens.colorWorldNightAsphalt : Tokens.colorWorldDayMarking),
        );
        if (i == last) {
          canvas.drawCircle(
            center,
            cell * 0.4,
            Paint()
              ..color = const Color(Tokens.colorBrandAccent)
              ..style = PaintingStyle.stroke
              ..strokeWidth = cell * 0.08,
          );
        }
      } else if (legal.contains(i)) {
        canvas.drawCircle(center, cell * 0.12, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
