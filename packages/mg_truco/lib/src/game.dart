import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'art.dart';
import 'rules.dart';

const _accent = Color(Tokens.colorBrandAccent);
const _text = Color(Tokens.colorUiText);
const _muted = Color(Tokens.colorUiTextMuted);

/// What a side said, as shown in its bubble.
const _said = {
  'truco2': MessageKey.trucoCall2,
  'truco3': MessageKey.trucoCall3,
  'truco4': MessageKey.trucoCall4,
  'envido': MessageKey.trucoEnvido,
  'real': MessageKey.trucoReal,
  'falta': MessageKey.trucoFalta,
  'quiero': MessageKey.trucoYes,
  'no': MessageKey.trucoNo,
};

/// Truco one on one: the rival above, the three tricks side by side, your hand with the strength of
/// each card below, and the bets that are legal now as buttons.
class TrucoGame implements Minigame {
  const TrucoGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.truco]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) => MinigameShell(
    id: MinigameId.truco,
    env: env,
    rules: const [MessageKey.trucoRules1, MessageKey.trucoRules2, MessageKey.trucoRules3],
    timeCapS: env.tuning.minigames.truco.timeCapS,
    onFinish: onFinish,
    body: (context, shell, hooks) => _TrucoBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
  );
}

class _TrucoBody extends StatefulWidget {
  const _TrucoBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_TrucoBody> createState() => _TrucoBodyState();
}

class _TrucoBodyState extends State<_TrucoBody> with DealTurns {
  final TrucoRules _rules = TrucoRules();
  late final TuningMinigamesTruco _tm = widget.env.tuning.minigames.truco;
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late TrucoState _s = _rules.start(TrucoConfig.fromTuning(_tm), widget.ctx.seed);

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);
  late final List<String> _names = [t(MessageKey.mgSeatYou), t(MessageKey.trucoRival)];

  bool get _mine => !_s.over && _s.phase == 'play' && _s.turn == 0;
  bool get _asked => _mine && (_s.envido.ask || _s.truco.ask > 0);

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
          : t(MessageKey.opponentTurn),
    );
  }

  void _timeout() {
    if (_s.over) return;
    stopTurns();
    setState(() => _s = _rules.apply(_s, const TrucoAction.timeout()));
    shell.finish(outcome!);
  }

  void _play(TrucoAction a) {
    if (_s.over) return;
    setState(() => _s = _rules.apply(_s, a));
    _status();
    after();
  }

  void _tap(TrucoAction a) {
    if (shell.paused || _s.over || _rules.actor(_s) != 0) return;
    _play(a);
  }

  String _call(int value) => t(_said['truco$value']!);

  Widget _side(int i) {
    final said = _s.said[i];
    return Container(
      key: ValueKey('side-$i'),
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: Tokens.spaceSm),
      decoration: BoxDecoration(
        border: Border.all(color: !_s.over && !waiting && _s.turn == i ? _accent : Colors.transparent, width: 2),
        borderRadius: BorderRadius.circular(Tokens.radiusButton),
      ),
      child: Row(
        spacing: Tokens.spaceXs,
        children: [
          Text.rich(
            TextSpan(
              text: '${_names[i]} ',
              children: [
                TextSpan(
                  text: '${_s.scores[i]}',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            style: const TextStyle(color: _text, fontSize: 15, height: 1.1),
          ),
          if (_s.mano == i)
            // Nearly all the free width; the spacer before the bubble gets the rest.
            Flexible(
              flex: 20,
              child: Text(
                t(MessageKey.trucoMano),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ),
          if (i == 1)
            for (var k = 0; k < _s.hands[1].length; k++)
              Container(
                width: 16,
                height: 24,
                decoration: BoxDecoration(
                  color: const Color(Tokens.colorTrucoBack),
                  border: Border.all(color: const Color(Tokens.colorTrucoBackLine)),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          if (said.isNotEmpty) ...[
            const Spacer(),
            Container(
              key: ValueKey('said-$i'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(Tokens.colorTrucoBubble),
                borderRadius: BorderRadius.circular(Tokens.radiusPill),
              ),
              child: Text(
                t(_said[said]!),
                maxLines: 1,
                style: const TextStyle(
                  color: Color(Tokens.colorTrucoInk),
                  fontSize: 14,
                  height: 1.3,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _envidoLine() {
    final e = _s.envido;
    if (e.winner < 0) return '';
    final how = e.counts[0] >= 0
        ? t(MessageKey.trucoEnvidoShown, {'you': e.counts[0], 'rival': e.counts[1]})
        : t(MessageKey.trucoEnvidoRefused);
    return '$how · ${t(MessageKey.trucoGain, {'name': _names[e.winner], 'n': e.points})}';
  }

  Widget _sheet() {
    final l = _s.last;
    final left = _s.hands[1];
    return DealSheet(
      title: t(MessageKey.trucoGain, {'name': _names[l.winner], 'n': l.points}),
      lines: [
        t(switch (l.how) {
          'tricks' => MessageKey.trucoHandTricks,
          'declined' => MessageKey.trucoHandRefused,
          _ => MessageKey.trucoHandEnvido,
        }),
        if (_s.envido.winner >= 0 && l.how != 'envido') _envidoLine(),
        if (l.how == 'envido' && _s.envido.counts[0] >= 0)
          t(MessageKey.trucoEnvidoShown, {'you': _s.envido.counts[0], 'rival': _s.envido.counts[1]}),
      ],
      rows: [
        if (left.isNotEmpty)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: Tokens.spaceXs,
            children: [
              Text(_names[1], style: const TextStyle(color: _text, fontSize: 15)),
              for (final c in left) SizedBox(width: 42, child: TrucoCard(c)),
            ],
          ),
      ],
      button: t(_s.scores.reduce(math.max) >= _tm.target ? MessageKey.mgShowResult : MessageKey.mgNextDeal),
      onTap: () => _tap(const TrucoAction.next()),
    );
  }

  Widget _trick(int k) {
    final won = k < _s.tricks.length ? _s.tricks[k] : -2;
    Widget slot(int i) => Expanded(
      child: Center(
        child: k < _s.table[i].length ? TrucoCard(_s.table[i][k], ring: won == i) : const TrucoCard.empty(),
      ),
    );
    return Column(
      children: [
        slot(1),
        SizedBox(
          height: 18,
          child: Text(
            won == -1 ? t(MessageKey.trucoTie) : '',
            style: const TextStyle(
              color: Color(Tokens.colorTrucoHighlight),
              fontSize: 13,
              height: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        slot(0),
      ],
    );
  }

  String _question() {
    if (_s.envido.ask) {
      final calls = _s.envido.calls;
      return t(MessageKey.trucoAsk, {
        'call': t(_said[calls.last]!),
        'n': _rules.envidoPoints(_s, calls),
        'm': _rules.refusedPoints(_s),
      });
    }
    return t(MessageKey.trucoAsk, {'call': _call(_s.truco.ask), 'n': _s.truco.ask, 'm': _s.truco.value});
  }

  Widget _note() {
    final count = t(MessageKey.trucoCount, {
      'n': envidoOf([..._s.hands[0], ..._s.table[0]]),
    });
    final line = _envidoLine();
    const quiet = TextStyle(color: _muted, fontSize: 15);
    if (!_asked) {
      return Text(
        line.isNotEmpty
            ? line
            : _s.tricks.isEmpty
            ? count
            : '',
        textAlign: TextAlign.center,
        style: quiet,
      );
    }
    return Column(
      children: [
        Text(
          _question(),
          textAlign: TextAlign.center,
          style: const TextStyle(color: _text, fontSize: 15, fontWeight: FontWeight.w700),
        ),
        if (_s.envido.ask) Text(count, style: quiet),
      ],
    );
  }

  Widget _hand(double width) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: Tokens.spaceMd,
    children: [
      for (final c in _s.hands[0])
        Flexible(
          child: GestureDetector(
            key: ValueKey('card-$c'),
            onTap: _mine && !_asked ? () => _tap(TrucoAction.play('player', c)) : null,
            child: Opacity(
              opacity: _mine && !_asked ? 1 : 0.6,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: width, child: TrucoCard(c)),
                  Text(
                    t(MessageKey.trucoStrength, {'n': strengthOf(c)}),
                    maxLines: 1,
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );

  /// Legal bets, three in a row.
  Widget _buttons({required bool compact}) {
    String label(String op) => switch (op) {
      'truco' => _call((_s.truco.ask > 0 ? _s.truco.ask : _s.truco.value) + 1),
      'accept' => t(MessageKey.trucoAccept),
      'decline' => t(MessageKey.trucoDecline),
      _ => t(_said[op]!),
    };
    final bets = [
      if (_mine)
        for (final a in _rules.legalActions(_s))
          if (a.op != 'play') a,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: Tokens.spaceXs,
      children: [
        for (var i = 0; i < bets.length; i += 3)
          Row(
            spacing: Tokens.spaceSm,
            children: [
              for (final a in bets.skip(i).take(3))
                Expanded(
                  child: DealButton(
                    key: ValueKey('bet-${a.op}'),
                    ghost: a.op != 'accept' && a.op != 'truco',
                    compact: compact,
                    onTap: () => _tap(a),
                    child: Text(label(a.op)),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = Text(
      '${t(MessageKey.mgDealTo, {'n': _s.deal, 'total': _tm.target})} · '
      '${t(MessageKey.trucoStake, {'n': _s.truco.value})}',
      textAlign: TextAlign.center,
      style: const TextStyle(color: _muted),
    );
    final table = Container(
      decoration: BoxDecoration(
        color: const Color(Tokens.colorTrucoTable),
        border: Border.all(color: const Color(Tokens.colorTrucoTableEdge), width: 4),
        borderRadius: BorderRadius.circular(Tokens.radiusButton),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.all(Tokens.spaceXs),
            child: Row(children: [for (var k = 0; k < 3; k++) Expanded(child: _trick(k))]),
          ),
          if (sheetDue) _sheet(),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceSm),
      child: LayoutBuilder(
        builder: (context, c) {
          if (dealWide(c)) {
            return Row(
              spacing: Tokens.spaceMd,
              children: [
                Expanded(
                  child: Column(
                    spacing: Tokens.spaceXs,
                    children: [
                      info,
                      _side(1),
                      Expanded(child: table),
                    ],
                  ),
                ),
                SizedBox(
                  width: math.min(c.maxWidth * 0.46, 420),
                  child: Column(
                    spacing: Tokens.spaceXs,
                    children: [
                      _side(0),
                      _note(),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: SizedBox(width: 280, child: _hand(70)),
                        ),
                      ),
                      _buttons(compact: true),
                    ],
                  ),
                ),
              ],
            );
          }
          final low = c.maxHeight < 660;
          return Column(
            spacing: Tokens.spaceXs,
            children: [
              info,
              _side(1),
              Expanded(child: table),
              _side(0),
              _note(),
              SizedBox(height: low ? 118 : 152, child: _hand(low ? 64 : 86)),
              SizedBox(
                height: low ? 92 : 112,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: c.maxWidth,
                      child: _buttons(compact: low),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

const _suitNames = ['swords', 'clubs', 'coins', 'cups'];
const _colors = {
  'card': Tokens.colorTrucoCard,
  'cardEdge': Tokens.colorTrucoCardEdge,
  'ink': Tokens.colorTrucoInk,
  'swords': Tokens.colorTrucoSwords,
  'clubs': Tokens.colorTrucoClubs,
  'coins': Tokens.colorTrucoCoins,
  'cups': Tokens.colorTrucoCups,
};

/// One Spanish card drawn procedurally: numbers in two corners, symbols for 1–7, a figure for
/// 10–12; or the empty place of a card on the table.
class TrucoCard extends StatelessWidget {
  const TrucoCard(this.card, {super.key, this.ring = false});
  const TrucoCard.empty({super.key}) : card = -1, ring = false;

  final int card;
  final bool ring;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 60 / 92,
    child: Container(
      margin: card < 0 ? const EdgeInsets.all(Tokens.spaceXs) : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: card < 0 ? null : const Color(Tokens.colorTrucoCard),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: Color(
            card < 0
                ? Tokens.colorTrucoTableEdge
                : ring
                ? Tokens.colorTrucoHighlight
                : Tokens.colorTrucoCardEdge,
          ),
          width: ring ? 3 : 1.5,
        ),
      ),
      child: card < 0 ? null : CustomPaint(painter: _FacePainter(card, DefaultTextStyle.of(context).style.fontFamily)),
    ),
  );
}

class _FacePainter extends CustomPainter {
  const _FacePainter(this.card, this.font);

  final int card;
  final String? font;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 60, size.height / 92);
    final n = numberOf(card), suit = suitOf(card);
    for (final top in const [true, false]) {
      final p = TextPainter(
        text: TextSpan(
          text: '$n',
          style: TextStyle(
            color: Color(_colors[_suitNames[suit]]!),
            fontFamily: font,
            fontSize: 13,
            height: 1,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(canvas, top ? const Offset(4, 3) : Offset(56 - p.width, 89 - p.height));
      p.dispose();
    }
    if (n >= 10) {
      _shapes(canvas, trucoFigures[n - 10], suit);
      _symbol(canvas, suit, 47, 15, 17);
    } else {
      for (final p in trucoPlaces[n - 1]) {
        _symbol(canvas, suit, p[0], p[1], p[2]);
      }
    }
  }

  void _symbol(Canvas canvas, int suit, double x, double y, double size) {
    canvas
      ..save()
      ..translate(x - size / 2, y - size / 2)
      ..scale(size / 20);
    _shapes(canvas, trucoSymbols[suit], suit);
    canvas.restore();
  }

  void _shapes(Canvas canvas, List<TrucoShape> shapes, int suit) {
    for (final s in shapes) {
      final paint = Paint()..color = Color(_colors[s.fill == 'suit' ? _suitNames[suit] : s.fill]!);
      if (s.points.isEmpty) {
        canvas.drawCircle(Offset(s.cx, s.cy), s.r, paint);
        continue;
      }
      final path = Path()
        ..addPolygon([for (var i = 0; i < s.points.length; i += 2) Offset(s.points[i], s.points[i + 1])], true);
      canvas
        ..drawPath(path, paint)
        ..drawPath(
          path,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6
            ..strokeJoin = StrokeJoin.round,
        );
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) => old.card != card || old.font != font;
}
