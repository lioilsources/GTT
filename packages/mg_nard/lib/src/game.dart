import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Board geometry in own units, shared with the web client: `u` runs along the board from the home
/// end, `v` across it from the player's edge. Wide: home right, player below; tall: home below,
/// player right.
class NardBoard {
  NardBoard(Size size) : this._(size, size.width > size.height);

  NardBoard._(Size size, this.wide)
    : k = math.min(size.width / (wide ? long : across), size.height / (wide ? across : long)),
      _size = size;

  static const long = 151.0, across = 104.0, tray = 13.0, frame = 3.0;
  static const point = 10.0, bar = 12.0, length = 43.0, man = 4.6;
  static const barU = tray + frame + 6 * point + bar / 2;

  final bool wide;

  /// Logical px per unit.
  final double k;
  final Size _size;

  Offset get _o => Offset(_size.width - (wide ? long : across) * k, _size.height - (wide ? across : long) * k) / 2;

  /// Middle of point [p] (player's count) along the board.
  static double pointU(int p) {
    final i = p < 12 ? p : 23 - p;
    return tray + frame + (i + 0.5) * point + (i > 5 ? bar : 0);
  }

  Offset at(double u, double v) => _o + (wide ? Offset(long - u, across - v) : Offset(across - v, long - u)) * k;

  Rect box(double u, double v, double du, double dv) => Rect.fromPoints(at(u, v), at(u + du, v + dv));

  /// The point under [o]: 0–23, the bar, −1 the player's tray, or null.
  int? hit(Offset o) {
    final q = (o - _o) / k;
    final u = long - (wide ? q.dx : q.dy), v = across - (wide ? q.dy : q.dx);
    if (u < 0 || u > long || v < 0 || v > across) return null;
    final low = v < across / 2;
    if (u < tray + frame / 2) return low ? -1 : null;
    if ((u - barU).abs() <= bar / 2) return low ? nardBar : null;
    final i = ((u - tray - frame - (u > barU ? bar : 0)) / point).floor().clamp(0, 11);
    return low ? i : 23 - i;
  }
}

/// Takhte nard: tap a man (movable ones are ringed), then one of its marked targets.
class NardGame implements Minigame {
  const NardGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.nard]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) => MinigameShell(
    id: MinigameId.nard,
    env: env,
    rules: const [MessageKey.nardRules1, MessageKey.nardRules2, MessageKey.nardRules3],
    timeCapS: env.tuning.minigames.nard.timeCapS,
    onFinish: onFinish,
    body: (context, shell, hooks) => _NardBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
  );
}

class _NardBody extends StatefulWidget {
  const _NardBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_NardBody> createState() => _NardBodyState();
}

class _NardBodyState extends State<_NardBody> with DealTurns {
  final NardRules _rules = NardRules();
  late final TuningMinigamesNard _tm = widget.env.tuning.minigames.nard;
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late NardState _s = _rules.start(NardConfig.fromTuning(_tm), widget.ctx.seed);
  List<NardAction> _moves = const [];
  int _from = -1;

  /// Points (player's count) the rival's men reached in its last turn.
  List<int> _lastAi = const [];
  late String _message = t(MessageKey.nardOpening, {'you': _s.opening[0], 'rival': _s.opening[1]});

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  bool get _mine => !_s.over && _s.turn == 0;

  @override
  ShellController get shell => widget.shell;
  @override
  double get thinkS => _tm.aiThinkS;
  @override
  bool get aiTurn => !_s.over && _s.turn == 1;
  @override
  bool get waiting => false;
  @override
  void aiMove() => _play(_rules.aiAction(_s, widget.ctx.difficulty, _ai));
  @override
  RulesOutcome? get outcome {
    final r = _rules.result(_s);
    return r == null ? null : RulesOutcome(winner: r.winner, stars: r.stars, score: r.score);
  }

  @override
  String get resultNote {
    final r = _rules.result(_s)!;
    return r.mars
        ? t(MessageKey.nardMars)
        : r.byPips
        ? t(MessageKey.nardByPips)
        : '';
  }

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = _timeout;
    _refresh();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _status();
      after();
    });
  }

  void _status() {
    if (!mounted) return;
    shell.status(
      _s.over
          ? ''
          : _mine
          ? t(MessageKey.yourTurn)
          : t(MessageKey.opponentTurn),
    );
  }

  void _refresh() {
    _moves = [
      if (_mine)
        for (final a in _rules.legalActions(_s))
          if (a.op == 'move') a,
    ];
    final froms = {for (final m in _moves) m.from};
    _from = froms.length == 1 ? froms.first : -1;
  }

  void _timeout() {
    if (_s.over) return;
    stopTurns();
    setState(() {
      _s = _rules.apply(_s, const NardAction.timeout());
      _refresh();
    });
    shell.finish(outcome!, note: resultNote);
  }

  void _play(NardAction a) {
    if (_s.over) return;
    final before = _s;
    setState(() {
      _s = _rules.apply(_s, a);
      _message = '';
      if (a.op == 'pass' && a.by == 'ai') {
        _message = t(MessageKey.nardRivalNoMove);
      } else if (a.op == 'move' && a.by == 'player' && _s.turn == 1 && before.left.length > 1) {
        _message = t(MessageKey.nardRestLost);
      }
      if (a.by == 'ai') {
        if (a.op == 'move') _lastAi = [..._lastAi, 23 - (a.from - a.die)];
      } else if (_s.turn == 1) {
        _lastAi = const [];
      }
      _refresh();
    });
    _status();
    after();
  }

  static int _target(NardAction m) => math.max(-1, m.from - m.die);

  void _tap(int p) {
    if (shell.paused || !_mine) return;
    final hits = [
      for (final m in _moves)
        if (m.from == _from && _target(m) == p) m,
    ];
    if (hits.isNotEmpty) {
      // Bearing off with either die: the lower one is enough.
      _play(hits.reduce((a, b) => b.die < a.die ? b : a));
      return;
    }
    if (!_moves.any((m) => m.from == p)) return;
    final many = {for (final m in _moves) m.from}.length > 1;
    setState(() => _from = p == _from && many ? -1 : p);
  }

  Widget _controls({required bool side}) {
    final dice = NardDice(dice: _s.dice, left: _s.left, rival: _s.turn == 1);
    final stuck = _mine && _moves.isEmpty;
    final note = stuck
        ? DealButton(
            key: const ValueKey('nard-pass'),
            compact: true,
            onTap: () {
              if (!shell.paused && _mine) _play(const NardAction.pass('player'));
            },
            child: Text(t(MessageKey.nardNoMove)),
          )
        : Text(
            _mine && _s.men[0][nardBar] > 0 ? t(MessageKey.nardFromBar) : _message,
            textAlign: TextAlign.center,
            maxLines: side ? 3 : 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(Tokens.colorUiNotice), fontSize: 15, fontWeight: FontWeight.w700),
          );
    return side
        ? Column(
            mainAxisSize: MainAxisSize.min,
            spacing: Tokens.spaceMd,
            children: [
              dice,
              SizedBox(
                width: double.infinity,
                height: 64,
                child: Center(child: note),
              ),
            ],
          )
        : SizedBox(
            height: 48,
            child: Row(
              spacing: Tokens.spaceSm,
              children: [
                dice,
                Expanded(child: Center(child: note)),
              ],
            ),
          );
  }

  @override
  Widget build(BuildContext context) {
    final info = Text(
      t(MessageKey.nardPips, {'you': pips(_s.men[0]), 'rival': pips(_s.men[1])}),
      textAlign: TextAlign.center,
      style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
    );
    final board = LayoutBuilder(
      builder: (context, c) {
        final b = NardBoard(c.biggest);
        return GestureDetector(
          key: const ValueKey('nard-board'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final p = b.hit(d.localPosition);
            if (p != null) _tap(p);
          },
          child: CustomPaint(
            size: Size.infinite,
            painter: NardBoardPainter(
              own: _s.men[0],
              rival: [for (var p = 0; p <= nardBar; p++) _s.men[1][p == nardBar ? nardBar : 23 - p]],
              off: _s.off,
              bar: true,
              from: _from,
              movable: {for (final m in _moves) m.from},
              targets: {
                for (final m in _moves)
                  if (m.from == _from) _target(m),
              },
              last: _lastAi,
              font: DefaultTextStyle.of(context).style.fontFamily,
            ),
          ),
        );
      },
    );
    return LongTableLayout(
      info: info,
      board: board,
      controls: (side) => _controls(side: side),
    );
  }
}

/// The throw of this turn; dice already played fade. Shared with tawla.
class NardDice extends StatelessWidget {
  const NardDice({super.key, required this.dice, required this.left, required this.rival});

  final List<int> dice, left;

  /// The rival's throw: dark dice.
  final bool rival;

  @override
  Widget build(BuildContext context) {
    final double_ = dice[0] == dice[1];
    final faces = double_ ? List.filled(4, dice[0]) : dice;
    final left = [...this.left];
    return SizedBox(
      width: 176,
      height: 38,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          for (final v in faces)
            Opacity(
              opacity: left.remove(v) ? 1 : 0.35,
              child: SizedBox.square(dimension: 36, child: CustomPaint(painter: _DiePainter(v, rival))),
            ),
        ],
      ),
    );
  }
}

class _DiePainter extends CustomPainter {
  const _DiePainter(this.value, this.rival);

  final int value;
  final bool rival;

  static const _pips = <int, List<(double, double)>>{
    1: [(0.5, 0.5)],
    2: [(0.27, 0.27), (0.73, 0.73)],
    3: [(0.27, 0.27), (0.5, 0.5), (0.73, 0.73)],
    4: [(0.27, 0.27), (0.73, 0.27), (0.27, 0.73), (0.73, 0.73)],
    5: [(0.27, 0.27), (0.73, 0.27), (0.5, 0.5), (0.27, 0.73), (0.73, 0.73)],
    6: [(0.27, 0.25), (0.73, 0.25), (0.27, 0.5), (0.73, 0.5), (0.27, 0.75), (0.73, 0.75)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final r = RRect.fromRectAndRadius((Offset.zero & Size.square(s)).deflate(1), Radius.circular(s * 0.2));
    canvas
      ..drawRRect(r, Paint()..color = Color(rival ? Tokens.colorNardRival : Tokens.colorNardDie))
      ..drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Color(rival ? Tokens.colorNardRivalEdge : Tokens.colorNardManEdge),
      );
    final pip = Paint()..color = Color(rival ? Tokens.colorNardMan : Tokens.colorNardPip);
    for (final (x, y) in _pips[value]!) {
      canvas.drawCircle(Offset(x * s, y * s), s * 0.1, pip);
    }
  }

  @override
  bool shouldRepaint(_DiePainter old) => old.value != value || old.rival != rival;
}

/// The board of a backgammon game (nard, tawla); every count in the player's numbering of points,
/// index [nardBar] the bar.
class NardBoardPainter extends CustomPainter {
  const NardBoardPainter({
    required this.own,
    required this.rival,
    required this.off,
    required this.bar,
    required this.from,
    required this.movable,
    required this.targets,
    required this.last,
    required this.font,
  });

  final List<int> own, rival, off;

  /// Whether the bar holds men (nard) or is only the middle of the board (tawla).
  final bool bar;

  /// The picked point, −1 none.
  final int from;

  /// Movable points, and targets of the picked man (−1 = bearing off).
  final Set<int> movable, targets;

  /// Points the rival's men reached in its last turn.
  final List<int> last;
  final String? font;

  static Paint _fill(int color) => Paint()..color = Color(color);
  static Paint _line(int color, double w) => Paint()
    ..color = Color(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w;

  @override
  void paint(Canvas canvas, Size size) {
    final b = NardBoard(size);
    final k = b.k;
    const tray = NardBoard.tray, frame = NardBoard.frame, across = NardBoard.across;
    const inner = tray + frame, quarter = 6 * NardBoard.point;
    void rect(double u, double v, double du, double dv, Paint p, [double r = 0]) =>
        canvas.drawRRect(RRect.fromRectAndRadius(b.box(u, v, du, dv), Radius.circular(r * k)), p);
    rect(0, 0, NardBoard.long, across, _fill(Tokens.colorNardFrame), 3);
    rect(0, 0, NardBoard.long, across, _line(Tokens.colorNardFrameEdge, 0.6 * k), 3);
    for (final u in const [inner, inner + quarter + NardBoard.bar]) {
      rect(u, frame, quarter, across - 2 * frame, _fill(Tokens.colorNardBoard));
    }
    for (final v in const [frame, across / 2 + 1]) {
      rect(2, v, tray - 3, across / 2 - frame - 1, _fill(Tokens.colorNardBar), 1.5);
    }
    // The player's home quarter: an inlaid edge.
    rect(inner, frame - 1.6, quarter, 1.6, _fill(Tokens.colorNardInlay));
    for (var p = 0; p < 24; p++) {
      final u = NardBoard.pointU(p);
      final low = p < 12;
      final start = low ? frame : across - frame;
      final dir = low ? 1 : -1;
      final tip = start + dir * NardBoard.length;
      canvas.drawPath(
        Path()..addPolygon([
          b.at(u - NardBoard.point / 2 + 0.4, start),
          b.at(u + NardBoard.point / 2 - 0.4, start),
          b.at(u, tip),
        ], true),
        _fill(p.isOdd ? Tokens.colorNardPointDark : Tokens.colorNardPointLight),
      );
      final ring = p == from
          ? (Tokens.colorNardTarget, 1.8)
          : movable.contains(p)
          ? (Tokens.colorNardMovable, 1.2)
          : null;
      _stack(canvas, b, u, start, dir, own[p], 0, NardBoard.length + 4, ring);
      _stack(
        canvas,
        b,
        u,
        start,
        dir,
        rival[p],
        1,
        NardBoard.length + 4,
        last.contains(p) ? (Tokens.colorNardLast, 1.2) : null,
      );
      if (targets.contains(p)) {
        final c = b.at(u, tip + dir * 4);
        canvas
          ..drawCircle(c, 2.6 * k, _fill(Tokens.colorNardTarget))
          ..drawCircle(c, 2.6 * k, _line(Tokens.colorNardMan, 0.6 * k));
      }
    }
    if (bar) {
      final ring = from == nardBar
          ? (Tokens.colorNardTarget, 1.8)
          : movable.contains(nardBar)
          ? (Tokens.colorNardMovable, 1.2)
          : null;
      _stack(canvas, b, NardBoard.barU, across / 2 - 3, -1, own[nardBar], 0, 40, ring);
      _stack(canvas, b, NardBoard.barU, across / 2 + 3, 1, rival[nardBar], 1, 40, null);
    }
    // Men already borne off lie edgewise in the tray.
    for (var side = 0; side < 2; side++) {
      for (var i = 0; i < off[side]; i++) {
        final v = side == 0 ? frame + 1 + i * 2.9 : across - frame - 1 - (i + 1) * 2.9;
        rect(3, v, tray - 5, 2.4, _fill(side == 0 ? Tokens.colorNardMan : Tokens.colorNardRival), 0.8);
        if (side == 1) rect(3, v, tray - 5, 2.4, _line(Tokens.colorNardRivalEdge, 0.3 * k), 0.8);
      }
    }
    if (targets.contains(-1)) {
      rect(2, frame, tray - 3, across / 2 - frame - 1, _line(Tokens.colorNardTarget, 1.6 * k), 1.5);
    }
  }

  /// A column of [n] men from [start] towards the middle; the top one gets the [ring].
  void _stack(
    Canvas canvas,
    NardBoard b,
    double u,
    double start,
    int dir,
    int n,
    int side,
    double room,
    (int, double)? ring,
  ) {
    if (n == 0) return;
    const r = NardBoard.man;
    final k = b.k;
    final step = n > 1 ? math.min(r * 2, (room - r * 2) / (n - 1)) : 0.0;
    final fill = _fill(side == 0 ? Tokens.colorNardMan : Tokens.colorNardRival);
    final edge = side == 0 ? Tokens.colorNardManEdge : Tokens.colorNardRivalEdge;
    for (var i = 0; i < n; i++) {
      final c = b.at(u, start + dir * (r + i * step));
      final top = i == n - 1 && ring != null;
      canvas
        ..drawCircle(c, r * k, fill)
        ..drawCircle(c, r * k, top ? _line(ring.$1, ring.$2 * k) : _line(edge, 0.5 * k))
        ..drawCircle(c, r * 0.6 * k, _line(edge, 0.5 * k));
    }
    if (n <= 5) return;
    final p = TextPainter(
      text: TextSpan(
        text: '$n',
        style: TextStyle(
          color: Color(side == 0 ? Tokens.colorNardCountOnMan : Tokens.colorNardCountOnRival),
          fontFamily: font,
          fontSize: 5.4 * k,
          height: 1,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    p
      ..paint(canvas, b.at(u, start + dir * (r + (n - 1) * step)) - Offset(p.width, p.height) / 2)
      ..dispose();
  }

  @override
  bool shouldRepaint(NardBoardPainter old) => true;
}
