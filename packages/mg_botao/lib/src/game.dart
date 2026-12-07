import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Board margin drawn around the pitch (u).
const _rim = 4000;

/// Fictional team colours (plan X12: no real club colours), as on web: orange at the bottom,
/// violet at the top.
const _teamPlayer = 5, _teamAi = 6, _ballColor = 0;

/// Knoflíkový fotbal (specs/minigames/botao.md): press one of your buttons and drag to flick it;
/// the NPC flicks after `ai_think_s`.
class BotaoGame implements Minigame {
  const BotaoGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.botao]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.botao;
    return MinigameShell(
      id: MinigameId.botao,
      env: env,
      rules: const [MessageKey.botaoRules1, MessageKey.botaoRules2, MessageKey.botaoRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _BotaoBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _BotaoBody extends StatefulWidget {
  const _BotaoBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_BotaoBody> createState() => _BotaoBodyState();
}

typedef _Aim = ({int x, int y, int power});
typedef _Shown = ({Pt ball, List<Pt> player, List<Pt> ai});

class _BotaoBodyState extends State<_BotaoBody> with TickerProviderStateMixin {
  final BotaoRules _rules = BotaoRules();
  late final TuningMinigamesBotao _tm = widget.env.tuning.minigames.botao;
  late final BotaoConfig _cfg = BotaoConfig.fromTuning(_tm);
  late BotaoState _s = _rules.start(_cfg);
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final FramePlayback _playback = FramePlayback(this, () => widget.shell.paused);
  late final PausableTimer _timer = PausableTimer(() => widget.shell.paused);
  final Toast _toast = Toast();
  late _Shown _shown = _of(_s);
  bool _busy = false;
  int _picked = -1;
  _Aim? _aim;
  Offset? _dragStart;
  Size _size = Size.zero;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  static _Shown _of(BotaoState s) => (ball: s.ball, player: s.player, ai: s.ai);

  WorldView get _view => WorldView.fit(
    _size,
    -_rim.toDouble(),
    -_rim.toDouble(),
    _cfg.w + _rim.toDouble(),
    _cfg.h + _rim.toDouble(),
    pad: 8,
  );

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
      '${t(MessageKey.botaoScore, {'player': _s.playerGoals, 'ai': _s.aiGoals})} · '
      '${t(MessageKey.botaoFlicks, {'n': _s.flicks, 'total': _cfg.maxFlicks})}',
    );
  }

  bool get _canAim => !widget.shell.paused && !_busy && !_s.over && _s.turn == 'player';

  /// Own button nearest to [p] (screen), within 1.5 × its radius.
  int _pick(Offset p) {
    final v = _view;
    final wx = v.x0 + (p.dx - v.ox) / v.k, wy = v.y1 - (p.dy - v.oy) / v.k;
    var best = -1;
    var bd = math.pow(1.5 * _cfg.buttonR, 2).toDouble();
    for (var i = 0; i < _s.player.length; i++) {
      final b = _s.player[i];
      final d = math.pow(b.x - wx, 2) + math.pow(b.y - wy, 2);
      if (d <= bd) {
        bd = d.toDouble();
        best = i;
      }
    }
    return best;
  }

  void _panStart(DragStartDetails d) {
    if (!_canAim) return;
    final b = _pick(d.localPosition);
    if (b < 0) return;
    _picked = b;
    _dragStart = d.localPosition;
    _panTo(d.localPosition);
  }

  void _panUpdate(DragUpdateDetails d) {
    if (_dragStart != null) _panTo(d.localPosition);
  }

  void _panTo(Offset p) {
    final d = p - _dragStart!;
    final k = _view.k;
    final me = _s.player[_picked];
    final power = dragPower(d.dx, d.dy, math.min(_size.width, _size.height) * 0.45);
    final ax = me.x + (d.dx / k).round(), ay = me.y + (-d.dy / k).round();
    setState(() => _aim = power > 0 && (ax != me.x || ay != me.y) ? (x: ax, y: ay, power: power) : null);
  }

  void _panEnd(DragEndDetails _) {
    final a = _aim, b = _picked;
    _dragStart = null;
    setState(() {
      _aim = null;
      if (a == null) _picked = -1;
    });
    if (a == null || b < 0 || !_canAim) return;
    _play(BotaoAction.flick('player', b, a.x, a.y, a.power));
  }

  /// Animates a flick from the recorded steps, then applies it through the rules.
  void _play(BotaoAction a) {
    setState(() {
      _busy = true;
      _aim = null;
      _picked = -1;
    });
    final n = _cfg.teamSize;
    final frames = <_Shown>[];
    var k = 0;
    simulateFlick(
      _cfg,
      _s,
      a.by,
      a.b,
      a.x,
      a.y,
      a.power,
      onStep: (bodies) {
        if (++k % _tm.stepsPerFrame != 0) return;
        Pt at(int i) => Pt(bodies[i].x, bodies[i].y);
        frames.add((
          ball: at(0),
          player: [for (var i = 0; i < n; i++) at(1 + i)],
          ai: [for (var i = 0; i < n; i++) at(1 + n + i)],
        ));
      },
    );
    _playback.play<_Shown>(frames, (f) => setState(() => _shown = f), () {
      if (!mounted) return;
      setState(() {
        _s = _rules.apply(_s, a);
        _shown = _of(_s);
      });
      _status();
      if (_s.last.goal != '') _toast.show(t(MessageKey.botaoGoal));
      final r = _rules.result(_s);
      if (r != null) {
        widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
        return;
      }
      if (_s.turn == 'ai') {
        _timer.later(Duration(milliseconds: (_tm.aiThinkS * 1000).round()), () {
          if (mounted && !_s.over) _play(_rules.aiAction(_s, widget.ctx.difficulty, _ai));
        });
      } else {
        setState(() => _busy = false);
      }
    });
  }

  void _timeout() {
    if (_s.over) return;
    _playback.cancel();
    _timer.cancel();
    setState(() => _s = _rules.apply(_s, const BotaoAction.timeout()));
    final r = _rules.result(_s)!;
    widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
  }

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(color: Color(Tokens.colorUiTextMuted));
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceSm),
      child: Column(
        children: [
          Text(_s.over ? '' : t(_s.turn == 'player' ? MessageKey.yourTurn : MessageKey.opponentTurn), style: muted),
          const SizedBox(height: Tokens.spaceXs),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                _size = c.biggest;
                return Stack(
                  children: [
                    GestureDetector(
                      key: const ValueKey('pitch'),
                      behavior: HitTestBehavior.opaque,
                      onPanStart: _panStart,
                      onPanUpdate: _panUpdate,
                      onPanEnd: _panEnd,
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _PitchPainter(
                          cfg: _cfg,
                          shown: _shown,
                          picked: _busy ? -1 : _picked,
                          aim: _busy ? null : _aim,
                        ),
                      ),
                    ),
                    ToastView(toast: _toast),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: Tokens.spaceXs),
          PowerBar(power: _aim?.power ?? 0),
        ],
      ),
    );
  }
}

/// Pitch, goals, aim guide, buttons and the ball (same look as the web client).
class _PitchPainter extends CustomPainter {
  _PitchPainter({required this.cfg, required this.shown, required this.picked, required this.aim});

  final BotaoConfig cfg;
  final _Shown shown;
  final int picked;
  final _Aim? aim;

  @override
  void paint(Canvas canvas, Size size) {
    final w = cfg.w.toDouble(), h = cfg.h.toDouble();
    final v = WorldView.fit(size, -_rim.toDouble(), -_rim.toDouble(), w + _rim, h + _rim, pad: 8);
    final k = v.k;
    final mid = w / 2, gh = cfg.goalHalf.toDouble();
    canvas.drawRect(
      Rect.fromPoints(v.p(-_rim, h + _rim), v.p(w + _rim, -_rim)),
      Paint()..color = const Color(Tokens.colorCarDetailLimoPillar),
    );
    canvas.drawRect(Rect.fromPoints(v.p(0, h), v.p(w, 0)), Paint()..color = const Color(Tokens.colorGreenGrass));
    final line = Paint()
      ..color = const Color(Tokens.colorWorldDayMarking)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, 250 * k);
    canvas.drawRect(Rect.fromPoints(v.p(0, h), v.p(w, 0)), line);
    canvas.drawLine(v.p(0, h / 2), v.p(w, h / 2), line);
    canvas.drawCircle(v.p(mid, h / 2), 8000 * k, line);
    final dark = Paint()..color = const Color(Tokens.colorUiLabelShadow);
    final post = Paint()..color = const Color(Tokens.colorWorldDayMarking);
    for (final (y0, dir) in [(0.0, 1.0), (h, -1.0)]) {
      // Penalty box and the goal mouth (its corners are the posts).
      final bw = 2 * gh + 12000, bd = 11000.0;
      canvas.drawRect(Rect.fromPoints(v.p(mid - bw / 2, y0), v.p(mid + bw / 2, y0 + dir * bd)), line);
      canvas.drawRect(Rect.fromPoints(v.p(mid - gh, y0), v.p(mid + gh, y0 - dir * _rim * 0.6)), dark);
      canvas.drawCircle(v.p(mid - gh, y0), 300 * k, post);
      canvas.drawCircle(v.p(mid + gh, y0), 300 * k, post);
    }
    final a = aim;
    if (a != null && picked >= 0) {
      final me = shown.player[picked];
      final dx = (a.x - me.x).toDouble(), dy = (a.y - me.y).toDouble();
      final l = math.max(math.sqrt(dx * dx + dy * dy), 1.0);
      final len = (cfg.buttonR * 2 + a.power * 300) * k;
      final from = v.p(me.x, me.y);
      dashedLine(
        canvas,
        from,
        from + Offset(dx / l, -dy / l) * len,
        Paint()
          ..color = const Color(Tokens.colorWorldDayMarking)
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }
    final shadow = Paint()
      ..color = const Color(Tokens.colorUiLabelShadow)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    void button(Pt p, int color, bool hot) {
      final c = v.p(p.x, p.y);
      final r = math.max(cfg.buttonR * k, 0.5);
      final fill = Paint()..color = Color(Tokens.colorGaragePaints[color]);
      canvas.drawCircle(c, r, fill);
      canvas.drawCircle(
        c,
        r,
        hot
            ? (Paint()
                ..color = const Color(Tokens.colorWorldDayMarking)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 3)
            : shadow,
      );
      canvas.drawCircle(c, r * 0.55, shadow);
    }

    for (final p in shown.ai) {
      button(p, _teamAi, false);
    }
    for (var i = 0; i < shown.player.length; i++) {
      button(shown.player[i], _teamPlayer, i == picked);
    }
    final bc = v.p(shown.ball.x, shown.ball.y);
    canvas.drawCircle(bc, math.max(cfg.ballR * k, 0.5), Paint()..color = Color(Tokens.colorGaragePaints[_ballColor]));
    canvas.drawCircle(bc, math.max(cfg.ballR * k, 0.5), shadow);
  }

  @override
  bool shouldRepaint(_PitchPainter old) => old.shown != shown || old.aim != aim || old.picked != picked;
}
