import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Rank and suit glyphs (symbols, not texts): rank = c mod 8, suit = c div 8.
const _ranks = ['7', '8', '9', 'Q', 'K', '10', 'A', 'J'];
const _suits = ['♦', '♥', '♠', '♣'];
const _accent = Color(Tokens.colorBrandAccent);
const _text = Color(Tokens.colorUiText);
const _muted = Color(Tokens.colorUiTextMuted);

/// Simplified skat: the two NPCs above, the trick in the middle, trump and the count you play for
/// under it, your hand in two rows. Bids, trump and the discard use the same row of buttons.
class SkatGame implements Minigame {
  const SkatGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.skat]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) => MinigameShell(
    id: MinigameId.skat,
    env: env,
    rules: const [MessageKey.skatRules1, MessageKey.skatRules2, MessageKey.skatRules3],
    timeCapS: env.tuning.minigames.skat.timeCapS,
    onFinish: onFinish,
    body: (context, shell, hooks) => _SkatBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
  );
}

class _SkatBody extends StatefulWidget {
  const _SkatBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_SkatBody> createState() => _SkatBodyState();
}

/// Hand order: trumps first from the strongest, then the suits from clubs, high cards first.
List<int> _sorted(List<int> hand, int trump) {
  final t = trump < 0 ? skatGrand : trump;
  int key(int c) => (isTrump(c, t) ? 1000 : suitOf(c) * 100) + powerOf(c, t);
  return [...hand]..sort((a, b) => key(b) - key(a));
}

class _SkatBodyState extends State<_SkatBody> with DealTurns {
  final SkatRules _rules = SkatRules();
  late final TuningMinigamesSkat _tm = widget.env.tuning.minigames.skat;
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late SkatState _s = _rules.start(SkatConfig.fromTuning(_tm), widget.ctx.seed);

  /// Cards picked for the discard.
  List<int> _sel = const [];

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);
  late final List<String> _names = [t(MessageKey.mgSeatYou), t(MessageKey.mgSeatLeft), t(MessageKey.mgSeatRight)];
  late final List<String> _bids = [t(MessageKey.skatBidPass), t(MessageKey.skatBidSuit), t(MessageKey.skatGrand)];

  bool get _mine => !_s.over && _s.phase != 'score' && _s.turn == 0;

  @override
  ShellController get shell => widget.shell;

  /// A finished trick stays on the table for a moment before an NPC leads the next one.
  @override
  double get thinkS =>
      _s.phase == 'play' && _s.trick.isEmpty && _s.lastTrick.winner >= 0 ? _tm.trickHoldS : _tm.aiThinkS;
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
    setState(() => _s = _rules.apply(_s, const SkatAction.timeout()));
    shell.finish(outcome!);
  }

  void _play(SkatAction a) {
    if (_s.over) return;
    setState(() {
      _s = _rules.apply(_s, a);
      if (_s.phase != 'discard') _sel = const [];
    });
    _status();
    after();
  }

  void _tap(SkatAction a) {
    if (shell.paused || _s.over || _rules.actor(_s) != 0) return;
    _play(a);
  }

  void _choose(int c) {
    if (shell.paused) return;
    setState(() {
      if (_sel.contains(c)) {
        _sel = [
          for (final x in _sel)
            if (x != c) x,
        ];
      } else {
        _sel = [if (_sel.isNotEmpty) _sel.last, c];
      }
    });
  }

  Widget _tag(String label, int color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(color: Color(color), borderRadius: BorderRadius.circular(Tokens.radiusPill)),
    child: Text(
      label,
      style: const TextStyle(color: Color(Tokens.colorSkatBlack), fontSize: 13, fontWeight: FontWeight.w800),
    ),
  );

  Widget _seat(int i) {
    final bid = _s.phase == 'bid' ? _s.bids[i] : -1;
    return Container(
      key: ValueKey('seat-$i'),
      padding: const EdgeInsets.symmetric(horizontal: Tokens.spaceSm, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(
          color: _rules.actor(_s) == i && !_s.over && !waiting ? _accent : Colors.transparent,
          width: 2,
        ),
        borderRadius: BorderRadius.circular(Tokens.radiusButton),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Tokens.spaceSm,
            children: [
              Text.rich(
                TextSpan(
                  text: '${_names[i]} ',
                  children: [
                    TextSpan(
                      text: t(MessageKey.skatScore, {'n': signed(_s.scores[i])}),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                style: const TextStyle(color: _text, fontSize: 14),
              ),
              if (i == 0 && _s.solo == 0) _tag(t(MessageKey.skatSoloTag), Tokens.colorSkatTrump),
              if (i == 0 && bid >= 0) _tag(_bids[bid], Tokens.colorSkatCard),
            ],
          ),
          if (i > 0)
            SizedBox(
              height: 24,
              width: 16 + 10.0 * math.max(0, _s.hands[i].length - 1),
              child: Stack(
                children: [
                  for (var k = 0; k < _s.hands[i].length; k++)
                    Positioned(left: k * 10, top: 0, bottom: 0, width: 16, child: const _Back(radius: 3, line: 1)),
                ],
              ),
            ),
          if (i > 0 && _s.solo == i) _tag(t(MessageKey.skatSoloTag), Tokens.colorSkatTrump),
          if (i > 0 && bid >= 0) _tag(_bids[bid], Tokens.colorSkatCard),
        ],
      ),
    );
  }

  Widget _trick() => LayoutBuilder(
    builder: (context, c) {
      final live = _s.trick.isNotEmpty;
      final cards = live ? _s.trick : _s.lastTrick.cards;
      final leader = live ? _s.leader : _s.lastTrick.leader;
      // Two overlapping rows of cards must fit the height.
      final h = math.min(c.maxHeight / 1.7, 138.0), w = h * 0.72;
      if (_s.phase == 'bid') {
        // The two hidden cards lie in the middle until the soloist takes them.
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: Tokens.spaceSm,
          children: [for (var i = 0; i < 2; i++) SizedBox(width: w, height: h, child: const _Back(radius: 7, line: 2))],
        );
      }
      // Seat → place in card sizes from the centre: you below, left, right.
      const at = [Offset(0, 0.32), Offset(-0.8, -0.32), Offset(0.8, -0.32)];
      return Stack(
        children: [
          for (final (k, card) in cards.indexed)
            Positioned(
              left: c.maxWidth / 2 + (at[(leader + k) % 3].dx - 0.5) * w,
              top: c.maxHeight / 2 + (at[(leader + k) % 3].dy - 0.5) * h,
              width: w,
              height: h,
              child: SkatCard(card, trump: _s.trump, ring: !live && (leader + k) % 3 == _s.lastTrick.winner),
            ),
        ],
      );
    },
  );

  Widget _sheet() {
    final l = _s.last;
    return DealSheet(
      title: t(l.won ? MessageKey.skatWon : MessageKey.skatLost, {'name': _names[l.solo]}),
      lines: [
        t(MessageKey.skatCards, {'solo': l.points, 'rest': 120 - l.points}),
        if (l.schneider) t(MessageKey.skatSchneider),
      ],
      rows: [
        Text(
          '${_names[l.solo]} ${signed(l.value, plus: true)}',
          style: const TextStyle(color: _accent, fontSize: 22, fontWeight: FontWeight.w700),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: Tokens.spaceLg,
          children: [
            for (var i = 0; i < 3; i++)
              Column(
                children: [
                  Text(_names[i], style: const TextStyle(color: _text, fontSize: 15)),
                  Text(
                    signed(_s.scores[i]),
                    style: const TextStyle(color: _text, fontSize: 19, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
          ],
        ),
      ],
      button: t(_s.deal >= _tm.deals ? MessageKey.mgShowResult : MessageKey.mgNextDeal),
      onTap: () => _tap(const SkatAction.next()),
    );
  }

  Widget _trumpLine() {
    const bold = TextStyle(color: _text, fontSize: 14, fontWeight: FontWeight.w700);
    if (_s.trump < 0) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Text(_s.solo >= 0 ? t(MessageKey.skatSoloNow, {'name': _names[_s.solo]}) : '', style: bold),
      );
    }
    return Row(
      children: [
        Expanded(
          child: _s.trump == skatGrand
              ? Text.rich(
                  TextSpan(
                    text: t(MessageKey.skatGrand),
                    children: [
                      TextSpan(
                        text: ' ♣ ♠ ♥ ♦ ${t(MessageKey.skatJacks)}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
                      ),
                    ],
                  ),
                  style: bold,
                )
              : Row(
                  children: [
                    Text(t(MessageKey.skatTrump, {'suit': ''}), style: bold),
                    _SuitChip(_s.trump),
                  ],
                ),
        ),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _s.solo == 0
                  ? t(MessageKey.skatMine, {'n': _s.points[0]})
                  : t(MessageKey.skatDefence, {'n': _s.points[1]}),
              style: const TextStyle(color: _text, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _note() {
    var text = '';
    if (_s.phase == 'bid') {
      text = t(_mine ? MessageKey.skatBidAsk : MessageKey.skatBidWait);
    } else if (_s.phase == 'trump' && _mine) {
      text = _s.forced ? t(MessageKey.skatForced, {'name': _names[0]}) : t(MessageKey.skatPickTrump);
    } else if (_s.phase == 'discard' && _mine) {
      text = t(MessageKey.skatDiscard, {'n': _sel.length});
    } else if (_s.forced && _s.phase == 'play' && _s.tricks == 0 && _s.solo != 0) {
      text = t(MessageKey.skatForced, {'name': _names[_s.solo]});
    }
    if (text.isEmpty) return const SizedBox.shrink();
    final hint = _mine && _s.phase == 'bid' ? _rules.advice(_s.hands[0]) : null;
    return Column(
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _text, fontSize: 16),
        ),
        // What a careful player would bid with this hand: a newcomer cannot judge it yet.
        if (hint != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: Tokens.spaceXs,
            children: [
              Text(
                t(MessageKey.skatHint, {'bid': _bids[hint.bid]}),
                style: const TextStyle(color: _muted, fontSize: 14),
              ),
              if (hint.bid == 1) _SuitChip(hint.suit),
            ],
          ),
      ],
    );
  }

  List<Widget> _buttons() {
    if (!_mine) return const [];
    switch (_s.phase) {
      case 'bid':
        return [
          for (final a in _rules.legalActions(_s))
            DealButton(
              key: ValueKey('bid-${a.value}'),
              ghost: a.value == 0,
              onTap: () => _tap(a),
              child: Text(_bids[a.value]),
            ),
        ];
      case 'trump':
        return [
          for (final i in const [3, 2, 1, 0, skatGrand])
            DealButton(
              key: ValueKey('trump-$i'),
              onTap: () => _tap(SkatAction.trump('player', i)),
              child: i == skatGrand ? Text(_bids[2], maxLines: 1) : _SuitChip(i),
            ),
        ];
      case 'discard':
        return [
          DealButton(
            key: const ValueKey('discard'),
            onTap: _sel.length == 2 ? () => _tap(SkatAction.discard('player', [..._sel]..sort())) : null,
            child: Text(t(MessageKey.skatDiscardBtn)),
          ),
        ];
    }
    return const [];
  }

  Widget _hand(double cardWidth) {
    final own = _sorted(_s.hands[0], _s.trump);
    final legal = _mine && _s.phase == 'play' ? _rules.legalCards(_s).toSet() : const <int>{};
    final per = own.length > 10 ? 6 : 5;
    return LayoutBuilder(
      builder: (context, c) {
        final w = math.min(cardWidth, (c.maxWidth - 4.0 * (per - 1)) / per);
        Widget card(int x) {
          final discard = _mine && _s.phase == 'discard';
          return GestureDetector(
            key: ValueKey('card-$x'),
            onTap: discard
                ? () => _choose(x)
                : legal.contains(x)
                ? () => _tap(SkatAction.play('player', x))
                : null,
            child: Transform.translate(
              offset: Offset(0, _sel.contains(x) ? -8 : 0),
              child: Opacity(
                opacity: _mine && _s.phase == 'play' && !legal.contains(x) ? 0.45 : 1,
                child: SizedBox(
                  width: w,
                  height: w / 0.72,
                  child: SkatCard(x, trump: _s.trump, ring: _sel.contains(x)),
                ),
              ),
            ),
          );
        }

        return SizedBox(
          width: per * w + (per - 1) * 4,
          height: 2 * cardWidth / 0.72 + 4,
          child: Wrap(spacing: 4, runSpacing: 4, children: [for (final x in own) card(x)]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = Text(
      t(MessageKey.mgDealOf, {'n': _s.deal, 'total': _tm.deals}),
      textAlign: TextAlign.center,
      style: const TextStyle(color: _muted),
    );
    final table = Container(
      decoration: BoxDecoration(
        color: const Color(Tokens.colorSkatFelt),
        borderRadius: BorderRadius.circular(Tokens.radiusButton),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.all(Tokens.spaceSm),
            child: Column(
              children: [
                SizedBox(
                  height: 78,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final i in const [1, 2]) Expanded(child: Center(heightFactor: 1, child: _seat(i))),
                    ],
                  ),
                ),
                Expanded(child: _trick()),
              ],
            ),
          ),
          if (sheetDue) _sheet(),
        ],
      ),
    );
    final buttons = _buttons();
    final row = buttons.isEmpty
        ? const SizedBox.shrink()
        : Row(
            spacing: Tokens.spaceSm,
            children: [for (final (i, b) in buttons.indexed) Expanded(flex: i == 4 ? 3 : 2, child: b)],
          );
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceSm),
      child: LayoutBuilder(
        builder: (context, c) => dealWide(c)
            ? Row(
                spacing: Tokens.spaceMd,
                children: [
                  Expanded(
                    child: Column(
                      spacing: Tokens.spaceXs,
                      children: [
                        info,
                        Expanded(child: table),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: math.min(c.maxWidth * 0.46, 420),
                    child: Column(
                      spacing: Tokens.spaceXs,
                      children: [
                        _trumpLine(),
                        _seat(0),
                        _note(),
                        const Spacer(),
                        row,
                        _hand(c.maxHeight < 340 ? 44 : 52),
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                spacing: Tokens.spaceXs,
                children: [
                  info,
                  Expanded(child: table),
                  _trumpLine(),
                  _seat(0),
                  _note(),
                  row,
                  _hand(66),
                ],
              ),
      ),
    );
  }
}

Color _suitColor(int s) => Color(s < 2 ? Tokens.colorSkatRed : Tokens.colorSkatBlack);

/// A suit symbol on a small piece of card (trump line, buttons).
class _SuitChip extends StatelessWidget {
  const _SuitChip(this.suit);

  final int suit;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: BoxDecoration(color: const Color(Tokens.colorSkatCard), borderRadius: BorderRadius.circular(5)),
    child: Text(_suits[suit], style: TextStyle(color: _suitColor(suit), fontSize: 16, height: 1.25)),
  );
}

/// The back of a card.
class _Back extends StatelessWidget {
  const _Back({required this.radius, required this.line});

  final double radius, line;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(Tokens.colorSkatBack),
      border: Border.all(color: const Color(Tokens.colorSkatBackLine), width: line),
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// One card face filling its box (0.72 : 1); the cards that are [trump] now have a gold foot.
class SkatCard extends StatelessWidget {
  const SkatCard(this.card, {super.key, required this.trump, this.ring = false});

  final int card, trump;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final color = _suitColor(suitOf(card));
    final suit = _suits[suitOf(card)];
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final corner = math.min(19.0, w * 0.3);
        return Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(Tokens.colorSkatCard),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: Color(ring ? Tokens.colorSkatTrump : Tokens.colorSkatCardEdge),
              width: ring ? 3 : 1,
            ),
          ),
          child: Stack(
            children: [
              if (trump >= 0 && isTrump(card, trump))
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 5,
                  child: ColoredBox(color: Color(Tokens.colorSkatTrump)),
                ),
              Positioned(
                left: 4,
                top: 2,
                child: Column(
                  children: [
                    Text(
                      _ranks[rankOf(card)],
                      style: TextStyle(color: color, fontSize: corner, height: 1.05, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      suit,
                      style: TextStyle(color: color, fontSize: corner * 0.8, height: 1.05),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 4,
                bottom: 5,
                child: Text(
                  suit,
                  style: TextStyle(color: color, fontSize: math.min(32.0, w * 0.48), height: 1),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
