import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// How long a caught cone stays in the hand on screen (UI only).
const _gotMs = 700;

/// Chyť zmrzlinu (specs/minigames/dondurma.md): tap when the teasing vendor really hands the cone over.
class DondurmaGame implements Minigame {
  const DondurmaGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.dondurma]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.dondurma;
    return MinigameShell(
      id: MinigameId.dondurma,
      env: env,
      rules: const [MessageKey.dondurmaRules1, MessageKey.dondurmaRules2, MessageKey.dondurmaRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _DondurmaBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _DondurmaBody extends StatefulWidget {
  const _DondurmaBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_DondurmaBody> createState() => _DondurmaBodyState();
}

class _DondurmaBodyState extends State<_DondurmaBody> with SingleTickerProviderStateMixin {
  final DondurmaRules _rules = DondurmaRules();
  late final TuningMinigamesDondurma _tm = widget.env.tuning.minigames.dondurma;
  late final DondurmaConfig _cfg = DondurmaConfig.fromTuning(_tm, widget.ctx.difficulty);
  late DondurmaState _s = _rules.start(_cfg, widget.ctx.seed);
  late final TickLoop _loop;
  final Stopwatch _clock = Stopwatch()..start();
  final Toast _toast = Toast();
  bool _finished = false;
  int _gotAt = -100000;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = () => _play(const DondurmaAction.timeout());
    _loop = TickLoop(
      this,
      hz: _tm.tickHz,
      paused: () => widget.shell.paused,
      running: () => !_finished,
      ticks: (n) => _play(DondurmaAction.tick(n)),
      frame: () {
        if (mounted) setState(() {});
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _status());
  }

  @override
  void dispose() {
    _loop.dispose();
    _toast.dispose();
    super.dispose();
  }

  void _status() {
    if (mounted) widget.shell.status(t(MessageKey.scoreValue, {'score': _s.score}));
  }

  void _play(DondurmaAction a) {
    if (_finished || _s.over || !mounted) return;
    final before = _s;
    setState(() => _s = _rules.apply(_s, a));
    if (_s.caught > before.caught) {
      _gotAt = _clock.elapsedMilliseconds;
      _toast.show(t(MessageKey.dondurmaGot));
    } else if (_s.misses > before.misses) {
      _toast.show(t(MessageKey.dondurmaMiss), ms: 700);
    } else if (_s.lost > before.lost) {
      _toast.show(t(MessageKey.dondurmaGone));
    }
    if (_s.score != before.score) _status();
    final r = _rules.result(_s);
    if (r != null) {
      _finished = true;
      _status();
      widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
    }
  }

  void _tap(PointerDownEvent e) {
    if (widget.shell.paused || _finished) return;
    _play(const DondurmaAction.tap());
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceSm),
      child: Column(
        children: [
          Text(
            '${t(MessageKey.dondurmaRound, {'n': _s.round, 'total': _cfg.rounds})} · '
            '${t(MessageKey.dondurmaCaught, {'n': _s.caught})}',
            style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
          ),
          const SizedBox(height: Tokens.spaceXs),
          Expanded(
            child: Stack(
              children: [
                Listener(
                  key: const ValueKey('stall'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _tap,
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _StallPainter(
                      cfg: _cfg,
                      s: _s,
                      now: _clock.elapsedMilliseconds,
                      got: _clock.elapsedMilliseconds - _gotAt < _gotMs,
                    ),
                  ),
                ),
                ToastView(toast: _toast),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Paint _fill(int c, {double alpha = 1}) => Paint()..color = Color(c).withValues(alpha: alpha);

class _StallPainter extends CustomPainter {
  _StallPainter({required this.cfg, required this.s, required this.now, required this.got});

  final DondurmaConfig cfg;
  final DondurmaState s;
  final int now;
  final bool got;

  void _cone(Canvas canvas, Offset at, double size, bool flip) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    if (flip) canvas.rotate(math.pi);
    canvas.drawPath(
      Path()
        ..moveTo(-size * 0.45, -size * 0.1)
        ..lineTo(size * 0.45, -size * 0.1)
        ..lineTo(0, size * 0.9)
        ..close(),
      _fill(Tokens.colorCityIstanbulFacades[3]),
    );
    final waffle = Paint()
      ..color = Color(Tokens.colorCityIstanbulFacades[5])
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      canvas.drawLine(Offset(-size * 0.45 + i * size * 0.22, -size * 0.1), Offset(0, size * 0.9), waffle);
    }
    canvas.drawCircle(Offset(0, -size * 0.3), size * 0.42, _fill(Tokens.colorCityIstanbulMarking));
    canvas.drawCircle(Offset(-size * 0.12, -size * 0.55), size * 0.26, _fill(Tokens.colorCityIstanbulFacades[1]));
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, _fill(Tokens.colorCityIstanbulSidewalk));
    // Striped awning and the stall.
    final awn = h * 0.1;
    for (var i = 0; i < 8; i++) {
      canvas.drawRect(
        Rect.fromLTWH(i * w / 8, 0, w / 8 + 1, awn),
        _fill(i.isEven ? Tokens.colorCityIstanbulFacades[1] : Tokens.colorCityIstanbulMarking),
      );
    }
    final blue = _fill(Tokens.colorCityIstanbulFacades[2]);
    canvas.drawRect(Rect.fromLTWH(0, awn, w, h * 0.02), blue);
    // The vendor: a fictional adult in a waistcoat behind the counter.
    final vx = w * 0.5, headY = h * 0.17, headR = math.min(w, h) * 0.06;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(vx, headY + headR * 2.6), width: headR * 3.4, height: headR * 3.2),
      math.pi,
      math.pi,
      true,
      blue,
    );
    canvas.drawRect(
      Rect.fromLTWH(vx - headR * 0.5, headY + headR, headR, headR * 1.6),
      _fill(Tokens.colorCityIstanbulMarking),
    );
    canvas.drawCircle(Offset(vx, headY), headR, _fill(Tokens.colorCityIstanbulFacades[0]));
    canvas.drawCircle(
      Offset(vx, headY),
      headR,
      Paint()
        ..color = Color(Tokens.colorCityIstanbulFacades[5])
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawRect(
      Rect.fromLTWH(vx - headR * 0.55, headY + headR * 0.3, headR * 1.1, headR * 0.18),
      _fill(Tokens.colorCityIstanbulFacades[5]),
    );
    final eye = _fill(Tokens.colorCityIstanbulRail);
    canvas.drawCircle(Offset(vx - headR * 0.35, headY - headR * 0.15), headR * 0.1, eye);
    canvas.drawCircle(Offset(vx + headR * 0.35, headY - headR * 0.15), headR * 0.1, eye);
    final counterY = h * 0.28;
    canvas.drawRect(Rect.fromLTWH(0, counterY, w, h * 0.06), blue);
    for (var i = 0; i < 6; i++) {
      canvas.drawCircle(
        Offset(w * (0.12 + i * 0.152), counterY + h * 0.03),
        h * 0.018,
        _fill(i.isOdd ? Tokens.colorCityIstanbulLandmark : Tokens.colorCityIstanbulModelGold),
      );
    }
    // The cone on the long stick: p 0 at the vendor, 100 at the player's hand.
    final handY = h * 0.84;
    final y0 = counterY + h * 0.04, y1 = handY - h * 0.07;
    final coneY = y0 + (y1 - y0) * s.p / 100;
    final sway = math.sin(now / 220 + s.seg) * w * 0.03 * (s.p / 100);
    final cx = vx + w * 0.08 + sway;
    final cs = math.min(w, h) * 0.07;
    canvas.drawLine(
      Offset(vx + headR * 1.4, headY + headR * 2),
      Offset(cx, got ? y0 : coneY - cs * 0.2),
      Paint()
        ..color = const Color(Tokens.colorCityIstanbulModelCopper)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    // Catch zone near the hand.
    final zy = y0 + (y1 - y0) * cfg.catchAt / 100;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(vx + w * 0.08, (zy + y1) / 2 + cs * 0.4),
        width: cs * 2.6,
        height: (y1 - zy) + 2 * cs,
      ),
      Paint()
        ..color = const Color(Tokens.colorCityIstanbulLandmark).withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    if (!got) _cone(canvas, Offset(cx, coneY), cs, s.flip);
    // The player's hand, greyed while pulled back.
    final locked = s.lock > 0;
    final alpha = locked ? 0.45 : 1.0;
    final hand = Offset(vx + w * 0.08, handY + (locked ? h * 0.05 : 0));
    final skin = _fill(Tokens.colorCityIstanbulFacades[0], alpha: alpha);
    canvas.drawRect(
      Rect.fromLTWH(hand.dx - cs * 0.6, hand.dy + cs * 0.55, cs * 1.2, h),
      _fill(Tokens.colorCityIstanbulFacades[2], alpha: alpha),
    );
    canvas.drawCircle(hand, cs * 0.75, skin);
    for (var i = 0; i < 4; i++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(hand.dx - cs * 0.5 + i * cs * 0.33, hand.dy - cs * 0.75),
          width: cs * 0.26,
          height: cs * 0.64,
        ),
        skin,
      );
    }
    if (got) _cone(canvas, hand.translate(0, -cs * 0.9), cs, false);
  }

  @override
  bool shouldRepaint(_StallPainter old) => true;
}
