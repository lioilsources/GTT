import 'package:mg_physics/mg_physics.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/botao.md, version 1 (physics: specs/minigames/fyzika.md v1). Pure Dart.
class BotaoConfig {
  const BotaoConfig({
    required this.w,
    required this.h,
    required this.ballR,
    required this.buttonR,
    required this.ballM,
    required this.buttonM,
    required this.goalHalf,
    required this.formation,
    required this.eBody,
    required this.eWall,
    required this.decBall,
    required this.decButton,
    required this.maxSpeed,
    required this.maxSteps,
    required this.goals,
    required this.maxFlicks,
    required this.aiCandidates,
    required this.aiScatter,
    required this.aiPowerBase,
    required this.aiPowerPerM,
    required this.starMargins,
  });

  factory BotaoConfig.fromTuning(TuningMinigamesBotao t) => BotaoConfig(
    w: t.w,
    h: t.h,
    ballR: t.ballR,
    buttonR: t.buttonR,
    ballM: t.ballM,
    buttonM: t.buttonM,
    goalHalf: t.goalHalf,
    formation: List.unmodifiable(t.formation),
    eBody: t.eBody,
    eWall: t.eWall,
    decBall: t.decBall,
    decButton: t.decButton,
    maxSpeed: t.maxSpeed,
    maxSteps: t.maxSteps,
    goals: t.goals,
    maxFlicks: t.maxFlicks,
    aiCandidates: List.unmodifiable(t.aiCandidates),
    aiScatter: List.unmodifiable(t.aiScatter),
    aiPowerBase: t.aiPowerBase,
    aiPowerPerM: t.aiPowerPerM,
    starMargins: List.unmodifiable(t.starMargins),
  );

  factory BotaoConfig.fromJson(Map<String, Object?> j) {
    List<int> l(String k) => List.unmodifiable((j[k] as List).cast<int>());
    int i(String k) => j[k] as int;
    return BotaoConfig(
      w: i('w'),
      h: i('h'),
      ballR: i('ballR'),
      buttonR: i('buttonR'),
      ballM: i('ballM'),
      buttonM: i('buttonM'),
      goalHalf: i('goalHalf'),
      formation: l('formation'),
      eBody: i('eBody'),
      eWall: i('eWall'),
      decBall: i('decBall'),
      decButton: i('decButton'),
      maxSpeed: i('maxSpeed'),
      maxSteps: i('maxSteps'),
      goals: i('goals'),
      maxFlicks: i('maxFlicks'),
      aiCandidates: l('aiCandidates'),
      aiScatter: l('aiScatter'),
      aiPowerBase: i('aiPowerBase'),
      aiPowerPerM: i('aiPowerPerM'),
      starMargins: l('starMargins'),
    );
  }

  final int w, h, ballR, buttonR, ballM, buttonM, goalHalf;
  final List<int> formation;
  final int eBody, eWall, decBall, decButton, maxSpeed, maxSteps, goals, maxFlicks;
  final List<int> aiCandidates, aiScatter;
  final int aiPowerBase, aiPowerPerM;
  final List<int> starMargins;

  /// Buttons per team.
  int get teamSize => formation.length ~/ 2;

  /// Home spot of button [i] of [side] (the AI mirrors the player's formation).
  Pt home(String side, int i) {
    final x = formation[2 * i], y = formation[2 * i + 1];
    return side == 'player' ? Pt(x, y) : Pt(w - x, h - y);
  }

  Pt get centre => Pt(w ~/ 2, h ~/ 2);

  /// Index of [side]'s button [b] in the physics world.
  int bodyIndex(String side, int b) => 1 + b + (side == 'ai' ? teamSize : 0);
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

class BotaoLast {
  const BotaoLast({required this.by, required this.b, required this.goal});

  static const none = BotaoLast(by: '', b: -1, goal: '');

  /// '', 'player' or 'ai'.
  final String by;
  final int b;

  /// '' or the side that scored.
  final String goal;

  Map<String, Object?> toJson() => {'by': by, 'b': b, 'goal': goal};
}

class BotaoState {
  const BotaoState({
    required this.ball,
    required this.player,
    required this.ai,
    required this.turn,
    required this.playerGoals,
    required this.aiGoals,
    required this.flicks,
    required this.last,
    required this.over,
  });

  final Pt ball;
  final List<Pt> player, ai;
  final String turn;
  final int playerGoals, aiGoals, flicks;
  final BotaoLast last;
  final bool over;

  BotaoState copyWith({Pt? ball, List<Pt>? player, List<Pt>? ai, int? playerGoals, int? aiGoals, bool? over}) =>
      BotaoState(
        ball: ball ?? this.ball,
        player: player ?? this.player,
        ai: ai ?? this.ai,
        turn: turn,
        playerGoals: playerGoals ?? this.playerGoals,
        aiGoals: aiGoals ?? this.aiGoals,
        flicks: flicks,
        last: last,
        over: over ?? this.over,
      );

  Map<String, Object?> toJson() => {
    'ball': ball.toJson(),
    'player': [for (final p in player) p.toJson()],
    'ai': [for (final p in ai) p.toJson()],
    'turn': turn,
    'playerGoals': playerGoals,
    'aiGoals': aiGoals,
    'flicks': flicks,
    'last': last.toJson(),
    'over': over,
  };
}

/// {by, op: flick, b, x, y, power} or {by: timeout}.
class BotaoAction {
  const BotaoAction.flick(this.by, this.b, this.x, this.y, this.power) : op = 'flick';
  const BotaoAction.timeout() : by = 'timeout', op = '', b = 0, x = 0, y = 0, power = 0;

  final String by, op;
  final int b, x, y, power;

  Map<String, Object?> toJson() =>
      by == 'timeout' ? {'by': by} : {'by': by, 'op': op, 'b': b, 'x': x, 'y': y, 'power': power};

  @override
  bool operator ==(Object other) =>
      other is BotaoAction &&
      other.by == by &&
      other.op == op &&
      other.b == b &&
      other.x == x &&
      other.y == y &&
      other.power == power;

  @override
  int get hashCode => Object.hash(by, op, b, x, y, power);

  @override
  String toString() => toJson().toString();
}

class BotaoResult {
  const BotaoResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.playerGoals,
    required this.aiGoals,
  });

  final String winner;
  final int stars, score, playerGoals, aiGoals;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'playerGoals': playerGoals,
    'aiGoals': aiGoals,
  };
}

String _opp(String side) => side == 'player' ? 'ai' : 'player';

/// Wall thickness (spec "Hřiště", T).
const _t = 20000;

/// Kick-off positions: ball on the centre spot, both teams on their home spots.
BotaoState kickoff(BotaoConfig c, BotaoState s) => s.copyWith(
  ball: c.centre,
  player: List.unmodifiable([for (var i = 0; i < c.teamSize; i++) c.home('player', i)]),
  ai: List.unmodifiable([for (var i = 0; i < c.teamSize; i++) c.home('ai', i)]),
);

/// What one flick did, before the rules are applied.
typedef FlickOutcome = ({List<Body> bodies, String goal});

/// Builds the world of a flick and simulates it; [onStep] (UI) sees the bodies after every step.
FlickOutcome simulateFlick(
  BotaoConfig c,
  BotaoState s,
  String by,
  int b,
  int ax,
  int ay,
  int power, {
  void Function(List<Body> bodies)? onStep,
}) {
  final w = c.w, h = c.h, e = c.eWall, mid = c.w ~/ 2, g = c.goalHalf;
  Body btn(Pt p) => Body(x: p.x, y: p.y, r: c.buttonR, m: c.buttonM);
  final bodies = [
    Body(x: s.ball.x, y: s.ball.y, r: c.ballR, m: c.ballM),
    for (final p in s.player) btn(p),
    for (final p in s.ai) btn(p),
  ];
  final me = bodies[c.bodyIndex(by, b)];
  final v = shotVelocity(me.x, me.y, ax, ay, trunc(power * c.maxSpeed, 100))!;
  me
    ..vx = v.vx
    ..vy = v.vy;
  var goal = '';
  final world = World(
    bodies: bodies,
    statics: [
      RectStatic(-_t, -_t, 0, h + _t, e),
      RectStatic(w, -_t, w + _t, h + _t, e),
      RectStatic(0, -_t, mid - g, 0, e),
      RectStatic(mid + g, -_t, w, 0, e),
      RectStatic(0, h, mid - g, h + _t, e),
      RectStatic(mid + g, h, w, h + _t, e),
    ],
    eBody: c.eBody,
    dec: (i, _) => i == 0 ? c.decBall : c.decButton,
    capture: (wd) {
      for (var i = 0; i < wd.bodies.length; i++) {
        final o = wd.bodies[i];
        if (!o.on || (o.y >= 0 && o.y <= h) || (o.x - mid).abs() > g) continue;
        off(o);
        if (i == 0) {
          goal = o.y < 0 ? 'ai' : 'player';
          return true;
        }
      }
      return false;
    },
  );
  simulate(world, c.maxSteps, onStep: onStep == null ? null : (wd) => onStep(wd.bodies));
  return (bodies: bodies, goal: goal);
}

/// A whole flick (simulation and rules 2–4) by [by], whoever's turn it is.
BotaoState playFlick(BotaoConfig c, BotaoState s, String by, int b, int ax, int ay, int power) {
  final out = simulateFlick(c, s, by, b, ax, ay, power);
  var playerGoals = s.playerGoals, aiGoals = s.aiGoals;
  Pt ball;
  List<Pt> player, ai;
  String turn;
  if (out.goal != '') {
    if (out.goal == 'player') {
      playerGoals++;
    } else {
      aiGoals++;
    }
    final k = kickoff(c, s);
    ball = k.ball;
    player = k.player;
    ai = k.ai;
    turn = _opp(out.goal);
  } else {
    Pt at(String side, int i) {
      final o = out.bodies[c.bodyIndex(side, i)];
      return o.on ? Pt(o.x, o.y) : c.home(side, i);
    }

    ball = Pt(out.bodies[0].x, out.bodies[0].y);
    player = List.unmodifiable([for (var i = 0; i < c.teamSize; i++) at('player', i)]);
    ai = List.unmodifiable([for (var i = 0; i < c.teamSize; i++) at('ai', i)]);
    turn = _opp(by);
  }
  final flicks = s.flicks + 1;
  return BotaoState(
    ball: ball,
    player: player,
    ai: ai,
    turn: turn,
    playerGoals: playerGoals,
    aiGoals: aiGoals,
    flicks: flicks,
    last: BotaoLast(by: by, b: b, goal: out.goal),
    over: playerGoals >= c.goals || aiGoals >= c.goals || flicks >= c.maxFlicks,
  );
}

typedef BotaoCandidate = ({int b, int x, int y, int power, int ease});

class BotaoRules extends MgRules<BotaoState, BotaoAction, BotaoResult> {
  BotaoConfig? _cfg;

  BotaoConfig get config => _cfg ?? (throw StateError('botao: init first'));

  @override
  String get id => 'botao';

  @override
  int get specVersion => 1;

  @override
  BotaoState init(Map<String, Object?> config, int seed) => start(BotaoConfig.fromJson(config));

  BotaoState start(BotaoConfig config) {
    _cfg = config;
    return kickoff(
      config,
      const BotaoState(
        ball: Pt(0, 0),
        player: [],
        ai: [],
        turn: 'player',
        playerGoals: 0,
        aiGoals: 0,
        flicks: 0,
        last: BotaoLast.none,
        over: false,
      ),
    );
  }

  @override
  List<BotaoAction> legalActions(BotaoState s) => const [];

  @override
  BotaoState apply(BotaoState s, BotaoAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true);
    if (a.op != 'flick' || a.by != s.turn || a.b < 0 || a.b >= config.teamSize || a.power < 1 || a.power > 100) {
      throw IllegalAction(id, a);
    }
    final me = (a.by == 'player' ? s.player : s.ai)[a.b];
    if (a.x == me.x && a.y == me.y) throw IllegalAction(id, a);
    return playFlick(config, s, a.by, a.b, a.x, a.y, a.power);
  }

  /// The AI's candidate flicks before sorting (spec "AI" 1–2).
  List<BotaoCandidate> candidates(BotaoState s) {
    final c = config;
    final mid = c.w ~/ 2, g2 = c.goalHalf ~/ 2;
    final targets = [Pt(mid, 0), Pt(mid - g2, 0), Pt(mid + g2, 0)];
    final bb = s.ball;
    final reach = c.ballR + c.buttonR;
    final list = <BotaoCandidate>[];
    for (var b = 0; b < s.ai.length; b++) {
      final p = s.ai[b];
      for (final t in targets) {
        final l = isqrt((t.x - bb.x) * (t.x - bb.x) + (t.y - bb.y) * (t.y - bb.y));
        if (l == 0) continue;
        final gx = bb.x - trunc((t.x - bb.x) * reach, l), gy = bb.y - trunc((t.y - bb.y) * reach, l);
        final lc = isqrt((gx - p.x) * (gx - p.x) + (gy - p.y) * (gy - p.y));
        if (lc == 0) continue;
        final ease = lc + l;
        final power = clampInt(c.aiPowerBase + trunc(ease * c.aiPowerPerM, 100000), 20, 100);
        list.add((b: b, x: gx, y: gy, power: power, ease: ease));
      }
    }
    return list;
  }

  /// Value of a simulated AI flick (spec "AI" 4).
  int _value(BotaoState before, BotaoState after) {
    if (after.aiGoals > before.aiGoals) return 100000;
    if (after.playerGoals > before.playerGoals) return -100000;
    final dx = after.ball.x - config.w ~/ 2, dy = after.ball.y;
    return -isqrt(dx * dx + dy * dy);
  }

  @override
  BotaoAction aiAction(BotaoState s, int level, Prng ai) {
    final c = config;
    final list = candidates(s);
    // Stable sort by ease (Dart's List.sort is not stable: index breaks ties).
    final idx = List.generate(list.length, (i) => i)
      ..sort((a, b) {
        final d = list[a].ease - list[b].ease;
        return d != 0 ? d : a - b;
      });
    final tried = [for (final i in idx.take(c.aiCandidates[level - 1])) list[i]];
    ({int b, int x, int y, int power}) best;
    if (tried.isEmpty) {
      best = (b: 0, x: s.ball.x, y: s.ball.y, power: 50);
    } else {
      int? bestV;
      best = (b: tried.first.b, x: tried.first.x, y: tried.first.y, power: tried.first.power);
      for (final k in tried) {
        final v = _value(s, playFlick(c, s, 'ai', k.b, k.x, k.y, k.power));
        if (bestV == null || v > bestV) {
          bestV = v;
          best = (b: k.b, x: k.x, y: k.y, power: k.power);
        }
      }
    }
    final me = s.ai[best.b];
    final sc = c.aiScatter[level - 1];
    final n = normalizedAim(me.x, me.y, best.x, best.y) ?? (x: best.x, y: best.y);
    final ex = ai.nextInt(2 * sc + 1) - sc;
    final ey = ai.nextInt(2 * sc + 1) - sc;
    return BotaoAction.flick('ai', best.b, n.x + ex, n.y + ey, best.power);
  }

  @override
  BotaoResult? result(BotaoState s) {
    if (!s.over) return null;
    final p = s.playerGoals, a = s.aiGoals;
    final winner = p > a
        ? 'player'
        : a > p
        ? 'ai'
        : 'draw';
    final m = p - a;
    final sm = config.starMargins;
    final stars = winner != 'player'
        ? 0
        : m >= sm[0]
        ? 3
        : m >= sm[1]
        ? 2
        : 1;
    return BotaoResult(winner: winner, stars: stars, score: p, playerGoals: p, aiGoals: a);
  }

  @override
  BotaoAction actionFromJson(Map<String, Object?> j) => j['by'] == 'timeout'
      ? const BotaoAction.timeout()
      : BotaoAction.flick(j['by'] as String, j['b'] as int, j['x'] as int, j['y'] as int, j['power'] as int);

  @override
  Map<String, Object?> stateToJson(BotaoState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(BotaoResult r) => r.toJson();
}
