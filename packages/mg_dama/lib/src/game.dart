import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Dama: tap a piece, then its destination; a multi-jump is tapped square by square along
/// prefixes of legal paths. The opponent answers after `ai_think_s`.
class DamaGame implements Minigame {
  const DamaGame();

  @override
  MinigameMeta get meta => minigameCatalog[MinigameId.dama]!;

  @override
  Widget build(MinigameContext ctx, MinigameEnv env, void Function(MinigameResult) onFinish) {
    final tm = env.tuning.minigames.dama;
    return MinigameShell(
      id: MinigameId.dama,
      env: env,
      rules: const [MessageKey.damaRules1, MessageKey.damaRules2, MessageKey.damaRules3],
      timeCapS: tm.timeCapS,
      onFinish: onFinish,
      body: (context, shell, hooks) => _DamaBody(ctx: ctx, env: env, shell: shell, hooks: hooks),
    );
  }
}

class _DamaBody extends StatefulWidget {
  const _DamaBody({required this.ctx, required this.env, required this.shell, required this.hooks});

  final MinigameContext ctx;
  final MinigameEnv env;
  final ShellController shell;
  final GameHooks hooks;

  @override
  State<_DamaBody> createState() => _DamaBodyState();
}

class _DamaBodyState extends State<_DamaBody> {
  final DamaRules _rules = DamaRules();
  late final Prng _ai = aiPrng(widget.ctx.seed);
  late final DamaConfig _cfg = DamaConfig.fromTuning(widget.env.tuning.minigames.dama);
  late final BoardOpponent<DamaState, DamaAction, DamaResult> _op = BoardOpponent(
    shell: widget.shell,
    env: widget.env,
    rules: _rules,
    thinkS: widget.env.tuning.minigames.dama.aiThinkS,
    initial: () => _rules.start(_cfg, widget.ctx.seed),
    state: () => _s,
    encode: (a) => a.toJson(),
    outcome: (r) => RulesOutcome(winner: r.winner, stars: r.stars, score: r.score),
    aiMove: () => _rules.aiAction(_s, widget.ctx.difficulty, _ai),
    play: _play,
    reset: (s) => setState(() {
      _s = s;
      _sel = const [];
      _refresh();
    }),
  );
  late DamaState _s = _op.start();
  List<List<int>> _legal = const [];
  List<int> _sel = const [];
  bool _must = false;

  String t(MessageKey k, [Map<String, Object> a = const {}]) => widget.env.t(k, a);

  /// The side this player moves (the guest at one table plays `ai`).
  String get _me => _op.me.name;

  /// The guest at one table sees the board turned 180°: own pieces at the bottom (contract v2).
  bool get _flip => _op.me == TableSide.ai;

  @override
  void initState() {
    super.initState();
    widget.hooks.onTimeout = _timeout;
    _refresh();
    WidgetsBinding.instance.addPostFrameCallback((_) => _op.refresh());
  }

  @override
  void dispose() {
    _op.stop();
    super.dispose();
  }

  void _refresh() {
    final mine = _s.turn == _me && !_s.over;
    _legal = mine ? [for (final a in _rules.legalActions(_s)) a.path] : const [];
    _must = mine && mustCapture(_s);
  }

  bool _startsWith(List<int> p, List<int> prefix) {
    if (p.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (p[i] != prefix[i]) return false;
    }
    return true;
  }

  void _tap(int i) {
    if (widget.shell.paused || !_op.myTurn()) return;
    final step = [..._sel, i];
    final matches = _sel.isEmpty ? const <List<int>>[] : _legal.where((p) => _startsWith(p, step)).toList();
    if (matches.isNotEmpty) {
      final full = matches.where((p) => p.length == step.length).firstOrNull;
      if (full != null) {
        _sel = const [];
        _play(DamaAction(_me, full));
        return;
      }
      setState(() => _sel = step);
    } else {
      setState(() => _sel = _legal.any((p) => p.first == i) ? [i] : const []);
    }
  }

  /// Applies a move of any side (throws when illegal), redraws, then tells the opponent helper.
  void _play(DamaAction a) {
    if (widget.shell.paused || _s.over) return;
    final n = _rules.apply(_s, a);
    setState(() {
      _s = n;
      _refresh();
    });
    _op.after(a);
  }

  void _timeout() {
    if (_s.over || _op.atTable) return;
    _op.halt();
    setState(() {
      _s = _rules.apply(_s, const DamaAction.timeout());
      _sel = const [];
      _refresh();
    });
    _op.refresh();
    final r = _rules.result(_s)!;
    widget.shell.finish(RulesOutcome(winner: r.winner, stars: r.stars, score: r.score));
  }

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(color: Color(Tokens.colorUiTextMuted));
    final next = <int>{
      if (_sel.isNotEmpty)
        for (final p in _legal)
          if (p.length > _sel.length && _startsWith(p, _sel)) p[_sel.length],
    };
    final starts = _must ? {for (final p in _legal) p.first} : const <int>{};
    return Padding(
      padding: const EdgeInsets.all(Tokens.spaceMd),
      child: Column(
        children: [
          Text(
            t(MessageKey.damaPieces, {
              'player': countPieces(_s.board, _me),
              'ai': countPieces(_s.board, _op.me.other.name),
            }),
            style: muted,
          ),
          const SizedBox(height: Tokens.spaceSm),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, box) => GestureDetector(
                    key: const ValueKey('dama-board'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      final cell = box.maxWidth / 8;
                      final r = (d.localPosition.dy / cell).floor(), c = (d.localPosition.dx / cell).floor();
                      final sq = _flip ? squareAt(7 - r, 7 - c) : squareAt(r, c);
                      if (sq >= 0) _tap(sq);
                    },
                    child: CustomPaint(
                      painter: _BoardPainter(_s.board, _sel, next, starts, flip: _flip),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: Tokens.spaceSm),
          Text(
            !_s.over && _must ? t(MessageKey.damaMustCapture) : '',
            style: const TextStyle(color: Color(Tokens.colorUiNotice), fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// 8×8 board with the AI on top (same layout as the web client); [flip] turns it 180° for the guest
/// at one table. Piece colours stay by the rules side.
class _BoardPainter extends CustomPainter {
  _BoardPainter(this.board, this.sel, this.next, this.must, {this.flip = false});

  final String board;
  final List<int> sel;
  final Set<int> next, must;
  final bool flip;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 8;
    final light = Paint()..color = const Color(Tokens.colorWorldDayLand);
    final dark = Paint()..color = Color(Tokens.colorWorldDayFacades[6]);
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        canvas.drawRect(Rect.fromLTWH(c * cell, r * cell, cell, cell), (r + c).isOdd ? dark : light);
      }
    }
    final trail = Paint()..color = const Color(Tokens.colorUiControlHand);
    final accent = Paint()..color = const Color(Tokens.colorBrandAccent);
    for (var i = 0; i < 32; i++) {
      final r = flip ? 7 - rowOf(i) : rowOf(i), c = flip ? 7 - colOf(i) : colOf(i);
      final center = Offset((c + 0.5) * cell, (r + 0.5) * cell);
      if (sel.contains(i)) {
        canvas.drawRect(Rect.fromCenter(center: center, width: cell, height: cell), trail);
      }
      final ch = board[i];
      if (ch != '.') {
        final mine = ch == 'w' || ch == 'W';
        canvas.drawCircle(
          center,
          cell * 0.38,
          Paint()..color = Color(mine ? Tokens.colorWorldDayMarking : Tokens.colorWorldNightAsphalt),
        );
        final ring = sel.isNotEmpty && sel.first == i
            ? (Tokens.colorBrandAccent, 0.15)
            : must.contains(i)
            ? (Tokens.colorUiNotice, 0.13)
            : (mine ? Tokens.colorWorldDayBridgeEdge : Tokens.colorWorldNightMarking, 0.06);
        canvas.drawCircle(
          center,
          cell * 0.38,
          Paint()
            ..color = Color(ring.$1)
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * ring.$2,
        );
        if (ch == 'W' || ch == 'B') {
          canvas.drawCircle(
            center,
            cell * 0.18,
            Paint()
              ..color = const Color(Tokens.colorBrandAccent)
              ..style = PaintingStyle.stroke
              ..strokeWidth = cell * 0.08,
          );
        }
      }
      if (next.contains(i)) canvas.drawCircle(center, cell * 0.14, accent);
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
