import 'dart:math' as math;

import 'package:mg_kulicky/mg_kulicky.dart' show DuelResult, scatterShot;
import 'package:mg_nohejbal/mg_nohejbal.dart' show NohejbalShot;
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/futevolei.md, version 1. Pure Dart: no Flutter imports here.
class FutevoleiConfig {
  const FutevoleiConfig({
    required this.halfWidth,
    required this.depth,
    required this.winPoints,
    required this.winBy,
    required this.maxPoints,
    required this.scatter,
    required this.serveExtra,
    required this.aiScatter,
    required this.aiReach,
    required this.playerReach,
    required this.reachMin,
    required this.sandDrag,
    required this.recover,
    required this.aiRecover,
    required this.aiMargin,
    required this.aiSmart,
    required this.starMargins,
  });

  factory FutevoleiConfig.fromTuning(TuningMinigamesFutevolei t) => FutevoleiConfig(
    halfWidth: t.halfWidth,
    depth: t.depth,
    winPoints: t.winPoints,
    winBy: t.winBy,
    maxPoints: t.maxPoints,
    scatter: List.unmodifiable(t.scatter),
    serveExtra: t.serveExtra,
    aiScatter: List.unmodifiable(t.aiScatter),
    aiReach: List.unmodifiable(t.aiReach),
    playerReach: t.playerReach,
    reachMin: t.reachMin,
    sandDrag: t.sandDrag,
    recover: t.recover,
    aiRecover: List.unmodifiable(t.aiRecover),
    aiMargin: List.unmodifiable(t.aiMargin),
    aiSmart: List.unmodifiable(t.aiSmart),
    starMargins: List.unmodifiable(t.starMargins),
  );

  factory FutevoleiConfig.fromJson(Map<String, Object?> j) {
    int i(String k) => j[k] as int;
    List<int> l(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return FutevoleiConfig(
      halfWidth: i('halfWidth'),
      depth: i('depth'),
      winPoints: i('winPoints'),
      winBy: i('winBy'),
      maxPoints: i('maxPoints'),
      scatter: l('scatter'),
      serveExtra: i('serveExtra'),
      aiScatter: l('aiScatter'),
      aiReach: l('aiReach'),
      playerReach: i('playerReach'),
      reachMin: i('reachMin'),
      sandDrag: i('sandDrag'),
      recover: i('recover'),
      aiRecover: l('aiRecover'),
      aiMargin: l('aiMargin'),
      aiSmart: l('aiSmart'),
      starMargins: l('starMargins'),
    );
  }

  final int halfWidth, depth, winPoints, winBy, maxPoints, serveExtra, playerReach, reachMin, sandDrag, recover;
  final List<int> scatter, aiScatter, aiReach, aiRecover, aiMargin, aiSmart, starMargins;

  /// Centre of a half, y back from the net (integer division).
  int get homeY => depth ~/ 2;
}

class FutevoleiState {
  const FutevoleiState({
    required this.playerPts,
    required this.aiPts,
    required this.turn,
    required this.server,
    required this.rally,
    required this.px,
    required this.py,
    required this.ax,
    required this.ay,
    required this.lastShot,
    required this.over,
    required this.rng,
  });

  final int playerPts, aiPts;

  /// Who plays the ball, 'player' or 'ai'; [server] served this rally.
  final String turn, server;

  /// Hits in this rally.
  final int rally;

  /// Player and rival positions in their own halves (cm, y back from the net).
  final int px, py, ax, ay;
  final NohejbalShot lastShot;
  final bool over;
  final int rng;

  FutevoleiState copyWith({
    int? playerPts,
    int? aiPts,
    String? turn,
    String? server,
    int? rally,
    int? px,
    int? py,
    int? ax,
    int? ay,
    NohejbalShot? lastShot,
    bool? over,
    int? rng,
  }) => FutevoleiState(
    playerPts: playerPts ?? this.playerPts,
    aiPts: aiPts ?? this.aiPts,
    turn: turn ?? this.turn,
    server: server ?? this.server,
    rally: rally ?? this.rally,
    px: px ?? this.px,
    py: py ?? this.py,
    ax: ax ?? this.ax,
    ay: ay ?? this.ay,
    lastShot: lastShot ?? this.lastShot,
    over: over ?? this.over,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'playerPts': playerPts,
    'aiPts': aiPts,
    'turn': turn,
    'server': server,
    'rally': rally,
    'px': px,
    'py': py,
    'ax': ax,
    'ay': ay,
    'lastShot': lastShot.toJson(),
    'over': over,
    'rng': rng,
  };
}

/// {by: player | ai, x, y, level} (aim in the receiver's half, cm) or {by: timeout}.
class FutevoleiAction {
  const FutevoleiAction(this.x, this.y, this.level, {this.by = 'player'});
  const FutevoleiAction.timeout() : by = 'timeout', x = 0, y = 0, level = 0;

  final String by;
  final int x, y, level;

  Map<String, Object?> toJson() => by == 'timeout' ? {'by': by} : {'by': by, 'x': x, 'y': y, 'level': level};

  @override
  bool operator ==(Object other) =>
      other is FutevoleiAction && other.by == by && other.x == x && other.y == y && other.level == level;

  @override
  int get hashCode => Object.hash(by, x, y, level);

  @override
  String toString() => toJson().toString();
}

/// True once a side has won: winPoints with a winBy lead, or maxPoints outright.
bool futevoleiOver(FutevoleiConfig c, int p, int a) {
  bool won(int x, int y) => (x >= c.winPoints && x - y >= c.winBy) || x >= c.maxPoints;
  return won(p, a) || won(a, p);
}

/// Reach of the side receiving the next ball, tired by the rally so far.
int futevoleiReach(FutevoleiConfig c, String receiver, int level, int rally) {
  final base = receiver == 'ai' ? c.aiReach[level - 1] : c.playerReach;
  return math.max(c.reachMin, base - c.sandDrag * rally);
}

/// Where a receiver stands when the ball arrives: [pct] % of the way back to the centre (truncated).
({int x, int y}) futevoleiRecover(FutevoleiConfig c, int x, int y, int pct) =>
    (x: x + (0 - x) * pct ~/ 100, y: y + (c.homeY - y) * pct ~/ 100);

/// Corner [k] of a half kept [m] inside the lines (as nohejbal's AI).
({int x, int y}) futevoleiCorner(FutevoleiConfig c, int k, int m) =>
    (x: (k % 2 == 0 ? -1 : 1) * (c.halfWidth - m), y: k < 2 ? m : c.depth - m);

class FutevoleiRules extends MgRules<FutevoleiState, FutevoleiAction, DuelResult> {
  FutevoleiConfig? _cfg;

  FutevoleiConfig get config => _cfg ?? (throw StateError('futevolei: init first'));

  @override
  String get id => 'futevolei';

  @override
  int get specVersion => 1;

  @override
  FutevoleiState init(Map<String, Object?> config, int seed) => start(FutevoleiConfig.fromJson(config), seed);

  FutevoleiState start(FutevoleiConfig config, int seed) {
    _cfg = config;
    return FutevoleiState(
      playerPts: 0,
      aiPts: 0,
      turn: 'player',
      server: 'player',
      rally: 0,
      px: 0,
      py: config.homeY,
      ax: 0,
      ay: config.homeY,
      lastShot: NohejbalShot.empty,
      over: false,
      rng: Prng(seed).state,
    );
  }

  /// Actions are continuous; [apply] checks them.
  @override
  List<FutevoleiAction> legalActions(FutevoleiState s) => const [];

  @override
  FutevoleiState apply(FutevoleiState s, FutevoleiAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true);
    final c = config;
    final table = a.by == 'player' ? c.scatter : c.aiScatter;
    if (a.by != s.turn ||
        a.level < 1 ||
        a.level > table.length ||
        a.level > c.aiReach.length ||
        a.level > c.aiRecover.length) {
      throw IllegalAction(id, a);
    }
    final l = a.level - 1;
    final sc = table[l] + (s.rally == 0 ? c.serveExtra : 0);
    final r = withRng(s.rng, (g) => scatterShot(g, a.x, a.y, sc));
    final p = r.value;
    final inCourt = p.x.abs() <= c.halfWidth && p.y >= 0 && p.y <= c.depth;
    final other = a.by == 'player' ? 'ai' : 'player';
    final rv = a.by == 'player'
        ? futevoleiRecover(c, s.ax, s.ay, c.aiRecover[l])
        : futevoleiRecover(c, s.px, s.py, c.recover);
    final reach = futevoleiReach(c, other, a.level, s.rally);
    final dx = p.x - rv.x, dy = p.y - rv.y;
    final reached = inCourt && dx * dx + dy * dy <= reach * reach;
    final lastShot = NohejbalShot(a.by, p.x, p.y, inCourt, reached);
    if (reached) {
      final moved = other == 'ai' ? s.copyWith(ax: p.x, ay: p.y) : s.copyWith(px: p.x, py: p.y);
      return moved.copyWith(lastShot: lastShot, turn: other, rally: s.rally + 1, rng: r.rng);
    }
    // Out: point to the receiver; in but out of reach: point to the hitter.
    final winner = inCourt ? a.by : other;
    final playerPts = s.playerPts + (winner == 'player' ? 1 : 0);
    final aiPts = s.aiPts + (winner == 'ai' ? 1 : 0);
    return s.copyWith(
      playerPts: playerPts,
      aiPts: aiPts,
      px: 0,
      py: c.homeY,
      ax: 0,
      ay: c.homeY,
      lastShot: lastShot,
      server: winner,
      turn: winner,
      rally: 0,
      over: futevoleiOver(c, playerPts, aiPts),
      rng: r.rng,
    );
  }

  /// A random corner, or (aiSmart %) the corner farthest from the player.
  @override
  FutevoleiAction aiAction(FutevoleiState s, int level, Prng ai) {
    final c = config;
    final m = c.aiMargin[level - 1];
    var k = ai.nextInt(4);
    final smart = ai.nextInt(100) < c.aiSmart[level - 1];
    if (smart) {
      var best = -1;
      for (var i = 0; i < 4; i++) {
        final p = futevoleiCorner(c, i, m);
        final d = (p.x - s.px) * (p.x - s.px) + (p.y - s.py) * (p.y - s.py);
        if (d > best) {
          best = d;
          k = i;
        }
      }
    }
    final p = futevoleiCorner(c, k, m);
    return FutevoleiAction(p.x, p.y, level, by: 'ai');
  }

  @override
  DuelResult? result(FutevoleiState s) => s.over ? DuelResult.of(s.playerPts, s.aiPts, config.starMargins) : null;

  @override
  FutevoleiAction actionFromJson(Map<String, Object?> j) => j['by'] == 'timeout'
      ? const FutevoleiAction.timeout()
      : FutevoleiAction(j['x'] as int, j['y'] as int, j['level'] as int, by: j['by'] as String);

  @override
  Map<String, Object?> stateToJson(FutevoleiState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(DuelResult r) => r.toJson();
}
