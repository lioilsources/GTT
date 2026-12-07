import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Piece faces, red (player) and black (AI): the pieces' glyphs like chess glyphs, not UI text.
const _glyph = {
  'K': '帥',
  'A': '仕',
  'E': '相',
  'H': '傌',
  'R': '俥',
  'C': '炮',
  'P': '兵',
  'k': '將',
  'a': '士',
  'e': '象',
  'h': '馬',
  'r': '車',
  'c': '砲',
  'p': '卒',
};
const _squares = xiangqiRows * xiangqiCols;

/// Čínské šachy (xiangqi): a portrait 9 × 10 board. Tap your piece to see its targets, tap a
/// target to move; the last move stays highlighted. The opponent answers after `ai_think_s`.
class XiangqiGame implements Minigame {
  const XiangqiGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.xiangqi]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.xiangqi;
    return MinigameShell(
      id: MinigameId.xiangqi,
      env: env,
      rules: const [MessageKey.xiangqiRules1, MessageKey.xiangqiRules2, MessageKey.xiangqiRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _XiangqiBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _XiangqiBody extends StatefulWidget {
  const _XiangqiBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_XiangqiBody> createState() => _XiangqiBodyState();
}

class _XiangqiBodyState extends State<_XiangqiBody> {
  final XiangqiRules _rules = XiangqiRules();
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final XiangqiConfig _cfg = XiangqiConfig.fromTuning(widget.env.tuning.minigames.xiangqi);
  late final BoardOpponent<XiangqiState, XiangqiAction, XiangqiResult> _op = BoardOpponent(
    shell: widget.shell,
    env: widget.env,
    rules: _rules,
    thinkS: widget.env.tuning.minigames.xiangqi.aiThinkS,
    initial: () => _rules.start(_cfg, widget.ctx.seed),
    state: () => _s,
    encode: (a) => a.toJson(),
    outcome: (r) => RulesOutcome(winner: r.winner, stars: r.stars, score: r.score),
    aiMove: () => _rules.aiAction(_s, widget.ctx.difficulty, _ai),
    play: _play,
    reset: (s) => setState(() {
      _s = s;
      _sel = null;
      _last = const [];
      _check = false;
      _refresh();
    }),
  );
  late XiangqiState _s = _op.start();
  List<XiangqiAction> _moves = const [];
  int? _sel;
  List<int> _last = const [];
  bool _check = false;
  Timer? _checkTimer;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  String get _me => _op.me.name;
  String get _them => _op.me.other.name;

  /// The guest at a table (side ai) sees the board turned so own pieces are at the bottom.
  bool get _flip => _op.me == TableSide.ai;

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
    _checkTimer?.cancel();
    super.dispose();
  }

  void _refresh() => _moves = _s.turn == _me && !_s.over ? _rules.legalActions(_s) : const [];

  void _tap(int i) {
    if (widget.shell.paused || !_op.myTurn()) return;
    final sel = _sel;
    if (sel != null) {
      final m = _moves.where((a) => a.from == sel && a.to == i);
      if (m.isNotEmpty) {
        _play(m.first);
        return;
      }
    }
    final can = _moves.any((a) => a.from == i);
    setState(() => _sel = can && sel != i ? i : null);
  }

  /// Applies an action of any side (throws when illegal), redraws, then tells the opponent helper.
  void _play(XiangqiAction a) {
    if (_s.over) return;
    final n = _rules.apply(_s, a);
    setState(() {
      _s = n;
      _sel = null;
      _last = [a.from, a.to];
      _check = !_s.over && _rules.check(_s);
      _refresh();
    });
    if (_check) {
      _checkTimer?.cancel();
      _checkTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _check = false);
      });
    }
    _op.after(a);
  }

  void _timeout() {
    if (_s.over || _op.atTable) return;
    _op.halt();
    setState(() {
      _s = _rules.apply(_s, const XiangqiAction.timeout());
      _refresh();
    });
    _op.refresh();
    final r = _rules.result(_s)!;
    widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
  }

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(color: Color(Tokens.colorUiTextMuted));
    final targets = {
      for (final m in _moves)
        if (m.from == _sel) m.to,
    };
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceMd),
      child: Column(
        children: [
          Text(
            t(MessageKey.xiangqiMaterial, {'player': xiangqiMaterial(_s, _me), 'ai': xiangqiMaterial(_s, _them)}),
            style: muted,
          ),
          const SizedBox(height: Tokens.spaceSm),
          Text(
            _check ? t(MessageKey.xiangqiCheck) : '',
            style: const TextStyle(color: Color(Tokens.colorUiNotice), fontWeight: FontWeight.w700),
          ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: xiangqiCols / xiangqiRows,
                child: LayoutBuilder(
                  builder: (context, box) => GestureDetector(
                    key: const ValueKey('xiangqi-board'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      final cell = box.maxWidth / xiangqiCols;
                      final r = (d.localPosition.dy / cell).floor(), c = (d.localPosition.dx / cell).floor();
                      if (r < 0 || r >= xiangqiRows || c < 0 || c >= xiangqiCols) return;
                      final v = r * xiangqiCols + c;
                      _tap(_flip ? _squares - 1 - v : v);
                    },
                    child: CustomPaint(
                      painter: _BoardPainter(_s, targets, _last, _sel, flip: _flip),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 9 × 10 intersections, the river band between rows 4 and 5, diagonals in both palaces, disc
/// pieces with their glyphs. Pieces are never rotated (one reader at the park table).
class _BoardPainter extends CustomPainter {
  _BoardPainter(this.s, this.targets, this.last, this.sel, {required this.flip});

  final XiangqiState s;
  final Set<int> targets;
  final List<int> last;
  final int? sel;
  final bool flip;

  void _piece(Canvas canvas, String ch, Offset at, double cell) {
    final red = ch == ch.toUpperCase();
    final ink = Color(red ? Tokens.colorXiangqiRed : Tokens.colorXiangqiBlack);
    canvas.drawCircle(at, cell * 0.44, Paint()..color = const Color(Tokens.colorXiangqiPiece));
    canvas.drawCircle(
      at,
      cell * 0.44,
      Paint()
        ..color = const Color(Tokens.colorXiangqiPieceEdge)
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.08,
    );
    canvas.drawCircle(
      at,
      cell * 0.36,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.04,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: _glyph[ch] ?? '',
        style: TextStyle(fontSize: cell * 0.48, color: ink, fontWeight: FontWeight.w700),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / xiangqiCols;
    double cx(int c) => (c + 0.5) * cell;
    double cy(int r) => (r + 0.5) * cell;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, cell * xiangqiCols, cell * xiangqiRows),
      Paint()..color = const Color(Tokens.colorXiangqiBoard),
    );
    canvas.drawRect(Rect.fromLTRB(cx(0), cy(4), cx(8), cy(5)), Paint()..color = const Color(Tokens.colorXiangqiRiver));
    final line = Paint()
      ..color = const Color(Tokens.colorXiangqiLine)
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * 0.04;
    void seg(int c1, int r1, int c2, int r2) => canvas.drawLine(Offset(cx(c1), cy(r1)), Offset(cx(c2), cy(r2)), line);
    for (var r = 0; r < xiangqiRows; r++) {
      seg(0, r, 8, r);
    }
    for (var c = 0; c < xiangqiCols; c++) {
      if (c == 0 || c == xiangqiCols - 1) {
        seg(c, 0, c, 9);
      } else {
        seg(c, 0, c, 4);
        seg(c, 5, c, 9);
      }
    }
    // The grid is symmetric under the 180° turn, so palaces sit on rows 0–2 and 7–9 either way.
    for (final r0 in const [0, 7]) {
      seg(3, r0, 5, r0 + 2);
      seg(5, r0, 3, r0 + 2);
    }
    for (var i = 0; i < _squares; i++) {
      final v = flip ? _squares - 1 - i : i;
      final at = Offset(cx(v % xiangqiCols), cy(v ~/ xiangqiCols));
      if (i == sel) {
        canvas.drawCircle(at, cell * 0.5, Paint()..color = const Color(Tokens.colorXiangqiHighlight));
      } else if (last.contains(i)) {
        canvas.drawCircle(
          at,
          cell * 0.5,
          Paint()..color = const Color(Tokens.colorXiangqiLast).withValues(alpha: 0.55),
        );
      }
      final ch = s.board[i];
      if (ch != '.') _piece(canvas, ch, at, cell);
      if (targets.contains(i)) {
        canvas.drawCircle(at, cell * 0.14, Paint()..color = const Color(Tokens.colorXiangqiDot));
      }
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
