import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_physics/mg_physics.dart' show aimR;
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Wooden rail and cushion drawn around the playing surface (u).
const _rail = 62000;
const _cushion = 22000;

/// Snooker (specs/minigames/snooker.md): turn the aim over the table, pull the power bar to shoot;
/// the NPC plays its shots after `ai_think_s`.
class SnookerGame implements Minigame {
  const SnookerGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.snooker]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) => MinigameShell(
    id: MinigameId.snooker,
    env: env,
    rules: const [MessageKey.snookerRules1, MessageKey.snookerRules2, MessageKey.snookerRules3],
    timeCapS: env.tuning.minigames.snooker.timeCapS,
    onFinish: onFinish,
    body: (context, shell, hooks) => _SnookerBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
  );
}

class _SnookerBody extends StatefulWidget {
  const _SnookerBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_SnookerBody> createState() => _SnookerBodyState();
}

class _SnookerBodyState extends State<_SnookerBody> with TickerProviderStateMixin {
  final SnookerRules _rules = SnookerRules();
  late final TuningMinigamesSnooker _tm = widget.env.tuning.minigames.snooker;
  late final SnookerConfig _cfg = SnookerConfig.fromTuning(_tm);
  late SnookerState _s = _rules.start(_cfg);
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final FramePlayback _playback = FramePlayback(this, () => widget.shell.paused);
  late final PausableTimer _timer = PausableTimer(() => widget.shell.paused);
  final Toast _toast = Toast();
  late List<Ball> _shown = _s.balls;
  bool _busy = false;

  /// Aim direction in the world (radians), kept between drags.
  double _angle = math.pi / 2;
  int _power = 0;
  double _pull = 0;

  /// Dragging the white inside the D (else turning the aim).
  bool _moving = false;
  Offset _last = Offset.zero;
  Size _size = Size.zero;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  LongView get _view => _fit(_cfg, _size);

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = _timeout;
    _aimNearest();
    WidgetsBinding.instance.addPostFrameCallback((_) => _status());
  }

  @override
  void dispose() {
    _playback.cancel();
    _timer.cancel();
    _toast.dispose();
    super.dispose();
  }

  void _status() {
    if (mounted) {
      widget.shell.status(t(MessageKey.snookerScore, {'player': _s.scores.player, 'ai': _s.scores.ai}));
    }
  }

  bool get _myTurn => !_busy && !_s.over && _s.turn == 'player';
  bool get _canPlay => _myTurn && !widget.shell.paused;

  /// Aims at the nearest ball on, so the guide always starts somewhere useful.
  void _aimNearest() {
    final c = _s.balls[0];
    var best = double.infinity;
    for (var i = 1; i < _s.balls.length; i++) {
      final b = _s.balls[i];
      if (!b.on || !_cfg.isOn(_s.on, i)) continue;
      final d = Offset((b.x - c.x).toDouble(), (b.y - c.y).toDouble());
      if (d.distance < best) {
        best = d.distance;
        _angle = d.direction;
      }
    }
  }

  Offset get _cue => Offset(_s.balls[0].x.toDouble(), _s.balls[0].y.toDouble());
  bool _overCue(Offset world, double r) => (world - _cue).distance < r * _cfg.ballR;

  void _tap(TapUpDetails d) {
    if (!_canPlay) return;
    final p = _view.at(d.localPosition);
    if (!_overCue(p, 1)) setState(() => _angle = (p - _cue).direction);
  }

  void _panStart(DragStartDetails d) {
    _last = _view.at(d.localPosition);
    _moving = _canPlay && _s.inHand && _overCue(_last, 3);
  }

  void _panUpdate(DragUpdateDetails d) {
    if (!_canPlay) return;
    final p = _view.at(d.localPosition);
    if (_moving) {
      _place(p);
    } else if (!_overCue(p, 2) && !_overCue(_last, 2)) {
      setState(() => _angle += (p - _cue).direction - (_last - _cue).direction);
    }
    _last = p;
  }

  /// Moves the white to the point of the D nearest to [p], when it is free there.
  void _place(Offset p) {
    var o = Offset(p.dx - _cfg.mid, math.min(0, p.dy - _cfg.baulkY));
    final m = _cfg.dR - 2.0;
    if (o.distance > m) o = o * (m / o.distance);
    final x = (_cfg.mid + o.dx).round(), y = math.min(_cfg.baulkY, (_cfg.baulkY + o.dy).round());
    if (!canPlace(_cfg, _s.balls, x, y)) return;
    setState(() {
      _s = _rules.apply(_s, SnookerAction.place('player', x, y));
      _shown = _s.balls;
    });
  }

  void _pullBy(double dx, double width) {
    _pull += dx;
    setState(() => _power = _canPlay ? (_pull / (width * 0.8) * 100).round().clamp(0, 100) : 0);
  }

  void _release({required bool shoot}) {
    final p = _power;
    setState(() {
      _power = 0;
      _pull = 0;
    });
    if (!shoot || p < 2 || !_canPlay) return;
    final c = _s.balls[0];
    final x = c.x + (math.cos(_angle) * aimR).round(), y = c.y + (math.sin(_angle) * aimR).round();
    _play(SnookerAction.shot('player', x, y, p));
  }

  /// Animates a shot from the recorded steps, then applies it through the rules.
  void _play(SnookerAction a) {
    setState(() => _busy = true);
    final frames = <List<Ball>>[];
    var n = 0;
    simulateShot(
      _cfg,
      _s.balls,
      a.x,
      a.y,
      a.power,
      onStep: (bodies) {
        if (++n % _tm.stepsPerFrame == 0) frames.add([for (final b in bodies) Ball(b.x, b.y, b.on)]);
      },
    );
    _playback.play<List<Ball>>(frames, (f) => setState(() => _shown = f), () {
      if (!mounted) return;
      final tied = _s.on == 7;
      setState(() {
        _s = _rules.apply(_s, a);
        _shown = _s.balls;
      });
      _status();
      final last = _s.last;
      if (tied && !_s.over && _s.inHand && _s.scores.player == _s.scores.ai) {
        _toast.show(t(MessageKey.snookerTie));
      } else if (last.foul > 0) {
        final k = a.by == 'player' ? MessageKey.snookerFoulPlayer : MessageKey.snookerFoulAi;
        _toast.show(t(k, {'pts': last.foul}));
      } else if (last.pts > 0) {
        _toast.show('+${last.pts}');
      }
      if (_s.over) return _finish();
      if (_s.turn == 'ai') {
        _timer.later(Duration(milliseconds: (_tm.aiThinkS * 1000).round()), () {
          if (mounted && !_s.over) _play(_rules.aiAction(_s, widget.ctx.difficulty, _ai));
        });
      } else {
        setState(() {
          _busy = false;
          _aimNearest();
        });
      }
    });
  }

  void _finish() {
    final r = _rules.result(_s)!;
    widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
  }

  void _timeout() {
    if (_s.over) return;
    _playback.cancel();
    _timer.cancel();
    setState(() => _s = _rules.apply(_s, const SnookerAction.timeout()));
    _finish();
  }

  String get _info {
    if (_s.over) return '';
    final on = switch (_s.on) {
      0 => MessageKey.snookerOnAny,
      1 => MessageKey.snookerOnRed,
      2 => MessageKey.snookerOn2,
      3 => MessageKey.snookerOn3,
      4 => MessageKey.snookerOn4,
      5 => MessageKey.snookerOn5,
      6 => MessageKey.snookerOn6,
      _ => MessageKey.snookerOn7,
    };
    return [
      t(
        _s.turn != 'player'
            ? MessageKey.opponentTurn
            : _s.inHand && !_busy
            ? MessageKey.snookerInHand
            : MessageKey.yourTurn,
      ),
      t(on),
      if (_s.run > 0) t(MessageKey.snookerBreak, {'n': _s.run}),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) => LongTableLayout(
    info: Text(
      _info,
      textAlign: TextAlign.center,
      style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
    ),
    board: LayoutBuilder(
      builder: (context, c) {
        _size = c.biggest;
        return Stack(
          children: [
            GestureDetector(
              key: const ValueKey('table'),
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onTapUp: _tap,
              onPanStart: _panStart,
              onPanUpdate: _panUpdate,
              onPanEnd: (_) => _moving = false,
              child: ClipRect(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _TablePainter(
                    cfg: _cfg,
                    balls: _shown,
                    on: _s.on,
                    aiming: _myTurn,
                    inHand: _s.inHand,
                    angle: _angle,
                    power: _power,
                  ),
                ),
              ),
            ),
            ToastView(toast: _toast),
          ],
        );
      },
    ),
    controls: (side) => _PowerPull(
      power: _power,
      enabled: _myTurn,
      height: side ? 96 : 48,
      hint: t(MessageKey.snookerPower),
      onPull: _pullBy,
      onRelease: _release,
    ),
  );
}

/// The power bar: pulled to the right to load the cue, let go to shoot, back to the left to cancel.
class _PowerPull extends StatelessWidget {
  const _PowerPull({
    required this.power,
    required this.enabled,
    required this.height,
    required this.hint,
    required this.onPull,
    required this.onRelease,
  });

  final int power;
  final bool enabled;
  final double height;
  final String hint;
  final void Function(double dx, double width) onPull;
  final void Function({required bool shoot}) onRelease;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => GestureDetector(
      key: const ValueKey('power'),
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onPanUpdate: (d) => onPull(d.delta.dx, c.maxWidth),
      onPanEnd: (_) => onRelease(shoot: true),
      onPanCancel: () => onRelease(shoot: false),
      child: Opacity(
        opacity: enabled ? 1 : 0.35,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Tokens.radiusButton),
          child: SizedBox(
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Color(Tokens.colorUiControlHalf)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: power / 100,
                    heightFactor: 1,
                    child: const ColoredBox(color: Color(Tokens.colorBrandAccent)),
                  ),
                ),
                Center(
                  child: Text(
                    power > 0 ? '$power' : hint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(Tokens.colorUiText),
                      fontWeight: FontWeight.w700,
                      shadows: [Shadow(color: Color(Tokens.colorUiLabelShadow), offset: Offset(0, 1), blurRadius: 2)],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

LongView _fit(SnookerConfig c, Size size) =>
    LongView.fit(size, -_rail, -_rail, c.tableW + _rail, c.tableH + _rail, pad: 2);

/// Table, guide, balls with their values and the cue stick (same look as the web client).
class _TablePainter extends CustomPainter {
  _TablePainter({
    required this.cfg,
    required this.balls,
    required this.on,
    required this.aiming,
    required this.inHand,
    required this.angle,
    required this.power,
  });

  final SnookerConfig cfg;
  final List<Ball> balls;
  final int on, power;
  final bool aiming, inHand;
  final double angle;

  static Paint _fill(int color) => Paint()..color = Color(color);
  static Paint _stroke(int color, double width) => Paint()
    ..color = Color(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  @override
  void paint(Canvas canvas, Size size) {
    final v = _fit(cfg, size);
    final k = v.k;
    _table(canvas, v);
    final c = balls[0];
    final u = Offset(math.cos(angle), math.sin(angle));
    if (aiming) {
      final line = _stroke(Tokens.colorSnookerGuide, 1.5);
      final g = _guide(u);
      final e = v.p(g.at.dx, g.at.dy);
      dashedLine(canvas, v.p(c.x, c.y), e, line);
      canvas.drawCircle(e, cfg.ballR * k, line);
      if (g.hit > 0 && cfg.isOn(on, g.hit)) {
        // Which way the ball on will go; nothing for a ball that would be a foul.
        final b = Offset(balls[g.hit].x.toDouble(), balls[g.hit].y.toDouble());
        final d = b - g.at;
        final end = b + d / math.max(d.distance, 1) * (cfg.ballR * 9.0);
        canvas.drawLine(v.p(b.dx, b.dy), v.p(end.dx, end.dy), line);
      }
    }
    for (var i = balls.length - 1; i >= 0; i--) {
      if (balls[i].on) _ball(canvas, v, i, aiming && i > 0 && cfg.isOn(on, i));
    }
    if (aiming) {
      final back = cfg.ballR * 1.6 + power * 1600, far = back + cfg.tableW * 0.75;
      canvas.drawLine(
        v.p(c.x - u.dx * back, c.y - u.dy * back),
        v.p(c.x - u.dx * far, c.y - u.dy * far),
        _stroke(Tokens.colorSnookerStick, math.max(3, cfg.ballR * 0.5 * k))..strokeCap = StrokeCap.round,
      );
    }
  }

  void _table(Canvas canvas, LongView v) {
    final w = cfg.tableW, h = cfg.tableH, k = v.k;
    void box(int m, int color, double radius) => canvas.drawRRect(
      RRect.fromRectAndRadius(v.box(-m, -m, w + m, h + m), Radius.circular(radius * k)),
      _fill(color),
    );
    box(_rail, Tokens.colorSnookerRail, _rail * 0.6);
    box(_cushion, Tokens.colorSnookerCushion, _cushion.toDouble());
    box(0, Tokens.colorSnookerCloth, 0);
    final line = _stroke(Tokens.colorSnookerLine, 1);
    canvas.drawLine(v.p(0, cfg.baulkY), v.p(w, cfg.baulkY), line);
    final d = Rect.fromCircle(center: v.p(cfg.mid, cfg.baulkY), radius: cfg.dR * k);
    final from = v.wide ? math.pi / 2 : 0.0;
    if (inHand && aiming) canvas.drawArc(d, from, math.pi, false, _fill(Tokens.colorSnookerHand));
    canvas.drawArc(d, from, math.pi, false, line);
    for (var c = 2; c <= 7; c++) {
      canvas.drawCircle(v.p(cfg.spot(c).x, cfg.spot(c).y), 1.2, _fill(Tokens.colorSnookerLine));
    }
    for (var p = 0; p < 6; p++) {
      final pk = cfg.pocket(p);
      canvas.drawCircle(v.p(pk.x, pk.y), pk.r * k, _fill(Tokens.colorSnookerPocket));
    }
  }

  void _ball(Canvas canvas, LongView v, int i, bool ring) {
    final o = v.p(balls[i].x, balls[i].y);
    final r = math.max(cfg.ballR * v.k, 0.5);
    if (ring) canvas.drawCircle(o, r + 2, _stroke(Tokens.colorSnookerOnRing, 2));
    final val = cfg.valueOf(i);
    canvas.drawCircle(o, r, _fill(i == 0 ? Tokens.colorSnookerCueBall : Tokens.colorSnookerBalls[val - 1]));
    canvas.drawCircle(o, r, _stroke(Tokens.colorSnookerEdge, 1));
    if (val < 2) {
      canvas.drawCircle(o - Offset(r * 0.32, r * 0.32), r * 0.2, _fill(Tokens.colorSnookerHand));
      return;
    }
    // The value on every colour: readable without telling the hues apart.
    final text = TextPainter(
      text: TextSpan(
        text: '$val',
        style: TextStyle(
          color: Color(val == 2 || val == 6 ? Tokens.colorSnookerMarkDark : Tokens.colorSnookerMarkLight),
          fontSize: math.max(8, r * 1.5),
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, o - Offset(text.width / 2, text.height / 2));
    text.dispose();
  }

  /// Where the cue ball stops along the aim: ghost-ball centre and the ball it would touch (−1 = cushion).
  ({Offset at, int hit}) _guide(Offset u) {
    final c = balls[0];
    final r = cfg.ballR;
    var best = double.infinity, hit = -1;
    for (var i = 1; i < balls.length; i++) {
      final b = balls[i];
      if (!b.on) continue;
      final ox = (b.x - c.x).toDouble(), oy = (b.y - c.y).toDouble();
      final along = ox * u.dx + oy * u.dy;
      final perp2 = ox * ox + oy * oy - along * along;
      if (along <= 0 || perp2 >= 4.0 * r * r) continue;
      final d = along - math.sqrt(4.0 * r * r - perp2);
      if (d < best) {
        best = d;
        hit = i;
      }
    }
    double wall(double d, int from, int size) => d > 0
        ? (size - r - from) / d
        : d < 0
        ? (r - from) / d
        : double.infinity;
    final w = math.min(wall(u.dx, c.x, cfg.tableW), wall(u.dy, c.y, cfg.tableH));
    if (w < best) {
      best = w;
      hit = -1;
    }
    return (at: Offset(c.x.toDouble(), c.y.toDouble()) + u * math.max(0, best), hit: hit);
  }

  @override
  bool shouldRepaint(_TablePainter old) =>
      old.balls != balls ||
      old.on != on ||
      old.aiming != aiming ||
      old.inHand != inHand ||
      old.angle != angle ||
      old.power != power;
}
