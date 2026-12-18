import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Pause between the end of one ball and the next run-up (UI only, as web).
const _nextMs = 1100;

/// How long the `last` label shows.
const _labelMs = 1000;

/// Longest real-time step the game clock takes per frame (app switches, hiccups).
const _maxFrameMs = 250;

/// Yard geometry as fractions of the field, shared with the web client (YARD in game.ts).
const _fence = 0.07, _bowlerY = 0.14, _arriveY = 0.8, _binY = 0.86, _batterX = 0.62, _bounce = 0.6;
const _lineX = [0.2, 0.5, 0.8];

/// Shot direction of a tap at field x: the left, middle or right third of the yard.
int kriketDirAt(double x, double width) => (3 * x / width).floor().clamp(0, 2);

/// Ball position along its flight (f 0 at release, 1 at arrival): one bounce at [_bounce].
({double x, double y, double lift}) kriketBallAt(int line, double f, double w, double h) {
  final x0 = w * 0.5, y0 = h * (_bowlerY + 0.03);
  final x1 = w * _lineX[line], y1 = h * _arriveY;
  final lift = f < _bounce
      ? math.sin(math.pi * f / _bounce) * 0.08
      : math.sin(math.pi * (f - _bounce) / (2 * (1 - _bounce))) * 0.035;
  return (x: x0 + (x1 - x0) * f, y: y0 + (y1 - y0) * f, lift: lift * h);
}

/// Backyard cricket, specs/minigames/kriket.md: tap the third the ball comes into, on time.
class KriketGame implements Minigame {
  const KriketGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.kriket]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) => MinigameShell(
    id: MinigameId.kriket,
    env: env,
    rules: const [MessageKey.kriketRules1, MessageKey.kriketRules2, MessageKey.kriketRules3],
    timeCapS: env.tuning.minigames.kriket.timeCapS,
    onFinish: onFinish,
    body: (context, shell, hooks) => _KriketBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
  );
}

class _KriketBody extends StatefulWidget {
  const _KriketBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_KriketBody> createState() => _KriketBodyState();
}

class _KriketBodyState extends State<_KriketBody> with SingleTickerProviderStateMixin {
  final KriketRules _rules = KriketRules();
  late final KriketConfig _cfg = KriketConfig.fromTuning(widget.env.tuning.minigames.kriket, widget.ctx.difficulty);
  late KriketState _s = _rules.start(_cfg, widget.ctx.seed);
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final Ticker _ticker = createTicker(_frame);
  final Stopwatch _wall = Stopwatch()..start();

  /// Game clock (ms); stands while paused.
  double _clock = 0;
  Duration? _last;
  int _lastWallUs = 0;
  bool _finished = false;
  int _nextAt = _nextMs;
  int _bowlAt = 0;
  ({int dir, double at})? _swing;
  String? _label;
  double _labelUntil = 0;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = () => _play(const KriketAction.timeout());
    _ticker.start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _status());
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _status() {
    if (mounted) widget.shell.status(t(MessageKey.kriketRuns, {'n': _s.runs}));
  }

  int get _arrival => _bowlAt + _s.ball.flightMs;

  void _frame(Duration elapsed) {
    if (widget.shell.paused || _finished) {
      _last = null;
      return;
    }
    final last = _last;
    _last = elapsed;
    _lastWallUs = _wall.elapsedMicroseconds;
    if (last != null) _clock += math.min((elapsed - last).inMicroseconds / 1000, _maxFrameMs.toDouble());
    final ms = _clock.floor();
    if (_s.phase == 'bowl' && ms >= _nextAt) {
      _play(_rules.aiAction(_s, _cfg.level, _ai));
      _bowlAt = ms;
      _swing = null;
    } else if (_s.phase == 'bat' && ms > _arrival + _cfg.edgeMs) {
      _play(const KriketAction.leave());
    } else {
      setState(() {});
    }
  }

  void _play(KriketAction a) {
    if (_finished || _s.over) return;
    setState(() {
      _s = _rules.apply(_s, a);
      if (a.by == 'player') {
        if (_s.last.isNotEmpty) {
          _label = _lastText(_s.last);
          _labelUntil = _clock + _labelMs;
        }
        _nextAt = _clock.floor() + _nextMs;
      }
    });
    _status();
    final r = _rules.result(_s);
    if (r != null) {
      _finished = true;
      widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
    }
  }

  String _lastText(String last) => t(switch (last) {
    'four' => MessageKey.kriketLastFour,
    'two' => MessageKey.kriketLastTwo,
    'one' => MessageKey.kriketLastOne,
    'tip' => MessageKey.kriketLastTip,
    'edge' => MessageKey.kriketLastEdge,
    'miss' => MessageKey.kriketLastMiss,
    'leave' => MessageKey.kriketLastLeave,
    'caught' => MessageKey.kriketLastCaught,
    'runout' => MessageKey.kriketLastRunout,
    'bowled' => MessageKey.kriketLastBowled,
    _ => MessageKey.kriketLastReprieve,
  });

  void _tap(Offset local, Size size) {
    if (widget.shell.paused || _finished || _s.phase != 'bat') return;
    // Game time of the tap: the clock of the last frame plus the real time since it.
    final at = _clock + (_last == null ? 0 : (_wall.elapsedMicroseconds - _lastWallUs) / 1000);
    if (at < _arrival - 2 * _cfg.edgeMs) return;
    final dir = kriketDirAt(local.dx, size.width);
    _swing = (dir: dir, at: at);
    _play(KriketAction.shot(dir, (at - _arrival).floor()));
  }

  @override
  Widget build(BuildContext context) {
    final label = _label != null && _clock < _labelUntil ? _label : null;
    final ball = math.min(_s.balls + (_s.phase == 'bat' ? 1 : 0), _cfg.maxBalls);
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceMd),
      child: Column(
        children: [
          Text(
            t(MessageKey.kriketCount, {
              'ball': ball,
              'balls': _cfg.maxBalls,
              'out': _s.wickets,
              'outs': _cfg.maxWickets,
            }),
            style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
          ),
          const SizedBox(height: Tokens.spaceSm),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final size = Size(box.maxWidth, box.maxHeight);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _tap(d.localPosition, size),
                  child: Stack(
                    children: [
                      CustomPaint(
                        key: const ValueKey('kriket-yard'),
                        painter: _YardPainter(_s, _clock, _bowlAt, _swing),
                        size: size,
                      ),
                      if (label != null)
                        Align(
                          alignment: const Alignment(0, -0.3),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: Tokens.spaceMd, vertical: Tokens.spaceSm),
                            decoration: BoxDecoration(
                              color: const Color(Tokens.colorKriketShadow),
                              borderRadius: BorderRadius.circular(Tokens.radiusButton),
                            ),
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(Tokens.colorKriketLabel),
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _YardPainter extends CustomPainter {
  _YardPainter(this.s, this.ms, this.bowlAt, this.swing);

  final KriketState s;
  final double ms;
  final int bowlAt;
  final ({int dir, double at})? swing;

  @override
  void paint(Canvas g, Size size) {
    final w = size.width, h = size.height;
    final m = math.min(w, h);
    // Lawn with mowing stripes and the back fence.
    g.drawRect(Offset.zero & size, Paint()..color = const Color(Tokens.colorKriketGrass));
    final stripe = Paint()..color = const Color(Tokens.colorKriketStripe);
    final sh = h * (1 - _fence) / 8;
    for (var i = 0; i < 8; i += 2) {
      g.drawRect(Rect.fromLTWH(0, h * _fence + i * sh, w, sh), stripe);
    }
    g.drawRect(Rect.fromLTWH(0, 0, w, h * _fence), Paint()..color = const Color(Tokens.colorKriketFence));
    final edge = Paint()
      ..color = const Color(Tokens.colorKriketFenceEdge)
      ..strokeWidth = 1;
    for (var x = 0.0; x < w; x += m * 0.05) {
      g.drawLine(Offset(x, 0), Offset(x, h * _fence), edge);
    }
    // Worn pitch from the bowler to the bin.
    g.drawPath(
      Path()
        ..moveTo(w * 0.45, h * _bowlerY)
        ..lineTo(w * 0.55, h * _bowlerY)
        ..lineTo(w * 0.62, h * _binY)
        ..lineTo(w * 0.38, h * _binY)
        ..close(),
      Paint()..color = const Color(Tokens.colorKriketPitch),
    );
    // The three thirds; the ball's one lights up while it flies.
    for (var i = 0; i < 3; i++) {
      final hot = s.phase == 'bat' && s.ball.line == i;
      g.drawRect(
        Rect.fromLTWH(w * i / 3 + 2, h * 0.62, w / 3 - 4, h * 0.3),
        Paint()..color = Color(hot ? Tokens.colorKriketLaneHot : Tokens.colorKriketLane),
      );
    }
    // Bowler.
    g.drawCircle(Offset(w * 0.5, h * _bowlerY), m * 0.035, Paint()..color = const Color(Tokens.colorKriketRival));
    // Wheelie bin as the wicket.
    final bw = m * 0.09, bh = m * 0.12;
    g.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.5 - bw / 2, h * _binY - bh / 2, bw, bh), const Radius.circular(4)),
      Paint()..color = const Color(Tokens.colorKriketBin),
    );
    g.drawRect(
      Rect.fromLTWH(w * 0.5 - bw * 0.55, h * _binY - bh / 2 - 4, bw * 1.1, 6),
      Paint()..color = const Color(Tokens.colorKriketBinLid),
    );
    // Batter and bat: the bat swings towards the tapped third.
    final bx = w * _batterX, by = h * (_binY + 0.02);
    g.drawCircle(Offset(bx, by), m * 0.045, Paint()..color = const Color(Tokens.colorKriketPlayer));
    final sw = swing;
    final swinging = sw != null && ms - sw.at < 250;
    final tx = swinging ? w * _lineX[sw.dir] : bx - m * 0.06;
    final ty = swinging ? h * _arriveY : by - m * 0.12;
    g.drawLine(
      Offset(bx - m * 0.02, by - m * 0.02),
      Offset(bx + (tx - bx) * 0.6, by + (ty - by) * 0.6),
      Paint()
        ..color = const Color(Tokens.colorKriketBat)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );
    // Ball in flight with its shadow on the grass.
    if (s.phase == 'bat') {
      final f = ((ms - bowlAt) / s.ball.flightMs).clamp(0.0, 1.25);
      final b = kriketBallAt(s.ball.line, f, w, h);
      final r = m * (0.012 + 0.014 * math.min(1.0, f));
      g.drawCircle(Offset(b.x, b.y), r, Paint()..color = const Color(Tokens.colorKriketShadow));
      g.drawCircle(Offset(b.x, b.y - b.lift), r, Paint()..color = const Color(Tokens.colorKriketBall));
    }
  }

  @override
  bool shouldRepaint(_YardPainter old) => true;
}
