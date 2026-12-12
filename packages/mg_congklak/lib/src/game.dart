import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Board geometry in own units, shared with the web client: `u` runs along the board from the
/// player's store, `v` across it from the player's edge (marks lie outside the board at `v` < 7.5).
/// Wide: own store left, own holes below; tall: own store below, own holes right.
class CongklakBoard {
  CongklakBoard(Size size) : this._(size, size.width > size.height);

  CongklakBoard._(Size size, this.wide)
    : k = math.min(size.width / (wide ? long : across), size.height / (wide ? across : long)),
      _size = size;

  static const long = 141.0, across = 72.0, edge = 7.5, store = 17.0, pitch = 15.0, hole = 6.9;
  static const own = 25.0, foe = 47.0, ownCount = 12.7, foeCount = 59.3, mark = 3.7;

  final bool wide;

  /// Logical px per unit.
  final double k;
  final Size _size;

  Offset get _o => Offset(_size.width - (wide ? long : across) * k, _size.height - (wide ? across : long) * k) / 2;

  Offset at(double u, double v) => _o + (wide ? Offset(u, across - v) : Offset(across - v, long - u)) * k;

  Rect box(double u, double v, double du, double dv) => Rect.fromPoints(at(u, v), at(u + du, v + dv));

  /// Middle of a cell (side · 8 + k, k = 7 the store) as (u, v).
  static (double, double) cellAt(int c) {
    final k = c % 8, side = c ~/ 8;
    if (k == 7) return (side == 1 ? long - store / 2 - 1 : store / 2 + 1, (own + foe) / 2);
    return (store + 1 + ((side == 1 ? 6 - k : k) + 0.5) * pitch, side == 1 ? foe : own);
  }

  /// The player's hole under [o], or null.
  int? hit(Offset o) {
    final q = (o - _o) / k;
    final u = wide ? q.dx : long - q.dy, v = across - (wide ? q.dy : q.dx);
    if (v < 0 || v > across / 2) return null;
    final i = ((u - store - 1) / pitch).floor();
    return i >= 0 && i < congklakHoles ? i : null;
  }
}

typedef _Frame = ({List<int> board, int cell, int hand});

/// Congklak: tap a hole of yours and watch the shells go round; a tap skips the sowing.
class CongklakGame implements Minigame {
  const CongklakGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.congklak]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) => MinigameShell(
    id: MinigameId.congklak,
    env: env,
    rules: const [MessageKey.congklakRules1, MessageKey.congklakRules2, MessageKey.congklakRules3],
    timeCapS: env.tuning.minigames.congklak.timeCapS,
    onFinish: onFinish,
    body: (context, shell, hooks) => _CongklakBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
  );
}

class _CongklakBody extends StatefulWidget {
  const _CongklakBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_CongklakBody> createState() => _CongklakBodyState();
}

class _CongklakBodyState extends State<_CongklakBody> with DealTurns {
  final CongklakRules _rules = CongklakRules();
  late final TuningMinigamesCongklak _tm = widget.env.tuning.minigames.congklak;
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late CongklakState _s = _rules.start(CongklakConfig.fromTuning(_tm), widget.ctx.seed);

  /// The sowing still to be shown, one frame per shell; empty = the state itself.
  List<_Frame> _frames = const [];
  int _frame = 0;
  Timer? _sowing;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);
  late final List<String> _names = [t(MessageKey.mgSeatYou), t(MessageKey.mgSeatRival)];

  bool get _busy => _frames.isNotEmpty;
  bool get _mine => !_s.over && !_busy && _s.turn == 0;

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
  void initState() {
    super.initState();
    widget.hooks.onTimeout = _timeout;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _status();
      after();
    });
  }

  @override
  void dispose() {
    _sowing?.cancel();
    super.dispose();
  }

  void _status() {
    if (!mounted) return;
    shell.status(
      _s.over || _busy
          ? ''
          : _mine
          ? t(MessageKey.yourTurn)
          : t(MessageKey.opponentTurn),
    );
  }

  void _timeout() {
    if (_s.over) return;
    _sowing?.cancel();
    stopTurns();
    setState(() {
      _frames = const [];
      _s = _rules.apply(_s, const CongklakAction.timeout());
    });
    shell.finish(outcome!);
  }

  void _play(CongklakAction a) {
    if (_s.over) return;
    final b = _s.board;
    final frames = <_Frame>[];
    congklakSow(b, _s.turn, a.hole, (cell, hand) => frames.add((board: [...b], cell: cell, hand: hand)));
    setState(() {
      _s = _rules.apply(_s, a);
      _frames = frames;
      _frame = 0;
    });
    _status();
    final ms = math.min(_tm.sowStepMs, _tm.sowMaxMs ~/ frames.length);
    _sowing = Timer.periodic(Duration(milliseconds: ms), (_) {
      if (shell.paused) return;
      if (_frame + 1 >= _frames.length) {
        _settle();
      } else {
        setState(() => _frame++);
      }
    });
  }

  void _settle() {
    _sowing?.cancel();
    setState(() => _frames = const []);
    _status();
    after();
  }

  void _tap(int? hole) {
    if (shell.paused || _s.over && !_busy) return;
    if (_busy) {
      _settle();
    } else if (_mine && hole != null && _s.holes[0][hole] > 0) {
      _play(CongklakAction('player', hole));
    }
  }

  /// Where the move from each own hole ends: 0 nowhere special, −1 once more, n > 0 a capture.
  List<int> _marks() => [
    for (var k = 0; k < congklakHoles; k++)
      if (_s.holes[0][k] == 0)
        0
      else
        switch (congklakSow(_s.board, 0, k)) {
          (laps: _, end: 'store', taken: _) => _s.left > 1 ? -1 : 0,
          (laps: _, end: 'take', :final taken) => taken,
          _ => 0,
        },
  ];

  @override
  Widget build(BuildContext context) {
    final m = _s.move;
    final left = [..._s.holes[0], ..._s.holes[1]].fold(0, (a, b) => a + b);
    final info = _busy
        ? ''
        : '${_names[0]} ${_s.store[0]} : ${_s.store[1]} ${_names[1]} · ${t(MessageKey.congklakLeft, {'n': left})}';
    final note = _busy
        ? ''
        : m.end == 'take'
        ? t(MessageKey.congklakTook, {'name': _names[m.by], 'n': m.taken})
        : !_mine
        ? ''
        : t(m.by == 0 ? MessageKey.congklakAgain : MessageKey.congklakPick);
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceSm),
      child: Column(
        spacing: Tokens.spaceXs,
        children: [
          Text(
            info,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final b = CongklakBoard(c.biggest);
                return GestureDetector(
                  key: const ValueKey('congklak-board'),
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _tap(b.hit(d.localPosition)),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _BoardPainter(
                      _busy ? _frames[_frame].board : _s.board,
                      _busy
                          ? _frames[_frame].cell
                          : m.by < 0
                          ? -1
                          : congklakCell(m.by, m.hole),
                      _busy ? _frames[_frame].hand : 0,
                      _mine ? _marks() : null,
                      DefaultTextStyle.of(context).style.fontFamily,
                    ),
                  ),
                );
              },
            ),
          ),
          Text(
            note,
            maxLines: 1,
            style: const TextStyle(color: Color(Tokens.colorUiNotice), fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  const _BoardPainter(this.board, this.last, this.hand, this.marks, this.font);

  final List<int> board;
  final int last, hand;

  /// Marks of the own holes when the player is to move, else null.
  final List<int>? marks;
  final String? font;

  static Paint _fill(int color) => Paint()..color = Color(color);
  static Paint _line(int color, double w) => Paint()
    ..color = Color(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w;

  void _text(Canvas canvas, Offset at, String text, double size, int color) {
    final p = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: Color(color), fontFamily: font, fontSize: size, height: 1, fontWeight: FontWeight.w800),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    p
      ..paint(canvas, at - Offset(p.width, p.height) / 2)
      ..dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final b = CongklakBoard(size);
    final k = b.k;
    const edge = CongklakBoard.edge, hole = CongklakBoard.hole;
    final plank = RRect.fromRectAndRadius(
      b.box(0, edge, CongklakBoard.long, CongklakBoard.across - 2 * edge),
      Radius.circular(9 * k),
    );
    canvas
      ..drawRRect(plank, _fill(Tokens.colorCongklakBoard))
      ..drawRRect(plank, _line(Tokens.colorCongklakBoardEdge, 1.2 * k));
    const tall = CongklakBoard.foe - CongklakBoard.own + 2 * hole;
    const half = CongklakBoard.store / 2 - 1.5;
    for (var c = 0; c < 16; c++) {
      final (u, v) = CongklakBoard.cellAt(c);
      final own = c < 8;
      final store = c % 8 == 7;
      final mid = b.at(u, v);
      final n = board[c];
      final open = marks != null && own && !store && n > 0;
      final side = own ? Tokens.colorCongklakPlayer : Tokens.colorCongklakRival;
      final pit = store
          ? RRect.fromRectAndRadius(b.box(u - half, v - tall / 2, half * 2, tall), Radius.circular(half * k))
          : RRect.fromRectAndRadius(Rect.fromCircle(center: mid, radius: hole * k), Radius.circular(hole * k));
      canvas
        ..drawRRect(pit, _fill(Tokens.colorCongklakHole))
        ..drawRRect(
          pit,
          c == last
              ? _line(Tokens.colorCongklakLast, 1.4 * k)
              : open
              ? _line(side, 1.2 * k)
              : _line(store ? side : Tokens.colorCongklakCarving, 0.7 * k),
        );
      final across = store ? tall / 2 - 4 : hole - 2;
      final along = store ? half - 2.5 : hole - 2;
      _shells(canvas, mid, math.min(n, store ? 60 : 18), b.wide ? along : across, b.wide ? across : along, k);
      _text(canvas, b.at(u, own ? CongklakBoard.ownCount : CongklakBoard.foeCount), '$n', 6 * k, side);
      if (!open) continue;
      final at = b.at(u, CongklakBoard.mark);
      if (marks![c] > 0) _text(canvas, at, '+${marks![c]}', 5.6 * k, Tokens.colorCongklakHint);
      if (marks![c] < 0) _again(canvas, at, k);
    }
    if (hand > 0) {
      final at = b.at(CongklakBoard.long / 2, (CongklakBoard.own + CongklakBoard.foe) / 2);
      _text(canvas, at, '$hand', 8 * k, Tokens.colorCongklakLast);
    }
  }

  /// [n] shells around [mid]: a sunflower spiral, always the same.
  void _shells(Canvas canvas, Offset mid, int n, double rx, double ry, double k) {
    final oval = Rect.fromCenter(center: Offset.zero, width: 3.5, height: 2.5);
    final body = _fill(Tokens.colorCongklakShell);
    final edge = _line(Tokens.colorCongklakShellEdge, 0.25);
    final slit = _line(Tokens.colorCongklakSlit, 0.35);
    for (var i = 0; i < n; i++) {
      final r = math.sqrt((i + 0.4) / math.max(n, 7));
      final a = i * 2.39996;
      canvas
        ..save()
        ..translate(mid.dx + math.cos(a) * r * rx * k, mid.dy + math.sin(a) * r * ry * k)
        ..scale(k)
        ..rotate((i * 67 % 180) * math.pi / 180)
        ..drawOval(oval, body)
        ..drawOval(oval, edge)
        ..drawLine(const Offset(-1.1, 0), const Offset(1.1, 0), slit)
        ..restore();
    }
  }

  /// "Once more": an arrow going round.
  void _again(Canvas canvas, Offset at, double k) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(k)
      ..drawArc(
        Rect.fromCircle(center: Offset.zero, radius: 2.6),
        0.42,
        2 * math.pi - 0.78,
        false,
        _line(Tokens.colorCongklakHint, 0.9),
      )
      ..drawPath(
        Path()..addPolygon(const [Offset(0.9, -1), Offset(3.9, -1), Offset(2.9, -3.4)], true),
        _fill(Tokens.colorCongklakHint),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
