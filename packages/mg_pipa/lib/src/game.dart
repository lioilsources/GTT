import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Pause between rounds while the cut kite drifts away (UI only).
const _breakMs = 1600;

/// Depth of the rooftops below the people (world units).
const _roofs = 200.0;

/// The kite that was cut, drifting away during the break (UI only).
class _Ghost {
  const _Ghost(this.x, this.y, this.player, this.wind, this.at);

  final int x, y, wind, at;
  final bool player;
}

/// Souboj draků (specs/minigames/pipa.md): cross the rival's kite line and out-pull it.
class PipaGame implements Minigame {
  const PipaGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.pipa]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.pipa;
    return MinigameShell(
      id: MinigameId.pipa,
      env: env,
      rules: const [MessageKey.pipaRules1, MessageKey.pipaRules2, MessageKey.pipaRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _PipaBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _PipaBody extends StatefulWidget {
  const _PipaBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_PipaBody> createState() => _PipaBodyState();
}

class _PipaBodyState extends State<_PipaBody> with SingleTickerProviderStateMixin {
  final PipaRules _rules = PipaRules();
  late final TuningMinigamesPipa _tm = widget.env.tuning.minigames.pipa;
  late final PipaConfig _cfg = PipaConfig.fromTuning(_tm, widget.ctx.difficulty);
  late PipaState _s = _rules.start(_cfg, widget.ctx.seed);
  late final TickLoop _loop;
  final Stopwatch _clock = Stopwatch()..start();
  final Toast _toast = Toast();
  bool _finished = false;
  int _breakUntil = 0;
  _Ghost? _ghost;
  int? _pointer;
  Size _size = Size.zero;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  bool get _resting => _clock.elapsedMilliseconds < _breakUntil;

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = () => _play(const PipaAction.timeout());
    _loop = TickLoop(
      this,
      hz: _tm.tickHz,
      paused: () => widget.shell.paused,
      running: () => !_finished && !_resting,
      ticks: (n) {
        // One tick at a time so a round end stops the clock right there.
        for (var i = 0; i < n && !_finished && !_resting; i++) {
          _play(const PipaAction.tick(1));
        }
      },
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

  void _play(PipaAction a) {
    if (_finished || _s.over || !mounted) return;
    final before = _s;
    setState(() => _s = _rules.apply(_s, a));
    final roundEnded = a.op == 'tick' && (_s.round != before.round || _s.over);
    if (roundEnded) {
      final now = _clock.elapsedMilliseconds;
      _ghost = null;
      if (_s.last == 'cut' || _s.last == 'lost') {
        final mine = _s.last == 'lost';
        _ghost = _Ghost(
          mine ? before.px : before.ax,
          mine ? before.py : before.ay,
          mine,
          before.wind == 0 ? 1 : before.wind,
          now,
        );
      }
      _toast.show(
        t(switch (_s.last) {
          'cut' => MessageKey.pipaCut,
          'lost' => MessageKey.pipaLost,
          _ => MessageKey.pipaDraw,
        }),
        ms: _breakMs,
      );
      _breakUntil = now + _breakMs;
      _pointer = null; // the new round starts without pulling (rules)
    }
    if (_s.score != before.score) _status();
    final r = _rules.result(_s);
    if (r != null) {
      _finished = true;
      _status();
      void finish() {
        if (mounted) widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
      }

      if (roundEnded) {
        Future<void>.delayed(const Duration(milliseconds: _breakMs), finish);
      } else {
        finish();
      }
    }
  }

  /// Finger x → sky x (the painter maps the sky the same way).
  int _skyX(Offset local) {
    final v = _SkyView(_size, _cfg);
    return ((local.dx - v.ox) / v.k).round();
  }

  void _down(PointerDownEvent e) {
    if (widget.shell.paused || _finished || _pointer != null || _resting) return;
    _pointer = e.pointer;
    _play(PipaAction.steer(_skyX(e.localPosition)));
    _play(const PipaAction.pull(true));
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer || _finished) return;
    _play(PipaAction.steer(_skyX(e.localPosition)));
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _play(const PipaAction.pull(false));
  }

  @override
  Widget build(BuildContext context) {
    final now = _clock.elapsedMilliseconds;
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceSm),
      child: Column(
        children: [
          Text(
            '${t(MessageKey.pipaRound, {'n': _s.round})} · '
            '${t(MessageKey.pipaScore, {'player': _s.pWins, 'ai': _s.aWins})}',
            style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
          ),
          const SizedBox(height: Tokens.spaceXs),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                _size = box.biggest;
                return Stack(
                  children: [
                    Listener(
                      key: const ValueKey('sky'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: _down,
                      onPointerMove: _move,
                      onPointerUp: _up,
                      onPointerCancel: _up,
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _SkyPainter(
                          cfg: _cfg,
                          s: _s,
                          now: now,
                          ghost: _resting ? _ghost : null,
                          breakMs: _breakMs,
                        ),
                      ),
                    ),
                    ToastView(toast: _toast),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// The sky [0, w] × [−roofs, maxY + 120] fitted into the canvas (y up).
class _SkyView {
  factory _SkyView(Size size, PipaConfig c) {
    final ww = c.w.toDouble(), hh = c.maxY + 120 + _roofs;
    final k = math.max(1e-9, math.min(size.width / ww, size.height / hh));
    return _SkyView._(k, (size.width - ww * k) / 2, (size.height - hh * k) / 2, c.maxY + 120.0);
  }

  const _SkyView._(this.k, this.ox, this.oy, this.top);

  final double k, ox, oy, top;

  Offset p(num x, num y) => Offset(ox + x * k, oy + (top - y) * k);
}

Paint _fill(int c, {double alpha = 1}) => Paint()..color = Color(c).withValues(alpha: Color(c).a * alpha);

class _SkyPainter extends CustomPainter {
  _SkyPainter({required this.cfg, required this.s, required this.now, required this.ghost, required this.breakMs});

  final PipaConfig cfg;
  final PipaState s;
  final int now, breakMs;
  final _Ghost? ghost;

  void _kite(Canvas canvas, Offset at, double size, int fill, int trim, double tilt, {double alpha = 1}) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(tilt);
    final tail = Path()..moveTo(0, size * 0.75);
    for (var i = 1; i <= 6; i++) {
      tail.lineTo(math.sin(now / 160 + i) * size * 0.18, size * 0.75 + i * size * 0.22);
    }
    final trimPaint = Paint()
      ..color = Color(trim).withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, size * 0.08);
    canvas
      ..drawPath(tail, trimPaint)
      ..drawPath(
        Path()
          ..moveTo(0, -size)
          ..lineTo(size * 0.7, 0)
          ..lineTo(0, size * 0.75)
          ..lineTo(-size * 0.7, 0)
          ..close(),
        _fill(fill, alpha: alpha),
      )
      ..drawLine(Offset(0, -size), Offset(0, size * 0.75), trimPaint..strokeWidth = math.max(1, size * 0.06))
      ..drawLine(Offset(-size * 0.7, 0), Offset(size * 0.7, 0), trimPaint)
      ..restore();
  }

  void _bar(Canvas canvas, Rect r, double k, int fill) {
    canvas
      ..drawRect(r, _fill(Tokens.colorPipaHpEmpty))
      ..drawRect(Rect.fromLTWH(r.left, r.top, r.width * k.clamp(0, 1), r.height), _fill(fill));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final v = _SkyView(size, cfg);
    final k = v.k;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(Tokens.colorPipaSkyTop), Color(Tokens.colorPipaSkyLow)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawCircle(v.p(cfg.w * 0.84, cfg.maxY + 40), k * 55, _fill(Tokens.colorPipaSun));
    // Rooftops of a hillside neighbourhood (no signs, no text).
    final unit = cfg.w / 10;
    for (var i = 0; i < 10; i++) {
      final top = i % 3 == 0 ? 0 : -((i * 53) % 90);
      final a = v.p(i * unit, top), b = v.p((i + 1) * unit, top);
      canvas
        ..drawRect(
          Rect.fromLTRB(a.dx, a.dy, b.dx + 1, size.height),
          _fill(Tokens.colorPipaFacades[i % Tokens.colorPipaFacades.length]),
        )
        ..drawRect(Rect.fromLTRB(a.dx, a.dy - k * 10, b.dx + 1, a.dy + k * 2), _fill(Tokens.colorPipaRoof));
      for (var r = 0; r < 2; r++) {
        for (var c = 0; c < 2; c++) {
          final wy = v.p(0, top - 40 - r * 70).dy;
          canvas.drawRect(
            Rect.fromLTWH(a.dx + (b.dx - a.dx) * (0.2 + c * 0.42), wy, (b.dx - a.dx) * 0.2, k * 32),
            _fill(Tokens.colorPipaWindow),
          );
        }
      }
    }
    // People on the flat roofs.
    for (final bx in [cfg.baseP, cfg.baseA]) {
      final f = v.p(bx, 0);
      canvas
        ..drawRect(Rect.fromLTWH(f.dx - k * 9, f.dy - k * 46, k * 18, k * 34), _fill(Tokens.colorPipaPerson))
        ..drawCircle(Offset(f.dx, f.dy - k * 56), k * 11, _fill(Tokens.colorPipaPerson));
    }
    // Wind flag.
    final fp = v.p(cfg.w / 2, cfg.maxY + 70);
    canvas
      ..drawLine(
        fp - Offset(0, k * 30),
        fp + Offset(0, k * 30),
        Paint()
          ..color = const Color(Tokens.colorPipaPerson)
          ..strokeWidth = 2,
      )
      ..drawPath(
        Path()
          ..moveTo(fp.dx, fp.dy - k * 30)
          ..lineTo(fp.dx + k * (s.wind == 0 ? 8 : 40 * s.wind.sign) + math.sin(now / 120) * k * 4, fp.dy - k * 20)
          ..lineTo(fp.dx, fp.dy - k * 10)
          ..close(),
        _fill(Tokens.colorPipaFlag),
      );
    // Straight lines, as in the rules: crossing on screen is crossing in the rules. Then the kites.
    final size0 = k * 46;
    final line = Paint()
      ..color = Color(s.cross ? Tokens.colorPipaCross : Tokens.colorPipaLine)
      ..strokeWidth = s.cross ? 3 : 1.5;
    final g = ghost;
    final hideMine = g != null && g.player, hideRival = g != null && !g.player;
    if (!hideMine) {
      canvas.drawLine(v.p(cfg.baseP, 0) - Offset(0, k * 40), v.p(s.px, s.py), line);
      _kite(canvas, v.p(s.px, s.py), size0, Tokens.colorPipaKitePlayer, Tokens.colorPipaKitePlayerTrim, s.wind * 0.12);
    }
    if (!hideRival) {
      canvas.drawLine(v.p(cfg.baseA, 0) - Offset(0, k * 40), v.p(s.ax, s.ay), line);
      _kite(canvas, v.p(s.ax, s.ay), size0, Tokens.colorPipaKiteRival, Tokens.colorPipaKiteRivalTrim, s.wind * 0.12);
    }
    if (g != null) {
      final q = ((now - g.at) / breakMs).clamp(0.0, 1.0);
      final gx = g.x + g.wind * 260 * q, gy = g.y + 120 * math.sin(q * math.pi) - 200 * q * q;
      _kite(
        canvas,
        v.p(gx, gy),
        size0,
        g.player ? Tokens.colorPipaKitePlayer : Tokens.colorPipaKiteRival,
        g.player ? Tokens.colorPipaKitePlayerTrim : Tokens.colorPipaKiteRivalTrim,
        q * 6,
        alpha: 1 - q,
      );
    }
    // Line strength (yours left, rival right) and your arm under yours.
    final bw = size.width * 0.36, bh = 8.0, m = 10.0;
    _bar(canvas, Rect.fromLTWH(m, m, bw, bh), s.pLine / cfg.lineHp, Tokens.colorPipaHpPlayer);
    _bar(canvas, Rect.fromLTWH(size.width - m - bw, m, bw, bh), s.aLine / cfg.lineHp, Tokens.colorPipaHpRival);
    _bar(canvas, Rect.fromLTWH(m, m + bh + 4, bw, bh * 0.6), s.stam / cfg.stamMax, Tokens.colorPipaStamina);
  }

  @override
  bool shouldRepaint(_SkyPainter old) => true;
}
