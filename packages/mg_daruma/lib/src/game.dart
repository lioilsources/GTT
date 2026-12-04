import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:mg_api/mg_api.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Below this many logical px of horizontal travel a release is not a strike (UI only).
const _minSwipePx = 12.0;

/// Animation lengths in ms (UI only): block flying out, tower falling, pause after a cleared tower.
const _knockMs = 380.0, _fallMs = 1100.0, _clearMs = 700.0;

const _lastWord = {
  DarumaLast.perfect: MessageKey.darumaPerfect,
  DarumaLast.good: MessageKey.darumaGood,
  DarumaLast.ok: MessageKey.darumaOk,
  DarumaLast.weak: MessageKey.darumaWeak,
  DarumaLast.strong: MessageKey.darumaStrong,
};

Color _blockColor(int w) => Color(
  w == 0
      ? Tokens.colorDarumaLight
      : w == 1
      ? Tokens.colorDarumaMedium
      : Tokens.colorDarumaHeavy,
);

/// Daruma otoshi (specs/minigames/daruma.md): swipe the bottom block out of the tower without
/// toppling it; three towers.
class DarumaGame implements Minigame {
  const DarumaGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.daruma]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.daruma;
    return MinigameShell(
      id: MinigameId.daruma,
      env: env,
      rules: const [MessageKey.darumaRules1, MessageKey.darumaRules2, MessageKey.darumaRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _DarumaBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _DarumaBody extends StatefulWidget {
  const _DarumaBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_DarumaBody> createState() => _DarumaBodyState();
}

enum _Anim { none, knock, fall, pause }

class _DarumaBodyState extends State<_DarumaBody> with SingleTickerProviderStateMixin {
  final DarumaRules _rules = DarumaRules();
  late final TuningMinigamesDaruma _tm = widget.env.tuning.minigames.daruma;
  late final DarumaConfig _cfg = DarumaConfig.fromTuning(_tm, widget.ctx.difficulty);
  late DarumaState _s = _rules.start(_cfg, widget.ctx.seed);
  late final Ticker _ticker = createTicker(_tick);
  final Toast _toast = Toast();

  /// The tower as drawn: the one before the strike while its animation runs.
  late List<int> _shown = _s.blocks;
  int _shownWob = 0;
  int _power = 0;
  int _dir = 1;
  double? _dragX;
  double _width = 1;

  /// Game time (ms, stops while paused) and the running animation.
  double _ms = 0;
  Duration _lastTick = Duration.zero;
  _Anim _anim = _Anim.none;
  double _animAt = 0;
  bool _pendingFall = false;
  bool _finished = false;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  bool get _busy => _anim != _Anim.none;

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = _timeout;
    _ticker.start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _status());
  }

  @override
  void dispose() {
    _ticker.dispose();
    _toast.dispose();
    super.dispose();
  }

  void _status() {
    if (mounted) widget.shell.status(t(MessageKey.scoreValue, {'score': _s.score}));
  }

  void _tick(Duration e) {
    final dt = (e - _lastTick).inMicroseconds / 1000;
    _lastTick = e;
    if (widget.shell.paused || _finished) return;
    setState(() => _ms += math.min(dt, 250));
    final since = _ms - _animAt;
    switch (_anim) {
      case _Anim.knock when since >= _knockMs:
        if (_pendingFall) {
          _startFall(knocked: true);
        } else {
          if (_shown.isNotEmpty) _shown = _shown.sublist(1);
          _afterTower();
        }
      case _Anim.fall when since >= _fallMs:
        _settle();
      case _Anim.pause when since >= _clearMs:
        _settle();
      default:
    }
  }

  void _startFall({required bool knocked}) {
    if (knocked && _shown.isNotEmpty) _shown = _shown.sublist(1);
    _anim = _Anim.fall;
    _animAt = _ms;
    _pendingFall = false;
    _toast.show(t(MessageKey.darumaToppled), ms: 900);
  }

  /// After a knock without a fall: pause on a cleared tower, else ready at once.
  void _afterTower() {
    if (_s.tower != _towerBefore) {
      _anim = _Anim.pause;
      _animAt = _ms;
      _toast.show(t(MessageKey.darumaCleared), ms: 900);
    } else {
      _settle();
    }
  }

  int _towerBefore = 1;

  void _settle() {
    setState(() {
      _anim = _Anim.none;
      _shown = _s.blocks;
      _shownWob = _s.wob;
    });
    final r = _rules.result(_s);
    if (r != null && !_finished) {
      _finished = true;
      widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
    }
  }

  void _strike(int power) {
    if (_busy || _s.over || _finished) return;
    final a = DarumaAction.strike(power);
    if (!_rules.legal(_s, a)) return;
    final before = _s;
    _towerBefore = before.tower;
    setState(() {
      _s = _rules.apply(_s, a);
      _shownWob = math.min(_s.wob, _cfg.wobMax);
    });
    _status();
    _toast.show(t(_lastWord[_s.last]!), ms: 700);
    final fell = _s.toppled > before.toppled;
    final knocked = _s.knocked > before.knocked;
    if (knocked) {
      _pendingFall = fell;
      _anim = _Anim.knock;
      _animAt = _ms;
    } else if (fell) {
      _startFall(knocked: false);
    } else {
      _settle();
    }
  }

  void _timeout() {
    if (_s.over || _finished) return;
    setState(() => _s = _rules.apply(_s, const DarumaAction.timeout()));
    _finished = true;
    final r = _rules.result(_s)!;
    widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
  }

  bool get _canDrag => !widget.shell.paused && !_busy && !_s.over && !_finished;

  void _panStart(DragStartDetails d) {
    if (!_canDrag) return;
    _dragX = d.localPosition.dx;
    _power = 0;
  }

  void _panUpdate(DragUpdateDetails d) {
    final x0 = _dragX;
    if (x0 == null) return;
    final dx = d.localPosition.dx - x0;
    setState(() {
      if (dx.abs() < _minSwipePx) {
        _power = 0;
        return;
      }
      _dir = dx > 0 ? 1 : -1;
      _power = darumaSwipePower(dx, _width, _tm.fullSwipe);
    });
  }

  void _panEnd(DragEndDetails _) {
    final p = _power;
    _dragX = null;
    setState(() => _power = 0);
    if (p < 1 || !_canDrag) return;
    _strike(p);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceSm),
      child: Column(
        children: [
          Text(
            _s.over ? '' : t(MessageKey.darumaTower, {'n': _s.tower, 'total': _cfg.towers}),
            style: const TextStyle(color: Color(Tokens.colorUiText)),
          ),
          const SizedBox(height: Tokens.spaceXs),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                _width = math.max(1, c.maxWidth);
                return Stack(
                  children: [
                    GestureDetector(
                      key: const ValueKey('daruma-field'),
                      behavior: HitTestBehavior.opaque,
                      onPanStart: _panStart,
                      onPanUpdate: _panUpdate,
                      onPanEnd: _panEnd,
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _TowerPainter(
                          cfg: _cfg,
                          blocks: _shown,
                          wob: _shownWob,
                          ms: _ms,
                          anim: _anim,
                          since: _ms - _animAt,
                          dir: _dir,
                          power: _power,
                          over: _s.over && !_busy,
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

class _TowerPainter extends CustomPainter {
  _TowerPainter({
    required this.cfg,
    required this.blocks,
    required this.wob,
    required this.ms,
    required this.anim,
    required this.since,
    required this.dir,
    required this.power,
    required this.over,
  });

  final DarumaConfig cfg;
  final List<int> blocks;
  final int wob, dir, power;
  final double ms, since;
  final _Anim anim;
  final bool over;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(Tokens.colorWorldDayPark));
    final table = h * 0.72;
    canvas.drawRect(Rect.fromLTRB(0, table, w, h), Paint()..color = const Color(Tokens.colorDarumaStall));
    final bw = math.min(w * 0.42, 190.0);
    final unit = math.min(h * 0.07, 46.0);
    double hgt(int wt) => unit * (1 + wt * 0.15);
    // Sway proportional to the wobble; a fall tips the tower over.
    var ang = (wob / math.max(1, cfg.wobMax)) * 0.12 * math.sin(ms / 160);
    if (anim == _Anim.fall) {
      final f = math.min(1.0, since / (_fallMs * 0.65));
      ang = dir * f * f * (math.pi / 2.2);
    }
    final knock = anim == _Anim.knock ? math.min(1.0, since / _knockMs) : 0.0;
    final ink = Paint()
      ..color = const Color(Tokens.colorDarumaInk)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.save();
    canvas.translate(w / 2, table);
    canvas.rotate(ang);
    var y = 0.0;
    final drop = blocks.isNotEmpty && anim == _Anim.knock ? hgt(blocks.first) * knock : 0.0;
    for (var i = 0; i < blocks.length; i++) {
      final bh = hgt(blocks[i]);
      var x = -bw / 2;
      if (i == 0 && anim == _Anim.knock) x += dir * w * knock;
      final rect = RRect.fromRectAndRadius(Rect.fromLTWH(x, -y - bh + (i > 0 ? drop : 0), bw, bh), const Radius.circular(6));
      canvas.drawRRect(rect, Paint()..color = _blockColor(blocks[i]));
      canvas.drawRRect(rect, ink);
      y += bh;
    }
    // Daruma head: a red body, a pale face and two eyes, drawn from shapes.
    final hr = bw * 0.45;
    final hc = Offset(0, -y - hr + drop);
    canvas.drawCircle(hc, hr, Paint()..color = const Color(Tokens.colorDarumaHead));
    canvas.drawCircle(hc, hr, ink);
    canvas.drawOval(
      Rect.fromCenter(center: hc + Offset(0, hr * 0.08), width: hr * 1.1, height: hr * 0.96),
      Paint()..color = const Color(Tokens.colorDarumaFace),
    );
    final eye = Paint()..color = const Color(Tokens.colorDarumaInk);
    canvas.drawCircle(hc + Offset(-hr * 0.22, 0), hr * 0.1, eye);
    canvas.drawCircle(hc + Offset(hr * 0.22, 0), hr * 0.1, eye);
    canvas.restore();
    if (over) return;
    // Mallet beside the bottom block, on the side the swipe comes from.
    final by = table - hgt(blocks.isEmpty ? 0 : blocks.first) / 2;
    final reach = power > 0 ? power / 100 * w * 0.08 : 0.0;
    final mx = w / 2 - dir * (bw / 2 + 28 - reach);
    final mallet = Paint()..color = const Color(Tokens.colorDarumaMallet);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(mx, by), width: 28, height: 32), const Radius.circular(5)),
      mallet,
    );
    canvas.drawRect(Rect.fromLTWH(mx - 3, by + 16, 6, h * 0.12), mallet);
    if (blocks.isEmpty) return;
    // Power meter with the ideal mark for the bottom block.
    final mw = math.min(w * 0.7, 300.0), mh = 12.0, mx0 = (w - mw) / 2, my = h - mh - 14;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(mx0, my, mw, mh), const Radius.circular(6)),
      Paint()..color = const Color(Tokens.colorDarumaMeter),
    );
    if (power > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(mx0, my, mw * power / 100, mh), const Radius.circular(6)),
        Paint()..color = _blockColor(blocks.first),
      );
    }
    final ideal = cfg.idealPower[blocks.first];
    canvas.drawRect(
      Rect.fromLTWH(mx0 + mw * ideal / 100 - 2, my - 6, 4, mh + 12),
      Paint()..color = const Color(Tokens.colorDarumaIdeal),
    );
  }

  @override
  bool shouldRepaint(_TowerPainter old) => true;
}
