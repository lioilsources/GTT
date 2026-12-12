import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

const _accent = Color(Tokens.colorBrandAccent);
const _text = Color(Tokens.colorUiText);
const _muted = Color(Tokens.colorUiTextMuted);
const _highlight = Color(Tokens.colorScopaHighlight);

const _colors = LatinColors({
  'card': Tokens.colorScopaCard,
  'cardEdge': Tokens.colorScopaCardEdge,
  'ink': Tokens.colorScopaInk,
  'swords': Tokens.colorScopaSwords,
  'clubs': Tokens.colorScopaClubs,
  'coins': Tokens.colorScopaCoins,
  'cups': Tokens.colorScopaCups,
  'highlight': Tokens.colorScopaHighlight,
});

/// One card: its value 1–10 in the corners, figures for 8–10.
class ScopaCard extends StatelessWidget {
  const ScopaCard(this.card, {super.key, this.ring = false});

  final int card;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final v = valueOf(card);
    return LatinCard(suit: suitOf(card), face: v < 8 ? v : v + 2, label: v, colors: _colors, ring: ring);
  }
}

/// Widest card at which [n] cards of 60 : 92 fit into [size].
double fitCards(int n, Size size, {double gap = 8, double max = 104}) {
  var best = 0.0;
  for (var cols = 1; cols <= math.max(1, n); cols++) {
    final rows = (n / cols).ceil();
    final w = (size.width - gap * (cols - 1)) / cols;
    final h = (size.height - gap * (rows - 1)) / rows * 60 / 92;
    best = math.max(best, math.min(w, h));
  }
  return math.max(20, math.min(best, max)).floorToDouble();
}

/// Scopa one on one: the rival above, the open table, your pile and hand below. A card with one
/// possible capture plays at once; with more, the sets are offered as buttons.
class ScopaGame implements Minigame {
  const ScopaGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.scopa]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) => MinigameShell(
    id: MinigameId.scopa,
    env: env,
    rules: const [MessageKey.scopaRules1, MessageKey.scopaRules2, MessageKey.scopaRules3],
    ruleArgs: {'target': env.tuning.minigames.scopa.target},
    timeCapS: env.tuning.minigames.scopa.timeCapS,
    onFinish: onFinish,
    body: (context, shell, hooks) => _ScopaBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
  );
}

class _ScopaBody extends StatefulWidget {
  const _ScopaBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_ScopaBody> createState() => _ScopaBodyState();
}

class _ScopaBodyState extends State<_ScopaBody> with DealTurns {
  final ScopaRules _rules = ScopaRules();
  final Toast _toast = Toast();
  late final TuningMinigamesScopa _tm = widget.env.tuning.minigames.scopa;
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late ScopaState _s = _rules.start(ScopaConfig.fromTuning(_tm), widget.ctx.seed);

  /// The hand card waiting for the choice of what it takes, −1 none.
  int _picked = -1;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);
  late final List<String> _names = [t(MessageKey.mgSeatYou), t(MessageKey.mgSeatRival)];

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

  @override
  void dispose() {
    _toast.dispose();
    super.dispose();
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
    setState(() {
      _picked = -1;
      _s = _rules.apply(_s, const ScopaAction.timeout());
    });
    shell.finish(outcome!);
  }

  void _play(ScopaAction a) {
    if (_s.over) return;
    setState(() {
      _s = _rules.apply(_s, a);
      _picked = -1;
    });
    if (a.op == 'play' && _s.move.scopa) _toast.show(t(MessageKey.scopaSweep));
    _status();
    after();
  }

  void _tap(ScopaAction a) {
    if (shell.paused || _s.over || _rules.actor(_s) != 0) return;
    _play(a);
  }

  void _pick(int card, List<List<int>> sets) {
    if (shell.paused || !_mine) return;
    if (sets.length < 2) {
      _tap(ScopaAction.play('player', card, sets.firstOrNull ?? const []));
      return;
    }
    setState(() => _picked = _picked == card ? -1 : card);
  }

  Widget _side(int i) {
    final pile = _s.taken[i];
    final coins = pile.where((c) => suitOf(c) == scopaCoins).length;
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
          if (i == 1)
            for (var k = 0; k < _s.hands[1].length; k++)
              Container(
                width: 16,
                height: 24,
                decoration: BoxDecoration(
                  color: const Color(Tokens.colorScopaBack),
                  border: Border.all(color: const Color(Tokens.colorScopaBackLine)),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: t(MessageKey.scopaPile, {'n': pile.length, 'm': coins}),
                children: [
                  if (_s.scope[i] > 0)
                    TextSpan(
                      text: ' +${_s.scope[i]}',
                      style: const TextStyle(color: _highlight, fontWeight: FontWeight.w700),
                    ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: const TextStyle(color: _muted, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sheet() {
    final l = _s.last;
    Widget row(String label, String a, String b, int win) {
      Text cell(String v, int i) => Text(
        v,
        maxLines: 1,
        textAlign: TextAlign.center,
        style: TextStyle(color: win == i ? _highlight : _muted, fontSize: 15, fontWeight: FontWeight.w700),
      );
      return Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: _muted, fontSize: 15)),
          ),
          SizedBox(width: 72, child: cell(a, 0)),
          SizedBox(width: 72, child: cell(b, 1)),
        ],
      );
    }

    Widget pair(MessageKey label, List<int> p) => row(
      t(label),
      '${p[0]}',
      '${p[1]}',
      p[0] == p[1]
          ? -1
          : p[0] > p[1]
          ? 0
          : 1,
    );
    final seven = l.settebello;
    return DealSheet(
      title: t(MessageKey.scopaGain, {'you': l.gain[0], 'rival': l.gain[1]}),
      rows: [
        row('', _names[0], _names[1], -1),
        pair(MessageKey.scopaRowCards, l.cards),
        pair(MessageKey.scopaRowCoins, l.coins),
        row(t(MessageKey.scopaRowSeven), seven == 0 ? '+1' : '', seven == 1 ? '+1' : '', seven),
        pair(MessageKey.scopaRowPrime, l.prime),
        pair(MessageKey.scopaRowSweeps, l.scope),
      ],
      button: t(_rules.decided(_s) ? MessageKey.mgShowResult : MessageKey.mgNextDeal),
      onTap: () => _tap(const ScopaAction.next()),
    );
  }

  Widget _table() {
    final offered = {
      if (_picked >= 0)
        for (final set in captures(_s.table, _picked)) ...set,
    };
    final m = _s.move;
    return Container(
      decoration: BoxDecoration(
        color: const Color(Tokens.colorScopaTable),
        border: Border.all(color: const Color(Tokens.colorScopaTableEdge), width: 4),
        borderRadius: BorderRadius.circular(Tokens.radiusButton),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.all(Tokens.spaceSm),
            child: LayoutBuilder(
              builder: (context, c) {
                final width = fitCards(math.max(4, _s.table.length), c.biggest);
                return Center(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final card in _s.table)
                        SizedBox(
                          key: ValueKey('table-$card'),
                          width: width,
                          child: Container(
                            foregroundDecoration:
                                m.by >= 0 && m.take.isEmpty && m.card == card && !offered.contains(card)
                                ? BoxDecoration(
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: _accent, width: 2),
                                  )
                                : null,
                            child: ScopaCard(card, ring: offered.contains(card)),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          ToastView(toast: _toast),
          if (sheetDue) _sheet(),
        ],
      ),
    );
  }

  /// The choice of the picked card, or what the last card did.
  Widget _note({required bool low}) {
    const style = TextStyle(color: _muted, fontSize: 15);
    if (_picked >= 0) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 2,
        children: [
          Text(t(MessageKey.scopaChoose), style: style.copyWith(height: 1.1)),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: Tokens.spaceSm,
              children: [
                for (final (i, take) in captures(_s.table, _picked).indexed)
                  GestureDetector(
                    key: ValueKey('take-$i'),
                    onTap: () => _tap(ScopaAction.play('player', _picked, take)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: Tokens.spaceSm, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(Tokens.colorScopaTable),
                        border: Border.all(color: _highlight, width: 2),
                        borderRadius: BorderRadius.circular(Tokens.radiusButton),
                      ),
                      child: Row(
                        spacing: 2,
                        children: [for (final c in take) SizedBox(width: low ? 28 : 42, child: ScopaCard(c))],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }
    final m = _s.move;
    if (m.by < 0) return const SizedBox.shrink();
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        spacing: Tokens.spaceXs,
        children: [
          Text(_names[m.by], style: style),
          SizedBox(width: low ? 32 : 40, child: ScopaCard(m.card)),
          if (m.take.isEmpty)
            Text(t(MessageKey.scopaLays), style: style)
          else
            const Icon(Icons.arrow_forward, color: _muted, size: 18),
          for (final c in m.take) SizedBox(width: low ? 32 : 40, child: ScopaCard(c)),
        ],
      ),
    );
  }

  Widget _own(int card, double width) {
    final sets = captures(_s.table, card);
    final n = sets.fold(0, (a, x) => math.max(a, x.length));
    return Flexible(
      child: GestureDetector(
        key: ValueKey('card-$card'),
        onTap: _mine ? () => _pick(card, sets) : null,
        child: Opacity(
          opacity: _mine ? 1 : 0.6,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: width,
                child: ScopaCard(card, ring: card == _picked),
              ),
              Text(
                n == 0 ? t(MessageKey.scopaLays) : t(MessageKey.scopaTakes, {'n': n}),
                maxLines: 1,
                style: TextStyle(
                  color: n == 0 ? _muted : _highlight,
                  fontSize: 12,
                  fontWeight: n == 0 ? FontWeight.w400 : FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hand(double width) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: Tokens.spaceMd,
    children: [for (final c in _s.hands[0]) _own(c, width)],
  );

  @override
  Widget build(BuildContext context) {
    final info = Text(
      '${t(MessageKey.mgDealTo, {'n': _s.deal, 'total': _tm.target})} · '
      '${t(MessageKey.scopaDeck, {'n': _s.deck.length})}',
      textAlign: TextAlign.center,
      style: const TextStyle(color: _muted),
    );
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceSm),
      child: LayoutBuilder(
        builder: (context, c) {
          if (dealWide(c)) {
            return Row(
              spacing: Tokens.spaceMd,
              children: [
                Expanded(child: _table()),
                SizedBox(
                  width: math.min(c.maxWidth * 0.42, 380),
                  child: Column(
                    spacing: Tokens.spaceXs,
                    children: [
                      info,
                      _side(1),
                      _side(0),
                      SizedBox(height: 78, child: Center(child: _note(low: true))),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: SizedBox(width: 300, child: _hand(78)),
                        ),
                      ),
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
              Expanded(child: _table()),
              _side(0),
              SizedBox(
                height: low ? 78 : 100,
                child: Center(child: _note(low: low)),
              ),
              SizedBox(height: low ? 118 : 154, child: _hand(low ? 64 : 88)),
            ],
          );
        },
      ),
    );
  }
}
