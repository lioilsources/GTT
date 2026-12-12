import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'layout.dart';
import 'rules.dart';

/// Cuban dominoes: the three NPCs above, the line on the table, your ten tiles in one row below.
/// Tap a tile to play it; when it fits both ends two buttons ask which one.
class DominoGame implements Minigame {
  const DominoGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.domino]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) => MinigameShell(
    id: MinigameId.domino,
    env: env,
    rules: const [MessageKey.dominoRules1, MessageKey.dominoRules2, MessageKey.dominoRules3],
    timeCapS: env.tuning.minigames.domino.timeCapS,
    onFinish: onFinish,
    body: (context, shell, hooks) => _DominoBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
  );
}

class _DominoBody extends StatefulWidget {
  const _DominoBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_DominoBody> createState() => _DominoBodyState();
}

const _us = Color(Tokens.colorDominoUs), _them = Color(Tokens.colorDominoThem);
const _muted = Color(Tokens.colorUiTextMuted);
Color _sideColor(int seat) => seat.isEven ? _us : _them;

class _DominoBodyState extends State<_DominoBody> with DealTurns {
  final DominoRules _rules = DominoRules();
  late final TuningMinigamesDomino _tm = widget.env.tuning.minigames.domino;
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late DominoState _s = _rules.start(DominoConfig.fromTuning(_tm), widget.ctx.seed);

  /// Tile waiting for the choice of an end, −1 none.
  int _sel = -1;

  /// Index in the line of the newest tile, −1 none.
  int _newest = -1;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);
  late final List<String> _names = [
    t(MessageKey.mgSeatYou),
    t(MessageKey.mgSeatLeft),
    t(MessageKey.dominoPartner),
    t(MessageKey.mgSeatRight),
  ];
  late final List<String> _teams = [t(MessageKey.dominoUs), t(MessageKey.dominoThem)];

  bool get _mine => !_s.over && _s.phase == 'play' && _s.turn == 0;

  @override
  ShellController get shell => widget.shell;
  @override
  double get thinkS => _tm.aiThinkS;
  @override
  bool get aiTurn => !_s.over && _rules.actor(_s) != 0;
  @override
  bool get waiting => !_s.over && _s.phase == 'score';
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

  void _status() {
    if (!mounted) return;
    shell.status(
      _s.over || waiting
          ? ''
          : _mine
          ? t(MessageKey.yourTurn)
          : _names[_s.turn],
    );
  }

  void _timeout() {
    if (_s.over) return;
    stopTurns();
    setState(() => _s = _rules.apply(_s, const DominoAction.timeout()));
    shell.finish(outcome!);
  }

  void _play(DominoAction a) {
    if (_s.over) return;
    setState(() {
      if (a.op == 'play') _newest = a.side == 'l' ? 0 : _s.line.length;
      if (a.op == 'next') _newest = -1;
      _sel = -1;
      _s = _rules.apply(_s, a);
    });
    _status();
    after();
  }

  void _tap(DominoAction a) {
    if (shell.paused || _s.over || _rules.actor(_s) != 0) return;
    _play(a);
  }

  void _pick(int tile, List<DominoAction> can) {
    if (shell.paused || !_mine) return;
    if (can.length == 1) return _tap(can.first);
    setState(() => _sel = _sel == tile ? -1 : tile);
  }

  Widget _score() {
    Widget side(int i) => Text.rich(
      TextSpan(
        text: '${_teams[i]} ',
        children: [
          TextSpan(
            text: '${_s.scores[i]}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      key: ValueKey('score-$i'),
      style: TextStyle(color: _sideColor(i), fontSize: 14),
    );
    return Row(
      children: [
        side(0),
        Expanded(
          child: Text(
            t(MessageKey.mgDealTo, {'n': _s.deal, 'total': _tm.target}),
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
        ),
        side(1),
      ],
    );
  }

  Widget _seat(int i) => Container(
    padding: const EdgeInsets.all(Tokens.spaceXs),
    decoration: BoxDecoration(
      border: Border.all(
        color: !_s.over && _s.phase == 'play' && _s.turn == i
            ? const Color(Tokens.colorBrandAccent)
            : Colors.transparent,
        width: 2,
      ),
      borderRadius: BorderRadius.circular(Tokens.radiusButton),
    ),
    child: Column(
      children: [
        Text(_names[i], maxLines: 1, style: TextStyle(color: _sideColor(i), fontSize: 14, height: 1.2)),
        const SizedBox(height: 3),
        SizedBox(
          height: 18,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 2,
            children: [
              for (var k = 0; k < _s.hands[i].length; k++)
                Container(
                  width: 8,
                  decoration: BoxDecoration(
                    color: const Color(Tokens.colorDominoTileBack),
                    border: Border.all(color: const Color(Tokens.colorDominoTileEdge)),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          ),
        ),
        Text(
          _s.passed[i] ? t(MessageKey.dominoPass) : '',
          style: const TextStyle(
            color: Color(Tokens.colorUiText),
            fontSize: 13,
            height: 1.3,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  Widget _sheet() {
    final l = _s.last;
    final done = _s.scores.reduce(math.max) >= _tm.target || _s.deal >= _tm.maxDeals;
    return DealSheet(
      title: l.how == 'out' ? t(MessageKey.dominoOut, {'name': _names[l.seat]}) : t(MessageKey.dominoBlocked),
      lines: [
        l.team < 0 ? t(MessageKey.dominoTie) : t(MessageKey.dominoGain, {'team': _teams[l.team], 'n': l.points}),
      ],
      rows: [
        for (final i in const [0, 2, 1, 3])
          Row(
            children: [
              SizedBox(
                width: 76,
                child: Text(_names[i], style: TextStyle(color: _sideColor(i), fontSize: 14)),
              ),
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: Row(
                    spacing: 2,
                    children: [for (final x in _s.hands[i]) Flexible(child: SizedBox(width: 19, child: DominoTile(x)))],
                  ),
                ),
              ),
              SizedBox(
                width: 32,
                child: Text(
                  '${l.pips[i]}',
                  textAlign: TextAlign.end,
                  style: TextStyle(color: _sideColor(i), fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
      ],
      button: t(done ? MessageKey.mgShowResult : MessageKey.mgNextDeal),
      onTap: () => _tap(const DominoAction.next()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final legal = _mine ? _rules.legalActions(_s) : const <DominoAction>[];
    final canPass = legal.any((a) => a.op == 'pass');
    final ends = _rules.ends(_s);
    final note = !_mine
        ? ''
        : canPass
        ? t(MessageKey.dominoNoMove)
        : _sel >= 0
        ? t(MessageKey.dominoPick)
        : _s.line.isEmpty
        ? t(MessageKey.dominoLead)
        : t(MessageKey.dominoPlay);
    final table = Container(
      key: const ValueKey('domino-table'),
      decoration: BoxDecoration(
        color: const Color(Tokens.colorDominoTable),
        border: Border.all(color: const Color(Tokens.colorDominoTableEdge), width: 4),
        borderRadius: BorderRadius.circular(Tokens.radiusButton),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.all(Tokens.spaceXs),
            child: CustomPaint(painter: _LinePainter(_s.line, _s.first, _newest)),
          ),
          if (sheetDue) _sheet(),
        ],
      ),
    );
    final seats = Row(
      children: [
        for (final i in const [1, 2, 3]) Expanded(child: _seat(i)),
      ],
    );
    final noteLine = Text(
      note,
      textAlign: TextAlign.center,
      style: const TextStyle(color: _muted),
    );
    Widget end(String side, MessageKey k, int n) => Expanded(
      child: DealButton(
        key: ValueKey('end-$side'),
        onTap: () => _tap(DominoAction.play('player', _sel, side)),
        child: Text(t(k, {'n': n})),
      ),
    );
    final buttons = SizedBox(
      height: 50,
      child: _sel >= 0 && ends.isNotEmpty
          ? Row(
              spacing: Tokens.spaceSm,
              children: [end('l', MessageKey.dominoEndLeft, ends[0]), end('r', MessageKey.dominoEndRight, ends[1])],
            )
          : canPass
          ? SizedBox(
              width: double.infinity,
              child: DealButton(
                key: const ValueKey('pass'),
                onTap: () => _tap(const DominoAction.pass('player')),
                child: Text(t(MessageKey.dominoPass)),
              ),
            )
          : null,
    );
    Widget hand(double maxTile) => SizedBox(
      height: maxTile * 2 + 8,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 3,
        children: [
          for (final x in _s.hands[0])
            Flexible(
              child: Builder(
                builder: (context) {
                  final can = [
                    for (final a in legal)
                      if (a.op == 'play' && a.tile == x) a,
                  ];
                  return GestureDetector(
                    key: ValueKey('tile-$x'),
                    onTap: can.isEmpty ? null : () => _pick(x, can),
                    child: Opacity(
                      opacity: _mine && can.isEmpty ? 0.4 : 1,
                      child: Transform.translate(
                        offset: Offset(0, x == _sel ? -8 : 0),
                        child: SizedBox(width: maxTile, child: DominoTile(x)),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceSm),
      child: LayoutBuilder(
        builder: (context, c) => dealWide(c)
            ? Row(
                spacing: Tokens.spaceMd,
                children: [
                  Expanded(child: table),
                  SizedBox(
                    width: math.min(c.maxWidth * 0.46, 420),
                    child: Column(
                      spacing: Tokens.spaceXs,
                      children: [_score(), seats, noteLine, const Spacer(), buttons, hand(38)],
                    ),
                  ),
                ],
              )
            : Column(
                spacing: Tokens.spaceXs,
                children: [
                  _score(),
                  seats,
                  Expanded(child: table),
                  noteLine,
                  buttons,
                  hand(44),
                ],
              ),
      ),
    );
  }
}

/// Pips 0–9 on a 3 × 3 grid, read row by row.
const _pips = ['', '4', '08', '048', '0268', '02468', '023568', '0234568', '01235678', '012345678'];

/// One tile in its own box of 1 × 2 units (100 each); [a] on top, or at the left when lying.
void _paintTile(Canvas canvas, int a, int b, {required bool vertical, bool newest = false}) {
  final w = vertical ? 100.0 : 200.0, h = vertical ? 200.0 : 100.0;
  final body = RRect.fromLTRBR(3, 3, w - 3, h - 3, const Radius.circular(14));
  canvas.drawRRect(body, Paint()..color = const Color(Tokens.colorDominoTile));
  canvas.drawRRect(
    body,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = newest ? 12 : 5
      ..color = Color(newest ? Tokens.colorDominoFirst : Tokens.colorDominoTileEdge),
  );
  final line = Paint()
    ..strokeWidth = 4
    ..color = const Color(Tokens.colorDominoDivider);
  vertical
      ? canvas.drawLine(const Offset(16, 100), const Offset(84, 100), line)
      : canvas.drawLine(const Offset(100, 16), const Offset(100, 84), line);
  final pip = Paint()..color = const Color(Tokens.colorDominoPip);
  for (final (k, n) in [a, b].indexed) {
    for (final c in _pips[n].codeUnits) {
      final i = c - 0x30;
      final u = 24.0 + (i % 3) * 26, v = 24.0 + (i ~/ 3) * 26;
      // A lying tile is the upright one turned by 90°, so the pips turn with it.
      canvas.drawCircle(vertical ? Offset(u, v + k * 100) : Offset(v + k * 100, 100 - u), 10, pip);
    }
  }
}

/// A standing tile of the double-nine set.
class DominoTile extends StatelessWidget {
  const DominoTile(this.tile, {super.key});

  final int tile;

  @override
  Widget build(BuildContext context) => AspectRatio(aspectRatio: 0.5, child: CustomPaint(painter: _TilePainter(tile)));
}

class _TilePainter extends CustomPainter {
  const _TilePainter(this.tile);

  final int tile;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    _paintTile(canvas, dominoTiles[tile][0], dominoTiles[tile][1], vertical: true);
  }

  @override
  bool shouldRepaint(_TilePainter old) => old.tile != tile;
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.line, this.first, this.newest);

  final List<List<int>> line;
  final int first, newest;

  @override
  void paint(Canvas canvas, Size size) {
    if (line.isEmpty) return;
    // A tall table takes shorter rows and larger tiles.
    final row = size.height > size.width * 1.2 ? 13 : 18;
    final p = layoutLine(line, first, row);
    final (x0, y0, x1, y1) = lineBounds(p);
    final k = math.min(size.width / math.max(row.toDouble(), x1 - x0), size.height / math.max(6.0, y1 - y0));
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(k)
      ..translate(-(x0 + x1) / 2, -(y0 + y1) / 2);
    for (final (i, t) in p.indexed) {
      canvas
        ..save()
        ..translate(t.x, t.y)
        ..scale(0.01);
      _paintTile(canvas, t.a, t.b, vertical: t.vertical, newest: i == newest);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.line != line || old.first != first || old.newest != newest;
}
