import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

const _squares = makrukSize * makrukSize;

/// Piece silhouettes in a 100 × 100 box (specs/minigames/makruk.md, UI): abstract turned pieces,
/// no letters, crowns or portraits. Every piece stands on the plinth rect(24, 82, 52, 8).
const makrukShapes = <String, List<List<int>>>{
  'p': [
    [28, 82, 32, 70, 50, 64, 68, 70, 72, 82],
  ],
  'm': [
    [32, 82, 40, 56, 50, 46, 60, 56, 68, 82],
  ],
  's': [
    [28, 82, 34, 64, 40, 64, 44, 42, 50, 32, 56, 42, 60, 64, 66, 64, 72, 82],
  ],
  'n': [
    [30, 82, 34, 62, 40, 48, 35, 38, 44, 24, 56, 20, 70, 34, 68, 44, 56, 42, 60, 58, 70, 82],
  ],
  'r': [
    [20, 82, 16, 60, 30, 64, 70, 64, 84, 60, 80, 82],
    [38, 64, 38, 50, 62, 50, 62, 64],
  ],
  'k': [
    [30, 82, 36, 58, 42, 58, 42, 38, 38, 38, 40, 32, 60, 32, 62, 38, 58, 38, 58, 58, 64, 58, 70, 82],
  ],
};

/// The khun's knob: circle (50, 24), radius 7.
const _knob = (50.0, 24.0, 7.0);

/// Mak ruk (Thai chess): an 8 × 8 board. Tap your piece to see its targets, tap a target to
/// move; the last move stays highlighted. The opponent answers after `ai_think_s`.
class MakrukGame implements Minigame {
  const MakrukGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.makruk]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.makruk;
    return MinigameShell(
      id: MinigameId.makruk,
      env: env,
      rules: const [MessageKey.makrukRules1, MessageKey.makrukRules2, MessageKey.makrukRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _MakrukBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _MakrukBody extends StatefulWidget {
  const _MakrukBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_MakrukBody> createState() => _MakrukBodyState();
}

class _MakrukBodyState extends State<_MakrukBody> {
  final MakrukRules _rules = MakrukRules();
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final MakrukConfig _cfg = MakrukConfig.fromTuning(widget.env.tuning.minigames.makruk);
  late final BoardOpponent<MakrukState, MakrukAction, MakrukResult> _op = BoardOpponent(
    shell: widget.shell,
    env: widget.env,
    rules: _rules,
    thinkS: widget.env.tuning.minigames.makruk.aiThinkS,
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
      _notice = null;
      _refresh();
    }),
  );
  late MakrukState _s = _op.start();
  List<MakrukAction> _moves = const [];
  int? _sel;
  List<int> _last = const [];
  MessageKey? _notice;
  Timer? _noticeTimer;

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
    _noticeTimer?.cancel();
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
  void _play(MakrukAction a) {
    if (_s.over) return;
    final before = _s.board[a.from];
    final n = _rules.apply(_s, a);
    final promoted = before.toLowerCase() == 'p' && n.board[a.to].toLowerCase() == 'm';
    setState(() {
      _s = n;
      _sel = null;
      _last = [a.from, a.to];
      _notice = !_s.over && _rules.check(_s)
          ? MessageKey.makrukCheck
          : promoted
          ? MessageKey.makrukPromote
          : null;
      _refresh();
    });
    if (_notice != null) {
      _noticeTimer?.cancel();
      _noticeTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _notice = null);
      });
    }
    _op.after(a);
  }

  void _timeout() {
    if (_s.over || _op.atTable) return;
    _op.halt();
    setState(() {
      _s = _rules.apply(_s, const MakrukAction.timeout());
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
    final notice = _notice;
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceMd),
      child: Column(
        children: [
          Text(
            _s.bare > 0
                ? t(MessageKey.makrukCount, {'n': _s.bare, 'max': _cfg.barePlies})
                : t(MessageKey.makrukMaterial, {'player': makrukMaterial(_s, _me), 'ai': makrukMaterial(_s, _them)}),
            style: muted,
          ),
          const SizedBox(height: Tokens.spaceSm),
          Text(
            notice != null ? t(notice) : '',
            style: const TextStyle(color: Color(Tokens.colorUiNotice), fontWeight: FontWeight.w700),
          ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, box) => GestureDetector(
                    key: const ValueKey('makruk-board'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      final cell = box.maxWidth / makrukSize;
                      final r = (d.localPosition.dy / cell).floor(), c = (d.localPosition.dx / cell).floor();
                      if (r < 0 || r >= makrukSize || c < 0 || c >= makrukSize) return;
                      final v = r * makrukSize + c;
                      _tap(_flip ? _squares - 1 - v : v);
                    },
                    child: CustomPaint(
                      painter: MakrukBoardPainter(_s.board, targets, _last, _sel, flip: _flip),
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

/// The plain wooden 8 × 8 board with lines, the promotion rows lightly tinted, pieces drawn by code.
/// Pieces are never rotated (one reader at the street table).
class MakrukBoardPainter extends CustomPainter {
  MakrukBoardPainter(this.board, this.targets, this.last, this.sel, {required this.flip});

  final String board;
  final Set<int> targets;
  final List<int> last;
  final int? sel;
  final bool flip;

  static void paintPiece(Canvas canvas, String ch, Offset topLeft, double cell) {
    final light = makrukOwner(ch) == 1;
    final fill = Paint()..color = Color(light ? Tokens.colorMakrukLight : Tokens.colorMakrukDark);
    final edge = Paint()
      ..color = Color(light ? Tokens.colorMakrukLightEdge : Tokens.colorMakrukDarkEdge)
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = cell * 0.04;
    final k = cell / 100;
    Offset p(num x, num y) => topLeft + Offset(x * k, y * k);
    void draw(Path path) {
      canvas.drawPath(path, fill);
      canvas.drawPath(path, edge);
    }

    final plinth = RRect.fromRectAndRadius(Rect.fromPoints(p(24, 82), p(76, 90)), Radius.circular(3 * k));
    canvas.drawRRect(plinth, fill);
    canvas.drawRRect(plinth, edge);
    for (final poly in makrukShapes[ch.toLowerCase()]!) {
      draw(Path()..addPolygon([for (var j = 0; j < poly.length; j += 2) p(poly[j], poly[j + 1])], true));
    }
    if (ch.toLowerCase() == 'k') {
      draw(Path()..addOval(Rect.fromCircle(center: p(_knob.$1, _knob.$2), radius: _knob.$3 * k)));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / makrukSize;
    canvas.drawRect(
      Offset.zero & Size(cell * makrukSize, cell * makrukSize),
      Paint()..color = const Color(Tokens.colorMakrukBoard),
    );
    for (final r in const [2, 5]) {
      final v = flip ? makrukSize - 1 - r : r;
      canvas.drawRect(
        Rect.fromLTWH(0, v * cell, cell * makrukSize, cell),
        Paint()..color = const Color(Tokens.colorMakrukZone),
      );
    }
    final line = Paint()
      ..color = const Color(Tokens.colorMakrukLine)
      ..strokeWidth = cell * 0.035;
    for (var k = 0; k <= makrukSize; k++) {
      canvas.drawLine(Offset(k * cell, 0), Offset(k * cell, makrukSize * cell), line);
      canvas.drawLine(Offset(0, k * cell), Offset(makrukSize * cell, k * cell), line);
    }
    for (var i = 0; i < _squares; i++) {
      final v = flip ? _squares - 1 - i : i;
      final tl = Offset((v % makrukSize) * cell, (v ~/ makrukSize) * cell);
      final rect = tl & Size(cell, cell);
      if (i == sel) {
        canvas.drawRect(rect, Paint()..color = const Color(Tokens.colorMakrukHighlight));
      } else if (last.contains(i)) {
        canvas.drawRect(rect, Paint()..color = const Color(Tokens.colorMakrukLast).withValues(alpha: 0.55));
      }
      final ch = board[i];
      if (ch != '.') paintPiece(canvas, ch, tl, cell);
      if (targets.contains(i)) {
        canvas.drawCircle(rect.center, cell * 0.14, Paint()..color = const Color(Tokens.colorMakrukDot));
      }
    }
  }

  @override
  bool shouldRepaint(MakrukBoardPainter old) => true;
}
