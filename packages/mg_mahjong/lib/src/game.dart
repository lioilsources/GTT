import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';
import 'tile.dart';

/// Mahjong, specs/minigames/mahjong.md: the three NPCs around the table with their melds and discards,
/// the last discard and the wall in the middle, your melds and one-row hand below. Tap a tile to select
/// it, tap again (or swipe it up, or Discard) to discard; claim buttons appear when a discard can be
/// called.
class MahjongGame implements Minigame {
  const MahjongGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.mahjong]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.mahjong;
    return MinigameShell(
      id: MinigameId.mahjong,
      env: env,
      rules: const [MessageKey.mahjongRules1, MessageKey.mahjongRules2, MessageKey.mahjongRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _MahjongBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _MahjongBody extends StatefulWidget {
  const _MahjongBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_MahjongBody> createState() => _MahjongBodyState();
}

class _MahjongBodyState extends State<_MahjongBody> {
  static const _small = 16.0;
  static const _gap = 2.0;
  static const _drawnGap = 6.0;

  final MahjongRules _rules = MahjongRules();
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late MahjongState _s = _rules.start(MahjongConfig.fromTuning(widget.env.tuning.minigames.mahjong), widget.ctx.seed);
  int _sel = -1;

  /// The tile the player just got from the wall, shown apart at the right.
  int _drawn = -1;
  double _swipe = 0;
  Timer? _aiTimer, _endTimer;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  bool get _mine => !_s.over && _rules.actor(_s) == 0;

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

  void _tap(MahjongAction a) {
    if (widget.shell.paused || !_mine) return;
    _play(a);
  }

  void _play(MahjongAction a) {
    if (_s.over) return;
    final before = _s.hands[0];
    setState(() {
      _s = _rules.apply(_s, a);
      if (!_s.over && _s.phase == 'discard' && _s.turn == 0 && _s.fresh) {
        final got = [
          for (final x in _s.hands[0])
            if (!before.contains(x)) x,
        ];
        _drawn = got.isEmpty ? -1 : got.last;
      } else if (_s.turn != 0 || _s.phase != 'discard') {
        _drawn = -1;
      }
      if (!_s.hands[0].contains(_sel)) _sel = -1;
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
    if (_s.over || _rules.actor(_s) == 0) return;
    _aiTimer?.cancel();
    final ms = (widget.env.tuning.minigames.mahjong.aiThinkS * 1000).round();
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
    setState(() => _s = _rules.apply(_s, const MahjongAction.timeout()));
    final r = _rules.result(_s)!;
    widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
  }

  void _discard(int tile) {
    if (widget.shell.paused || !_mine || _s.phase != 'discard' || tile < 0) return;
    _sel = -1;
    _play(MahjongAction('player', 'discard', tile: tile));
  }

  void _tapTile(int tile) {
    if (widget.shell.paused) return;
    if (_sel == tile && _mine && _s.phase == 'discard') return _discard(tile);
    setState(() => _sel = _sel == tile ? -1 : tile);
  }

  Widget _windTile(int seat) => MahjongTile((27 + _rules.wind(_s, seat)) * 4, width: _small);

  Widget _meld(MahjongMeld m) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < m.tiles.length; i++)
        Padding(
          padding: const EdgeInsets.only(right: 1),
          child: MahjongTile(m.tiles[i], width: _small, back: m.type == 'ckong' && (i == 0 || i == m.tiles.length - 1)),
        ),
    ],
  );

  Widget _melds(int seat) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 3,
    runSpacing: 2,
    children: [for (final m in _s.melds[seat]) _meld(m)],
  );

  Widget _pond(int seat) {
    final d = _s.discards[seat];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 3,
      runSpacing: 2,
      children: [
        for (final x in d.sublist(math.max(0, d.length - 6))) MahjongTile(x, width: _small, last: x == _s.last),
      ],
    );
  }

  Widget _seat(int i, double maxW) {
    const name = TextStyle(color: Color(Tokens.colorUiText), fontSize: 13);
    const muted = TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: 11);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxW),
      child: _Box(
        key: ValueKey('seat-$i'),
        on: !_s.over && _rules.actor(_s) == i,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _windTile(i),
                const SizedBox(width: Tokens.spaceXs),
                Flexible(child: Text(t(MessageKey.mahjongOpp, {'n': i}), style: name, softWrap: false)),
              ],
            ),
            Text(t(MessageKey.mahjongTiles, {'n': _s.hands[i].length}), style: muted),
            const SizedBox(height: 2),
            _melds(i),
            const SizedBox(height: 2),
            _pond(i),
          ],
        ),
      ),
    );
  }

  String _note() {
    if (_s.over) {
      if (_s.how == 'wall') return t(MessageKey.mahjongWallOut);
      if (_s.how != 'self' && _s.how != 'discard') return '';
      final how = _s.how == 'self' ? t(MessageKey.mahjongSelf) : t(MessageKey.mahjongRon);
      return '$how · ${t(MessageKey.mahjongFan, {'n': _s.fan})}';
    }
    if (!_mine) return t(MessageKey.mahjongWaitNpc);
    return _s.phase == 'claim' ? t(MessageKey.mahjongClaim) : t(MessageKey.mahjongYourTurn);
  }

  List<Widget> _buttons() {
    final legal = _mine ? _rules.legalActions(_s) : const <MahjongAction>[];
    final out = <Widget>[];
    for (final a in legal) {
      switch (a.op) {
        case 'win':
          out.add(FilledButton(onPressed: () => _tap(a), child: Text(t(MessageKey.mahjongWin))));
        case 'kong':
          out.add(FilledButton(onPressed: () => _tap(a), child: Text(t(MessageKey.mahjongKong))));
        case 'pung':
          out.add(FilledButton(onPressed: () => _tap(a), child: Text(t(MessageKey.mahjongPung))));
        case 'chow':
          out.add(
            FilledButton(
              key: ValueKey('chow-${a.low}'),
              onPressed: () => _tap(a),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(t(MessageKey.mahjongChow)),
                  const SizedBox(width: Tokens.spaceXs),
                  for (var k = a.low; k < a.low + 3; k++)
                    Padding(padding: const EdgeInsets.only(right: 1), child: MahjongTile(k * 4, width: 14)),
                ],
              ),
            ),
          );
        case 'pass':
          out.add(OutlinedButton(onPressed: () => _tap(a), child: Text(t(MessageKey.mahjongPass))));
      }
    }
    if (_mine && _s.phase == 'discard') {
      out.add(
        FilledButton(onPressed: _sel < 0 ? null : () => _discard(_sel), child: Text(t(MessageKey.mahjongDiscardBtn))),
      );
    }
    return out;
  }

  Widget _hand() => LayoutBuilder(
    builder: (context, box) {
      final tiles = _s.hands[0];
      final drawn = tiles.contains(_drawn) ? _drawn : -1;
      final order = drawn >= 0
          ? [
              for (final x in tiles)
                if (x != drawn) x,
              drawn,
            ]
          : tiles;
      final n = math.max(order.length, 14);
      final w = math.min(34.0, (box.maxWidth - (n - 1) * _gap - _drawnGap) / n);
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < order.length; i++)
              Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : (order[i] == drawn ? _drawnGap + _gap : _gap)),
                child: GestureDetector(
                  key: ValueKey('tile-${order[i]}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _tapTile(order[i]),
                  onVerticalDragStart: (_) => _swipe = 0,
                  onVerticalDragUpdate: (d) => _swipe += d.delta.dy,
                  onVerticalDragEnd: (_) {
                    if (_swipe < -40) _discard(order[i]);
                    _swipe = 0;
                  },
                  child: MahjongTile(order[i], width: w, sel: order[i] == _sel),
                ),
              ),
          ],
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: 11);
    const info = TextStyle(color: Color(Tokens.colorUiText), fontSize: 13);
    return ColoredBox(
      color: const Color(Tokens.colorMahjongFelt),
      child: Padding(
        padding: const EdgeInsets.all(Tokens.spaceSm),
        child: LayoutBuilder(
          builder: (context, box) {
            final side = box.maxWidth * 0.36;
            return Column(
              children: [
                _seat(2, box.maxWidth * 0.6),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: _seat(3, side)),
                    _Box(
                      key: const ValueKey('center'),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _s.last >= 0 ? MahjongTile(_s.last, width: 40, last: true) : const MahjongTile(-1, width: 40),
                          const SizedBox(height: 2),
                          Text(t(MessageKey.mahjongWall, {'n': _s.wall.length}), style: muted),
                        ],
                      ),
                    ),
                    Flexible(child: _seat(1, side)),
                  ],
                ),
                const Spacer(),
                _Box(
                  key: const ValueKey('own'),
                  on: _mine,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [_windTile(0), const SizedBox(height: 2), _melds(0), const SizedBox(height: 2), _pond(0)],
                  ),
                ),
                const SizedBox(height: Tokens.spaceXs),
                Text(_note(), style: info, textAlign: TextAlign.center),
                _hand(),
                const SizedBox(height: Tokens.spaceSm),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: Tokens.spaceSm,
                  runSpacing: Tokens.spaceXs,
                  children: _buttons(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A rounded box around a seat or the centre; [on] marks the seat that decides now.
class _Box extends StatelessWidget {
  const _Box({super.key, required this.child, this.on = false});

  final Widget child;
  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(Tokens.spaceXs),
    decoration: BoxDecoration(
      border: Border.all(color: Color(on ? Tokens.colorBrandAccent : 0x00000000), width: 2),
      borderRadius: BorderRadius.circular(Tokens.radiusButton),
    ),
    child: child,
  );
}
