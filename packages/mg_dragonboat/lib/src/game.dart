import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:mg_api/mg_api.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Swipe up: at least this many logical px upwards, faster than [swipeMs] (spec "UI").
const swipePx = 40.0, swipeMs = 300;

/// Course units visible on screen, one paddle pull and how long a rating word stays (UI only).
const _viewSpan = 150.0, _pullMs = 260.0, _toastMs = 600;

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

/// Moves a shown distance towards the real one so boats glide between beats.
double glide(double shown, double real, double dtMs) {
  final k = 1 - math.exp(-math.max(0, dtMs) / 180);
  return shown + (real - shown) * k;
}

/// Paddle swing −1…1 for a pull that started at [t0] (−1 = forward, reaching for the catch).
double paddleSwing(double t0, double ms) {
  final ph = (ms - t0) / _pullMs;
  if (ph < 0 || ph >= 2) return -1;
  return ph < 1 ? -1 + 2 * ph : 1 - 2 * (ph - 1);
}

/// Dragon boats, specs/minigames/dragonboat.md: paddle on the drum beat, swipe up for a power stroke.
class DragonboatGame implements Minigame {
  const DragonboatGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.dragonboat]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.dragonboat;
    return MinigameShell(
      id: MinigameId.dragonboat,
      env: env,
      rules: const [MessageKey.dragonboatRules1, MessageKey.dragonboatRules2, MessageKey.dragonboatRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _DragonboatBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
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

class _DragonboatBody extends StatefulWidget {
  const _DragonboatBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_DragonboatBody> createState() => _DragonboatBodyState();
}

class _DragonboatBodyState extends State<_DragonboatBody> with SingleTickerProviderStateMixin {
  final DragonboatRules _rules = DragonboatRules();
  late final TuningMinigamesDragonboat _tm = widget.env.tuning.minigames.dragonboat;
  late final DragonboatConfig _cfg = DragonboatConfig.fromTuning(_tm, widget.ctx.difficulty);
  late DragonboatState _s = _rules.start(_cfg, widget.ctx.seed);
  late final List<int> _times = _cfg.beatTimes(_tm.leadInMs);
  late final GameClock _clock = GameClock(() => widget.shell.paused);
  late final Ticker _ticker = createTicker((e) => _frame(e.inMicroseconds / 1000));
  late final List<double> _shownNpc = List.filled(_s.npc.length, 0);
  double _shownMe = 0, _lastMs = 0;
  bool _finished = false;
  double _pullAt = -1e9;
  bool _pullPower = false;
  String? _toast;
  double _toastAt = -1e9;
  _Down? _down;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = () => _play(const DragonboatAction.timeout());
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

  void _play(DragonboatAction a) {
    if (_finished || _s.over) return;
    final before = _s;
    setState(() {
      _s = _rules.apply(_s, a);
      if (a.by == 'player') {
        final missed = _s.misses > before.misses;
        final power = _s.powers > before.powers;
        if (!missed) {
          _pullAt = _clock.now;
          _pullPower = power;
        }
        final word = missed
            ? t(MessageKey.dragonboatMiss)
            : power
            ? t(MessageKey.dragonboatPower)
            : _s.perfect > before.perfect
            ? t(MessageKey.dragonboatPerfect)
            : _s.good > before.good
            ? t(MessageKey.dragonboatGood)
            : t(MessageKey.dragonboatOk);
        _toast = _s.combo >= 2 && !missed ? '$word · ${t(MessageKey.dragonboatCombo, {'n': _s.combo})}' : word;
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
    final dt = ms - _lastMs;
    _lastMs = ms;
    _shownMe = glide(_shownMe, _s.dist.toDouble(), dt);
    for (var k = 0; k < _shownNpc.length; k++) {
      _shownNpc[k] = glide(_shownNpc[k], _s.npc[k].toDouble(), dt);
    }
    if (_finished || widget.shell.paused || _s.over) {
      if (mounted) setState(() {});
      return;
    }
    final d = _down;
    // A held finger that has not swiped up within swipeMs is a tap (its time is the touch).
    if (d != null && !d.sent) {
      if (ms - d.at >= swipeMs) {
        _send(0);
      } else if (d.at >= _times[_s.next] - _cfg.okMs) {
        // An undecided touch belongs to beat `next`: no miss yet.
        setState(() {});
        return;
      }
    }
    // No stroke until ok_ms after the beat: a miss.
    if (!_s.over && ms > _times[_s.next] + _cfg.okMs) _play(const DragonboatAction.miss());
    if (mounted) setState(() {});
  }

  void _send(int input) {
    final d = _down;
    if (d == null || d.sent) return;
    d.sent = true;
    final err = inputErr(_times, _s.next, d.at, _cfg.okMs);
    if (err != null) _play(DragonboatAction.hit(input, err));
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
            t(MessageKey.dragonboatPlace, {'n': _s.place, 'max': _s.npc.length + 1}),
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
                    key: const ValueKey('dragonboat-field'),
                    painter: _DragonboatPainter(
                      s: _s,
                      cfg: _cfg,
                      times: _times,
                      ms: now,
                      shownMe: _shownMe,
                      shownNpc: List.of(_shownNpc),
                      pullAt: _pullAt,
                      pullPower: _pullPower,
                    ),
                  ),
                  if (toast != null)
                    Align(
                      alignment: const Alignment(0, -0.85),
                      child: Text(
                        toast,
                        style: const TextStyle(
                          color: Color(Tokens.colorDragonboatRing),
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

class _DragonboatPainter extends CustomPainter {
  _DragonboatPainter({
    required this.s,
    required this.cfg,
    required this.times,
    required this.ms,
    required this.shownMe,
    required this.shownNpc,
    required this.pullAt,
    required this.pullPower,
  });

  final DragonboatState s;
  final DragonboatConfig cfg;
  final List<int> times;
  final double ms, shownMe, pullAt;
  final List<double> shownNpc;
  final bool pullPower;

  static const _npcCols = [Tokens.colorDragonboatNpcA, Tokens.colorDragonboatNpcB, Tokens.colorDragonboatNpcC];

  Paint _fill(int c) => Paint()..color = Color(c);

  Paint _stroke(int c, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = w
    ..color = Color(c);

  void _boat(Canvas canvas, double x, double bowY, double len, double w, int hull, double swing, bool power, bool lit) {
    // Hull: a long narrow boat, bow up, with a tail at the stern.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x - w / 2, bowY, w, len), Radius.circular(w / 2)),
      _fill(hull),
    );
    canvas.drawPath(
      Path()
        ..moveTo(x - w * 0.3, bowY + len - w * 0.2)
        ..lineTo(x + w * 0.3, bowY + len - w * 0.2)
        ..lineTo(x, bowY + len + w * 0.9)
        ..close(),
      _fill(hull),
    );
    // Dragon head on the bow: neck, head, mane spikes and eyes.
    final hy = bowY - w * 0.5;
    final dragon = _fill(Tokens.colorDragonboatDragon);
    canvas.drawPath(
      Path()
        ..moveTo(x - w * 0.45, bowY + w * 0.4)
        ..lineTo(x + w * 0.45, bowY + w * 0.4)
        ..lineTo(x + w * 0.35, hy)
        ..lineTo(x - w * 0.35, hy)
        ..close(),
      dragon,
    );
    canvas.drawCircle(Offset(x, hy), w * 0.5, dragon);
    final mane = Path();
    for (final sx in [-1, 1]) {
      mane
        ..moveTo(x + sx * w * 0.3, hy + w * 0.2)
        ..lineTo(x + sx * w * 0.9, hy + w * 0.5)
        ..lineTo(x + sx * w * 0.35, hy + w * 0.6)
        ..close();
    }
    canvas.drawPath(mane, dragon);
    canvas.drawCircle(Offset(x - w * 0.18, hy - w * 0.1), w * 0.1, _fill(Tokens.colorDragonboatEye));
    canvas.drawCircle(Offset(x + w * 0.18, hy - w * 0.1), w * 0.1, _fill(Tokens.colorDragonboatEye));
    // Drummer at the bow.
    canvas.drawCircle(
      Offset(x, bowY + w * 0.9),
      w * 0.32,
      _fill(lit ? Tokens.colorDragonboatDrumHead : Tokens.colorDragonboatDrum),
    );
    // Crew in pairs with paddles.
    const rows = 5;
    final paddle = _stroke(
      power && swing > -1 ? Tokens.colorDragonboatPower : Tokens.colorDragonboatPaddle,
      math.max(1.5, w * 0.12),
    );
    for (var i = 0; i < rows; i++) {
      final cy = bowY + w * 1.7 + i * (len - w * 2.4) / (rows - 1);
      for (final sx in [-1, 1]) {
        canvas.drawCircle(Offset(x + sx * w * 0.22, cy), w * 0.17, _fill(Tokens.colorDragonboatCrew));
        final reach = w * (power ? 0.95 : 0.75);
        canvas.drawLine(
          Offset(x + sx * w * 0.35, cy),
          Offset(x + sx * (w * 0.5 + reach), cy + swing * w * 0.8),
          paddle,
        );
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, u = math.min(w, h);
    final scale = h * 0.78 / _viewSpan;
    final meY = h * 0.42;
    double yOf(double d) => meY - (d - shownMe) * scale;
    canvas.drawRect(Offset.zero & size, _fill(Tokens.colorDragonboatWater));
    // Waves drift with the course so the water moves past the boats.
    const step = 18.0;
    final wave = _stroke(Tokens.colorDragonboatWave, 2);
    for (var d = ((shownMe - _viewSpan) / step).floor() * step; d < shownMe + _viewSpan; d += step) {
      final y = yOf(d);
      final off = ((d / step).round() % 2) * w * 0.12;
      for (var x = off + w * 0.05; x < w; x += w * 0.24) {
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x + w * 0.03, y - 5, x + w * 0.06, y),
          wave,
        );
      }
    }
    // Lanes: player second from the left.
    final lanes = shownNpc.length + 1;
    final laneW = w / lanes;
    final lane = _stroke(Tokens.colorDragonboatLane, 3);
    for (var i = 1; i < lanes; i++) {
      canvas.drawLine(Offset(i * laneW, 0), Offset(i * laneW, h), lane);
    }
    // Finish line: a checkered band across the water (no text, no flags).
    final fy = yOf(cfg.course.toDouble());
    if (fy > -20 && fy < h) {
      final sq = w / 16;
      for (var i = 0; i < 16; i++) {
        final a = i.isEven ? Tokens.colorDragonboatFinish : Tokens.colorDragonboatLane;
        final b = i.isOdd ? Tokens.colorDragonboatFinish : Tokens.colorDragonboatLane;
        canvas.drawRect(Rect.fromLTWH(i * sq, fy - sq / 2, sq, sq / 2), _fill(a));
        canvas.drawRect(Rect.fromLTWH(i * sq, fy, sq, sq / 2), _fill(b));
      }
    }
    // Boats: the bow sits at the boat's distance.
    final bw = math.min(laneW * 0.32, u * 0.08);
    final blen = bw * 7;
    final beatT = s.next > 0 ? times[math.min(s.next - 1, times.length - 1)].toDouble() : 0.0;
    final lit = s.next > 0 && ms - beatT < 120;
    const order = [1, 0, 2, 3];
    for (var k = 0; k < shownNpc.length; k++) {
      final ln = order[(k + 1) % order.length];
      final swing = s.next > 0 ? paddleSwing(beatT, ms) : -1.0;
      _boat(canvas, (ln + 0.5) * laneW, yOf(shownNpc[k]), blen, bw, _npcCols[k % _npcCols.length], swing, false, lit);
    }
    _boat(
      canvas,
      (order[0] + 0.5) * laneW,
      yOf(shownMe),
      blen,
      bw,
      Tokens.colorDragonboatHull,
      paddleSwing(pullAt, ms),
      pullPower,
      lit,
    );

    // The drum at the bottom with a ring closing on it before the beat.
    final dx = w / 2, dy = h * 0.9, dr = u * 0.07;
    canvas.drawCircle(Offset(dx, dy), dr * 1.15, _fill(Tokens.colorDragonboatDrum));
    canvas.drawCircle(Offset(dx, dy), dr, _fill(lit ? Tokens.colorDragonboatRing : Tokens.colorDragonboatDrumHead));
    if (!s.over) {
      final left = times[s.next] - ms;
      if (left < 1200) {
        canvas.drawCircle(Offset(dx, dy), dr * (1 + math.max(0, left) / 350), _stroke(Tokens.colorDragonboatRing, 3));
      }
    }
    // Crew strength next to the drum; grey when a power stroke is not possible.
    final sw = u * 0.05, sh = u * 0.22, sx = dx + dr * 2.2, sy = dy + dr - sh;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(sx, sy, sw, sh), Radius.circular(sw / 3)),
      _fill(Tokens.colorDragonboatLane),
    );
    final f = s.stamina / cfg.maxStamina;
    final can = s.stamina >= cfg.powerCost;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(sx, sy + sh * (1 - f), sw, sh * f), Radius.circular(sw / 3)),
      _fill(can ? Tokens.colorDragonboatStamina : Tokens.colorDragonboatMiss),
    );
    // Power arrow above the gauge.
    canvas.drawPath(
      Path()
        ..moveTo(sx + sw / 2, sy - sw * 1.4)
        ..lineTo(sx + sw * 1.1, sy - sw * 0.3)
        ..lineTo(sx - sw * 0.1, sy - sw * 0.3)
        ..close(),
      _fill(can ? Tokens.colorDragonboatPower : Tokens.colorDragonboatMiss),
    );
  }

  @override
  bool shouldRepaint(_DragonboatPainter old) => true;
}
