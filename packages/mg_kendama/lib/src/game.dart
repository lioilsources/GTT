import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:mg_api/mg_api.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Swipe up: at least this many logical px upwards, faster than [swipeMs] (spec "UI").
const swipePx = 40.0, swipeMs = 300;

/// How long a dropped ball dangles below the ken and a rating word stays (UI only).
const _dropMs = 500, _toastMs = 600;

/// Game clock for timing: ms of unpaused time since start. [frame] once per frame with the ticker
/// time; [at] reads it at an input's time (frame time + real time since that frame), so a touch
/// between two frames gets its own time (port of web/src/minigames/clock.ts).
class GameClock {
  GameClock(this._paused);

  final bool Function() _paused;
  final Stopwatch _real = Stopwatch()..start();
  double _ms = 0;
  double _last = -1;
  double _realAtFrame = 0;

  double get now => _ms;
  double get _realMs => _real.elapsedMicroseconds / 1000;

  double frame(double tickerMs) {
    if (_paused()) {
      _last = -1;
    } else {
      if (_last >= 0) _ms += math.max(0, tickerMs - _last);
      _last = tickerMs;
      _realAtFrame = _realMs;
    }
    return _ms;
  }

  double at() => _last >= 0 && !_paused() ? _ms + math.max(0, _realMs - _realAtFrame) : _ms;
}

/// Kendama, specs/minigames/kendama.md: tap to catch the ball in the cup, swipe up to spike it.
class KendamaGame implements Minigame {
  const KendamaGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.kendama]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.kendama;
    return MinigameShell(
      id: MinigameId.kendama,
      env: env,
      rules: const [MessageKey.kendamaRules1, MessageKey.kendamaRules2, MessageKey.kendamaRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _KendamaBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _Down {
  _Down(this.pointer, this.y, this.at);
  final int pointer;
  final double y;

  /// Game time of the touch-down (the input's time).
  final double at;
  bool sent = false;
}

class _KendamaBody extends StatefulWidget {
  const _KendamaBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_KendamaBody> createState() => _KendamaBodyState();
}

class _KendamaBodyState extends State<_KendamaBody> with SingleTickerProviderStateMixin {
  final KendamaRules _rules = KendamaRules();
  late final TuningMinigamesKendama _tm = widget.env.tuning.minigames.kendama;
  late final KendamaConfig _cfg = KendamaConfig.fromTuning(_tm, widget.ctx.difficulty);
  late KendamaState _s = _rules.start(_cfg, widget.ctx.seed);
  late final List<int> _times = _cfg.catchTimes(_s.kinds, _tm.leadInMs);
  late final GameClock _clock = GameClock(() => widget.shell.paused);
  late final Ticker _ticker = createTicker((e) => _frame(e.inMicroseconds / 1000));
  bool _finished = false;
  double _dropAt = -1e9;
  String? _toast;
  double _toastAt = -1e9;
  _Down? _down;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = () => _play(const KendamaAction.timeout());
    _ticker.start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _status());
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _status() {
    if (mounted) widget.shell.status(t(MessageKey.scoreValue, {'score': _s.score}));
  }

  void _play(KendamaAction a) {
    if (_finished || _s.over) return;
    final before = _s;
    setState(() {
      _s = _rules.apply(_s, a);
      if (a.by == 'player') {
        final dropped = _s.drops > before.drops;
        if (dropped) _dropAt = _clock.now;
        final word = dropped
            ? t(MessageKey.kendamaDrop)
            : _s.perfect > before.perfect
            ? t(MessageKey.kendamaPerfect)
            : _s.good > before.good
            ? t(MessageKey.kendamaGood)
            : t(MessageKey.kendamaOk);
        _toast = _s.combo >= 2 && !dropped ? '$word · ${t(MessageKey.kendamaCombo, {'n': _s.combo})}' : word;
        _toastAt = _clock.now;
      }
    });
    _status();
    final r = _rules.result(_s);
    if (r != null) {
      _finished = true;
      widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
    }
  }

  void _frame(double tickerMs) {
    final ms = _clock.frame(tickerMs);
    if (_finished || widget.shell.paused || _s.over) return;
    final d = _down;
    // A held finger that has not swiped up within swipeMs is a tap (its time is the touch).
    if (d != null && !d.sent) {
      if (ms - d.at >= swipeMs) {
        _send(0);
      } else if (d.at >= _times[_s.next] - _cfg.okMs) {
        // An undecided touch belongs to catch `next`: no miss yet.
        setState(() {});
        return;
      }
    }
    // No input until ok_ms after the catch time: a drop.
    if (!_s.over && ms > _times[_s.next] + _cfg.okMs) _play(const KendamaAction.miss());
    if (mounted) setState(() {});
  }

  void _send(int input) {
    final d = _down;
    if (d == null || d.sent) return;
    d.sent = true;
    final err = inputErr(_times, _s.next, d.at, _cfg.okMs);
    if (err != null) _play(KendamaAction.hit(input, err));
  }

  void _onDown(PointerDownEvent e) {
    if (widget.shell.paused || _finished || _down != null) return;
    _down = _Down(e.pointer, e.localPosition.dy, _clock.at());
  }

  bool _swiped(_Down d, double y) => d.y - y >= swipePx && _clock.at() - d.at < swipeMs;

  void _onMove(PointerMoveEvent e) {
    final d = _down;
    if (d == null || e.pointer != d.pointer) return;
    if (_swiped(d, e.localPosition.dy)) _send(1);
  }

  void _onUp(PointerUpEvent e) {
    final d = _down;
    if (d == null || e.pointer != d.pointer) return;
    _send(_swiped(d, e.localPosition.dy) ? 1 : 0);
    _down = null;
  }

  void _onCancel(PointerCancelEvent e) {
    if (_down?.pointer == e.pointer) _down = null;
  }

  @override
  Widget build(BuildContext context) {
    final now = _clock.now;
    final toast = now - _toastAt < _toastMs ? _toast : null;
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceMd),
      child: Column(
        children: [
          Text(
            t(MessageKey.kendamaDrops, {'n': _s.drops, 'max': _cfg.maxDrops}),
            style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
          ),
          const SizedBox(height: Tokens.spaceSm),
          Expanded(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _onDown,
              onPointerMove: _onMove,
              onPointerUp: _onUp,
              onPointerCancel: _onCancel,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    key: const ValueKey('kendama-field'),
                    painter: _KendamaPainter(_s, _times, now, now - _dropAt),
                  ),
                  if (toast != null)
                    Align(
                      alignment: const Alignment(0, -0.85),
                      child: Text(
                        toast,
                        style: const TextStyle(
                          color: Color(Tokens.colorKendamaRing),
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ball height above its catch point as a fraction of the flight's apex: a parabola from the
/// previous catch (0) through the apex at half the gap (1) to the next catch (0).
double flightLift(double t0, double t1, double ms) {
  final ph = ((ms - t0) / math.max(1, t1 - t0)).clamp(0.0, 1.0);
  return 4 * ph * (1 - ph);
}

class _KendamaPainter extends CustomPainter {
  _KendamaPainter(this.s, this.times, this.ms, this.sinceDrop);

  final KendamaState s;
  final List<int> times;
  final double ms;

  /// Game ms since the last drop.
  final double sinceDrop;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, u = math.min(w, h);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(Tokens.colorCityTokyoPark));
    // The ken: a handle with a cross piece (cups on its ends) and the spike on top.
    final kx = w / 2, handTop = h * 0.7, handBot = h * 0.9, cupY = h * 0.66, spikeTip = h * 0.6;
    Paint stroke(int color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = Color(color);
    canvas.drawLine(Offset(kx, handBot), Offset(kx, spikeTip), stroke(Tokens.colorKendamaKen, u * 0.035));
    canvas.drawLine(Offset(kx - u * 0.1, cupY), Offset(kx + u * 0.1, cupY), stroke(Tokens.colorKendamaKen, u * 0.03));
    final ken = Paint()..color = const Color(Tokens.colorKendamaKen);
    for (final dx in [-1, 1]) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(kx + dx * u * 0.1, cupY - u * 0.01), radius: u * 0.035),
        0,
        math.pi,
        true,
        ken,
      );
    }
    canvas.drawCircle(Offset(kx, handTop + (handBot - handTop) * 0.5), u * 0.02, ken);

    // The ball: flies from the previous catch to the next one; a spike catch flies higher.
    final br = u * 0.04;
    final i = math.min(s.next, times.length - 1);
    final t1 = times[i].toDouble(), t0 = i > 0 ? times[i - 1].toDouble() : 0.0;
    final spike = !s.over && s.kinds[s.next] == 1;
    final landY = spike ? spikeTip - br * 0.6 : cupY - br;
    final apex = (spike ? 0.48 : 0.36) * h;
    final dropped = sinceDrop < _dropMs;
    var bx = kx;
    double by;
    if (dropped || s.over) {
      // Dangling below the cross piece on the string, swinging out.
      final k = math.max(0.0, 1 - sinceDrop / _dropMs);
      bx = kx + math.sin(sinceDrop / 70) * u * 0.12 * k;
      by = cupY + h * 0.12;
    } else {
      by = landY - apex * flightLift(t0, t1, ms);
    }
    final string = Path()
      ..moveTo(kx, cupY)
      ..quadraticBezierTo(kx + u * 0.08, (cupY + by) / 2, bx, by);
    canvas.drawPath(string, stroke(Tokens.colorKendamaString, 1.5));
    canvas.drawCircle(
      Offset(bx, by),
      br,
      Paint()..color = Color(dropped ? Tokens.colorKendamaMiss : Tokens.colorKendamaBall),
    );

    // Approaching catch: a ring closing on the landing point, an arrow before a spike catch.
    if (!s.over) {
      final left = times[s.next] - ms;
      final col = spike ? Tokens.colorKendamaSpike : Tokens.colorKendamaRing;
      final r0 = br * 1.6;
      final r = r0 * (1 + math.max(0, left) / 400);
      if (left < 1200) canvas.drawCircle(Offset(kx, landY), r, stroke(col, 3));
      if (spike) {
        final ay = h * 0.2, aw = u * 0.06;
        final arrow = Path()
          ..moveTo(kx, ay - aw)
          ..lineTo(kx + aw, ay + aw * 0.4)
          ..lineTo(kx - aw, ay + aw * 0.4)
          ..close();
        canvas.drawPath(arrow, Paint()..color = Color(col));
      }
    }
  }

  @override
  bool shouldRepaint(_KendamaPainter old) => true;
}
