import 'package:mg_physics/mg_physics.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/petanque.md, version 1 (physics: specs/minigames/fyzika.md v1). Pure Dart.
class PetanqueConfig {
  const PetanqueConfig({
    required this.laneW,
    required this.laneH,
    required this.circleY,
    required this.bouleR,
    required this.jackR,
    required this.bouleM,
    required this.jackM,
    required this.jackDx,
    required this.jackY0,
    required this.jackY1,
    required this.boules,
    required this.target,
    required this.maxEnds,
    required this.eBody,
    required this.decBoule,
    required this.decJack,
    required this.lobSpeed,
    required this.maxSteps,
    required this.scatterRoll,
    required this.scatterLob,
    required this.aiScatterRoll,
    required this.aiScatterLob,
    required this.aiRolls,
    required this.aiLobs,
    required this.aiLobCost,
    required this.starMargins,
  });

  factory PetanqueConfig.fromTuning(TuningMinigamesPetanque t) => PetanqueConfig(
    laneW: t.laneW,
    laneH: t.laneH,
    circleY: t.circleY,
    bouleR: t.bouleR,
    jackR: t.jackR,
    bouleM: t.bouleM,
    jackM: t.jackM,
    jackDx: t.jackDx,
    jackY0: t.jackY0,
    jackY1: t.jackY1,
    boules: t.boules,
    target: t.target,
    maxEnds: t.maxEnds,
    eBody: t.eBody,
    decBoule: t.decBoule,
    decJack: t.decJack,
    lobSpeed: t.lobSpeed,
    maxSteps: t.maxSteps,
    scatterRoll: List.unmodifiable(t.scatterRoll),
    scatterLob: List.unmodifiable(t.scatterLob),
    aiScatterRoll: List.unmodifiable(t.aiScatterRoll),
    aiScatterLob: List.unmodifiable(t.aiScatterLob),
    aiRolls: List.unmodifiable(t.aiRolls),
    aiLobs: List.unmodifiable(t.aiLobs),
    aiLobCost: t.aiLobCost,
    starMargins: List.unmodifiable(t.starMargins),
  );

  factory PetanqueConfig.fromJson(Map<String, Object?> j) {
    int i(String k) => j[k] as int;
    List<int> l(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return PetanqueConfig(
      laneW: i('laneW'),
      laneH: i('laneH'),
      circleY: i('circleY'),
      bouleR: i('bouleR'),
      jackR: i('jackR'),
      bouleM: i('bouleM'),
      jackM: i('jackM'),
      jackDx: i('jackDx'),
      jackY0: i('jackY0'),
      jackY1: i('jackY1'),
      boules: i('boules'),
      target: i('target'),
      maxEnds: i('maxEnds'),
      eBody: i('eBody'),
      decBoule: i('decBoule'),
      decJack: i('decJack'),
      lobSpeed: i('lobSpeed'),
      maxSteps: i('maxSteps'),
      scatterRoll: l('scatterRoll'),
      scatterLob: l('scatterLob'),
      aiScatterRoll: l('aiScatterRoll'),
      aiScatterLob: l('aiScatterLob'),
      aiRolls: l('aiRolls'),
      aiLobs: l('aiLobs'),
      aiLobCost: i('aiLobCost'),
      starMargins: l('starMargins'),
    );
  }

  final int laneW,
      laneH,
      circleY,
      bouleR,
      jackR,
      bouleM,
      jackM,
      jackDx,
      jackY0,
      jackY1,
      boules,
      target,
      maxEnds,
      eBody,
      decBoule,
      decJack,
      lobSpeed,
      maxSteps,
      aiLobCost;
  final List<int> scatterRoll, scatterLob, aiScatterRoll, aiScatterLob, aiRolls, aiLobs, starMargins;

  /// Centre of the throwing circle.
  Pt get circle => Pt(laneW ~/ 2, circleY);

  bool inside(int x, int y) => x >= 0 && x <= laneW && y >= 0 && y <= laneH;
}

class Pt {
  const Pt(this.x, this.y);

  final int x, y;

  Map<String, Object?> toJson() => {'x': x, 'y': y};

  @override
  bool operator ==(Object other) => other is Pt && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x, $y)';
}

int _dist2(int ax, int ay, int bx, int by) => (ax - bx) * (ax - bx) + (ay - by) * (ay - by);

String _opp(String side) => side == 'player' ? 'ai' : 'player';

class Boule {
  const Boule(this.by, this.x, this.y, this.on);

  final String by;
  final int x, y;

  /// False once it left the lane (dead).
  final bool on;

  int dist2(Pt jack) => _dist2(x, y, jack.x, jack.y);

  Map<String, Object?> toJson() => {'by': by, 'x': x, 'y': y, 'on': on};
}

/// A number per side.
class Pair {
  const Pair(this.player, this.ai);

  final int player, ai;

  int of(String side) => side == 'player' ? player : ai;
  Pair add(String side, int n) => side == 'player' ? Pair(player + n, ai) : Pair(player, ai + n);

  Map<String, Object?> toJson() => {'player': player, 'ai': ai};
}

/// The last throw and where it was really aimed after the scatter.
class LastThrow {
  const LastThrow(this.by, this.kind, this.x, this.y);

  final String by, kind;
  final int x, y;

  Map<String, Object?> toJson() => {'by': by, 'kind': kind, 'x': x, 'y': y};
}

/// How an end finished: no [winner] = no points; [isVoid] = the jack left the lane.
class EndResult {
  const EndResult(this.winner, this.pts, this.isVoid);

  final String winner;
  final int pts;
  final bool isVoid;

  Map<String, Object?> toJson() => {'winner': winner, 'pts': pts, 'void': isVoid};
}

class PetanqueState {
  const PetanqueState({
    required this.end,
    required this.jack,
    required this.boules,
    required this.left,
    required this.turn,
    required this.starter,
    required this.scores,
    required this.last,
    required this.lastEnd,
    required this.over,
    required this.rng,
  });

  final int end;
  final Pt jack;

  /// Boules of this end in throwing order.
  final List<Boule> boules;
  final Pair left;
  final String turn, starter;
  final Pair scores;
  final LastThrow last;
  final EndResult lastEnd;
  final bool over;
  final int rng;

  PetanqueState copyWith({
    int? end,
    Pt? jack,
    List<Boule>? boules,
    Pair? left,
    String? turn,
    String? starter,
    Pair? scores,
    LastThrow? last,
    EndResult? lastEnd,
    bool? over,
    int? rng,
  }) => PetanqueState(
    end: end ?? this.end,
    jack: jack ?? this.jack,
    boules: boules ?? this.boules,
    left: left ?? this.left,
    turn: turn ?? this.turn,
    starter: starter ?? this.starter,
    scores: scores ?? this.scores,
    last: last ?? this.last,
    lastEnd: lastEnd ?? this.lastEnd,
    over: over ?? this.over,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'end': end,
    'jack': jack.toJson(),
    'boules': [for (final b in boules) b.toJson()],
    'left': left.toJson(),
    'turn': turn,
    'starter': starter,
    'scores': scores.toJson(),
    'last': last.toJson(),
    'lastEnd': lastEnd.toJson(),
    'over': over,
    'rng': rng,
  };
}

/// {by, op: throw, kind: roll | lob, x, y, level (player only)} or {by: timeout}.
class PetanqueAction {
  const PetanqueAction.toss(this.by, this.kind, this.x, this.y, {this.level = 0}) : op = 'throw';
  const PetanqueAction.timeout() : by = 'timeout', op = '', kind = '', x = 0, y = 0, level = 0;

  final String by, op, kind;
  final int x, y, level;

  Map<String, Object?> toJson() => by == 'timeout'
      ? {'by': by}
      : {'by': by, 'op': op, 'kind': kind, 'x': x, 'y': y, if (by == 'player') 'level': level};

  @override
  String toString() => toJson().toString();
}

class PetanqueResult {
  const PetanqueResult({required this.winner, required this.stars, required this.playerPts, required this.aiPts});

  final String winner;
  final int stars, playerPts, aiPts;

  int get score => playerPts;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'playerPts': playerPts,
    'aiPts': aiPts,
  };
}

/// What one throw did, before the rules are applied; `boules` includes the thrown one (last).
typedef ThrowOutcome = ({Pt jack, bool jackOn, List<Boule> boules});

/// Speed of a rolled boule that stops after [d] on an empty lane.
int rollSpeed(PetanqueConfig c, int d) {
  final h = trunc(c.decBoule, 2);
  final v = isqrt(2 * c.decBoule * d + h * h) - h;
  return v < 1 ? 1 : v;
}

/// Builds the world of a throw at the exact point (x, y) (scatter already added) and simulates it.
/// Body 0 is the jack, body i + 1 boule i, the thrown boule last; [onStep] (UI) sees every step.
ThrowOutcome simulateThrow(
  PetanqueConfig c,
  Pt jack,
  List<Boule> boules,
  String by,
  String kind,
  int x,
  int y, {
  void Function(List<Body> bodies)? onStep,
}) {
  final o = c.circle;
  final roll = kind == 'roll';
  final v = shotVelocity(o.x, o.y, x, y, roll ? rollSpeed(c, isqrt(_dist2(o.x, o.y, x, y))) : c.lobSpeed)!;
  final bodies = [
    Body(x: jack.x, y: jack.y, r: c.jackR, m: c.jackM),
    for (final b in boules) Body(x: b.x, y: b.y, r: c.bouleR, m: c.bouleM, on: b.on),
    Body(x: roll ? o.x : x, y: roll ? o.y : y, r: c.bouleR, m: c.bouleM)
      ..vx = v.vx
      ..vy = v.vy,
  ];
  final world = World(
    bodies: bodies,
    statics: const [],
    eBody: c.eBody,
    dec: (i, _) => i == 0 ? c.decJack : c.decBoule,
    capture: (w) {
      for (final b in w.bodies) {
        if (b.on && !c.inside(b.x, b.y)) off(b);
      }
      return false;
    },
  );
  simulate(world, c.maxSteps, onStep: onStep == null ? null : (w) => onStep(w.bodies));
  Boule at(int i, String owner) => Boule(owner, bodies[i + 1].x, bodies[i + 1].y, bodies[i + 1].on);
  return (
    jack: Pt(bodies[0].x, bodies[0].y),
    jackOn: bodies[0].on,
    boules: List.unmodifiable([for (var i = 0; i < boules.length; i++) at(i, boules[i].by), at(boules.length, by)]),
  );
}

/// Squared distance of a side's best boule to the jack, −1 when it has none on the lane.
int bestDist2(Pt jack, List<Boule> boules, String side) {
  var best = -1;
  for (final b in boules) {
    if (b.by != side || !b.on) continue;
    final d = b.dist2(jack);
    if (best < 0 || d < best) best = d;
  }
  return best;
}

/// Who holds the point and how many boules count for it.
({String winner, int pts}) standing(Pt jack, List<Boule> boules) {
  final p = bestDist2(jack, boules, 'player'), a = bestDist2(jack, boules, 'ai');
  if (p == a) return (winner: '', pts: 0);
  final winner = a < 0 || (p >= 0 && p < a) ? 'player' : 'ai';
  final rival = winner == 'player' ? a : p;
  final pts = boules.where((b) => b.by == winner && b.on && (rival < 0 || b.dist2(jack) < rival)).length;
  return (winner: winner, pts: pts);
}

/// Points of an end whose jack left the lane: the boules of the only side that still has some.
({String winner, int pts}) _voidEnd(Pair left) {
  if (left.player > 0 && left.ai == 0) return (winner: 'player', pts: left.player);
  if (left.ai > 0 && left.player == 0) return (winner: 'ai', pts: left.ai);
  return (winner: '', pts: 0);
}

/// Aim points of the AI's rolls around the jack, in units of (bouleR + jackR) / 2.
const _rolls = [(0, -2), (0, 0), (-2, -1), (2, -1), (0, -4), (-3, 0), (3, 0), (0, 2), (0, -6)];

class PetanqueRules extends MgRules<PetanqueState, PetanqueAction, PetanqueResult> {
  PetanqueConfig? _cfg;

  PetanqueConfig get config => _cfg ?? (throw StateError('petanque: init first'));

  @override
  String get id => 'petanque';

  @override
  int get specVersion => 1;

  @override
  PetanqueState init(Map<String, Object?> config, int seed) => start(PetanqueConfig.fromJson(config), seed);

  PetanqueState start(PetanqueConfig config, int seed) {
    _cfg = config;
    final r = Prng(seed);
    final jack = _placeJack(r);
    return PetanqueState(
      end: 1,
      jack: jack,
      boules: const [],
      left: Pair(config.boules, config.boules),
      turn: 'player',
      starter: 'player',
      scores: const Pair(0, 0),
      last: const LastThrow('', '', 0, 0),
      lastEnd: const EndResult('', 0, false),
      over: false,
      rng: r.state,
    );
  }

  Pt _placeJack(Prng r) {
    final c = config;
    final x = c.laneW ~/ 2 + r.nextInt(2 * c.jackDx + 1) - c.jackDx;
    return Pt(x, c.jackY0 + r.nextInt(c.jackY1 - c.jackY0 + 1));
  }

  @override
  List<PetanqueAction> legalActions(PetanqueState s) => const [];

  @override
  PetanqueState apply(PetanqueState s, PetanqueAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true);
    final c = config, o = c.circle;
    final byPlayer = a.by == 'player';
    if (a.op != 'throw' || a.by != s.turn || (a.kind != 'roll' && a.kind != 'lob')) throw IllegalAction(id, a);
    if (byPlayer && (a.y <= o.y || a.level < 1 || a.level > c.scatterRoll.length)) throw IllegalAction(id, a);
    var x = a.x, y = a.y, rng = s.rng;
    if (byPlayer) {
      final sc = (a.kind == 'roll' ? c.scatterRoll : c.scatterLob)[a.level - 1];
      final r = Prng(rng);
      x += r.nextInt(2 * sc + 1) - sc;
      y += r.nextInt(2 * sc + 1) - sc;
      rng = r.state;
    }
    if (x == o.x && y == o.y) y += 1;
    final out = simulateThrow(c, s.jack, s.boules, a.by, a.kind, x, y);
    final left = s.left.add(a.by, -1);
    final n = s.copyWith(jack: out.jack, boules: out.boules, left: left, last: LastThrow(a.by, a.kind, x, y), rng: rng);
    if (!out.jackOn) return _finishEnd(n, _voidEnd(left), true);
    if (left.player + left.ai == 0) return _finishEnd(n, standing(out.jack, out.boules), false);
    // The side farther from the jack throws (no boule = farthest; level = the other side).
    final hold = standing(out.jack, out.boules).winner;
    var turn = _opp(hold == '' ? a.by : hold);
    if (left.of(turn) == 0) turn = _opp(turn);
    return n.copyWith(turn: turn);
  }

  PetanqueState _finishEnd(PetanqueState s, ({String winner, int pts}) e, bool isVoid) {
    final c = config;
    final scores = e.winner == '' ? s.scores : s.scores.add(e.winner, e.pts);
    final lastEnd = EndResult(e.winner, e.pts, isVoid);
    if (scores.player >= c.target || scores.ai >= c.target || s.end >= c.maxEnds) {
      return s.copyWith(scores: scores, lastEnd: lastEnd, over: true);
    }
    final starter = e.winner == '' ? s.starter : e.winner;
    final r = Prng(s.rng);
    final jack = _placeJack(r);
    return s.copyWith(
      scores: scores,
      lastEnd: lastEnd,
      rng: r.state,
      jack: jack,
      starter: starter,
      turn: starter,
      end: s.end + 1,
      boules: const [],
      left: Pair(c.boules, c.boules),
    );
  }

  /// Value of an AI throw for the standing of the end (spec "AI" 3).
  int _value(PetanqueState s, String kind, int x, int y) {
    final c = config;
    final out = simulateThrow(c, s.jack, s.boules, 'ai', kind, x, y);
    final e = out.jackOn ? standing(out.jack, out.boules) : _voidEnd(s.left.add('ai', -1));
    final d2 = out.jackOn ? bestDist2(out.jack, out.boules, 'ai') : -1;
    final near = d2 < 0 ? 5000 : trunc(isqrt(d2), 1000);
    return (e.winner == 'ai' ? e.pts : -e.pts) * 10000 - near - (kind == 'lob' ? c.aiLobCost : 0);
  }

  @override
  PetanqueAction aiAction(PetanqueState s, int level, Prng ai) {
    final c = config, o = c.circle;
    final u = trunc(c.bouleR + c.jackR, 2);
    final tries = <({String kind, int x, int y})>[
      for (final (i, j) in _rolls.take(c.aiRolls[level - 1])) (kind: 'roll', x: s.jack.x + i * u, y: s.jack.y + j * u),
    ];
    final own = bestDist2(s.jack, s.boules, 'ai');
    final rivals = [
      for (var i = 0; i < s.boules.length; i++)
        if (s.boules[i].by == 'player' && s.boules[i].on && (own < 0 || s.boules[i].dist2(s.jack) < own)) i,
    ];
    rivals.sort((a, b) {
      final d = s.boules[a].dist2(s.jack).compareTo(s.boules[b].dist2(s.jack));
      return d != 0 ? d : a - b;
    });
    for (final i in rivals.take(c.aiLobs[level - 1])) {
      // Land one radius short of the boule, on the line from the circle.
      final b = s.boules[i];
      final l0 = isqrt(_dist2(b.x, b.y, o.x, o.y));
      final l = l0 < 1 ? 1 : l0;
      tries.add((kind: 'lob', x: b.x - trunc((b.x - o.x) * c.bouleR, l), y: b.y - trunc((b.y - o.y) * c.bouleR, l)));
    }
    var best = tries.first;
    int? bestV;
    for (final k in tries) {
      final v = _value(s, k.kind, k.x, k.y);
      if (bestV == null || v > bestV) {
        bestV = v;
        best = k;
      }
    }
    final sc = (best.kind == 'roll' ? c.aiScatterRoll : c.aiScatterLob)[level - 1];
    final ex = ai.nextInt(2 * sc + 1) - sc;
    final ey = ai.nextInt(2 * sc + 1) - sc;
    return PetanqueAction.toss('ai', best.kind, best.x + ex, best.y + ey);
  }

  @override
  PetanqueResult? result(PetanqueState s) {
    if (!s.over) return null;
    final p = s.scores.player, a = s.scores.ai;
    final m = config.starMargins;
    return PetanqueResult(
      winner: p > a
          ? 'player'
          : a > p
          ? 'ai'
          : 'draw',
      stars: p <= a
          ? 0
          : p - a >= m[0]
          ? 3
          : p - a >= m[1]
          ? 2
          : 1,
      playerPts: p,
      aiPts: a,
    );
  }

  @override
  PetanqueAction actionFromJson(Map<String, Object?> j) => j['by'] == 'timeout'
      ? const PetanqueAction.timeout()
      : PetanqueAction.toss(
          j['by'] as String,
          j['kind'] as String,
          j['x'] as int,
          j['y'] as int,
          level: j['level'] as int? ?? 0,
        );

  @override
  Map<String, Object?> stateToJson(PetanqueState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(PetanqueResult r) => r.toJson();
}
