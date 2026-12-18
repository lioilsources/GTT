import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Board geometry in view units, shared with the web client (`LAYOUT` in web/src/minigames/yutnori/game.ts):
/// stations on 0–100 ([yutStationXY]), the rival's tray above, the player's below, the goal mark outside
/// the start corner.
class YutnoriLayout {
  YutnoriLayout(Size size) : k = math.min(size.width / width, size.height / height), _size = size;

  static const minX = -12.0, minY = -38.0, width = 128.0, height = 178.0;
  static const station = 4.0, corner = 6.0, piece = 4.4, rivalTray = -22.0, ownTray = 128.0;
  static const goal = (109.0, 108.0);

  /// Logical px per unit.
  final double k;
  final Size _size;

  Offset get _o => Offset(_size.width - width * k, _size.height - height * k) / 2;

  Offset at(double x, double y) => _o + Offset(x - minX, y - minY) * k;

  Offset stationAt(int s) {
    final (x, y) = yutStationXY(s);
    return at(x, y);
  }

  Rect box(double x, double y, double w, double h) => Rect.fromLTWH(at(x, y).dx, at(x, y).dy, w * k, h * k);

  /// What is under [o]: a station 0–28, [yutDone] (the goal), [yutHome] (the player's tray), or null.
  int? hit(Offset o) {
    final q = (o - _o) / k + const Offset(minX, minY);
    for (var s = 0; s < yutStations; s++) {
      final (x, y) = yutStationXY(s);
      if ((q - Offset(x, y)).distance <= 7.5) return s;
    }
    if ((q - Offset(goal.$1, goal.$2)).distance <= 8) return yutDone;
    if (q.dx >= -12 && q.dx <= 46 && (q.dy - ownTray).abs() <= 12) return yutHome;
    return null;
  }
}

/// Message key of a throw value.
const yutThrowKeys = {
  -1: MessageKey.yutnoriBackDo,
  1: MessageKey.yutnoriDo,
  2: MessageKey.yutnoriGae,
  3: MessageKey.yutnoriGeol,
  4: MessageKey.yutnoriYut,
  5: MessageKey.yutnoriMo,
};

/// Yut nori: throw the sticks, then tap a piece (or the home tray) and a marked target.
class YutnoriGame implements Minigame {
  const YutnoriGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.yutnori]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) => MinigameShell(
    id: MinigameId.yutnori,
    env: env,
    rules: const [MessageKey.yutnoriRules1, MessageKey.yutnoriRules2, MessageKey.yutnoriRules3],
    timeCapS: env.tuning.minigames.yutnori.timeCapS,
    onFinish: onFinish,
    body: (context, shell, hooks) => _YutnoriBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
  );
}

class _YutnoriBody extends StatefulWidget {
  const _YutnoriBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_YutnoriBody> createState() => _YutnoriBodyState();
}

class _YutnoriBodyState extends State<_YutnoriBody> with DealTurns {
  final YutnoriRules _rules = YutnoriRules();
  late final TuningMinigamesYutnori _tm = widget.env.tuning.minigames.yutnori;
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late YutnoriState _s = _rules.start(YutnoriConfig.fromTuning(_tm), widget.ctx.seed);
  List<YutnoriAction> _moves = const [];

  /// Picked source: [yutHome], a station, or null.
  int? _from;

  /// Stations the rival's pieces reached in its current turn.
  List<int> _lastAi = const [];
  String _message = '';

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
  String get resultNote => _rules.result(_s)!.byRace ? t(MessageKey.yutnoriByRace) : '';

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
    _from = froms.length == 1
        ? froms.first
        : _from != null && froms.contains(_from)
        ? _from
        : null;
  }

  void _timeout() {
    if (_s.over) return;
    stopTurns();
    setState(() {
      _s = _rules.apply(_s, const YutnoriAction.timeout());
      _refresh();
    });
    shell.finish(outcome!, note: t(MessageKey.yutnoriByRace));
  }

  void _play(YutnoriAction a) {
    if (_s.over) return;
    final side = _s.turn;
    setState(() {
      _s = _rules.apply(_s, a);
      _message = '';
      final flat = _s.sticks.fold(0, (x, y) => x + y);
      if (_s.lost > 0) {
        _message = t(MessageKey.yutnoriLost);
      } else if (side == 0 && a.op == 'throw' && flat == 4) {
        _message = t(MessageKey.yutnoriAgainYut);
      } else if (side == 0 && a.op == 'throw' && flat == 0) {
        _message = t(MessageKey.yutnoriAgainMo);
      } else if (side == 0 && _s.captured > 0) {
        _message = t(MessageKey.yutnoriCaught);
      }
      if (a.by == 'ai' && a.op == 'move') {
        final to = yutDest(a.from, a.steps);
        if (to != yutDone) _lastAi = [..._lastAi, to];
      }
      if (side == 1 && _s.turn == 0) _from = null;
      if (side == 0 && _s.turn == 1) _lastAi = const [];
      _refresh();
    });
    _status();
    after();
  }

  void _tap(int k) {
    if (shell.paused || !_mine || _s.phase != 'move') return;
    final hits = [
      for (final m in _moves)
        if (m.from == _from && yutDest(m.from, m.steps) == k) m,
    ];
    if (hits.isNotEmpty) {
      // Into the goal with several throws: the smallest is enough.
      _play(hits.reduce((a, b) => b.steps < a.steps ? b : a));
      return;
    }
    if (!_moves.any((m) => m.from == k)) return;
    final many = {for (final m in _moves) m.from}.length > 1;
    setState(() => _from = k == _from && many ? null : k);
  }

  void _throw() {
    if (!shell.paused && _mine && _s.phase == 'throw') _play(const YutnoriAction.throwSticks('player'));
  }

  Widget _controls({required bool side}) {
    final sticks = SizedBox(width: 96, height: 54, child: CustomPaint(painter: _SticksPainter(_s.sticks)));
    final chips = Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final v in _s.throws)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Color(v < 0 ? Tokens.colorYutnoriChipBack : Tokens.colorYutnoriChip),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              t(yutThrowKeys[v]!),
              style: TextStyle(
                color: Color(_s.turn == 1 ? Tokens.colorYutnoriRival : Tokens.colorYutnoriLine),
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
      ],
    );
    final note = _mine && _s.phase == 'throw'
        ? DealButton(
            key: const ValueKey('yutnori-throw'),
            compact: true,
            onTap: _throw,
            child: Text(t(MessageKey.yutnoriThrow)),
          )
        : Text(
            _message.isNotEmpty
                ? _message
                : _mine
                ? t(MessageKey.yutnoriPick)
                : '',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(Tokens.colorUiNotice), fontSize: 15, fontWeight: FontWeight.w700),
          );
    final right = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Tokens.spaceXs,
      children: [
        SizedBox(height: 24, child: chips),
        SizedBox(height: 42, child: Center(child: note)),
      ],
    );
    return side
        ? Column(mainAxisSize: MainAxisSize.min, spacing: Tokens.spaceMd, children: [sticks, right])
        : SizedBox(
            height: 72,
            child: Row(
              spacing: Tokens.spaceSm,
              children: [
                sticks,
                Expanded(child: right),
              ],
            ),
          );
  }

  @override
  Widget build(BuildContext context) {
    final info = Text(
      t(MessageKey.yutnoriLeft, {'you': yutLeft(_s.pieces[0]), 'rival': yutLeft(_s.pieces[1])}),
      textAlign: TextAlign.center,
      style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
    );
    final targets = <int, List<int>>{};
    for (final m in _moves) {
      if (m.from != _from) continue;
      targets.putIfAbsent(yutDest(m.from, m.steps), () => []).add(m.steps);
    }
    final board = LayoutBuilder(
      builder: (context, c) {
        final b = YutnoriLayout(c.biggest);
        return GestureDetector(
          key: const ValueKey('yutnori-board'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final k = b.hit(d.localPosition);
            if (k != null) _tap(k);
          },
          child: CustomPaint(
            size: Size.infinite,
            painter: _BoardPainter(
              _s,
              _from,
              {for (final m in _moves) m.from},
              {for (final e in targets.entries) e.key: e.value.map((v) => t(yutThrowKeys[v]!)).join(' · ')},
              _lastAi,
              t(MessageKey.yutnoriHome),
              t(MessageKey.yutnoriDone),
              DefaultTextStyle.of(context).style.fontFamily,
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

/// The four sticks of the last throw: flat side light, round side dark, the marked one crossed.
class _SticksPainter extends CustomPainter {
  const _SticksPainter(this.sticks);

  final List<int> sticks;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / 60, size.height / 34);
    final o = Offset(size.width - 60 * k, size.height - 34 * k) / 2;
    for (var i = 0; i < 4; i++) {
      final flat = sticks[i] == 1;
      final y = 1 + i * 8.2;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(o.dx + 2 * k, o.dy + y * k, 56 * k, 6.4 * k),
        Radius.circular(3.2 * k),
      );
      canvas
        ..drawRRect(r, Paint()..color = Color(flat ? Tokens.colorYutnoriStickFlat : Tokens.colorYutnoriStickRound))
        ..drawRRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6 * k
            ..color = const Color(Tokens.colorYutnoriStickEdge),
        );
      if (flat && i == 0) {
        final p = Paint()
          ..color = const Color(Tokens.colorYutnoriStickMark)
          ..strokeWidth = 1.2 * k
          ..strokeCap = StrokeCap.round;
        Offset at(double x, double yy) => o + Offset(x, yy) * k;
        canvas
          ..drawLine(at(27, y + 0.8), at(31.8, y + 5.6), p)
          ..drawLine(at(31.8, y + 0.8), at(27, y + 5.6), p);
      }
    }
  }

  @override
  bool shouldRepaint(_SticksPainter old) => true;
}

class _BoardPainter extends CustomPainter {
  const _BoardPainter(
    this.s,
    this.from,
    this.movable,
    this.targets,
    this.last,
    this.homeLabel,
    this.doneLabel,
    this.font,
  );

  final YutnoriState s;
  final int? from;
  final Set<int> movable;

  /// Target station (or [yutDone]) → label of the throws that reach it.
  final Map<int, String> targets;
  final List<int> last;
  final String homeLabel, doneLabel;
  final String? font;

  static Paint _fill(int color) => Paint()..color = Color(color);
  static Paint _line(int color, double w) => Paint()
    ..color = Color(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w;

  void _text(Canvas canvas, Offset at, String text, int color, double size, {TextAlign align = TextAlign.center}) {
    final p = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: Color(color), fontFamily: font, fontSize: size, height: 1, fontWeight: FontWeight.w800),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = switch (align) {
      TextAlign.left => 0.0,
      TextAlign.right => p.width,
      _ => p.width / 2,
    };
    p
      ..paint(canvas, at - Offset(dx, p.height / 2))
      ..dispose();
  }

  /// A stack of [n] pieces of [side] at [c]; the top one gets the [ring].
  void _piece(Canvas canvas, YutnoriLayout b, Offset c, int side, int n, (int, double)? ring, {double opacity = 1}) {
    final k = b.k;
    const r = YutnoriLayout.piece;
    final fill = Color(side == 0 ? Tokens.colorYutnoriPlayer : Tokens.colorYutnoriRival).withValues(alpha: opacity);
    final edge = Color(
      side == 0 ? Tokens.colorYutnoriPlayerEdge : Tokens.colorYutnoriRivalEdge,
    ).withValues(alpha: opacity);
    final shown = math.min(n, 3);
    for (var i = shown - 1; i >= 0; i--) {
      final at = c - Offset(0, i * 1.2 * k);
      canvas
        ..drawCircle(at, r * k, Paint()..color = fill)
        ..drawCircle(
          at,
          r * k,
          i == 0 && ring != null
              ? _line(ring.$1, ring.$2 * k)
              : (Paint()
                  ..color = edge
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 0.6 * k),
        );
    }
    if (n > 1) _text(canvas, c - Offset(0, (shown - 1) * 1.2 * k), '$n', Tokens.colorYutnoriCount, 5 * k);
  }

  void _tray(Canvas canvas, YutnoriLayout b, int side) {
    final k = b.k;
    final y = side == 1 ? YutnoriLayout.rivalTray : YutnoriLayout.ownTray;
    final home = RRect.fromRectAndRadius(b.box(-10, y - 8, 54, 16), Radius.circular(4 * k));
    final done = RRect.fromRectAndRadius(b.box(56, y - 8, 54, 16), Radius.circular(4 * k));
    for (final r in [home, done]) {
      canvas
        ..drawRRect(r, _fill(Tokens.colorYutnoriMat))
        ..drawRRect(r, _line(Tokens.colorYutnoriMatEdge, 0.6 * k));
    }
    if (side == 0 && from == yutHome) {
      canvas.drawRRect(home, _line(Tokens.colorYutnoriTarget, 1.8 * k));
    } else if (side == 0 && movable.contains(yutHome)) {
      canvas.drawRRect(home, _line(Tokens.colorYutnoriMovable, 1.3 * k));
    }
    _text(canvas, b.at(-8, y - 11.5), homeLabel, Tokens.colorUiTextMuted, 4.2 * k, align: TextAlign.left);
    _text(canvas, b.at(108, y - 11.5), doneLabel, Tokens.colorUiTextMuted, 4.2 * k, align: TextAlign.right);
    final ps = s.pieces[side];
    final nHome = ps.where((p) => p == yutHome).length, nDone = ps.where((p) => p == yutDone).length;
    for (var i = 0; i < nHome; i++) {
      _piece(canvas, b, b.at(-2 + i * 10.5, y), side, 1, null);
    }
    for (var i = 0; i < nDone; i++) {
      _piece(canvas, b, b.at(102 - i * 10.5, y), side, 1, null, opacity: 0.55);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final b = YutnoriLayout(size);
    final k = b.k;
    final mat = RRect.fromRectAndRadius(b.box(-9, -9, 118, 118), Radius.circular(5 * k));
    canvas
      ..drawRRect(mat, _fill(Tokens.colorYutnoriMat))
      ..drawRRect(mat, _line(Tokens.colorYutnoriMatEdge, 1.2 * k));
    final path = _line(Tokens.colorYutnoriLine, 0.9 * k);
    canvas
      ..drawRect(b.box(0, 0, 100, 100), path)
      ..drawLine(b.stationAt(5), b.stationAt(15), path)
      ..drawLine(b.stationAt(10), b.stationAt(0), path);
    for (var st = 0; st < yutStations; st++) {
      final c = b.stationAt(st);
      final big = yutShortcuts.contains(st) || st == 0;
      final r = (big ? YutnoriLayout.corner : YutnoriLayout.station) * k;
      canvas
        ..drawCircle(c, r, _fill(big ? Tokens.colorYutnoriCorner : Tokens.colorYutnoriStation))
        ..drawCircle(
          c,
          r,
          st == 0 ? _line(Tokens.colorYutnoriStart, 1.4 * k) : _line(Tokens.colorYutnoriStationEdge, 0.7 * k),
        );
      final own = s.pieces[0].where((p) => p == st).length;
      final foe = s.pieces[1].where((p) => p == st).length;
      if (own > 0) {
        _piece(
          canvas,
          b,
          c,
          0,
          own,
          st == from
              ? (Tokens.colorYutnoriTarget, 1.8)
              : movable.contains(st)
              ? (Tokens.colorYutnoriMovable, 1.3)
              : null,
        );
      }
      if (foe > 0) _piece(canvas, b, c, 1, foe, last.contains(st) ? (Tokens.colorYutnoriLast, 1.3) : null);
      final label = targets[st];
      if (label != null) {
        canvas.drawCircle(c, (YutnoriLayout.corner + 1.4) * k, _line(Tokens.colorYutnoriTarget, 1.4 * k));
        _text(canvas, c - Offset(0, (YutnoriLayout.corner + 4.5) * k), label, Tokens.colorYutnoriTarget, 4.2 * k);
      }
    }
    // The goal: past the start corner.
    final (gx, gy) = YutnoriLayout.goal;
    final arrow = Paint()
      ..color = const Color(Tokens.colorYutnoriStart)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawLine(b.at(gx - 5, gy - 5), b.at(gx + 2, gy + 2), arrow)
      ..drawPath(
        Path()
          ..moveTo(b.at(gx + 2, gy - 3).dx, b.at(gx + 2, gy - 3).dy)
          ..lineTo(b.at(gx + 2, gy + 2).dx, b.at(gx + 2, gy + 2).dy)
          ..lineTo(b.at(gx - 3, gy + 2).dx, b.at(gx - 3, gy + 2).dy),
        arrow,
      );
    if (targets.containsKey(yutDone)) canvas.drawCircle(b.at(gx, gy), 6 * k, _line(Tokens.colorYutnoriTarget, 1.4 * k));
    _tray(canvas, b, 1);
    _tray(canvas, b, 0);
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
