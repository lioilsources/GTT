import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

const _text = Color(Tokens.colorUiText);
const _muted = Color(Tokens.colorUiTextMuted);
const _ink = Color(Tokens.colorLoteriaInk);
const _win = Color(Tokens.colorLoteriaWin);

/// How long a wrong or late tap stays marked on the cell.
const _flash = Duration(milliseconds: 450);

/// The caller's clock ticks this often.
const _tickMs = 100;

/// Lotería: three NPCs with their bean boards above, the caller's card in the middle with the time
/// it stays, your 4 × 4 board below and the big ¡Lotería! button (specs/minigames/loteria.md).
class LoteriaGame implements Minigame {
  const LoteriaGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.loteria]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) => MinigameShell(
    id: MinigameId.loteria,
    env: env,
    rules: const [MessageKey.loteriaRules1, MessageKey.loteriaRules2, MessageKey.loteriaRules3],
    timeCapS: env.tuning.minigames.loteria.timeCapS,
    onFinish: onFinish,
    body: (context, shell, hooks) => _LoteriaBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
  );
}

/// One picture card: the picture (or a plain face when the art is missing) with its name below.
class LoteriaCard extends StatelessWidget {
  const LoteriaCard({super.key, required this.id, required this.name, this.bean = false, this.ring, this.width = 80});

  final String id, name;
  final bool bean;

  /// Outline colour (winning shape, a wrong or late tap), or null.
  final Color? ring;
  final double width;

  @override
  Widget build(BuildContext context) {
    final path = artIndex.loteriaCard(id);
    final plain = Container(color: const Color(Tokens.colorLoteriaBoard));
    return AspectRatio(
      aspectRatio: 0.78,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(Tokens.colorLoteriaCard),
          border: Border.all(color: ring ?? const Color(Tokens.colorLoteriaCardEdge), width: ring != null ? 3 : 1.5),
          borderRadius: BorderRadius.circular(6),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (path != null) ArtImage(path: path, decodeWidth: width, fallback: plain) else plain,
                  if (bean)
                    Center(
                      child: FractionallySizedBox(
                        widthFactor: 0.42,
                        child: AspectRatio(
                          aspectRatio: 1.3,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: const RadialGradient(
                                center: Alignment(-0.3, -0.4),
                                colors: [Color(Tokens.colorLoteriaBeanHi), Color(Tokens.colorLoteriaBean)],
                              ),
                              borderRadius: BorderRadius.circular(100),
                              boxShadow: [
                                BoxShadow(
                                  color: _ink.withValues(alpha: 0.4),
                                  blurRadius: 3,
                                  offset: const Offset(1, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  name,
                  maxLines: 1,
                  style: const TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w700, height: 1.2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoteriaBody extends StatefulWidget {
  const _LoteriaBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_LoteriaBody> createState() => _LoteriaBodyState();
}

class _LoteriaBodyState extends State<_LoteriaBody> {
  final LoteriaRules _rules = LoteriaRules();
  late final TuningMinigamesLoteria _tm = widget.env.tuning.minigames.loteria;
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final int _level = widget.ctx.difficulty.clamp(1, 5);
  late final int _callMs = (_tm.callS[_level - 1] * 1000).round();
  late LoteriaState _s = _rules.start(LoteriaConfig.fromTuning(_tm), widget.ctx.seed);

  Timer? _clock, _hold;

  /// Play time of the caller's card and the clock of the screen, in ticks of [_tickMs].
  int _elapsed = 0;
  int _now = 0;
  bool _sheetDue = false;
  ({int cell, LoteriaTap kind, int until})? _flashed;
  int _falseUntil = 0;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);
  late final Map<String, MessageKey> _keys = {for (final k in MessageKey.values) k.key: k};
  String _name(int card) => t(_keys['loteriaCard_${_tm.cards[card]}']!);
  late final List<String> _names = [
    t(MessageKey.mgSeatYou),
    t(MessageKey.loteriaRival1),
    t(MessageKey.loteriaRival2),
    t(MessageKey.loteriaRival3),
  ];
  String _seat(int i) => i < _names.length ? _names[i] : '${t(MessageKey.mgSeatRival)} $i';

  bool get _playing => !_s.over && _s.phase == 'play';
  int _won(int seat) => _s.phase == 'score' && _s.winner == seat ? loteriaShapes[_s.shape] : 0;

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = _timeout;
    // The caller: one card per call_s of play time; the pause stops the clock.
    _clock = Timer.periodic(const Duration(milliseconds: _tickMs), (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) => _status());
  }

  @override
  void dispose() {
    _clock?.cancel();
    _hold?.cancel();
    super.dispose();
  }

  void _tick() {
    if (!mounted) return;
    final now = _now += _tickMs;
    if (widget.shell.paused || !_playing) return;
    _elapsed += _tickMs;
    if (_elapsed >= _callMs) {
      _play(_rules.aiAction(_s, _level, _ai));
    } else {
      setState(() {
        if (_flashed != null && _flashed!.until <= now) _flashed = null;
      });
    }
  }

  void _status() {
    if (!mounted) return;
    widget.shell.status(
      !_playing
          ? ''
          : _falseUntil > _now
          ? t(MessageKey.loteriaFalse)
          : t(MessageKey.loteriaWins, {'n': _s.wins[0]}),
    );
  }

  void _timeout() {
    if (_s.over) return;
    _clock?.cancel();
    _hold?.cancel();
    setState(() => _s = _rules.apply(_s, const LoteriaAction.timeout()));
    widget.shell.finish(_outcome()!);
  }

  RulesOutcome? _outcome() {
    final r = _rules.result(_s);
    return r == null ? null : RulesOutcome(winner: r.winner, stars: r.stars, score: r.score);
  }

  void _play(LoteriaAction a) {
    if (_s.over) return;
    final round = _s.round;
    setState(() {
      _s = _rules.apply(_s, a);
      if (_s.round != round || a.by == 'ai') _elapsed = 0;
      _sheetDue = false;
    });
    _status();
    _hold?.cancel();
    final o = _outcome();
    if (o != null) {
      _clock?.cancel();
      _hold = Timer(const Duration(milliseconds: 900), () {
        if (mounted) widget.shell.finish(o);
      });
    } else if (_s.phase == 'score') {
      _hold = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _sheetDue = true);
      });
    }
  }

  void _mark(int cell) {
    if (widget.shell.paused || !_playing || _s.marked(0, cell)) return;
    final kind = _rules.tapKind(_s, cell);
    if (kind != LoteriaTap.bean) {
      _flashed = (cell: cell, kind: kind, until: _now + _flash.inMilliseconds);
      if (kind == LoteriaTap.foul) widget.shell.status(t(MessageKey.loteriaFoul));
    }
    _play(LoteriaAction.mark(cell));
  }

  void _shout() {
    if (widget.shell.paused || !_playing) return;
    final before = _s.fouls;
    _play(const LoteriaAction.loteria());
    if (_s.fouls > before) {
      _falseUntil = _now + 1500;
      _status();
    }
  }

  void _next() {
    if (widget.shell.paused || _s.over || _s.phase != 'score') return;
    _play(const LoteriaAction.next());
  }

  Widget _mini(int seat, double size) {
    final shape = _won(seat);
    final cell = size / 4;
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(Tokens.colorLoteriaBoard),
          border: Border.all(color: const Color(Tokens.colorLoteriaBoardEdge)),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Wrap(
          children: [
            for (var i = 0; i < loteriaCells; i++)
              SizedBox(
                width: cell - 0.5,
                height: cell - 0.5,
                child: Center(
                  child: Container(
                    width: cell * 0.55,
                    height: cell * 0.55,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _s.marked(seat, i) ? const Color(Tokens.colorLoteriaBean) : Colors.transparent,
                      border: shape & (1 << i) != 0 ? Border.all(color: _win, width: 2) : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _rival(int seat) => Container(
    key: ValueKey('rival-$seat'),
    padding: const EdgeInsets.all(Tokens.spaceXs),
    decoration: BoxDecoration(
      border: Border.all(color: _s.phase == 'score' && _s.winner == seat ? _win : Colors.transparent, width: 2),
      borderRadius: BorderRadius.circular(Tokens.radiusButton),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        Text.rich(
          TextSpan(
            text: '${_seat(seat)} ',
            children: [
              TextSpan(
                text: '${_s.wins[seat]}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          maxLines: 1,
          style: const TextStyle(color: _text, fontSize: 13),
        ),
        _mini(seat, 46),
      ],
    ),
  );

  Widget _caller(double width) {
    final prev = [
      for (final i in [_s.called - 2, _s.called - 3])
        if (i >= 0) _s.deck[i],
    ];
    final left = _playing ? (1 - _elapsed / _callMs).clamp(0.0, 1.0) : 0.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: Tokens.spaceXs,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: Tokens.spaceSm,
          children: [
            SizedBox(
              key: const ValueKey('caller'),
              width: width,
              child: LoteriaCard(id: _tm.cards[_s.current], name: _name(_s.current), width: width),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              spacing: Tokens.spaceXs,
              children: [
                for (final c in prev)
                  Opacity(
                    opacity: 0.7,
                    child: SizedBox(
                      width: width * 0.4,
                      child: LoteriaCard(id: _tm.cards[c], name: _name(c), width: width * 0.4),
                    ),
                  ),
              ],
            ),
          ],
        ),
        SizedBox(
          width: width * 1.5,
          height: 6,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: left,
              backgroundColor: const Color(Tokens.colorLoteriaTableEdge),
              color: const Color(Tokens.colorLoteriaTimer),
            ),
          ),
        ),
      ],
    );
  }

  Widget _board(double width) {
    final mine = _won(0);
    final now = _now;
    final cellW = (width - 3 * Tokens.spaceXs) / 4;
    return SizedBox(
      width: width,
      child: Wrap(
        spacing: Tokens.spaceXs,
        runSpacing: Tokens.spaceXs,
        children: [
          for (var i = 0; i < loteriaCells; i++)
            SizedBox(
              width: cellW,
              child: GestureDetector(
                key: ValueKey('cell-$i'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => _mark(i),
                child: LoteriaCard(
                  id: _tm.cards[_s.boards[0][i]],
                  name: _name(_s.boards[0][i]),
                  bean: _s.marked(0, i),
                  width: cellW,
                  ring: mine & (1 << i) != 0
                      ? _win
                      : _flashed != null && _flashed!.cell == i && _flashed!.until > now
                      ? Color(_flashed!.kind == LoteriaTap.foul ? Tokens.colorLoteriaFoul : Tokens.colorUiTextMuted)
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sheet() {
    final w = _s.winner;
    return DealSheet(
      title: w >= 0 ? t(MessageKey.loteriaRoundWon, {'name': _seat(w)}) : t(MessageKey.loteriaNoWinner),
      lines: [
        [for (var i = 0; i < _s.wins.length; i++) '${_seat(i)} ${_s.wins[i]}'].join(' · '),
        t(MessageKey.loteriaStats, {'beans': _s.beans, 'misses': _s.misses, 'fouls': _s.fouls}),
      ],
      rows: [
        if (w > 0)
          SizedBox(
            width: 220,
            child: Wrap(
              spacing: 2,
              runSpacing: 2,
              children: [
                for (var i = 0; i < loteriaCells; i++)
                  SizedBox(
                    width: 52,
                    child: LoteriaCard(
                      id: _tm.cards[_s.boards[w][i]],
                      name: _name(_s.boards[w][i]),
                      bean: _s.marked(w, i),
                      ring: _won(w) & (1 << i) != 0 ? _win : null,
                      width: 52,
                    ),
                  ),
              ],
            ),
          ),
      ],
      button: t(_s.round >= _tm.rounds ? MessageKey.mgShowResult : MessageKey.loteriaNextRound),
      onTap: _next,
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = Text(
      '${t(MessageKey.loteriaRound, {'n': _s.round, 'total': _tm.rounds})} · '
      '${t(MessageKey.loteriaCaller, {'n': _s.called})}',
      textAlign: TextAlign.center,
      style: const TextStyle(color: _muted),
    );
    final rivals = Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [for (var s = 1; s <= _tm.rivals; s++) _rival(s)],
    );
    final shout = SizedBox(
      width: double.infinity,
      child: DealButton(
        key: const ValueKey('shout'),
        onTap: _playing ? _shout : null,
        child: Text(t(MessageKey.loteriaShout)),
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceSm),
      child: LayoutBuilder(
        builder: (context, c) {
          final table = DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(Tokens.colorLoteriaTable),
              border: Border.all(color: const Color(Tokens.colorLoteriaTableEdge), width: 4),
              borderRadius: BorderRadius.circular(Tokens.radiusButton),
            ),
            child: Center(
              child: FittedBox(fit: BoxFit.scaleDown, child: _caller(c.maxWidth > c.maxHeight ? 120 : 110)),
            ),
          );
          final Widget body;
          if (dealWide(c)) {
            final side = math.min(c.maxWidth * 0.5, 440.0);
            body = Row(
              spacing: Tokens.spaceMd,
              children: [
                Expanded(
                  child: Column(
                    spacing: Tokens.spaceXs,
                    children: [
                      info,
                      rivals,
                      Expanded(child: table),
                    ],
                  ),
                ),
                SizedBox(
                  width: side,
                  child: Column(
                    spacing: Tokens.spaceXs,
                    children: [
                      Expanded(
                        child: FittedBox(fit: BoxFit.scaleDown, child: _board(side)),
                      ),
                      shout,
                    ],
                  ),
                ),
              ],
            );
          } else {
            body = Column(
              spacing: Tokens.spaceXs,
              children: [
                info,
                rivals,
                Expanded(flex: 2, child: table),
                Expanded(
                  flex: 5,
                  child: FittedBox(fit: BoxFit.scaleDown, child: _board(math.min(c.maxWidth, 440))),
                ),
                shout,
              ],
            );
          }
          return Stack(
            fit: StackFit.expand,
            children: [body, if (_sheetDue && !_s.over && _s.phase == 'score') _sheet()],
          );
        },
      ),
    );
  }
}
