import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_kulicky/mg_kulicky.dart' show BoardMap, DuelFrame, DuelTimer, drawGuide, duelMinSwipePx;
import 'package:mg_nohejbal/mg_nohejbal.dart' show CourtLayout, NohejbalShot;
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

const _tween = Duration(milliseconds: 520);
const _show = Duration(milliseconds: 850);
const _aiDelay = Duration(milliseconds: 650);

/// Futevôlei (specs/minigames/futevolei.md): beach footvolley on the nohejbal court. Board cm, y up:
/// the rival's half y ∈ [0, depth] at the top, the player's y ∈ [−depth, 0] below (same as web).
class FutevoleiGame implements Minigame {
  const FutevoleiGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.futevolei]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.futevolei;
    return MinigameShell(
      id: MinigameId.futevolei,
      env: env,
      rules: const [MessageKey.futevoleiRules1, MessageKey.futevoleiRules2, MessageKey.futevoleiRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _FutevoleiBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _FutevoleiBody extends StatefulWidget {
  const _FutevoleiBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_FutevoleiBody> createState() => _FutevoleiBodyState();
}

class _FutevoleiBodyState extends State<_FutevoleiBody> with SingleTickerProviderStateMixin {
  final FutevoleiRules _rules = FutevoleiRules();
  final DuelTimer _timer = DuelTimer();
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final FutevoleiConfig _cfg = FutevoleiConfig.fromTuning(widget.env.tuning.minigames.futevolei);
  late final int _level = widget.ctx.difficulty;
  late FutevoleiState _s = _rules.start(_cfg, widget.ctx.seed);
  late final AnimationController _fly = AnimationController(vsync: this, duration: _tween);
  late Offset _me = Offset(0, -_cfg.homeY.toDouble()), _rival = Offset(0, _cfg.homeY.toDouble());
  late Offset _ball = _me;
  double _lift = 0;
  Offset? _mark;
  bool _busy = false;
  String _note = '';
  bool _flash = false;
  Offset? _dragStart;
  Offset _drag = Offset.zero;

  double get _mmPerPx => widget.env.tuning.minigames.futevolei.flickMmPerPx;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = _timeout;
    WidgetsBinding.instance.addPostFrameCallback((_) => _status());
  }

  @override
  void dispose() {
    _fly.dispose();
    _timer.cancel();
    super.dispose();
  }

  void _status() {
    if (mounted) widget.shell.status(t(MessageKey.futevoleiScore, {'player': _s.playerPts, 'ai': _s.aiPts}));
  }

  bool get _blocked => widget.shell.paused || _s.over || _busy || _s.turn != 'player';

  void _panStart(DragStartDetails d) {
    if (_blocked) return;
    setState(() {
      _dragStart = d.localPosition;
      _drag = Offset.zero;
    });
  }

  void _panUpdate(DragUpdateDetails d) {
    final start = _dragStart;
    if (start != null) setState(() => _drag = d.localPosition - start);
  }

  void _panEnd(DragEndDetails _) {
    if (_dragStart == null) return;
    final swipe = _drag;
    setState(() => _dragStart = null);
    if (_blocked || swipe.dy > -duelMinSwipePx) return;
    final aim = CourtLayout.aim(swipe.dx, swipe.dy, _mmPerPx);
    _play(FutevoleiAction(aim.x, aim.y, _level));
  }

  void _home() {
    _me = Offset(_s.px.toDouble(), -_s.py.toDouble());
    _rival = Offset(_s.ax.toDouble(), _s.ay.toDouble());
    _ball = _s.turn == 'player' ? _me : _rival;
  }

  /// Applies one hit and animates the ball and the receiver (back towards the centre, or to the ball).
  void _play(FutevoleiAction a) {
    final before = _s;
    setState(() {
      _s = _rules.apply(_s, a);
      _busy = true;
      _mark = null;
      _note = '';
      _flash = false;
    });
    _status();
    final shot = _s.lastShot;
    final toRival = shot.by == 'player';
    final target = Offset(shot.x.toDouble(), (toRival ? shot.y : -shot.y).toDouble());
    final rv = toRival
        ? futevoleiRecover(_cfg, before.ax, before.ay, _cfg.aiRecover[_level - 1])
        : futevoleiRecover(_cfg, before.px, before.py, _cfg.recover);
    final runTo = shot.reached ? target : Offset(rv.x.toDouble(), (toRival ? rv.y : -rv.y).toDouble());
    final ball0 = _ball, runner0 = toRival ? _rival : _me;
    void tick() {
      final k = Curves.easeOut.transform(_fly.value);
      setState(() {
        _ball = Offset.lerp(ball0, target, k)!;
        _lift = math.sin(math.pi * _fly.value);
        final r = Offset.lerp(runner0, runTo, k)!;
        toRival ? _rival = r : _me = r;
      });
    }

    void status(AnimationStatus st) {
      if (st != AnimationStatus.completed) return;
      _fly
        ..removeListener(tick)
        ..removeStatusListener(status);
      if (mounted) _landed(before, shot, target);
    }

    _fly
      ..addListener(tick)
      ..addStatusListener(status)
      ..forward(from: 0);
  }

  void _landed(FutevoleiState before, NohejbalShot shot, Offset target) {
    setState(() {
      _mark = target;
      _lift = 0;
    });
    if (shot.reached) {
      if (_s.turn == 'ai') {
        _timer.later(_aiDelay, () => widget.shell.paused, _rivalShot);
      } else {
        setState(() => _busy = false);
      }
      return;
    }
    final won = _s.playerPts > before.playerPts;
    setState(() {
      _note = t(won ? MessageKey.roundWon : MessageKey.roundLost);
      _flash = won;
    });
    _timer.later(_show, () => widget.shell.paused, () {
      if (!mounted) return;
      final r = _rules.result(_s);
      if (r != null) {
        widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
        return;
      }
      setState(() {
        _flash = false;
        _mark = null;
        _home();
      });
      if (_s.turn == 'ai') {
        _timer.later(_aiDelay, () => widget.shell.paused, _rivalShot);
      } else {
        setState(() => _busy = false);
      }
    });
  }

  void _rivalShot() {
    if (!mounted || _s.over) return;
    _play(_rules.aiAction(_s, _level, _ai));
  }

  void _timeout() {
    if (_s.over) return;
    _timer.cancel();
    _fly.stop();
    setState(() => _s = _rules.apply(_s, const FutevoleiAction.timeout()));
    _status();
    final r = _rules.result(_s)!;
    widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
  }

  @override
  Widget build(BuildContext context) {
    final aim = _dragStart != null && _drag.dy < -duelMinSwipePx ? CourtLayout.aim(_drag.dx, _drag.dy, _mmPerPx) : null;
    final turn = t(_s.turn == 'player' ? MessageKey.yourTurn : MessageKey.opponentTurn);
    // Reach circles where each side will stand when the next ball comes (only between hits).
    final rv = futevoleiRecover(_cfg, _s.ax, _s.ay, _cfg.aiRecover[_level - 1]);
    final pv = futevoleiRecover(_cfg, _s.px, _s.py, _cfg.recover);
    final idle = !_busy && !_s.over;
    return DuelFrame(
      info: _s.over ? '' : (_s.rally == 0 ? '$turn · ${t(MessageKey.futevoleiServe)}' : turn),
      note: _note,
      flash: _flash,
      board: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: _panStart,
        onPanUpdate: _panUpdate,
        onPanEnd: _panEnd,
        child: CustomPaint(
          size: Size.infinite,
          painter: _BeachPainter(
            cfg: _cfg,
            me: _me,
            rival: _rival,
            ball: _ball,
            lift: _lift,
            mark: _mark,
            guide: aim == null ? null : Offset(aim.x.toDouble(), aim.y.toDouble()),
            rivalReach: idle && _s.turn == 'player'
                ? (Offset(rv.x.toDouble(), rv.y.toDouble()), futevoleiReach(_cfg, 'ai', _level, _s.rally).toDouble())
                : null,
            myReach: idle && _s.turn == 'ai'
                ? (
                    Offset(pv.x.toDouble(), -pv.y.toDouble()),
                    futevoleiReach(_cfg, 'player', _level, _s.rally).toDouble(),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

/// Sand, sea beyond the rival's end, court lines, net, reach circles, players and the ball.
class _BeachPainter extends CustomPainter {
  _BeachPainter({
    required this.cfg,
    required this.me,
    required this.rival,
    required this.ball,
    required this.lift,
    required this.mark,
    required this.guide,
    required this.rivalReach,
    required this.myReach,
  });

  final FutevoleiConfig cfg;
  final Offset me, rival, ball;
  final double lift;
  final Offset? mark, guide;
  final (Offset, double)? rivalReach, myReach;

  @override
  void paint(Canvas canvas, Size size) {
    final pad = ([...cfg.scatter, ...cfg.aiScatter].reduce(math.max) + cfg.serveExtra).toDouble();
    final hw = cfg.halfWidth.toDouble(), d = cfg.depth.toDouble();
    final w = hw + pad, dd = d + pad;
    final m = BoardMap(size, -w, dd, 2 * w, 2 * dd);
    final k = m.k;
    Offset p(Offset o) => m.p(o.dx, o.dy);
    final manR = hw * 0.1, ballR = hw * 0.05;
    canvas.drawRect(Rect.fromPoints(m.p(-w, dd), m.p(w, -dd)), Paint()..color = const Color(Tokens.colorFutevoleiSand));
    canvas.drawRect(
      Rect.fromPoints(m.p(-w, dd), m.p(w, dd - pad * 0.55)),
      Paint()..color = const Color(Tokens.colorFutevoleiSea),
    );
    canvas.drawLine(
      m.p(-w, dd - pad * 0.55),
      m.p(w, dd - pad * 0.55),
      Paint()
        ..color = const Color(Tokens.colorFutevoleiFoam)
        ..strokeWidth = 14 * k,
    );
    final print = Paint()..color = const Color(Tokens.colorFutevoleiSandShade);
    for (var i = 0; i < 14; i++) {
      final fx = ((i * 337) % (2 * hw)) - hw, fy = ((i * 211) % (2 * d)) - d;
      canvas.drawOval(Rect.fromCenter(center: m.p(fx, -fy), width: ballR * k, height: ballR * 1.6 * k), print);
    }
    canvas.drawRect(
      Rect.fromPoints(m.p(-hw, d), m.p(hw, -d)),
      Paint()
        ..color = const Color(Tokens.colorFutevoleiLine)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10 * k,
    );
    canvas.drawLine(
      m.p(-w, 0),
      m.p(w, 0),
      Paint()
        ..color = const Color(Tokens.colorFutevoleiNet)
        ..strokeWidth = 12 * k,
    );
    final reach = Paint()
      ..color = const Color(Tokens.colorFutevoleiReach).withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * k;
    for (final r in [rivalReach, myReach]) {
      if (r != null) canvas.drawCircle(p(r.$1), r.$2 * k, reach);
    }
    final g = guide;
    if (g != null) drawGuide(canvas, p(me), p(g), k);
    final mk = mark;
    if (mk != null) {
      canvas.drawCircle(p(mk), ballR * 0.6 * k, Paint()..color = const Color(Tokens.colorUiControlBrake));
    }
    final skin = Paint()
      ..color = const Color(Tokens.colorFutevoleiSkin)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12 * k;
    canvas
      ..drawCircle(p(me), manR * k, Paint()..color = const Color(Tokens.colorFutevoleiPlayer))
      ..drawCircle(p(me), manR * k, skin)
      ..drawCircle(p(rival), manR * k, Paint()..color = const Color(Tokens.colorFutevoleiRival))
      ..drawCircle(p(rival), manR * k, skin);
    final br = ballR * (1 + 0.6 * lift) * k;
    canvas
      ..drawCircle(p(ball), br, Paint()..color = const Color(Tokens.colorFutevoleiBall))
      ..drawCircle(
        p(ball),
        br,
        Paint()
          ..color = const Color(Tokens.colorFutevoleiLine)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * k,
      );
  }

  @override
  bool shouldRepaint(_BeachPainter old) =>
      old.me != me ||
      old.rival != rival ||
      old.ball != ball ||
      old.lift != lift ||
      old.mark != mark ||
      old.guide != guide ||
      old.rivalReach != rivalReach ||
      old.myReach != myReach;
}
