import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rack.dart';
import 'rules.dart';

const _colors = [Tokens.colorOkeyRed, Tokens.colorOkeyBlue, Tokens.colorOkeyBlack, Tokens.colorOkeyYellow];

/// Okey: the three NPCs around the table with their discards, the pile, the indicator and the okey in
/// the middle, your discard below, and your two-row rack at the bottom. Tap or drag tiles to arrange
/// them, drag one onto your discard (or tap Discard) to play it.
class OkeyGame implements Minigame {
  const OkeyGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.okey]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.okey;
    return MinigameShell(
      id: MinigameId.okey,
      env: env,
      rules: const [MessageKey.okeyRules1, MessageKey.okeyRules2, MessageKey.okeyRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _OkeyBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _OkeyBody extends StatefulWidget {
  const _OkeyBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_OkeyBody> createState() => _OkeyBodyState();
}

class _OkeyBodyState extends State<_OkeyBody> {
  final OkeyRules _rules = OkeyRules();
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final int _cols = widget.env.tuning.minigames.okey.rackCols;
  late OkeyState _s = _rules.start(
    OkeyConfig.fromTuning(widget.env.tuning.minigames.okey, widget.ctx.difficulty),
    widget.ctx.seed,
  );
  late List<int> _slots = okeySyncSlots(const [], _s.racks[0], _cols);
  int _sel = -1;
  Timer? _aiTimer, _endTimer;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  bool get _mine => !_s.over && _s.turn == 0;

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = _timeout;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _status();
      _scheduleAi();
    });
  }

  @override
  void dispose() {
    _aiTimer?.cancel();
    _endTimer?.cancel();
    super.dispose();
  }

  void _status() {
    if (!mounted) return;
    widget.shell.status(_s.over ? '' : (_mine ? t(MessageKey.yourTurn) : t(MessageKey.opponentTurn)));
  }

  void _tap(OkeyAction a) {
    if (widget.shell.paused || !_mine) return;
    _play(a);
  }

  void _play(OkeyAction a) {
    if (_s.over) return;
    setState(() {
      _s = _rules.apply(_s, a);
      _slots = okeySyncSlots(_slots, _s.racks[0], _cols);
      if (!_s.racks[0].contains(_sel)) _sel = -1;
    });
    _status();
    final r = _rules.result(_s);
    if (r != null) {
      _endTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
      });
      return;
    }
    _scheduleAi();
  }

  void _scheduleAi() {
    if (_s.over || _s.turn == 0) return;
    _aiTimer?.cancel();
    final ms = (widget.env.tuning.minigames.okey.aiThinkS * 1000).round();
    void tick() {
      if (!mounted) return;
      if (widget.shell.paused) {
        _aiTimer = Timer(const Duration(milliseconds: 200), tick);
        return;
      }
      _play(_rules.aiAction(_s, widget.ctx.difficulty, _ai));
    }

    _aiTimer = Timer(Duration(milliseconds: ms), tick);
  }

  void _timeout() {
    if (_s.over) return;
    _aiTimer?.cancel();
    setState(() => _s = _rules.apply(_s, const OkeyAction.timeout()));
    final r = _rules.result(_s)!;
    widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
  }

  /// Plays a tile from the rack: a winning discard always lays the rack out.
  void _discard(int tile) {
    if (widget.shell.paused || !_mine || _s.phase != 'discard' || tile < 0) return;
    final fin = OkeyAction('player', 'finish', tile);
    _sel = -1;
    _play(_rules.legalActions(_s).contains(fin) ? fin : OkeyAction('player', 'discard', tile));
  }

  void _tapTile(int tile) {
    if (widget.shell.paused) return;
    setState(() {
      if (_sel < 0 || _sel == tile) {
        _sel = _sel == tile ? -1 : tile;
      } else {
        _slots = okeyMoveTile(_slots, _sel, _slots.indexOf(tile));
        _sel = -1;
      }
    });
  }

  void _moveTo(int tile, int slot) {
    if (widget.shell.paused) return;
    setState(() {
      _slots = okeyMoveTile(_slots, tile, slot);
      _sel = -1;
    });
  }

  void _sort(bool runs) {
    if (widget.shell.paused) return;
    setState(() {
      _slots = okeySortSlots(_s.racks[0], _s.okey, runs: runs, cols: _cols);
      _sel = -1;
    });
  }

  Widget _pileTop(int i, double w) {
    final p = _s.piles[i];
    return p.isEmpty ? _TileFace.empty(width: w) : _TileFace(p.last, okey: _s.okey, width: w);
  }

  Widget _seat(int i) {
    const muted = TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: 11);
    const name = TextStyle(color: Color(Tokens.colorUiText), fontSize: 13);
    final takeable = i == 3 && _mine && _s.phase == 'draw' && _s.piles[3].isNotEmpty;
    return GestureDetector(
      key: ValueKey('seat-$i'),
      onTap: takeable ? () => _tap(const OkeyAction('player', 'take')) : null,
      child: _Box(
        on: !_s.over && _s.turn == i,
        tap: takeable,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t(MessageKey.okeyOpp, {'n': i}), style: name),
            Text(t(MessageKey.okeyTiles, {'n': _s.racks[i].length}), style: muted),
            const SizedBox(height: Tokens.spaceXs),
            _pileTop(i, 34),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(color: Color(Tokens.colorUiText), fontSize: 13);
    const muted = TextStyle(color: Color(Tokens.colorUiTextMuted));
    final legal = _mine ? _rules.legalActions(_s) : const <OkeyAction>[];
    final fin = [
      for (final a in legal)
        if (a.op == 'finish') a.tile,
    ];
    final canDraw = _mine && _s.phase == 'draw';
    final canDiscard = _mine && _s.phase == 'discard';
    return ColoredBox(
      color: const Color(Tokens.colorOkeyFelt),
      child: Padding(
        padding: const EdgeInsets.all(Tokens.spaceSm),
        child: Column(
          children: [
            _seat(2),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _seat(3),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          key: const ValueKey('stock'),
                          onTap: canDraw ? () => _tap(const OkeyAction('player', 'draw')) : null,
                          child: _Box(
                            tap: canDraw,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const _TileFace.back(width: 34),
                                Text(t(MessageKey.okeyStock, {'n': _s.stock.length}), style: label),
                              ],
                            ),
                          ),
                        ),
                        _Box(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _TileFace(_s.indicator, okey: -1, width: 34),
                              Text(t(MessageKey.okeyIndicator), style: label),
                            ],
                          ),
                        ),
                        _Box(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _TileFace(_s.okey, okey: _s.okey, width: 34),
                              Text(t(MessageKey.okeyWild), style: label),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                _seat(1),
              ],
            ),
            const Spacer(),
            DragTarget<int>(
              onWillAcceptWithDetails: (_) => canDiscard,
              onAcceptWithDetails: (d) => _discard(d.data),
              builder: (context, cand, _) => _Box(
                key: const ValueKey('own-pile'),
                on: !_s.over && _s.turn == 0,
                tap: cand.isNotEmpty,
                child: SizedBox(
                  width: 80,
                  child: Column(
                    children: [
                      Text(t(MessageKey.okeyYou), style: label),
                      const SizedBox(height: Tokens.spaceXs),
                      _pileTop(0, 34),
                    ],
                  ),
                ),
              ),
            ),
            const Spacer(),
            Text(
              !_mine
                  ? ''
                  : _s.phase == 'draw'
                  ? t(MessageKey.okeyDraw)
                  : t(MessageKey.okeyDiscard),
              style: muted,
            ),
            const SizedBox(height: Tokens.spaceSm),
            _rack(),
            const SizedBox(height: Tokens.spaceSm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: () => _sort(true), child: Text(t(MessageKey.okeyRuns))),
                ),
                const SizedBox(width: Tokens.spaceSm),
                Expanded(
                  child: OutlinedButton(onPressed: () => _sort(false), child: Text(t(MessageKey.okeyGroups))),
                ),
                if (fin.isNotEmpty || canDiscard) ...[
                  const SizedBox(width: Tokens.spaceSm),
                  Expanded(
                    child: fin.isNotEmpty
                        ? FilledButton(
                            onPressed: () => _discard(fin.contains(_sel) ? _sel : fin.first),
                            child: Text(t(MessageKey.okeyFinish)),
                          )
                        : FilledButton(
                            onPressed: _sel < 0 ? null : () => _discard(_sel),
                            child: Text(t(MessageKey.okeyDiscardBtn)),
                          ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _rack() => LayoutBuilder(
    builder: (context, box) {
      final w = (box.maxWidth - 2 * Tokens.spaceXs - (_cols - 1) * 2) / _cols;
      Widget slot(int i) {
        final tile = _slots[i];
        return DragTarget<int>(
          onAcceptWithDetails: (d) => _moveTo(d.data, i),
          builder: (context, cand, _) => GestureDetector(
            onTap: tile < 0 && _sel >= 0 ? () => _moveTo(_sel, i) : null,
            child: Container(
              key: ValueKey('slot-$i'),
              width: w,
              height: w / 0.72,
              decoration: BoxDecoration(
                color: Color(cand.isNotEmpty ? Tokens.colorBrandAccent : Tokens.colorOkeyRackSlot),
                borderRadius: BorderRadius.circular(3),
              ),
              child: tile < 0
                  ? null
                  : Draggable<int>(
                      data: tile,
                      feedback: _TileFace(tile, okey: _s.okey, width: w * 1.2),
                      childWhenDragging: Opacity(
                        opacity: 0.3,
                        child: _TileFace(tile, okey: _s.okey, width: w),
                      ),
                      child: GestureDetector(
                        key: ValueKey('tile-$tile'),
                        onTap: () => _tapTile(tile),
                        child: _TileFace(tile, okey: _s.okey, width: w, sel: tile == _sel),
                      ),
                    ),
            ),
          ),
        );
      }

      return Container(
        padding: const EdgeInsets.all(Tokens.spaceXs),
        decoration: BoxDecoration(
          color: const Color(Tokens.colorOkeyRack),
          borderRadius: BorderRadius.circular(Tokens.radiusButton),
        ),
        child: Column(
          children: [
            for (var row = 0; row < 2; row++)
              Padding(
                padding: EdgeInsets.only(top: row == 0 ? 0 : 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [for (var c = 0; c < _cols; c++) slot(row * _cols + c)],
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// A rounded box around a seat, the pile or the own discard; [on] marks the seat to move, [tap] a target.
class _Box extends StatelessWidget {
  const _Box({super.key, required this.child, this.on = false, this.tap = false});

  final Widget child;
  final bool on, tap;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(Tokens.spaceXs),
    margin: const EdgeInsets.symmetric(horizontal: 2),
    decoration: BoxDecoration(
      color: Color(tap ? Tokens.colorUiPill : 0x00000000),
      border: Border.all(color: Color(on || tap ? Tokens.colorBrandAccent : 0x00000000), width: 2),
      borderRadius: BorderRadius.circular(Tokens.radiusButton),
    ),
    child: child,
  );
}

/// One tile: an ivory plate with the number in its colour; the false joker as ✦ in the okey colour;
/// an okey tile with a turquoise ring.
class _TileFace extends StatelessWidget {
  const _TileFace(this.tile, {required this.okey, required this.width, this.sel = false}) : kind = 0;
  const _TileFace.back({required this.width}) : tile = -1, okey = -1, sel = false, kind = 1;
  const _TileFace.empty({required this.width}) : tile = -1, okey = -1, sel = false, kind = 2;

  final int tile, okey;
  final double width;
  final bool sel;
  final int kind;

  @override
  Widget build(BuildContext context) {
    final h = width / 0.72;
    if (kind == 2) {
      return Container(
        width: width,
        height: h,
        decoration: BoxDecoration(
          border: Border.all(color: const Color(Tokens.colorUiTextFaint)),
          borderRadius: BorderRadius.circular(4),
        ),
      );
    }
    if (kind == 1) {
      return Container(
        width: width,
        height: h,
        decoration: BoxDecoration(color: const Color(Tokens.colorOkeyTileEdge), borderRadius: BorderRadius.circular(4)),
      );
    }
    final k = okeyKind(tile);
    final fake = k == okeyFake;
    final face = fake ? okey : k;
    final wild = okey >= 0 && okeyIsWild(tile, okey);
    return Transform.translate(
      offset: Offset(0, sel ? -6 : 0),
      child: Container(
        width: width,
        height: h,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(Tokens.colorOkeyTile),
          borderRadius: BorderRadius.circular(4),
          border: sel
              ? Border.all(color: const Color(Tokens.colorBrandAccent), width: 2)
              : wild
              ? Border.all(color: const Color(Tokens.colorOkeyWild), width: 3)
              : const Border(bottom: BorderSide(color: Color(Tokens.colorOkeyTileEdge), width: 3)),
        ),
        child: FittedBox(
          child: Text(
            fake ? '✦' : '${okeyNumber(k)}',
            style: TextStyle(
              color: Color(_colors[okeyColor(face < 0 ? 0 : face)]),
              fontSize: width * 0.6,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
