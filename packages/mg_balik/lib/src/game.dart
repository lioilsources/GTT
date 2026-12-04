import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Bobber flight after a cast (UI only).
const _flightMs = 450;

const _fishKeys = [MessageKey.balikFish0, MessageKey.balikFish1, MessageKey.balikFish2, MessageKey.balikFish3];

/// Screen layout of the view from the bridge: horizon, rail and the rod tip.
class BalikLayout {
  BalikLayout(this.size) : top = size.height * 0.16, rail = size.height * 0.8;

  final Size size;
  final double top, rail;

  Offset get tip => Offset(size.width / 2, rail - size.height * 0.02);

  /// Water point (x across, d away from the bridge) → screen, with a little perspective; k = scale.
  ({Offset o, double k}) toScreen(BalikConfig c, int x, int d) {
    final far = c.castMax + (c.castMax - c.castMin) / 8;
    final f = (d / far).clamp(0.0, 1.0);
    final k = 1 - 0.45 * f;
    return (o: Offset(size.width / 2 + x / c.halfW * (size.width / 2 - 18) * k, rail - f * (rail - top)), k: k);
  }

  /// A slingshot drag (dx, dy in px from the press) → aim −100…100 and power 0…100.
  ({int aim, int power}) aimOf(double dx, double dy) => (
    aim: (-dx / (size.width * 0.4) * 100).round().clamp(-100, 100),
    power: dy > 0 ? dragPower(0, dy, size.height * 0.35) : 0,
  );
}

/// Rybaření z mostu (specs/minigames/balik.md): cast by dragging down, strike on the bite, hold to reel.
class BalikGame implements Minigame {
  const BalikGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.balik]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.balik;
    return MinigameShell(
      id: MinigameId.balik,
      env: env,
      rules: const [MessageKey.balikRules1, MessageKey.balikRules2, MessageKey.balikRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _BalikBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _BalikBody extends StatefulWidget {
  const _BalikBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_BalikBody> createState() => _BalikBodyState();
}

class _BalikBodyState extends State<_BalikBody> with SingleTickerProviderStateMixin {
  final BalikRules _rules = BalikRules();
  late final TuningMinigamesBalik _tm = widget.env.tuning.minigames.balik;
  late final BalikConfig _cfg = BalikConfig.fromTuning(_tm, widget.ctx.difficulty);
  late BalikState _s = _rules.start(_cfg, widget.ctx.seed);
  late final TickLoop _loop;
  final Stopwatch _clock = Stopwatch()..start();
  final Toast _toast = Toast();
  bool _finished = false;
  int _castAt = -100000;
  ({int pointer, Offset at, bool drag})? _down;
  ({int aim, int power})? _aim;
  Size _size = Size.zero;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = () => _play(const BalikAction.timeout());
    _loop = TickLoop(
      this,
      hz: _tm.tickHz,
      paused: () => widget.shell.paused,
      running: () => !_finished,
      ticks: (n) => _play(BalikAction.tick(n)),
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

  int get _secondsLeft => math.max(0, (_cfg.gameTicks - _s.tick + _tm.tickHz - 1) ~/ _tm.tickHz);

  void _status() {
    if (!mounted) return;
    widget.shell.status(
      '${t(MessageKey.scoreValue, {'score': _s.score})} · ${t(MessageKey.balikTime, {'seconds': _secondsLeft})}',
    );
  }

  void _play(BalikAction a) {
    if (_finished || _s.over || !mounted) return;
    final before = _s;
    setState(() => _s = _rules.apply(_s, a));
    final f = [for (var i = 0; i < 4; i++) i].indexWhere((i) => _s.caught[i] > before.caught[i]);
    if (f >= 0) {
      _toast.show(t(MessageKey.balikCaught, {'fish': t(_fishKeys[f]), 'points': _cfg.fishPoints[f]}));
    } else if (_s.snaps > before.snaps) {
      _toast.show(t(MessageKey.balikSnap));
    } else if (_s.escaped > before.escaped) {
      _toast.show(t(MessageKey.balikEscaped));
    } else if (_s.scared > before.scared) {
      _toast.show(t(MessageKey.balikScared));
    }
    if (_s.score != before.score || _s.tick ~/ _tm.tickHz != before.tick ~/ _tm.tickHz) _status();
    final r = _rules.result(_s);
    if (r != null) {
      _finished = true;
      _status();
      widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
    }
  }

  void _pointerDown(PointerDownEvent e) {
    if (widget.shell.paused || _finished || _down != null) return;
    switch (_s.phase) {
      case 'aim':
        _down = (pointer: e.pointer, at: e.localPosition, drag: true);
        setState(() => _aim = (aim: 0, power: 0));
      case 'fight':
        _down = (pointer: e.pointer, at: e.localPosition, drag: false);
        _play(const BalikAction.hold(true));
      default:
        _down = (pointer: e.pointer, at: e.localPosition, drag: false);
        _play(const BalikAction.strike());
    }
  }

  void _pointerMove(PointerMoveEvent e) {
    final d = _down;
    if (d == null || d.pointer != e.pointer || !d.drag) return;
    final delta = e.localPosition - d.at;
    setState(() => _aim = BalikLayout(_size).aimOf(delta.dx, delta.dy));
  }

  void _pointerEnd(PointerEvent e, {required bool ok}) {
    final d = _down;
    if (d == null || d.pointer != e.pointer) return;
    _down = null;
    if (d.drag) {
      final delta = e.localPosition - d.at;
      final a = ok ? BalikLayout(_size).aimOf(delta.dx, delta.dy) : null;
      setState(() => _aim = null);
      if (a != null && a.power > 0 && _s.phase == 'aim' && !widget.shell.paused) {
        _castAt = _clock.elapsedMilliseconds;
        _play(BalikAction.cast(a.aim, a.power));
      }
    } else if (_s.phase == 'fight' && _s.hold) {
      _play(const BalikAction.hold(false));
    }
  }

  String get _hint => switch (_s.phase) {
    'aim' => t(MessageKey.balikCast),
    'wait' => t(MessageKey.balikWait),
    'bite' => t(MessageKey.balikBite),
    _ => t(MessageKey.balikFight),
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceSm),
      child: Column(
        children: [
          Text(_hint, style: const TextStyle(color: Color(Tokens.colorUiTextMuted))),
          const SizedBox(height: Tokens.spaceXs),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                _size = c.biggest;
                return Stack(
                  children: [
                    Listener(
                      key: const ValueKey('water'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: _pointerDown,
                      onPointerMove: _pointerMove,
                      onPointerUp: (e) => _pointerEnd(e, ok: true),
                      onPointerCancel: (e) => _pointerEnd(e, ok: false),
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _WaterPainter(
                          cfg: _cfg,
                          s: _s,
                          aim: _aim,
                          now: _clock.elapsedMilliseconds,
                          castAt: _castAt,
                          warnPct: _tm.warnPct,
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

Paint _fill(int c) => Paint()..color = Color(c);

Paint _stroke(int c, double w, {double alpha = 1}) => Paint()
  ..color = Color(c).withValues(alpha: alpha)
  ..style = PaintingStyle.stroke
  ..strokeWidth = w;

class _WaterPainter extends CustomPainter {
  _WaterPainter({
    required this.cfg,
    required this.s,
    required this.aim,
    required this.now,
    required this.castAt,
    required this.warnPct,
  });

  final BalikConfig cfg;
  final BalikState s;
  final ({int aim, int power})? aim;
  final int now, castAt, warnPct;

  void _rings(Canvas canvas, Offset c, double r0, double grow, int periodMs, int n, double width) {
    for (var i = 0; i < n; i++) {
      final ph = (now / periodMs + i / n) % 1;
      final r = r0 + ph * grow;
      canvas.drawOval(
        Rect.fromCenter(center: c, width: 2 * r, height: 0.8 * r),
        _stroke(Tokens.colorCityIstanbulMarking, width, alpha: 0.6 * (1 - ph)),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final l = BalikLayout(size);
    final w = size.width, h = size.height;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, l.top), _fill(Tokens.colorCityIstanbulLand));
    // Far shore: domes and minarets as flat silhouettes (no real building traced).
    final dark = _fill(Tokens.colorCityIstanbulRail);
    final base = l.top - h * 0.025;
    canvas.drawRect(Rect.fromLTWH(0, base, w, h * 0.025), dark);
    for (final (i, u) in [0.18, 0.5, 0.79].indexed) {
      final cx = w * u, r = w * (i == 1 ? 0.085 : 0.06);
      canvas.drawArc(Rect.fromCircle(center: Offset(cx, base), radius: r), math.pi, math.pi, true, dark);
      for (final side in [-1, 1]) {
        final mx = cx + side * r * 1.6;
        canvas.drawRect(Rect.fromLTWH(mx - 2, base - r * 2.1, 4, r * 2.1), dark);
        canvas.drawPath(
          Path()
            ..moveTo(mx - 3, base - r * 2.1)
            ..lineTo(mx + 3, base - r * 2.1)
            ..lineTo(mx, base - r * 2.5)
            ..close(),
          dark,
        );
      }
    }
    canvas.drawRect(Rect.fromLTRB(0, l.top, w, l.rail), _fill(Tokens.colorCityIstanbulWater));
    final wave = _stroke(Tokens.colorCityIstanbulMarking, 1.5, alpha: 0.25);
    for (var i = 0; i < 9; i++) {
      final y = l.top + (i + 0.5) / 9 * (l.rail - l.top);
      final off = (now / 40 + i * 37) % 60 - 30;
      for (var x = -60 + off; x < w; x += 70) {
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x + 10, y - 4, x + 20, y),
          wave,
        );
      }
    }
    // The shoal.
    final sh = l.toScreen(cfg, s.shoalX, s.shoalD);
    final rw = cfg.shoalR[cfg.level - 1] / cfg.halfW * (w / 2) * sh.k;
    _rings(canvas, sh.o, rw * 0.3, rw * 0.7, 900, 3, 2);
    // Aim preview.
    final a = aim;
    if (s.phase == 'aim' && a != null && a.power > 0) {
      final p = castPoint(cfg, a.aim, a.power);
      final q = l.toScreen(cfg, p.x, p.d).o;
      final dash = _stroke(Tokens.colorCityIstanbulMarking, 2);
      final n = ((q - l.tip).distance / 12).floor();
      for (var i = 0; i < n; i += 2) {
        canvas.drawLine(Offset.lerp(l.tip, q, i / n)!, Offset.lerp(l.tip, q, (i + 1) / n)!, dash);
      }
      canvas.drawCircle(q, 6, _fill(Tokens.colorCityIstanbulFacades[1]));
      canvas.drawCircle(q, 6, _stroke(Tokens.colorCityIstanbulMarking, 2));
    }
    if (s.phase != 'aim') {
      final q = l.toScreen(cfg, s.x, s.d);
      final fl = math.min(1.0, (now - castAt) / _flightMs);
      var b = Offset.lerp(l.tip, q.o, fl)!.translate(0, -math.sin(fl * math.pi) * h * 0.15);
      if (s.phase == 'fight') {
        final f = math.min(1.0, s.dist / cfg.fishDist[s.fish]);
        b = Offset.lerp(l.tip, q.o, f)!.translate(math.sin(now / 60) * (2 + s.surge / 3), 0);
      }
      final taut = s.phase == 'fight' ? math.min(1.0, s.tension / cfg.snapAt) : 0.2;
      final mid = Offset((l.tip.dx + b.dx) / 2, (l.tip.dy + b.dy) / 2 + (1 - taut) * 30);
      canvas.drawPath(
        Path()
          ..moveTo(l.tip.dx, l.tip.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy),
        _stroke(Tokens.colorCityIstanbulMarking, 1.2),
      );
      if (s.phase == 'fight') {
        canvas.save();
        canvas.translate(b.dx, b.dy + 4);
        canvas.rotate(math.sin(now / 90) * 0.5);
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 28, height: 12), dark);
        canvas.restore();
        _rings(canvas, b, 10, 20, 500, 2, 1.5);
      } else {
        final bob = fl < 1 ? 0.0 : math.sin(now / 300) * 1.5;
        final dip = s.phase == 'bite'
            ? 9.0
            : nibbling(cfg, s)
            ? 4 + math.sin(now / 40) * 2
            : 0.0;
        final r = 6.0 * (fl < 1 ? 1.0 : q.k + 0.3);
        if (s.phase == 'bite') _rings(canvas, b, 6, 26, 350, 3, 2);
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(b.dx - 20, b.dy - 40, 40, 40 + (fl < 1 ? 40 : 0)));
        final c = b.translate(0, bob + dip);
        canvas.drawCircle(c, r, _fill(Tokens.colorCityIstanbulFacades[1]));
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          math.pi,
          math.pi,
          true,
          _fill(Tokens.colorCityIstanbulMarking),
        );
        canvas.restore();
      }
    }
    // The bridge rail in front, the rod over it.
    canvas.drawRect(Rect.fromLTRB(0, l.rail, w, h), _fill(Tokens.colorCityIstanbulBridgeDeck));
    final edge = _fill(Tokens.colorCityIstanbulBridgeEdge);
    canvas.drawRect(Rect.fromLTWH(0, l.rail, w, 6), edge);
    for (var x = 10.0; x < w; x += 34) {
      canvas.drawRect(Rect.fromLTWH(x, l.rail + 6, 5, h * 0.07), edge);
    }
    canvas.drawRect(Rect.fromLTWH(0, l.rail + 6 + h * 0.07, w, 5), edge);
    canvas.drawLine(
      Offset(w * 0.62, h - 4),
      l.tip,
      _stroke(Tokens.colorCityIstanbulFacades[5], 5)..strokeCap = StrokeCap.round,
    );
    // Tension gauge during the fight.
    if (s.phase == 'fight') {
      final gx = w - 26, gy = l.top + 12, gh = l.rail - l.top - 24;
      canvas.drawRect(Rect.fromLTWH(gx, gy, 14, gh), _fill(Tokens.colorCityIstanbulShadow));
      final f = math.min(1.0, s.tension / cfg.snapAt);
      final warn = s.tension * 100 >= cfg.snapAt * warnPct;
      final col = warn
          ? Tokens.colorCityIstanbulFacades[1]
          : s.tension == 0
          ? Tokens.colorCityIstanbulFacades[3]
          : Tokens.colorCityIstanbulLandmark;
      canvas.drawRect(Rect.fromLTWH(gx, gy + gh * (1 - f), 14, gh * f), _fill(col));
      final line = _stroke(Tokens.colorCityIstanbulMarking, 2);
      canvas.drawRect(Rect.fromLTWH(gx, gy, 14, gh), line);
      final wy = gy + gh * (1 - warnPct / 100);
      canvas.drawLine(Offset(gx - 4, wy), Offset(gx + 18, wy), line);
    }
  }

  @override
  bool shouldRepaint(_WaterPainter old) => true;
}
