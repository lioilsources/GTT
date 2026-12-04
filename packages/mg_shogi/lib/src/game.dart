import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Piece faces (kanji are the pieces' glyphs like chess glyphs, not UI text).
const _kanji = {
  'K': '玉',
  'k': '王',
  'g': '金',
  's': '銀',
  'b': '角',
  'r': '飛',
  'p': '歩',
  't': 'と',
  'e': '全',
  'h': '馬',
  'd': '龍',
};
const _promoted = {'t', 'e', 'h', 'd'};

/// Šógi (minishogi 5×5): tap your piece or a piece in hand to see its targets, tap a target to
/// move or drop; the last move stays highlighted. The opponent answers after `ai_think_s`.
class ShogiGame implements Minigame {
  const ShogiGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.shogi]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.shogi;
    return MinigameShell(
      id: MinigameId.shogi,
      env: env,
      rules: const [MessageKey.shogiRules1, MessageKey.shogiRules2, MessageKey.shogiRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _ShogiBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _ShogiBody extends StatefulWidget {
  const _ShogiBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_ShogiBody> createState() => _ShogiBodyState();
}

/// Selection: a board square 0–24, a hand kind as −1 − k, or [_none].
const _none = -100;

class _ShogiBodyState extends State<_ShogiBody> {
  final ShogiRules _rules = ShogiRules();
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final ShogiConfig _cfg = ShogiConfig.fromTuning(widget.env.tuning.minigames.shogi);
  late final BoardOpponent<ShogiState, ShogiAction, ShogiResult> _op = BoardOpponent(
    shell: widget.shell,
    env: widget.env,
    rules: _rules,
    thinkS: widget.env.tuning.minigames.shogi.aiThinkS,
    initial: () => _rules.start(_cfg, widget.ctx.seed),
    state: () => _s,
    encode: (a) => a.toJson(),
    outcome: (r) => RulesOutcome(winner: r.winner, stars: r.stars, score: r.score),
    aiMove: () => _rules.aiAction(_s, widget.ctx.difficulty, _ai),
    play: _play,
    reset: (s) => setState(() {
      _s = s;
      _sel = _none;
      _last = const [];
      _check = false;
      _refresh();
    }),
  );
  late ShogiState _s = _op.start();
  List<ShogiAction> _moves = const [];
  int _sel = _none;
  List<int> _last = const [];
  bool _check = false;
  Timer? _checkTimer;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  String get _me => _op.me.name;
  String get _them => _op.me.other.name;

  /// The guest at a table sees the board turned 180°: own pieces at the bottom.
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

  bool _ofSel(ShogiAction a) => _sel >= 0 ? (!a.isDrop && a.from == _sel) : (a.isDrop && a.drop == -1 - _sel);

  /// [i] is a board square or a hand kind as −1 − k.
  void _tap(int i) {
    if (widget.shell.paused || !_op.myTurn()) return;
    if (_sel != _none && i >= 0) {
      final m = _moves.where((a) => _ofSel(a) && a.to == i);
      if (m.isNotEmpty) {
        _play(m.first);
        return;
      }
    }
    final can = i >= 0 ? _moves.any((a) => !a.isDrop && a.from == i) : _moves.any((a) => a.drop == -1 - i);
    setState(() => _sel = can && _sel != i ? i : _none);
  }

  /// Applies an action of any side (throws when illegal), redraws, then tells the opponent helper.
  void _play(ShogiAction a) {
    if (_s.over) return;
    final n = _rules.apply(_s, a);
    setState(() {
      _s = n;
      _sel = _none;
      _last = a.isDrop ? [a.to] : [a.from, a.to];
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
      _s = _rules.apply(_s, const ShogiAction.timeout());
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
        if (_ofSel(m)) m.to,
    };
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceMd),
      child: Column(
        children: [
          Text(
            t(MessageKey.shogiMaterial, {'player': shogiMaterial(_s, _me), 'ai': shogiMaterial(_s, _them)}),
            style: muted,
          ),
          const SizedBox(height: Tokens.spaceSm),
          Text(
            _check ? t(MessageKey.shogiCheck) : '',
            style: const TextStyle(color: Color(Tokens.colorUiNotice), fontWeight: FontWeight.w700),
          ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 5 / 7,
                child: LayoutBuilder(
                  builder: (context, box) => Semantics(
                    label: t(MessageKey.shogiHand),
                    child: GestureDetector(
                      key: const ValueKey('shogi-board'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) {
                        final cell = box.maxWidth / 5;
                        final r = (d.localPosition.dy / cell).floor(), c = (d.localPosition.dx / cell).floor();
                        if (c < 0 || c >= 5) return;
                        if (r == 6) {
                          if (c < shogiHand.length) _tap(-1 - c);
                        } else if (r >= 1 && r <= 5) {
                          final v = (r - 1) * 5 + c;
                          _tap(_flip ? 24 - v : v);
                        }
                      },
                      child: CustomPaint(
                        painter: _BoardPainter(
                          _s,
                          targets,
                          _last,
                          _sel,
                          meIsPlayer: _me == 'player',
                        ),
                        size: Size.infinite,
                      ),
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

/// Opponent hand row on top, the 5×5 board, own hand row below. Pieces are pentagons pointing
/// away from their owner; the viewer's own pieces point up.
class _BoardPainter extends CustomPainter {
  _BoardPainter(this.s, this.targets, this.last, this.sel, {required this.meIsPlayer});

  final ShogiState s;
  final Set<int> targets;
  final List<int> last;
  final int sel;
  final bool meIsPlayer;

  void _piece(Canvas canvas, String ch, Rect rect, bool flip) {
    canvas.save();
    canvas.translate(rect.center.dx, rect.center.dy);
    if (flip) canvas.rotate(math.pi);
    final w = rect.width, hgt = rect.height;
    Offset p(double fx, double fy) => Offset((fx - 0.5) * w, (fy - 0.5) * hgt);
    final path = Path()
      ..moveTo(p(0.5, 0.08).dx, p(0.5, 0.08).dy)
      ..lineTo(p(0.82, 0.24).dx, p(0.82, 0.24).dy)
      ..lineTo(p(0.88, 0.92).dx, p(0.88, 0.92).dy)
      ..lineTo(p(0.12, 0.92).dx, p(0.12, 0.92).dy)
      ..lineTo(p(0.18, 0.24).dx, p(0.18, 0.24).dy)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(Tokens.colorShogiPiece));
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(Tokens.colorShogiPieceEdge)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.04,
    );
    final lp = ch == 'K' ? 'K' : ch.toLowerCase();
    final tp = TextPainter(
      text: TextSpan(
        text: _kanji[lp] ?? '',
        style: TextStyle(
          fontSize: w * 0.46,
          color: Color(_promoted.contains(lp) ? Tokens.colorShogiPromoted : Tokens.colorShogiInk),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, p(0.5, 0.6) - Offset(tp.width / 2, tp.height / 2));
    canvas.restore();
  }

  void _handRow(Canvas canvas, List<int> counts, bool upper, double y, double cell, bool own) {
    for (var k = 0; k < shogiHand.length; k++) {
      final rect = Rect.fromLTWH(k * cell, y, cell, cell);
      if (own && sel == -1 - k) canvas.drawRect(rect, Paint()..color = const Color(Tokens.colorShogiHighlight));
      final n = counts[k];
      if (n <= 0) continue;
      _piece(canvas, upper ? shogiHand[k].toUpperCase() : shogiHand[k], rect.deflate(cell * 0.1), !own);
      if (n > 1) {
        final tp = TextPainter(
          text: TextSpan(
            text: '$n',
            style: TextStyle(fontSize: cell * 0.3, color: const Color(Tokens.colorShogiInk)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, rect.bottomRight - Offset(tp.width + 2, tp.height));
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 5;
    final top = cell;
    canvas.drawRect(Rect.fromLTWH(0, top, cell * 5, cell * 5), Paint()..color = const Color(Tokens.colorShogiBoard));
    final mine = meIsPlayer ? s.hand : s.aiHand;
    final theirs = meIsPlayer ? s.aiHand : s.hand;
    _handRow(canvas, theirs, !meIsPlayer, 0, cell, false);
    _handRow(canvas, mine, meIsPlayer, top + cell * 5, cell, true);
    final line = Paint()
      ..color = const Color(Tokens.colorShogiLine)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 25; i++) {
      final v = meIsPlayer ? i : 24 - i;
      final rect = Rect.fromLTWH((v % 5) * cell, top + (v ~/ 5) * cell, cell, cell);
      if (i == sel) {
        canvas.drawRect(rect, Paint()..color = const Color(Tokens.colorShogiHighlight));
      } else if (last.contains(i)) {
        canvas.drawRect(rect, Paint()..color = const Color(Tokens.colorShogiLast).withValues(alpha: 0.55));
      }
      canvas.drawRect(rect, line);
      final ch = s.board[i];
      if (ch != '.') {
        final own = (ch == ch.toUpperCase()) == meIsPlayer;
        _piece(canvas, ch, rect, !own);
      }
      if (targets.contains(i)) {
        canvas.drawCircle(rect.center, cell * 0.14, Paint()..color = const Color(Tokens.colorShogiDot));
      }
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
