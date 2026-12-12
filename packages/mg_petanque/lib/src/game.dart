import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Wooden edge drawn around the lane (u).
const _edge = 90000;

/// Pebbles of the ground (drawing only).
const _pebbles = 170;

/// Pétanque (specs/minigames/petanque.md): choose roll or shoot, drag up the lane to aim, let go to
/// throw; the NPC throws after `ai_think_s`.
class PetanqueGame implements Minigame {
  const PetanqueGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.petanque]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.petanque;
    return MinigameShell(
      id: MinigameId.petanque,
      env: env,
      rules: const [MessageKey.petanqueRules1, MessageKey.petanqueRules2, MessageKey.petanqueRules3],
      ruleArgs: {'target': tm.target},
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _PetanqueBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

/// What is on the lane right now; [lift] > 0 raises the last boule (a lob in flight).
typedef _Shown = ({Pt jack, List<Boule> boules, double lift});

class _PetanqueBody extends StatefulWidget {
  const _PetanqueBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_PetanqueBody> createState() => _PetanqueBodyState();
}

class _PetanqueBodyState extends State<_PetanqueBody> with TickerProviderStateMixin {
  final PetanqueRules _rules = PetanqueRules();
  late final TuningMinigamesPetanque _tm = widget.env.tuning.minigames.petanque;
  late final PetanqueConfig _cfg = PetanqueConfig.fromTuning(_tm);
  late PetanqueState _s = _rules.start(_cfg, widget.ctx.seed);
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final FramePlayback _playback = FramePlayback(this, () => widget.shell.paused);
  late final PausableTimer _timer = PausableTimer(() => widget.shell.paused);
  final Toast _toast = Toast();
  late _Shown _shown = (jack: _s.jack, boules: _s.boules, lift: 0);
  bool _busy = false;

  /// The finished end is on screen with its measuring lines.
  bool _measured = false;
  String _endText = '';
  String _kind = 'roll';
  Pt? _aim;
  Offset _dragStart = Offset.zero;
  Size _size = Size.zero;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = _timeout;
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
    if (!mounted) return;
    widget.shell.status(
      t(MessageKey.petanqueScore, {'player': _s.scores.player, 'ai': _s.scores.ai, 'target': _cfg.target}),
    );
  }

  bool get _canPlay => !_busy && !_s.over && _s.turn == 'player' && !widget.shell.paused;

  void _panUpdate(DragUpdateDetails u) {
    final v = _fit(_cfg, _size);
    final d = v.d(u.localPosition - _dragStart);
    setState(() {
      // Up the lane by at least 10 px; dragging back cancels.
      if (!_canPlay || d.dy * v.k < 10) {
        _aim = null;
        return;
      }
      final o = _cfg.circle;
      _aim = Pt(
        (o.x + d.dx * _tm.aimGain).clamp(0, _cfg.laneW).round(),
        (o.y + d.dy * _tm.aimGain).clamp(o.y + _cfg.bouleR, _cfg.laneH).round(),
      );
    });
  }

  void _panEnd({required bool go}) {
    final a = _aim;
    setState(() => _aim = null);
    if (go && a != null && _canPlay) {
      _play(PetanqueAction.toss('player', _kind, a.x, a.y, level: widget.ctx.difficulty));
    }
  }

  /// Applies a throw, animates it (flight of a lob, then the recorded steps) and shows a finished end.
  void _play(PetanqueAction a) {
    setState(() => _busy = true);
    final before = _s;
    final after = _rules.apply(_s, a);
    final last = after.last, o = _cfg.circle;
    final frames = <_Shown>[];
    if (last.kind == 'lob') {
      for (var i = 0; i < _tm.lobFrames; i++) {
        final f = i / _tm.lobFrames;
        final b = Boule(a.by, (o.x + (last.x - o.x) * f).round(), (o.y + (last.y - o.y) * f).round(), true);
        frames.add((jack: before.jack, boules: [...before.boules, b], lift: 4 * f * (1 - f) + 1e-6));
      }
    }
    final owners = [for (final b in before.boules) b.by, a.by];
    var n = 0;
    final out = simulateThrow(
      _cfg,
      before.jack,
      before.boules,
      a.by,
      last.kind,
      last.x,
      last.y,
      onStep: (bodies) {
        if (++n % _tm.stepsPerFrame != 0) return;
        frames.add((
          jack: Pt(bodies[0].x, bodies[0].y),
          boules: [
            for (var i = 0; i < owners.length; i++)
              Boule(owners[i], bodies[i + 1].x, bodies[i + 1].y, bodies[i + 1].on),
          ],
          lift: 0,
        ));
      },
    );
    _playback.play<_Shown>(frames, (f) => setState(() => _shown = f), () {
      if (!mounted) return;
      final ended = after.over || after.end != before.end;
      setState(() {
        _s = after;
        _shown = (jack: out.jack, boules: out.boules, lift: 0);
        _measured = ended;
        if (ended) {
          final e = after.lastEnd;
          _endText = e.winner == ''
              ? t(MessageKey.petanqueEndNone)
              : t(e.winner == 'player' ? MessageKey.petanqueEndPlayer : MessageKey.petanqueEndAi, {'pts': e.pts});
        }
      });
      _status();
      if (!ended) return _next();
      if (after.lastEnd.isVoid) _toast.show(t(MessageKey.petanqueJackOut));
      _timer.later(Duration(milliseconds: (_tm.endShowS * 1000).round()), _next);
    });
  }

  void _next() {
    if (!mounted) return;
    setState(() {
      _measured = false;
      _endText = '';
      _busy = _s.over || _s.turn == 'ai';
      if (!_s.over) _shown = (jack: _s.jack, boules: _s.boules, lift: 0);
    });
    if (_s.over) return _finish();
    if (_s.turn == 'ai') {
      _timer.later(Duration(milliseconds: (_tm.aiThinkS * 1000).round()), () {
        if (mounted && !_s.over) _play(_rules.aiAction(_s, widget.ctx.difficulty, _ai));
      });
    }
  }

  void _finish() {
    final r = _rules.result(_s)!;
    widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
  }

  void _timeout() {
    if (_s.over) return;
    _playback.cancel();
    _timer.cancel();
    setState(() => _s = _rules.apply(_s, const PetanqueAction.timeout()));
    _finish();
  }

  String get _info {
    if (_measured || _s.over) return _endText;
    final hold = standing(_s.jack, _s.boules).winner;
    return [
      t(_s.turn == 'player' ? MessageKey.yourTurn : MessageKey.opponentTurn),
      if (hold != '') t(hold == 'player' ? MessageKey.petanqueHoldPlayer : MessageKey.petanqueHoldAi),
    ].join(' · ');
  }

  /// Boules a side still holds: the one in the air is gone already.
  int _left(String side) {
    if (_measured) return 0;
    final flying = _busy && _shown.boules.length > _s.boules.length && _s.turn == side;
    return _s.left.of(side) - (flying ? 1 : 0);
  }

  Widget _kindButton(String kind, MessageKey label) => SizedBox(
    height: 48,
    child: _kind == kind
        ? FilledButton(onPressed: () {}, child: Text(t(label)))
        : OutlinedButton(onPressed: () => setState(() => _kind = kind), child: Text(t(label))),
  );

  @override
  Widget build(BuildContext context) => LongTableLayout(
    info: Text(
      _info,
      textAlign: TextAlign.center,
      style: _measured
          ? const TextStyle(color: Color(Tokens.colorUiText), fontWeight: FontWeight.w700)
          : const TextStyle(color: Color(Tokens.colorUiTextMuted)),
    ),
    board: LayoutBuilder(
      builder: (context, c) {
        _size = c.biggest;
        return Stack(
          children: [
            GestureDetector(
              key: const ValueKey('lane'),
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onPanStart: (d) => _dragStart = d.localPosition,
              onPanUpdate: _panUpdate,
              onPanEnd: (_) => _panEnd(go: true),
              onPanCancel: () => _panEnd(go: false),
              child: ClipRect(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _LanePainter(
                    cfg: _cfg,
                    shown: _shown,
                    measured: _measured,
                    marks: _measured || !_busy,
                    left: Pair(_left('player'), _left('ai')),
                    kind: _kind,
                    aim: _canPlay ? _aim : null,
                    scatter: (_kind == 'roll' ? _cfg.scatterRoll : _cfg.scatterLob)[widget.ctx.difficulty - 1],
                  ),
                ),
              ),
            ),
            ToastView(toast: _toast),
          ],
        );
      },
    ),
    controls: (side) {
      final roll = _kindButton('roll', MessageKey.petanqueRoll), lob = _kindButton('lob', MessageKey.petanqueLob);
      return side
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                roll,
                const SizedBox(height: Tokens.spaceSm),
                lob,
              ],
            )
          : Row(
              children: [
                Expanded(child: roll),
                const SizedBox(width: Tokens.spaceSm),
                Expanded(child: lob),
              ],
            );
    },
  );
}

LongView _fit(PetanqueConfig c, Size size) =>
    LongView.fit(size, -_edge, -_edge, c.laneW + _edge, c.laneH + _edge, pad: 2);

/// Lane, boules with their side's mark, the jack, the aim and the measuring lines (as on web).
class _LanePainter extends CustomPainter {
  _LanePainter({
    required this.cfg,
    required this.shown,
    required this.measured,
    required this.marks,
    required this.left,
    required this.kind,
    required this.aim,
    required this.scatter,
  });

  final PetanqueConfig cfg;
  final _Shown shown;
  final bool measured, marks;
  final Pair left;
  final String kind;
  final Pt? aim;
  final int scatter;

  static Paint _fill(int color, [double alpha = 1]) {
    final c = Color(color);
    return Paint()..color = c.withValues(alpha: c.a * alpha);
  }

  static Paint _stroke(int color, double width, [double alpha = 1]) => _fill(color, alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  @override
  void paint(Canvas canvas, Size size) {
    final v = _fit(cfg, size);
    final k = v.k, r = cfg.bouleR * k;
    _lane(canvas, v);
    final jack = v.p(shown.jack.x, shown.jack.y);
    final hold = standing(shown.jack, shown.boules).winner;
    if (measured) {
      // Measuring lines from the jack to the best boule of each side.
      for (final side in const ['player', 'ai']) {
        final d2 = bestDist2(shown.jack, shown.boules, side);
        for (final b in shown.boules) {
          if (b.by != side || !b.on || b.dist2(shown.jack) != d2) continue;
          canvas.drawLine(jack, v.p(b.x, b.y), _stroke(Tokens.colorPetanqueMeasure, 2));
          break;
        }
      }
    }
    final rival = bestDist2(shown.jack, shown.boules, hold == 'player' ? 'ai' : 'player');
    for (var i = 0; i < shown.boules.length; i++) {
      final b = shown.boules[i];
      final lift = i == shown.boules.length - 1 ? shown.lift : 0.0;
      final o = v.p(b.x, b.y);
      if (b.on) canvas.drawCircle(o + Offset(2 + lift * 14, 3 + lift * 22), r, _fill(Tokens.colorPetanqueShadow));
      final counts = lift == 0 && b.on && b.by == hold && (rival < 0 || b.dist2(shown.jack) < rival);
      if (counts && marks) canvas.drawCircle(o, r + 3.5, _stroke(Tokens.colorPetanqueLine, 3));
      _boule(canvas, o, r * (1 + lift * 0.55), b.by, b.on ? 1 : 0.35);
    }
    final jr = math.max(4.0, cfg.jackR * k);
    canvas.drawCircle(jack, jr, _fill(Tokens.colorPetanqueJack));
    canvas.drawCircle(jack, jr, _stroke(Tokens.colorPetanqueEdge, 1.5));
    // Boules still to throw: the player's bottom left, the rival's bottom right.
    for (final side in const ['player', 'ai']) {
      for (var i = 0; i < left.of(side); i++) {
        final x = 110000 + i * cfg.bouleR * 2.3;
        _boule(canvas, v.p(side == 'player' ? x : cfg.laneW - x, 110000), r, side, 1);
      }
    }
    final a = aim;
    if (a != null) _aimGuide(canvas, v, a);
  }

  void _lane(Canvas canvas, LongView v) {
    final w = cfg.laneW, h = cfg.laneH;
    canvas.drawRRect(
      RRect.fromRectAndRadius(v.box(-_edge, -_edge, w + _edge, h + _edge), Radius.circular(_edge * v.k)),
      _fill(Tokens.colorPetanqueBorder),
    );
    for (var i = 0; i < 5; i++) {
      final color = i.isEven ? Tokens.colorPetanqueGroundShade : Tokens.colorPetanqueGround;
      canvas.drawRect(v.box(0, i * h / 5, w, (i + 1) * h / 5), _fill(color));
    }
    final pebble = _fill(Tokens.colorPetanquePebble);
    for (var i = 1; i <= _pebbles; i++) {
      // A fixed scatter from two irrational strides, the same in both clients.
      final o = v.p((i * 0.754877) % 1 * w, (0.01 + 0.98 * ((i * 0.56984) % 1)) * h);
      canvas.drawRect(Rect.fromLTWH(o.dx, o.dy, i % 3 == 0 ? 2.5 : 1.5, i % 4 == 0 ? 2 : 1.5), pebble);
    }
    final c = cfg.circle;
    canvas.drawCircle(v.p(c.x, c.y), cfg.bouleR * 1.8 * v.k, _stroke(Tokens.colorPetanqueLine, 2));
  }

  /// A boule with its side's mark: the player's has a ring, the rival's a cross, so hue is not needed.
  void _boule(Canvas canvas, Offset o, double r, String by, double alpha) {
    final mine = by == 'player';
    canvas.drawCircle(o, r, _fill(mine ? Tokens.colorPetanquePlayer : Tokens.colorPetanqueRival, alpha));
    canvas.drawCircle(o, r, _stroke(Tokens.colorPetanqueEdge, 1.5, alpha));
    final mark = _stroke(
      mine ? Tokens.colorPetanquePlayerMark : Tokens.colorPetanqueRivalMark,
      math.max(1.5, r * 0.2),
      alpha,
    );
    if (mine) {
      canvas.drawCircle(o, r * 0.52, mark);
    } else {
      final d = r * 0.5;
      canvas.drawLine(o + Offset(-d, -d), o + Offset(d, d), mark);
      canvas.drawLine(o + Offset(d, -d), o + Offset(-d, d), mark);
    }
  }

  void _aimGuide(Canvas canvas, LongView v, Pt a) {
    final line = _stroke(Tokens.colorPetanqueAim, 2);
    final o = cfg.circle;
    final from = v.p(o.x, o.y), to = v.p(a.x, a.y);
    if (kind == 'roll') {
      dashedLine(canvas, from, to, line);
    } else {
      final mid = (from + to) / 2;
      final bend = v.wide
          ? mid - Offset(0, (to.dx - from.dx).abs() * 0.28)
          : mid + Offset((to.dy - from.dy).abs() * 0.28, 0);
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(bend.dx, bend.dy, to.dx, to.dy);
      for (final m in path.computeMetrics()) {
        for (var s = 0.0; s < m.length; s += 13) {
          canvas.drawPath(m.extractPath(s, math.min(s + 7, m.length)), line);
        }
      }
      // It keeps going a little after it lands.
      final d = Offset((a.x - o.x).toDouble(), (a.y - o.y).toDouble());
      final run = d / math.max(d.distance, 1) * (cfg.lobSpeed * cfg.lobSpeed / (2 * cfg.decBoule));
      final tip = v.p(a.x + run.dx, a.y + run.dy);
      canvas.drawLine(to, tip, line);
      final an = (tip - to).direction;
      for (final s in const [-0.5, 0.5]) {
        canvas.drawLine(tip, tip - Offset.fromDirection(an + s, 9), line);
      }
    }
    canvas.drawCircle(to, (cfg.bouleR + scatter) * v.k, line);
    canvas.drawCircle(to, 3, _fill(Tokens.colorPetanqueAim));
  }

  @override
  bool shouldRepaint(_LanePainter old) =>
      old.shown != shown ||
      old.measured != measured ||
      old.marks != marks ||
      old.left.player != left.player ||
      old.left.ai != left.ai ||
      old.kind != kind ||
      old.aim != aim ||
      old.scatter != scatter;
}
