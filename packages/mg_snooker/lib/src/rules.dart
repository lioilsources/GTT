import 'package:mg_physics/mg_physics.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/snooker.md, version 1 (physics: specs/minigames/fyzika.md v1). Pure Dart.
class SnookerConfig {
  const SnookerConfig({
    required this.tableW,
    required this.tableH,
    required this.ballR,
    required this.pockets,
    required this.reds,
    required this.rackY,
    required this.rackDx,
    required this.rackDy,
    required this.baulkY,
    required this.dR,
    required this.spots,
    required this.maxSpeed,
    required this.dec,
    required this.eBall,
    required this.eCushion,
    required this.maxSteps,
    required this.maxShots,
    required this.foulMin,
    required this.aiCandidates,
    required this.aiContacts,
    required this.aiScatter,
    required this.aiPowerBase,
    required this.aiPowerPerM,
    required this.aiSafePower,
    required this.aiCaution,
    required this.starMargins,
  });

  factory SnookerConfig.fromTuning(TuningMinigamesSnooker t) => SnookerConfig(
    tableW: t.tableW,
    tableH: t.tableH,
    ballR: t.ballR,
    pockets: List.unmodifiable(t.pockets),
    reds: t.reds,
    rackY: t.rackY,
    rackDx: t.rackDx,
    rackDy: t.rackDy,
    baulkY: t.baulkY,
    dR: t.dR,
    spots: List.unmodifiable(t.spots),
    maxSpeed: t.maxSpeed,
    dec: t.dec,
    eBall: t.eBall,
    eCushion: t.eCushion,
    maxSteps: t.maxSteps,
    maxShots: t.maxShots,
    foulMin: t.foulMin,
    aiCandidates: List.unmodifiable(t.aiCandidates),
    aiContacts: List.unmodifiable(t.aiContacts),
    aiScatter: List.unmodifiable(t.aiScatter),
    aiPowerBase: t.aiPowerBase,
    aiPowerPerM: t.aiPowerPerM,
    aiSafePower: t.aiSafePower,
    aiCaution: List.unmodifiable(t.aiCaution),
    starMargins: List.unmodifiable(t.starMargins),
  );

  factory SnookerConfig.fromJson(Map<String, Object?> j) {
    int i(String k) => j[k] as int;
    List<int> l(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return SnookerConfig(
      tableW: i('tableW'),
      tableH: i('tableH'),
      ballR: i('ballR'),
      pockets: l('pockets'),
      reds: i('reds'),
      rackY: i('rackY'),
      rackDx: i('rackDx'),
      rackDy: i('rackDy'),
      baulkY: i('baulkY'),
      dR: i('dR'),
      spots: l('spots'),
      maxSpeed: i('maxSpeed'),
      dec: i('dec'),
      eBall: i('eBall'),
      eCushion: i('eCushion'),
      maxSteps: i('maxSteps'),
      maxShots: i('maxShots'),
      foulMin: i('foulMin'),
      aiCandidates: l('aiCandidates'),
      aiContacts: l('aiContacts'),
      aiScatter: l('aiScatter'),
      aiPowerBase: i('aiPowerBase'),
      aiPowerPerM: i('aiPowerPerM'),
      aiSafePower: i('aiSafePower'),
      aiCaution: l('aiCaution'),
      starMargins: l('starMargins'),
    );
  }

  final int tableW,
      tableH,
      ballR,
      reds,
      rackY,
      rackDx,
      rackDy,
      baulkY,
      dR,
      maxSpeed,
      dec,
      eBall,
      eCushion,
      maxSteps,
      maxShots,
      foulMin,
      aiPowerBase,
      aiPowerPerM,
      aiSafePower;
  final List<int> pockets, spots, aiCandidates, aiContacts, aiScatter, aiCaution, starMargins;

  int get mid => tableW ~/ 2;

  /// Value of ball i: 1 for a red, 2–7 for a colour (0 for the cue ball).
  int valueOf(int i) => i == 0
      ? 0
      : i <= reds
      ? 1
      : i - reds + 1;

  /// Index of the colour worth v (2–7).
  int colourIndex(int v) => reds + v - 1;

  /// Whether ball i may be struck first (and potted) when [on] is the ball on.
  bool isOn(int on, int i) => on == 0 ? valueOf(i) >= 2 : valueOf(i) == on;

  /// Pocket p (0–5): centre and capture radius.
  ({int x, int y, int r}) pocket(int p) => (x: pockets[3 * p], y: pockets[3 * p + 1], r: pockets[3 * p + 2]);

  /// Spot of the colour worth v (2–7).
  ({int x, int y}) spot(int v) => (x: spots[2 * (v - 2)], y: spots[2 * (v - 2) + 1]);
}

int _dist2(int ax, int ay, int bx, int by) => (ax - bx) * (ax - bx) + (ay - by) * (ay - by);

String _opp(String side) => side == 'player' ? 'ai' : 'player';

class Ball {
  const Ball(this.x, this.y, this.on);

  final int x, y;
  final bool on;

  Map<String, Object?> toJson() => {'x': x, 'y': y, 'on': on};

  @override
  bool operator ==(Object other) => other is Ball && other.x == x && other.y == y && other.on == on;

  @override
  int get hashCode => Object.hash(x, y, on);

  @override
  String toString() => 'Ball($x, $y, $on)';
}

/// A number per side.
class Pair {
  const Pair(this.player, this.ai);

  final int player, ai;

  int of(String side) => side == 'player' ? player : ai;
  Pair withSide(String side, int n) => side == 'player' ? Pair(n, ai) : Pair(player, n);

  /// The side with more, 'draw' when level.
  String get leader => player > ai
      ? 'player'
      : ai > player
      ? 'ai'
      : 'draw';

  Map<String, Object?> toJson() => {'player': player, 'ai': ai};
}

class LastShot {
  const LastShot({required this.by, required this.firstHit, required this.pots, required this.pts, required this.foul});

  static const none = LastShot(by: '', firstHit: -1, pots: [], pts: 0, foul: 0);

  final String by;
  final int firstHit;
  final List<int> pots;

  /// Points scored by the striker, points given to the opponent (0 = no foul).
  final int pts, foul;

  Map<String, Object?> toJson() => {'by': by, 'firstHit': firstHit, 'pots': pots, 'pts': pts, 'foul': foul};
}

class SnookerState {
  const SnookerState({
    required this.balls,
    required this.turn,
    required this.on,
    required this.scores,
    required this.run,
    required this.best,
    required this.inHand,
    required this.shots,
    required this.last,
    required this.winner,
    required this.over,
  });

  /// 0 cue, 1…reds reds, then yellow, green, brown, blue, pink, black.
  final List<Ball> balls;
  final String turn;

  /// Ball on: 1 a red, 0 any colour, 2–7 that colour.
  final int on;
  final Pair scores;

  /// Points of the running visit to the table.
  final int run;
  final Pair best;

  /// The cue ball may be placed in the D before the shot.
  final bool inHand;
  final int shots;
  final LastShot last;
  final String winner;
  final bool over;

  SnookerState copyWith({
    List<Ball>? balls,
    String? turn,
    int? on,
    Pair? scores,
    int? run,
    Pair? best,
    bool? inHand,
    int? shots,
    LastShot? last,
    String? winner,
    bool? over,
  }) => SnookerState(
    balls: balls ?? this.balls,
    turn: turn ?? this.turn,
    on: on ?? this.on,
    scores: scores ?? this.scores,
    run: run ?? this.run,
    best: best ?? this.best,
    inHand: inHand ?? this.inHand,
    shots: shots ?? this.shots,
    last: last ?? this.last,
    winner: winner ?? this.winner,
    over: over ?? this.over,
  );

  Map<String, Object?> toJson() => {
    'balls': [for (final b in balls) b.toJson()],
    'turn': turn,
    'on': on,
    'scores': scores.toJson(),
    'run': run,
    'best': best.toJson(),
    'inHand': inHand,
    'shots': shots,
    'last': last.toJson(),
    'winner': winner,
    'over': over,
  };
}

/// {by, op: shot, x, y, power}, {by, op: place, x, y} or {by: timeout}.
class SnookerAction {
  const SnookerAction.shot(this.by, this.x, this.y, this.power) : op = 'shot';
  const SnookerAction.place(this.by, this.x, this.y) : op = 'place', power = 0;
  const SnookerAction.timeout() : by = 'timeout', op = '', x = 0, y = 0, power = 0;

  final String by, op;
  final int x, y, power;

  Map<String, Object?> toJson() =>
      by == 'timeout' ? {'by': by} : {'by': by, 'op': op, 'x': x, 'y': y, if (op == 'shot') 'power': power};

  @override
  String toString() => toJson().toString();
}

class SnookerResult {
  const SnookerResult({
    required this.winner,
    required this.stars,
    required this.playerPts,
    required this.aiPts,
    required this.bestRun,
  });

  final String winner;
  final int stars, playerPts, aiPts, bestRun;

  int get score => playerPts;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'playerPts': playerPts,
    'aiPts': aiPts,
    'bestRun': bestRun,
  };
}

/// True when a ball centred on (x, y) touches nobody (ball [skip] is ignored).
bool _free(SnookerConfig c, List<Ball> balls, int x, int y, int skip) {
  final r2 = 4 * c.ballR * c.ballR;
  for (var i = 0; i < balls.length; i++) {
    final b = balls[i];
    if (i != skip && b.on && _dist2(b.x, b.y, x, y) < r2) return false;
  }
  return true;
}

/// Whether the cue ball may be placed at (x, y): inside the D and touching nobody.
bool canPlace(SnookerConfig c, List<Ball> balls, int x, int y) =>
    y <= c.baulkY && _dist2(x, y, c.mid, c.baulkY) <= c.dR * c.dR && _free(c, balls, x, y, 0);

/// The default place of the cue ball in the D: the first free one of a fixed list.
Ball defaultPlace(SnookerConfig c, List<Ball> balls) {
  final q = trunc(c.dR, 4);
  for (var j = 0; j <= 3; j++) {
    for (final i in const [2, -2, 1, -1, 3, -3, 0]) {
      final x = c.mid + i * q, y = c.baulkY - j * q;
      if (canPlace(c, balls, x, y)) return Ball(x, y, true);
    }
  }
  return Ball(c.mid + 2 * q, c.baulkY, true);
}

List<Ball> rackBalls(SnookerConfig c) {
  final balls = <Ball>[const Ball(0, 0, false)];
  for (var k = 0; balls.length <= c.reds; k++) {
    for (var j = 0; j <= k && balls.length <= c.reds; j++) {
      balls.add(Ball(c.mid + trunc((2 * j - k) * c.rackDx, 2), c.rackY + k * c.rackDy, true));
    }
  }
  for (var v = 2; v <= 7; v++) {
    balls.add(Ball(c.spot(v).x, c.spot(v).y, true));
  }
  balls[0] = defaultPlace(c, balls);
  return List.unmodifiable(balls);
}

/// What one shot did, before the rules are applied.
typedef ShotOutcome = ({List<Ball> balls, int firstHit, List<int> pots});

/// Thickness of the cushion rectangles.
const _t = 200000;

/// Builds the world of a shot and simulates it; [onStep] (UI) sees the bodies after every step.
ShotOutcome simulateShot(
  SnookerConfig c,
  List<Ball> balls,
  int ax,
  int ay,
  int power, {
  void Function(List<Body> bodies)? onStep,
}) {
  final w = c.tableW, h = c.tableH, e = c.eCushion;
  final bodies = [for (final b in balls) Body(x: b.x, y: b.y, r: c.ballR, on: b.on)];
  final v = shotVelocity(bodies[0].x, bodies[0].y, ax, ay, trunc(power * c.maxSpeed, 100))!;
  bodies[0]
    ..vx = v.vx
    ..vy = v.vy;
  final pots = <int>[];
  var firstHit = -1;
  final world = World(
    bodies: bodies,
    statics: [
      RectStatic(-_t, -_t, 0, h + _t, e),
      RectStatic(w, -_t, w + _t, h + _t, e),
      RectStatic(0, -_t, w, 0, e),
      RectStatic(0, h, w, h + _t, e),
    ],
    eBody: c.eBall,
    dec: (_, _) => c.dec,
    capture: (wd) {
      for (var i = 0; i < wd.bodies.length; i++) {
        final b = wd.bodies[i];
        if (!b.on) continue;
        for (var p = 0; p < 6; p++) {
          final pk = c.pocket(p);
          if (_dist2(b.x, b.y, pk.x, pk.y) <= pk.r * pk.r) {
            off(b);
            pots.add(i);
            break;
          }
        }
      }
      return false;
    },
    onHit: (i, j) {
      if (firstHit < 0 && i == 0) firstHit = j;
    },
  );
  simulate(world, c.maxSteps, onStep: onStep == null ? null : (wd) => onStep(wd.bodies));
  return (balls: [for (final b in bodies) Ball(b.x, b.y, b.on)], firstHit: firstHit, pots: pots);
}

/// Puts the colour worth v back (spec "Vracení barev").
void _respot(SnookerConfig c, List<Ball> balls, int v) {
  final id = c.colourIndex(v);
  bool put(int x, int y) {
    if (!_free(c, balls, x, y, id)) return false;
    balls[id] = Ball(x, y, true);
    return true;
  }

  final own = c.spot(v);
  if (put(own.x, own.y)) return;
  for (var u = 7; u >= 2; u--) {
    if (put(c.spot(u).x, c.spot(u).y)) return;
  }
  final step = trunc(c.ballR, 10);
  for (var y = own.y + step; y <= c.tableH - c.ballR; y += step) {
    if (put(own.x, y)) return;
  }
  for (var y = own.y - step; y >= c.ballR; y -= step) {
    if (put(own.x, y)) return;
  }
  balls[id] = Ball(own.x, own.y, true);
}

/// Lowest colour on the table (2–7), 8 when the table is clear.
int _lowest(SnookerConfig c, List<Ball> balls) {
  for (var v = 2; v <= 7; v++) {
    if (balls[c.colourIndex(v)].on) return v;
  }
  return 8;
}

/// Points still on the table in the clearance of the colours.
int coloursLeft(SnookerConfig c, List<Ball> balls) {
  var n = 0;
  for (var v = 2; v <= 7; v++) {
    if (balls[c.colourIndex(v)].on) n += v;
  }
  return n;
}

int redsLeft(SnookerConfig c, List<Ball> balls) => balls.sublist(1, c.reds + 1).where((b) => b.on).length;

/// A whole shot (simulation and rules) by [by], whoever's turn it is.
SnookerState playShot(SnookerConfig c, SnookerState s, String by, int ax, int ay, int power) {
  final out = simulateShot(c, s.balls, ax, ay, power);
  final firstHit = out.firstHit, pots = out.pots, on = s.on;
  final other = _opp(by);
  // Value of the ball on: the colour hit first when any colour is on.
  final onV = on == 0 ? (firstHit > c.reds ? c.valueOf(firstHit) : 0) : on;
  var foul = false;
  var fv = onV > c.foulMin ? onV : c.foulMin;
  void penalty(int v) {
    foul = true;
    if (v > fv) fv = v;
  }

  if (firstHit < 0) {
    foul = true;
  } else if (!c.isOn(on, firstHit)) {
    penalty(c.valueOf(firstHit));
  }
  var pts = 0;
  for (final i in pots) {
    final v = c.valueOf(i);
    if (v == onV && v > 0) {
      pts += v;
    } else {
      penalty(v);
    }
  }
  if (foul) pts = 0;

  final balls = out.balls;
  for (var v = 7; v >= 2; v--) {
    if (pots.contains(c.colourIndex(v)) && (foul || on == 0)) _respot(c, balls, v);
  }
  var inHand = false;
  if (pots.contains(0)) {
    inHand = true;
    balls[0] = defaultPlace(c, balls);
  }
  final scores = foul
      ? s.scores.withSide(other, s.scores.of(other) + fv)
      : s.scores.withSide(by, s.scores.of(by) + pts);
  final run = s.run + pts;
  final best = run > s.best.of(by) ? s.best.withSide(by, run) : s.best;

  final keeps = pts > 0;
  var next = keeps && on == 1
      ? 0
      : redsLeft(c, balls) > 0
      ? 1
      : _lowest(c, balls);
  var turn = keeps ? by : other;
  final shots = s.shots + 1;
  final lead = (scores.player - scores.ai).abs();
  final blackDone = on == 7 && (foul || pts > 0);
  var over = false;
  if (blackDone && lead == 0) {
    // Respotted black: the colours are gone, the opponent plays it from the D.
    for (var i = 0; i < balls.length; i++) {
      balls[i] = Ball(balls[i].x, balls[i].y, false);
    }
    _respot(c, balls, 7);
    balls[0] = defaultPlace(c, balls);
    inHand = true;
    next = 7;
    turn = other;
  } else {
    over = blackDone || (next >= 2 && lead > coloursLeft(c, balls));
  }
  if (shots >= c.maxShots) over = true;
  return SnookerState(
    balls: List.unmodifiable(balls),
    turn: turn,
    on: next,
    scores: scores,
    run: keeps ? run : 0,
    best: best,
    inHand: inHand,
    shots: shots,
    last: LastShot(by: by, firstHit: firstHit, pots: List.unmodifiable(pots), pts: pts, foul: foul ? fv : 0),
    winner: over ? scores.leader : '',
    over: over,
  );
}

/// [ease]: effective length of the shot (u); 0 for contacts and escapes.
typedef _Candidate = ({int x, int y, int power, int ease});

class SnookerRules extends MgRules<SnookerState, SnookerAction, SnookerResult> {
  SnookerConfig? _cfg;

  SnookerConfig get config => _cfg ?? (throw StateError('snooker: init first'));

  @override
  String get id => 'snooker';

  @override
  int get specVersion => 1;

  @override
  SnookerState init(Map<String, Object?> config, int seed) => start(SnookerConfig.fromJson(config));

  SnookerState start(SnookerConfig config) {
    _cfg = config;
    return SnookerState(
      balls: rackBalls(config),
      turn: 'player',
      on: 1,
      scores: const Pair(0, 0),
      run: 0,
      best: const Pair(0, 0),
      inHand: true,
      shots: 0,
      last: LastShot.none,
      winner: '',
      over: false,
    );
  }

  @override
  List<SnookerAction> legalActions(SnookerState s) => const [];

  @override
  SnookerState apply(SnookerState s, SnookerAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true, winner: s.scores.leader);
    if (a.by != s.turn) throw IllegalAction(id, a);
    if (a.op == 'place') {
      if (!s.inHand || !canPlace(config, s.balls, a.x, a.y)) throw IllegalAction(id, a);
      return s.copyWith(balls: List.unmodifiable([Ball(a.x, a.y, true), ...s.balls.skip(1)]));
    }
    final cue = s.balls[0];
    if (a.op != 'shot' || a.power < 1 || a.power > 100 || (a.x == cue.x && a.y == cue.y)) throw IllegalAction(id, a);
    return playShot(config, s, a.by, a.x, a.y, a.power);
  }

  /// Balls on, nearest to the cue ball first.
  List<int> _targets(SnookerState s) {
    final c = config, cue = s.balls[0];
    int d(int i) => _dist2(s.balls[i].x, s.balls[i].y, cue.x, cue.y);
    return [
      for (var i = 1; i < s.balls.length; i++)
        if (s.balls[i].on && c.isOn(s.on, i)) i,
    ]..sort((a, b) {
      final k = d(a).compareTo(d(b));
      return k != 0 ? k : a - b;
    });
  }

  /// Pots of a ball on into a pocket (spec "AI" 2), easiest first.
  List<_Candidate> _potCandidates(SnookerState s) {
    final c = config, cue = s.balls[0], d = 2 * c.ballR;
    final list = <_Candidate>[];
    for (var i = 1; i < s.balls.length; i++) {
      final t = s.balls[i];
      if (!t.on || !c.isOn(s.on, i)) continue;
      for (var p = 0; p < 6; p++) {
        final pk = c.pocket(p);
        final l = isqrt(_dist2(pk.x, pk.y, t.x, t.y));
        if (l == 0) continue;
        final gx = t.x - trunc((pk.x - t.x) * d, l), gy = t.y - trunc((pk.y - t.y) * d, l);
        final lc = isqrt(_dist2(gx, gy, cue.x, cue.y));
        if (lc == 0) continue;
        final dot = (gx - cue.x) * (pk.x - t.x) + (gy - cue.y) * (pk.y - t.y);
        final cos = trunc(trunc(dot, l) * 1000, lc);
        if (cos < 200) continue;
        final ease = trunc((lc + l) * 1000, cos);
        final power = clampInt(c.aiPowerBase + trunc(ease * c.aiPowerPerM, 1000000), 15, 100);
        list.add((x: gx, y: gy, power: power, ease: ease));
      }
    }
    // Stable sort by ease (Dart's List.sort is not stable: index breaks ties).
    final idx = List.generate(list.length, (i) => i)
      ..sort((a, b) {
        final k = list[a].ease - list[b].ease;
        return k != 0 ? k : a - b;
      });
    return [for (final i in idx) list[i]];
  }

  /// Value of a simulated AI shot (spec "AI" 5).
  int _value(SnookerState after, int ease, int caution) {
    if (after.over) {
      return after.winner == 'ai'
          ? 1000000
          : after.winner == 'player'
          ? -1000000
          : 0;
    }
    if (after.last.foul > 0) return -1000 * after.last.foul;
    final ts = _targets(after);
    var near = 0;
    if (ts.isNotEmpty) {
      final t = after.balls[ts.first], q = after.balls[0];
      near = trunc(isqrt(_dist2(t.x, t.y, q.x, q.y)), 20000);
      if (near > 99) near = 99;
    }
    if (after.turn == 'ai') return 1000 * after.last.pts + 200 - near - trunc(ease * caution, 1000000);
    return near;
  }

  @override
  SnookerAction aiAction(SnookerState s, int level, Prng ai) {
    final c = config, cue = s.balls[0];
    final caution = c.aiCaution[level - 1];
    _Candidate? best;
    int? bestV;
    void consider(_Candidate k) {
      if (k.x == cue.x && k.y == cue.y) return;
      final v = _value(playShot(c, s, 'ai', k.x, k.y, k.power), k.ease, caution);
      if (bestV == null || v > bestV!) {
        bestV = v;
        best = k;
      }
    }

    _potCandidates(s).take(c.aiCandidates[level - 1]).forEach(consider);
    final near = _targets(s);
    // Plain contacts: full and thin on either side (safety play).
    for (final i in near.take(c.aiContacts[level - 1])) {
      final t = s.balls[i];
      final l = isqrt(_dist2(t.x, t.y, cue.x, cue.y));
      if (l == 0) continue;
      final ox = trunc((cue.y - t.y) * c.ballR * 3, 2 * l), oy = trunc((t.x - cue.x) * c.ballR * 3, 2 * l);
      final power = clampInt(c.aiSafePower + trunc(l * c.aiPowerPerM, 2000000), 15, 100);
      for (final m in const [0, 1, -1]) {
        consider((x: t.x + m * ox, y: t.y + m * oy, power: power, ease: 0));
      }
    }
    // Snookered: one-cushion escapes to the nearest ball on.
    if ((bestV ?? -1) < 0 && near.isNotEmpty) {
      final t = s.balls[near.first], r = c.ballR;
      for (final (x, y) in [
        (2 * r - t.x, t.y),
        (2 * (c.tableW - r) - t.x, t.y),
        (t.x, 2 * r - t.y),
        (t.x, 2 * (c.tableH - r) - t.y),
      ]) {
        final l = isqrt(_dist2(x, y, cue.x, cue.y));
        final power = clampInt(c.aiSafePower + trunc(l * c.aiPowerPerM, 1000000), 15, 100);
        consider((x: x, y: y, power: power, ease: 0));
      }
    }
    final k = best ?? (x: cue.x, y: cue.y + 1, power: c.aiSafePower, ease: 0);
    final sc = c.aiScatter[level - 1];
    final n = normalizedAim(cue.x, cue.y, k.x, k.y)!;
    final ex = ai.nextInt(2 * sc + 1) - sc;
    final ey = ai.nextInt(2 * sc + 1) - sc;
    return SnookerAction.shot('ai', n.x + ex, n.y + ey, k.power);
  }

  @override
  SnookerResult? result(SnookerState s) {
    if (!s.over) return null;
    final p = s.scores.player, a = s.scores.ai;
    final m = config.starMargins;
    return SnookerResult(
      winner: s.scores.leader,
      stars: p <= a
          ? 0
          : p - a >= m[0]
          ? 3
          : p - a >= m[1]
          ? 2
          : 1,
      playerPts: p,
      aiPts: a,
      bestRun: s.best.player,
    );
  }

  @override
  SnookerAction actionFromJson(Map<String, Object?> j) => switch (j) {
    {'by': 'timeout'} => const SnookerAction.timeout(),
    {'op': 'place'} => SnookerAction.place(j['by'] as String, j['x'] as int, j['y'] as int),
    _ => SnookerAction.shot(j['by'] as String, j['x'] as int, j['y'] as int, j['power'] as int),
  };

  @override
  Map<String, Object?> stateToJson(SnookerState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(SnookerResult r) => r.toJson();
}
