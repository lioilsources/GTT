import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_physics/mg_physics.dart' show aimR;
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Wooden frame drawn around the playing surface (u).
const _frame = 60000;

/// A striker on the board: its centre and whether it is still there (it may drop into a pocket).
typedef _Striker = ({int x, int y, bool on});

/// Carrom (specs/minigames/carrom.md): slide the striker along the baseline, turn the aim over the
/// board, pull the power bar to shoot; the NPC plays its shots after `ai_think_s`.
class CarromGame implements Minigame {
  const CarromGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.carrom]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) => MinigameShell(
    id: MinigameId.carrom,
    env: env,
    rules: const [MessageKey.carromRules1, MessageKey.carromRules2, MessageKey.carromRules3],
    timeCapS: env.tuning.minigames.carrom.timeCapS,
    onFinish: onFinish,
    body: (context, shell, hooks) => _CarromBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
  );
}

class _CarromBody extends StatefulWidget {
  const _CarromBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_CarromBody> createState() => _CarromBodyState();
}

class _CarromBodyState extends State<_CarromBody> with TickerProviderStateMixin {
  final CarromRules _rules = CarromRules();
  late final TuningMinigamesCarrom _tm = widget.env.tuning.minigames.carrom;
  late final CarromConfig _cfg = CarromConfig.fromTuning(_tm);
  late CarromState _s = _rules.start(_cfg);
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final FramePlayback _playback = FramePlayback(this, () => widget.shell.paused);
  late final PausableTimer _timer = PausableTimer(() => widget.shell.paused);
  final Toast _toast = Toast();
  late List<Coin> _shown = _s.coins;
  late _Striker _striker = (x: defaultPlace(_cfg, _s.coins, 'player'), y: _cfg.baseY, on: true);
  bool _busy = false;

  /// Aim direction in the world (radians), kept between drags.
  double _angle = math.pi / 2;
  int _power = 0;
  double _pull = 0;

  /// Sliding the striker along the baseline (else turning the aim).
  bool _sliding = false;
  Offset _last = Offset.zero;
  Size _size = Size.zero;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  WorldView get _view => _fit(_cfg, _size);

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
    if (!mounted) return;
    widget.shell.status(
      t(MessageKey.carromScore, {
        'player': coinsPerSide - coinsLeft(_s.coins, 'player'),
        'ai': coinsPerSide - coinsLeft(_s.coins, 'ai'),
      }),
    );
  }

  bool get _myTurn => !_busy && !_s.over && _s.turn == 'player';
  bool get _canPlay => _myTurn && !widget.shell.paused;

  Offset get _st => Offset(_striker.x.toDouble(), _striker.y.toDouble());

  /// Aims at the nearest coin to pocket, so the guide starts somewhere useful.
  void _aimNearest() {
    var best = double.infinity;
    for (final i in _rules.targets(_s)) {
      final d = Offset(_s.coins[i].x.toDouble(), _s.coins[i].y.toDouble()) - _st;
      if (d.distance < best) {
        best = d.distance;
        _angle = d.direction;
      }
    }
  }

  Offset _world(Offset local) {
    final w = _view.toWorld(local);
    return Offset(w.x, w.y);
  }

  bool _nearStriker(Offset world, double r) => (world - _st).distance < r * _cfg.strikerR;

  void _tap(TapUpDetails d) {
    if (!_canPlay) return;
    final p = _world(d.localPosition);
    if (!_nearStriker(p, 1)) setState(() => _angle = (p - _st).direction);
  }

  void _panStart(DragStartDetails d) {
    _last = _world(d.localPosition);
    _sliding =
        _canPlay &&
        (_last.dy - _cfg.baseY).abs() < 2.2 * _cfg.strikerR &&
        (_last.dx - _cfg.mid).abs() < _cfg.baseHalf + 2 * _cfg.strikerR;
  }

  void _panUpdate(DragUpdateDetails d) {
    if (!_canPlay) return;
    final p = _world(d.localPosition);
    if (_sliding) {
      final x = p.dx.round().clamp(_cfg.mid - _cfg.baseHalf, _cfg.mid + _cfg.baseHalf);
      if (canPlace(_cfg, _s.coins, 'player', x)) setState(() => _striker = (x: x, y: _cfg.baseY, on: true));
    } else if (!_nearStriker(p, 2) && !_nearStriker(_last, 2)) {
      setState(() => _angle += (p - _st).direction - (_last - _st).direction);
    }
    _last = p;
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
    final x = _striker.x + (math.cos(_angle) * aimR).round(), y = _striker.y + (math.sin(_angle) * aimR).round();
    _play(CarromAction.shot('player', _striker.x, x, y, p));
  }

  void _placeFor(String side) => _striker = (x: defaultPlace(_cfg, _s.coins, side), y: _cfg.baseOf(side), on: true);

  /// Animates a shot from the recorded steps, then applies it through the rules.
  void _play(CarromAction a) {
    setState(() {
      _busy = true;
      _striker = (x: a.sx, y: _cfg.baseOf(a.by), on: true);
    });
    final frames = <(List<Coin>, _Striker)>[];
    var n = 0;
    simulateShot(
      _cfg,
      _s.coins,
      a.by,
      a.sx,
      a.x,
      a.y,
      a.power,
      onStep: (bodies) {
        if (++n % _tm.stepsPerFrame == 0) {
          frames.add((
            [for (final b in bodies.skip(1)) Coin(b.x, b.y, b.on)],
            (x: bodies[0].x, y: bodies[0].y, on: bodies[0].on),
          ));
        }
      },
    );
    _playback.play<(List<Coin>, _Striker)>(
      frames,
      (f) => setState(() {
        _shown = f.$1;
        _striker = f.$2;
      }),
      () {
        if (!mounted) return;
        final before = _s.queen;
        setState(() {
          _s = _rules.apply(_s, a);
          _shown = _s.coins;
        });
        _status();
        final last = _s.last;
        if (last.foul) {
          _toast.show(t(a.by == 'player' ? MessageKey.carromFoulPlayer : MessageKey.carromFoulAi));
        } else if (_s.queen == a.by && before != a.by) {
          _toast.show(t(MessageKey.carromCovered));
        } else if (before == 'pending' && _s.queen == '') {
          _toast.show(t(MessageKey.carromQueenBack));
        } else if (last.pots.isNotEmpty) {
          _toast.show('+${last.pots.where((i) => ownerOf(i) == a.by).length}');
        }
        if (_s.over) return _finish();
        setState(() => _placeFor(_s.turn));
        if (_s.turn == 'ai') {
          _timer.later(Duration(milliseconds: (_tm.aiThinkS * 1000).round()), () {
            if (!mounted || _s.over) return;
            final next = _rules.aiAction(_s, widget.ctx.difficulty, _ai);
            setState(() => _striker = (x: next.sx, y: _cfg.baseOf('ai'), on: true));
            _timer.later(const Duration(milliseconds: 350), () {
              if (mounted && !_s.over) _play(next);
            });
          });
        } else {
          setState(() {
            _busy = false;
            _aimNearest();
          });
        }
      },
    );
  }

  void _finish() {
    final r = _rules.result(_s)!;
    widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
  }

  void _timeout() {
    if (_s.over) return;
    _playback.cancel();
    _timer.cancel();
    setState(() => _s = _rules.apply(_s, const CarromAction.timeout()));
    _finish();
  }

  String get _info {
    if (_s.over) return '';
    final who = _s.turn != 'player'
        ? MessageKey.opponentTurn
        : _busy
        ? MessageKey.yourTurn
        : MessageKey.carromPlace;
    final queen = switch (_s.queen) {
      'pending' => MessageKey.carromQueenPending,
      'player' => MessageKey.carromQueenPlayer,
      'ai' => MessageKey.carromQueenAi,
      _ => MessageKey.carromQueenBoard,
    };
    return '${t(who)} · ${t(queen)}';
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
              key: const ValueKey('board'),
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onTapUp: _tap,
              onPanStart: _panStart,
              onPanUpdate: _panUpdate,
              onPanEnd: (_) => _sliding = false,
              child: ClipRect(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _BoardPainter(
                    cfg: _cfg,
                    coins: _shown,
                    striker: _striker,
                    targets: _myTurn ? _rules.targets(_s) : const [],
                    aiming: _myTurn,
                    angle: _angle,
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
      hint: t(MessageKey.carromPower),
      onPull: _pullBy,
      onRelease: _release,
    ),
  );
}

/// The power bar: pulled to the right to load the flick, let go to shoot, back to the left to cancel.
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

WorldView _fit(CarromConfig c, Size size) =>
    WorldView.fit(size, -_frame.toDouble(), -_frame.toDouble(), (c.board + _frame).toDouble(), (c.board + _frame).toDouble(), pad: 2);

/// Board, baselines, guide, coins and the striker (same look as the web client).
class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.cfg,
    required this.coins,
    required this.striker,
    required this.targets,
    required this.aiming,
    required this.angle,
  });

  final CarromConfig cfg;
  final List<Coin> coins;
  final _Striker striker;
  final List<int> targets;
  final bool aiming;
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
    _board(canvas, v);
    if (aiming) {
      final line = _stroke(Tokens.colorCarromGuide, 1.5);
      final g = _guide(Offset(math.cos(angle), math.sin(angle)));
      final e = v.p(g.at.dx, g.at.dy);
      dashedLine(canvas, v.p(striker.x, striker.y), e, line);
      canvas.drawCircle(e, cfg.strikerR * k, line);
      if (g.hit >= 0) {
        final b = Offset(coins[g.hit].x.toDouble(), coins[g.hit].y.toDouble());
        final d = b - g.at;
        final end = b + d / math.max(d.distance, 1) * (cfg.coinR * 9.0);
        canvas.drawLine(v.p(b.dx, b.dy), v.p(end.dx, end.dy), line);
      }
    }
    for (var i = 0; i < coins.length; i++) {
      if (coins[i].on) _coin(canvas, v, i, targets.contains(i));
    }
    if (striker.on) _drawStriker(canvas, v);
  }

  /// Rotates a point of the bottom side around the centre onto side [side] (0 bottom, 1 right, 2 top, 3 left).
  Offset _side(WorldView v, int side, num x, num y) {
    final m = cfg.mid, dx = x - m, dy = y - m;
    final rx = switch (side) {
      0 => dx,
      1 => -dy,
      2 => -dx,
      _ => dy,
    };
    final ry = switch (side) {
      0 => dy,
      1 => dx,
      2 => -dy,
      _ => -dx,
    };
    return v.p(m + rx, m + ry);
  }

  void _board(Canvas canvas, WorldView v) {
    final b = cfg.board, k = v.k, m = cfg.mid;
    final outer = Rect.fromPoints(v.p(-_frame, b + _frame), v.p(b + _frame, -_frame));
    canvas.drawRect(outer, _fill(Tokens.colorCarromFrame));
    canvas.drawRect(outer, _stroke(Tokens.colorCarromFrameEdge, 2));
    canvas.drawRect(Rect.fromPoints(v.p(0, b), v.p(b, 0)), _fill(Tokens.colorCarromBoard));
    final line = _stroke(Tokens.colorCarromLine, 1);
    final bh = cfg.baseHalf, by = cfg.baseY, w = cfg.strikerR;
    for (var side = 0; side < 4; side++) {
      for (final y in [by - w, by + w]) {
        canvas.drawLine(_side(v, side, m - bh, y), _side(v, side, m + bh, y), line);
      }
      for (final e in const [-1, 1]) {
        final o = _side(v, side, m + e * bh, by);
        canvas.drawCircle(o, w * k, _fill(Tokens.colorCarromLineRed));
        canvas.drawCircle(o, w * k, line);
      }
    }
    canvas.drawCircle(v.p(m, m), 85000 * k, line);
    canvas.drawCircle(v.p(m, m), 16000 * k, _stroke(Tokens.colorCarromLineRed, 1));
    for (final (ex, ey) in const [(-1, -1), (1, -1), (-1, 1), (1, 1)]) {
      canvas.drawLine(v.p(m + ex * 130000, m + ey * 130000), v.p(m + ex * 270000, m + ey * 270000), line);
    }
    if (aiming) {
      canvas.drawRect(Rect.fromPoints(v.p(m - bh, by + w), v.p(m + bh, by - w)), _fill(Tokens.colorCarromZone));
    }
    for (var p = 0; p < 4; p++) {
      final pk = cfg.pocket(p);
      canvas.drawCircle(v.p(pk.x, pk.y), pk.r * k, _fill(Tokens.colorCarromPocket));
    }
  }

  void _coin(Canvas canvas, WorldView v, int i, bool ring) {
    final o = v.p(coins[i].x, coins[i].y);
    final r = math.max(cfg.coinR * v.k, 0.5);
    if (ring) canvas.drawCircle(o, r + 2.5, _stroke(Tokens.colorCarromOnRing, 2.5));
    final own = ownerOf(i);
    final fill = own == ''
        ? Tokens.colorCarromQueen
        : own == 'player'
        ? Tokens.colorCarromWhite
        : Tokens.colorCarromBlack;
    canvas.drawCircle(o, r, _fill(fill));
    canvas.drawCircle(o, r, _stroke(Tokens.colorCarromEdge, 1));
    // Carved rings on every coin; the queen has a solid centre so she reads without colour.
    canvas.drawCircle(o, r * 0.62, _stroke(own == 'player' ? Tokens.colorCarromStrikerMark : Tokens.colorCarromMark, 1));
    if (own == '') canvas.drawCircle(o, r * 0.3, _fill(Tokens.colorCarromMark));
  }

  void _drawStriker(Canvas canvas, WorldView v) {
    final o = v.p(striker.x, striker.y);
    final r = math.max(cfg.strikerR * v.k, 0.5);
    canvas.drawCircle(o, r, _fill(Tokens.colorCarromStriker));
    canvas.drawCircle(o, r, _stroke(Tokens.colorCarromEdge, 1.5));
    // A star marks the striker apart from the coins by shape.
    final star = Path();
    for (var j = 0; j < 10; j++) {
      final a = -math.pi / 2 + j * math.pi / 5, q = j.isEven ? r * 0.6 : r * 0.26;
      final pt = o + Offset(math.cos(a) * q, math.sin(a) * q);
      j == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(star..close(), _fill(Tokens.colorCarromStrikerMark));
  }

  /// Where the striker stops along the aim: its centre at the touch and the coin it would touch (−1 = frame).
  ({Offset at, int hit}) _guide(Offset u) {
    final r = cfg.strikerR, rr = (cfg.coinR + cfg.strikerR).toDouble();
    var best = double.infinity, hit = -1;
    for (var i = 0; i < coins.length; i++) {
      final b = coins[i];
      if (!b.on) continue;
      final ox = (b.x - striker.x).toDouble(), oy = (b.y - striker.y).toDouble();
      final along = ox * u.dx + oy * u.dy;
      final perp2 = ox * ox + oy * oy - along * along;
      if (along <= 0 || perp2 >= rr * rr) continue;
      final d = along - math.sqrt(rr * rr - perp2);
      if (d < best) {
        best = d;
        hit = i;
      }
    }
    double wall(double d, int from) => d > 0
        ? (cfg.board - r - from) / d
        : d < 0
        ? (r - from) / d
        : double.infinity;
    final w = math.min(wall(u.dx, striker.x), wall(u.dy, striker.y));
    if (w < best) {
      best = w;
      hit = -1;
    }
    return (at: Offset(striker.x.toDouble(), striker.y.toDouble()) + u * math.max(0, best), hit: hit);
  }

  @override
  bool shouldRepaint(_BoardPainter old) =>
      old.coins != coins ||
      old.striker != striker ||
      old.aiming != aiming ||
      old.angle != angle ||
      old.targets.length != targets.length;
}
