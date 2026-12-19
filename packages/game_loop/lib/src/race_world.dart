// A race in the world, the client part (specs/raceworld.md v1, P1): the track geometry in metres,
// the local host, the session of the player (grid, lights, checkpoints, off track, wrong way,
// return, end, derby) and the results for the save. Pure Dart: no Flutter, no physics. Port of
// web/src/race/{track,host,session,results}.ts and the pure parts of hud.ts.
import 'dart:math' as math;

import 'package:shared_gen/shared_gen.dart' show Tuning, TuningRace;

import 'race.dart';

// ---------------------------------------------------------------- track

class RacePose {
  const RacePose(this.x, this.y, this.heading);
  final double x, y, heading;
}

/// A projection of a point on the track line.
class RaceProjection {
  /// Distance along the lap, metres (0 = start line).
  double s = 0;

  /// Distance from the line, metres.
  double dist = 0;

  /// Closest point on the line.
  double x = 0, y = 0;

  /// Unit direction of the segment (driving direction).
  double dirX = 1, dirY = 0;
  int layer = 0, seg = 0;

  void copyFrom(RaceProjection o) {
    s = o.s;
    dist = o.dist;
    x = o.x;
    y = o.y;
    dirX = o.dirX;
    dirY = o.dirY;
    layer = o.layer;
    seg = o.seg;
  }
}

/// A checkpoint of a track in metres: point, direction, layer and half road width.
class RaceCp {
  const RaceCp(this.s, this.x, this.y, this.dirX, this.dirY, this.layer, this.halfWidth);
  final double s, x, y, dirX, dirY, halfWidth;
  final int layer;
}

/// Group of a layer for drawing and projection: the tunnel (−1) or the rest (ground and bridges).
int raceLayerGroup(int layer) => layer < 0 ? -1 : 0;

/// A point on the line at a lap distance.
typedef RaceAt = ({double x, double y, double dirX, double dirY, int layer, int seg});

/// The closed lap polyline in metres with cumulative lengths.
class RaceGeom {
  /// [pts]: x0, y0, … in metres (a closing duplicate point is dropped); [layers] per point.
  RaceGeom(List<double> pts, List<int> layers) {
    var n = pts.length ~/ 2;
    if (n >= 2 && pts[0] == pts[2 * n - 2] && pts[1] == pts[2 * n - 1]) n--;
    this.n = n;
    x = List<double>.generate(n, (i) => pts[2 * i]);
    y = List<double>.generate(n, (i) => pts[2 * i + 1]);
    layer = List<int>.generate(n, (i) => i < layers.length ? layers[i] : 0);
    cum = List<double>.filled(n + 1, 0);
    for (var i = 0; i < n; i++) {
      final j = (i + 1) % n;
      cum[i + 1] = cum[i] + math.sqrt(math.pow(x[j] - x[i], 2) + math.pow(y[j] - y[i], 2));
    }
  }

  late final int n;
  late final List<double> x, y;
  late final List<int> layer;

  /// cum[i] = distance of point i from the start; cum[n] = lap length.
  late final List<double> cum;

  double get length => cum[n];

  /// s taken mod the lap length.
  double wrap(double s) {
    final l = length;
    return ((s % l) + l) % l;
  }

  int segAt(double s0) {
    final s = wrap(s0);
    var lo = 0, hi = n - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (cum[mid] <= s) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// Point, direction and layer at lap distance [s0] (m).
  RaceAt at(double s0) {
    final s = wrap(s0);
    final i = segAt(s), j = (i + 1) % n;
    final len = cum[i + 1] - cum[i];
    final dx = x[j] - x[i], dy = y[j] - y[i];
    final t = len > 0 ? (s - cum[i]) / len : 0.0;
    return (
      x: x[i] + dx * t,
      y: y[i] + dy * t,
      dirX: len > 0 ? dx / len : 1.0,
      dirY: len > 0 ? dy / len : 0.0,
      layer: layer[i],
      seg: i,
    );
  }

  void _projectSeg(int i, double px, double py, RaceProjection out) {
    final j = (i + 1) % n;
    final ax = x[i], ay = y[i];
    final dx = x[j] - ax, dy = y[j] - ay;
    final len2 = dx * dx + dy * dy;
    final t = len2 > 0 ? (((px - ax) * dx + (py - ay) * dy) / len2).clamp(0.0, 1.0) : 0.0;
    final qx = ax + dx * t, qy = ay + dy * t;
    final len = math.sqrt(len2);
    out
      ..s = cum[i] + len * t
      ..dist = math.sqrt((px - qx) * (px - qx) + (py - qy) * (py - qy))
      ..x = qx
      ..y = qy
      ..dirX = len > 0 ? dx / len : 1
      ..dirY = len > 0 ? dy / len : 0
      ..layer = layer[i]
      ..seg = i;
  }

  /// Closest point of the segments in the layer group of [layer] (spec "Průmět"); with [hint] only
  /// the segments within [window] metres of it along the line (null = the whole lap). Falls back to
  /// every segment when the group has none.
  RaceProjection project(double px, double py, int layer, double? hint, double window) {
    final best = RaceProjection()..dist = double.infinity;
    final tmp = RaceProjection();
    final g = raceLayerGroup(layer);
    final l = length;
    double d(double v, double h) {
      final x = (v - h).abs() % l;
      return math.min(x, l - x);
    }

    void scan(bool sameGroup, double? h) {
      for (var i = 0; i < n; i++) {
        if (sameGroup && raceLayerGroup(this.layer[i]) != g) continue;
        if (h != null) {
          final a = cum[i], b = cum[i + 1];
          final inside = (h >= a && h <= b) || d(a, h) <= window || d(b, h) <= window;
          if (!inside) continue;
        }
        _projectSeg(i, px, py, tmp);
        if (tmp.dist < best.dist) best.copyFrom(tmp);
      }
    }

    scan(true, hint);
    if (best.dist == double.infinity) scan(false, hint);
    if (best.dist == double.infinity) scan(false, null);
    return best;
  }

  /// Signed distance along the loop from [a] to [b] in (−L/2, L/2].
  double delta(double a, double b) {
    final l = length;
    var d = (b - a) % l;
    if (d > l / 2) d -= l;
    if (d <= -l / 2) d += l;
    return d;
  }
}

/// One track of a city as the client drives it (spec "Trať v klientu").
class RaceTrackDef {
  RaceTrackDef({
    required this.id,
    required this.kind,
    required this.index,
    required this.fp,
    required this.laps,
    required this.lengthM,
    required this.p0,
    required this.geom,
    required this.cps,
    required this.grid,
    required this.staging,
  });

  final String id, kind;

  /// Index in races.pb (= races.yaml order, part of the protocol).
  final int index, fp, laps;
  final double lengthM;

  /// P0 input (specs/race.md "Trať").
  final RaceTrack p0;
  final RaceGeom geom;

  /// Checkpoints, cps[0] = the start line.
  final List<RaceCp> cps;

  /// 8 grid slots: row = i ÷ 2 (0 at the front), column = i mod 2.
  final List<RacePose> grid;
  final RacePose staging;
}

/// Half width of the kept road nearest to a point, or null (the loader passes the city graph).
typedef RaceHalfWidthAt = double? Function(double x, double y);

/// A track of races.pb (`Race`: points and layers in dm, checkpoint distances in dm, grid and
/// staging spawns as (x dm, y dm, heading rad)) as the client drives it.
RaceTrackDef raceTrackDef({
  required String id,
  required String kind,
  required int index,
  required int fp,
  required int laps,
  required int lengthDm,
  required List<int> points,
  required List<int> layers,
  required List<int> cpsDm,
  required List<({int x, int y, double heading})> grid,
  required ({int x, int y, double heading})? staging,
  required TuningRace rt,
  RaceHalfWidthAt? halfWidthAt,
}) {
  // A point equal to the one before it is dropped with its layer (zero-length segments; lengths
  // and checkpoint distances do not change). The closing point stays (P0 drops it).
  final pts = <int>[];
  final lay = <int>[];
  for (var i = 0; i < points.length ~/ 2; i++) {
    final x = points[2 * i], y = points[2 * i + 1];
    if (i > 0 && x == pts[pts.length - 2] && y == pts[pts.length - 1]) continue;
    pts.addAll([x, y]);
    lay.add(i < layers.length ? layers[i] : 0);
  }
  final geom = RaceGeom([for (final v in pts) v / 10], lay);
  final cps = [
    for (final c in cpsDm)
      if (geom.at(c / 10) case final p)
        RaceCp(c / 10, p.x, p.y, p.dirX, p.dirY, p.layer, halfWidthAt?.call(p.x, p.y) ?? rt.gridWidthM / 2),
  ];
  final s0 = geom.at(0);
  final startPose = RacePose(s0.x, s0.y, math.atan2(s0.dirY, s0.dirX));
  final g = [for (final s in grid) RacePose(s.x / 10, s.y / 10, s.heading)];
  while (g.length < 8) {
    g.add(startPose);
  }
  final l = math.max(1, laps);
  return RaceTrackDef(
    id: id,
    kind: kind,
    index: index,
    fp: fp & 0xFFFFFFFF,
    laps: l,
    lengthM: lengthDm / 10,
    p0: RaceTrack(pts: pts, layers: lay, cps: cpsDm, laps: l),
    geom: geom,
    cps: cps,
    grid: g,
    staging: staging == null ? g.last : RacePose(staging.x / 10, staging.y / 10, staging.heading),
  );
}

/// A track from a plain polyline in metres (the synthetic track of scenarios/race, tests): ground
/// layer, checkpoints at the given lap distances, grid slots [x, y, heading] and the staging pose.
RaceTrackDef raceTrackFromLine(
  String id,
  List<num> ptsM,
  List<num> cpsM,
  List<List<num>> grid,
  List<num> staging,
  double halfWidth,
  int laps,
) {
  final pts = [for (final v in ptsM) v.toDouble(), ptsM[0].toDouble(), ptsM[1].toDouble()];
  final zeros = List<int>.filled(pts.length ~/ 2, 0);
  final geom = RaceGeom(pts, zeros);
  final cps = [
    for (final s in cpsM)
      if (geom.at(s.toDouble()) case final p) RaceCp(s.toDouble(), p.x, p.y, p.dirX, p.dirY, 0, halfWidth),
  ];
  RacePose pose(List<num> g) => RacePose(g[0].toDouble(), g[1].toDouble(), g.length > 2 ? g[2].toDouble() : 0);
  return RaceTrackDef(
    id: id,
    kind: 'short',
    index: 0,
    fp: 0,
    laps: laps,
    lengthM: geom.length,
    p0: RaceTrack(
      pts: [for (final v in pts) (v * 10).round()],
      layers: zeros,
      cps: [for (final s in cpsM) (s * 10).round()],
      laps: laps,
    ),
    geom: geom,
    cps: cps,
    grid: [for (final g in grid) pose(g)],
    staging: pose(staging),
  );
}

/// P0 config of specs/race.md "Config" from the tuning and a track (metres × 10, rounded).
RaceConfig raceConfigOf(Tuning t, RaceTrack? track) {
  final r = t.race;
  int dm(double m) => (m * 10).round();
  return RaceConfig.fromJson({
    'field': r.field,
    'offerS': r.offerS,
    'gatherS': r.gatherS,
    'lightsS': r.lightsS,
    'finishWindowS': r.finishWindowS,
    'finishWindowPm': r.finishWindowPm,
    'timeCapS': r.timeCapS,
    'clockTolMs': r.clockTolMs,
    'maxDms': (t.coop.maxSpeedMps * 10).round(),
    'graceS': r.derby.graceS,
    'points': [...r.points],
    'license': [...r.license],
    'gridRowDm': dm(r.gridRowM),
    'ai': {
      'sampleDm': dm(r.ai.sampleM),
      'laneDm': dm(r.ai.laneM),
      'topDms': [...r.ai.topDms],
      'latDms2': [...r.ai.latDms2],
      'accDms2': [...r.ai.accDms2],
      'brakeDms2': [...r.ai.brakeDms2],
      'paceSpreadPm': r.ai.paceSpreadPm,
      'reactMs': [...r.ai.reactMs],
      'slips': r.ai.slips,
      'slipMs': [...r.ai.slipMs],
      'slipDm': dm(r.ai.slipM),
    },
    'derby': {
      'hp': r.derby.hp,
      'dvMin': r.derby.dvMin,
      'dmgPerDms': r.derby.dmgPerDms,
      'sidePm': r.derby.sidePm,
      'wallPm': r.derby.wallPm,
      'dmgRateS': r.derby.dmgRateS,
      'aiHitsMax': r.derby.aiHitsMax,
      'aiHitMsPerDms': r.derby.aiHitMsPerDms,
      'aiHitMaxMs': r.derby.aiHitMaxMs,
    },
    'track': ?(track == null ? null : {'pts': track.pts, 'layers': track.layers, 'cps': track.cps, 'laps': track.laps}),
  });
}

// ---------------------------------------------------------------- host

/// The race host (spec "Hostitel"): holds the P0 state and its clock; the client only calls the
/// actions and reads [race]. The Spolu host (R4) mirrors the server instead.
abstract class RaceHost {
  Race get race;

  /// Room clock, ms (local: game time since the host was made; Spolu: server time).
  int now();

  /// The id of this player in the race.
  String get me;

  /// True when other people may be in the race (results wait for `done`, the clock runs in pauses).
  bool get shared;

  void announce({
    required int track,
    required int laps,
    required bool collisions,
    required int fp,
    required int tier,
    required int seed,
  });
  void ready();
  void cp(int lap, int cp, int ms);
  void leave(String why);
  void damage(int dv, String kind, String by);
  void hit(int k, int ms, int dv, String by);

  /// Advances the clock by a world step (local host only).
  void advance(double dtMs);

  /// Ends the race state (results closed).
  void close();

  /// Spolu: the server time of the end (RaceEnd), null before it; the local host has none.
  int? endAt();
}

/// The host without a network (Z4): announce `alone`, the clock is the game time.
class LocalRaceHost implements RaceHost {
  LocalRaceHost(RaceConfig config) : race = Race(config);

  @override
  final Race race;
  @override
  final String me = 'me';
  @override
  final bool shared = false;
  double _clock = 0;

  @override
  int now() => _clock.floor();

  @override
  void advance(double dtMs) {
    _clock += math.max(0, dtMs);
    race.tick(now());
  }

  @override
  void announce({
    required int track,
    required int laps,
    required bool collisions,
    required int fp,
    required int tier,
    required int seed,
  }) => race.apply({
    'op': 'announce',
    'id': me,
    'track': track,
    'laps': laps,
    'collisions': collisions,
    'fp': fp,
    'tier': tier,
    'seed': seed,
    'now': now(),
    'alone': true,
  });

  @override
  void ready() => race.apply({'op': 'ready', 'id': me, 'now': now()});

  @override
  void cp(int lap, int cp, int ms) =>
      race.apply({'op': 'cp', 'id': me, 'lap': lap, 'cp': cp, 'ms': ms, 'now': race.t0 + ms});

  @override
  void leave(String why) => race.apply({'op': 'leave', 'id': me, 'why': why, 'now': now()});

  @override
  void damage(int dv, String kind, String by) =>
      race.apply({'op': 'damage', 'id': me, 'dv': dv, 'kind': kind, 'by': by, 'now': now()});

  @override
  void hit(int k, int ms, int dv, String by) =>
      race.apply({'op': 'hit', 'k': k, 'ms': ms, 'dv': dv, 'by': by, 'now': now()});

  @override
  void close() => race.apply({'op': 'close'});

  @override
  int? endAt() => null;
}

// ---------------------------------------------------------------- session

/// The car after a physics step (metres, radians, m/s ≥ 0).
typedef RaceCar = ({double x, double y, double heading, double speed, int layer});

/// Events of the session, drained by the client per frame.
sealed class RaceEvent {
  const RaceEvent();
}

/// Put the car at [pose] at rest (`grid`, `cut` = back after off track, `track` = raceToTrack).
class RacePlace extends RaceEvent {
  const RacePlace(this.pose, this.why);
  final RacePose pose;
  final String why;
}

class RaceGrid extends RaceEvent {
  const RaceGrid(this.slot);
  final int slot;
}

class RaceLight extends RaceEvent {
  const RaceLight(this.n);
  final int n;
}

class RaceGo extends RaceEvent {
  const RaceGo();
}

/// A passed checkpoint; [split] vs the leader or the personal record ([vs] `leader` / `best`).
class RaceCpEvent extends RaceEvent {
  const RaceCpEvent(this.lap, this.cp, this.ms, this.split, this.vs);
  final int lap, cp, ms;
  final int? split;
  final String? vs;
}

class RaceLapEvent extends RaceEvent {
  const RaceLapEvent(this.lap, this.lapMs);
  final int lap, lapMs;
}

/// A status on or off: `missed`, `offTrack`, `wrongWay`.
class RaceFlag extends RaceEvent {
  const RaceFlag(this.kind, this.on);
  final String kind;
  final bool on;
}

class RaceFastest extends RaceEvent {
  const RaceFastest(this.id, this.ms);
  final String id;
  final int ms;
}

class RaceFinished extends RaceEvent {
  const RaceFinished(this.place, this.ms);
  final int place, ms;
}

class RaceWrecked extends RaceEvent {
  const RaceWrecked();
}

class RaceTakedown extends RaceEvent {
  const RaceTakedown(this.k);
  final int k;
}

/// The race is over for the player: the final rows (empty = the race went away) at [endMs].
class RaceOver extends RaceEvent {
  const RaceOver(this.rows, this.endMs);
  final List<RaceRow> rows;
  final int endMs;
}

/// Pose of a computer driver for drawing and the derby body (metres, radians).
class RaceAiPose {
  const RaceAiPose({
    required this.k,
    required this.id,
    required this.x,
    required this.y,
    required this.heading,
    required this.layer,
    required this.speed,
    required this.wrecked,
    required this.hidden,
  });
  final int k, layer;
  final String id;
  final double x, y, heading, speed;
  final bool wrecked;

  /// Wrecked longer than derby.wreck_hide_s: not drawn, no body.
  final bool hidden;
}

/// The race of the player: one session per announce (a rematch is a new session).
class RaceSession {
  RaceSession(this.track, this.t, this.host, {this.record});

  final RaceTrackDef track;
  final TuningRace t;
  final RaceHost host;

  /// The player's personal record of this track (race ms), or null.
  final int? record;

  final List<RaceEvent> _events = [];

  /// The player's input is held (on the grid until T0, wrecked).
  bool hold = false;

  /// Last projection on the line (null before the run or after a move until the next step).
  RaceProjection? proj;
  bool offTrack = false, wrongWay = false, missed = false;
  double _offMs = 0, _wrongMs = 0;
  int _lights = 0;
  bool _wasRun = false;
  int _placedSlot = -1;
  int _fastestMs = -1;
  bool _finished = false, _wreckedSeen = false;
  bool over = false;
  List<RaceRow> rows = [];

  /// Race time of the end (results), ms.
  int endMs = -1;

  /// Id of the holder of the fastest lap so far ('' none).
  String fastest = '';

  /// Times at which each entry reached each progress count (cps), for gaps and splits.
  final Map<String, Map<int, int>> cpTimes = {};
  final Map<int, int> _lastHit = {};
  final Set<int> _takedowns = {};

  Race get race => host.race;

  RaceEntry? get me {
    for (final e in race.entries) {
      if (e.id == host.me && e.ai < 0) return e;
    }
    return null;
  }

  /// Race time now, ms (negative before T0).
  int get ms => host.now() - race.t0;

  /// Lights on now (0–5).
  int get lightsOn => _lights;
  int get ncp => track.cps.length;

  /// The checkpoint the player must pass next.
  int get next {
    final e = me;
    if (e == null) return 0;
    return e.cp + 1 < ncp ? e.cp + 1 : 0;
  }

  void _emit(RaceEvent e) => _events.add(e);

  /// Takes the events of the last step(s).
  List<RaceEvent> drain() {
    final out = List<RaceEvent>.of(_events);
    _events.clear();
    return out;
  }

  /// The grid slot pose of the player (P0 slot), or null before ready.
  RacePose? slotPose() {
    final e = me;
    return e != null && e.grid >= 0 ? track.grid[math.min(e.grid, track.grid.length - 1)] : null;
  }

  /// The pose of the last passed checkpoint along the track (spec "Návrat na trať").
  RacePose lastCpPose() {
    final e = me;
    final i = e == null ? 0 : e.cp;
    final c = i < track.cps.length ? track.cps[i] : track.cps[0];
    return RacePose(c.x, c.y, math.atan2(c.dirY, c.dirX));
  }

  /// raceToTrack, a rescue or a water fall during the run: back to the last checkpoint.
  bool toTrack([String why = 'track']) {
    if (race.phase != 'run' || _finished || over) return false;
    final e = me;
    if (e == null || e.out != '') return false;
    _emit(RacePlace(lastCpPose(), why));
    proj = null;
    _offMs = 0;
    _wrongMs = 0;
    if (offTrack) _emit(const RaceFlag('offTrack', false));
    if (wrongWay) _emit(const RaceFlag('wrongWay', false));
    if (missed) _emit(const RaceFlag('missed', false));
    offTrack = wrongWay = missed = false;
    return true;
  }

  /// Gives the race up (raceGiveUp).
  void giveUp() {
    if (over) return;
    host.leave('gaveup');
    hold = false;
    _finishIfSettled();
  }

  /// Top speed multiplier from the damage (spec "Zpomalení"); 1 without collisions.
  double topScale(int maxHp, int slowFrom, int slowPm) {
    final e = me;
    if (e == null || !race.collisions || maxHp <= slowFrom) return 1;
    final k = ((e.hp - slowFrom) / (maxHp - slowFrom)).clamp(0.0, 1.0);
    return 1 - (1 - slowPm / 1000) * k;
  }

  /// Derby: the player's car touched computer driver [k] (spec "Náraz hráče do jezdce"). [dv] in
  /// dm/s; [attacker] = the player moved into the contact faster.
  void contactAi(int k, int dv, bool attacker) {
    if (!race.collisions || race.phase != 'run' || over) return;
    final m = ms;
    final last = _lastHit[k];
    if (last != null && m - last < t.derby.hitGapMs) return;
    _lastHit[k] = m;
    host.hit(k, m, dv, attacker ? host.me : '');
    final e = me;
    if (e != null && e.ms < 0 && e.out == '') host.damage(dv, attacker ? 'car' : 'side', '');
    _checkWrecks();
  }

  /// Derby between people (spec v2 "Derby mezi lidmi"): the player's car touched the car of racer
  /// [id]. Only the own damage; the other client counts its own side.
  void contactPeer(String id, int dv, bool attacker) {
    if (!race.collisions || race.phase != 'run' || over) return;
    final m = ms;
    final last = _peerHit[id];
    if (last != null && m - last < t.derby.hitGapMs) return;
    _peerHit[id] = m;
    final e = me;
    if (e != null && e.ms < 0 && e.out == '') host.damage(dv, attacker ? 'car' : 'side', '');
  }

  final Map<String, int> _peerHit = {};

  /// Derby: a wall, building or rail hit at [dv] dm/s into it.
  void contactWall(int dv) {
    if (!race.collisions || race.phase != 'run' || over) return;
    final e = me;
    if (e == null || e.ms >= 0 || e.out != '') return;
    host.damage(dv, 'wall', '');
    _checkWrecks();
  }

  void _checkWrecks() {
    for (final e in race.entries) {
      if (e.ai < 0 || _takedowns.contains(e.ai)) continue;
      final d = race.driver(e.ai);
      if (d != null && d.wrecked && d.wreckBy == host.me) {
        _takedowns.add(e.ai);
        _emit(RaceTakedown(e.ai));
      }
    }
    final m = me;
    if (m != null && m.out == 'wrecked' && !_wreckedSeen) {
      _wreckedSeen = true;
      hold = true;
      _emit(const RaceWrecked());
    }
  }

  /// Computer drivers at the current race time (drawing, bodies, arrows).
  List<RaceAiPose> aiPoses() {
    final out = <RaceAiPose>[];
    final m = math.max(0, ms);
    if (race.phase == 'none') return out;
    final g = track.geom;
    final running = race.phase == 'run' || race.phase == 'done';
    for (final e in race.entries) {
      if (e.ai < 0) continue;
      final d = race.driver(e.ai);
      if (d == null) continue;
      final at = running ? m : 0;
      final p = d.at(at);
      final s = p.s / 10;
      // Heading from the line around s (smooth over vertices).
      final a = g.at(s - 3), b = g.at(s + 3);
      final heading = math.atan2(b.y - a.y, b.x - a.x);
      final p2 = d.at(at + 250);
      final speed = math.max(0, (p2.d - p.d) / 10 / 0.25).toDouble();
      final hidden = p.wrecked && m - d.wreckAt > t.derby.wreckHideS * 1000;
      out.add(
        RaceAiPose(
          k: e.ai,
          id: e.id,
          x: p.x / 10,
          y: p.y / 10,
          heading: heading,
          layer: p.layer,
          speed: p.wrecked ? 0 : speed,
          wrecked: p.wrecked,
          hidden: hidden,
        ),
      );
    }
    return out;
  }

  /// One world step: [dtMs] of game time (0 while paused) and the car after the physics step.
  void step(double dtMs, RaceCar car) {
    if (over) return;
    host.advance(dtMs);
    final st = race;
    final now = host.now();
    final e = me;
    if (st.phase == 'none' || e == null) {
      // The race went away (closed, or the player left before the run).
      over = true;
      hold = false;
      rows = [];
      _emit(const RaceOver([], -1));
      return;
    }
    bool pre() => st.phase == 'open' || st.phase == 'gather';
    // ---- grid: settle in the zone, or get placed when the lights come on
    if (pre() && e.grid < 0 && car.speed < t.gridStopMps) {
      final zone2 = t.gridZoneM * t.gridZoneM;
      final near = track.grid.any((g) => math.pow(g.x - car.x, 2) + math.pow(g.y - car.y, 2) <= zone2);
      if (near && raceLayerGroup(car.layer) == raceLayerGroup(track.cps[0].layer)) host.ready();
    }
    if (e.grid >= 0 && _placedSlot != e.grid && (pre() || st.phase == 'lights')) {
      _placedSlot = e.grid;
      _emit(RacePlace(slotPose()!, 'grid'));
      _emit(RaceGrid(e.grid));
    }
    if (pre() || st.phase == 'lights') hold = e.grid >= 0;
    // ---- lights
    if (st.phase == 'lights') {
      final from = st.t0 - t.lightsS * 1000;
      final n = ((now - from) ~/ t.lightsStepMs + 1).clamp(0, 5);
      while (_lights < n) {
        _emit(RaceLight(++_lights));
      }
    }
    if ((st.phase == 'run' || st.phase == 'done') && !_wasRun) {
      _wasRun = true;
      _lights = 0;
      hold = e.out == 'wrecked';
      _emit(const RaceGo());
    }
    if (st.phase == 'run' && e.ms < 0 && e.out == '') _drive(dtMs, car);
    // ---- standings, fastest lap, progress times
    final p = proj;
    final sMap = st.phase == 'run' && p != null && !offTrack ? {host.me: (p.s * 10).round()} : null;
    if (st.phase == 'run' || st.phase == 'done') rows = race.standings(now, sMap);
    for (final r in rows) {
      final a = cpTimes.putIfAbsent(r.id, () => {});
      if (r.cps > 0) a.putIfAbsent(r.cps, () => r.cpMs);
      if (r.ms >= 0) a.putIfAbsent(st.laps * ncp, () => r.ms);
      if (r.best >= 0 && (_fastestMs < 0 || r.best < _fastestMs)) {
        _fastestMs = r.best;
        fastest = r.id;
        _emit(RaceFastest(r.id, r.best));
      }
    }
    _checkWrecks();
    if (!_finished && e.ms >= 0) {
      _finished = true;
      hold = false;
      var place = 0;
      for (final r in rows) {
        if (r.id == host.me) place = r.place;
      }
      _emit(RaceFinished(place, e.ms));
    }
    _finishIfSettled();
  }

  /// Time left of the finish window after the first finisher (ms), or −1.
  int windowLeft() {
    final st = race;
    if (st.phase != 'run' || st.first < 0) return -1;
    // Alone against the computer there is no window (specs/race.md v2).
    if (st.entries.where((x) => x.ai < 0).length < 2) return -1;
    final w = math.max(t.finishWindowS * 1000, st.first * t.finishWindowPm ~/ 1000);
    return math.max(0, st.t0 + st.first + w - host.now());
  }

  void _drive(double dtMs, RaceCar car) {
    final g = track.geom, e = me!;
    final m = ms;
    final p = g.project(car.x, car.y, car.layer, proj?.s, t.projectWindowM);
    proj = p;
    // ---- off track (Z15)
    final off = p.dist > t.offTrackM || raceLayerGroup(car.layer) != raceLayerGroup(p.layer);
    if (off != offTrack) {
      offTrack = off;
      _emit(RaceFlag('offTrack', off));
    }
    _offMs = off ? _offMs + dtMs : 0;
    if (off && _offMs >= t.offTrackS * 1000) {
      toTrack('cut');
      return;
    }
    // ---- wrong way
    final hx = math.cos(car.heading), hy = math.sin(car.heading);
    final ang = math.acos((hx * p.dirX + hy * p.dirY).clamp(-1.0, 1.0));
    final against = !off && car.speed >= t.wrongWayMinMps && ang > t.wrongWayRad;
    _wrongMs = against ? _wrongMs + dtMs : 0;
    final ww = _wrongMs >= t.wrongWayS * 1000;
    if (ww != wrongWay) {
      wrongWay = ww;
      _emit(RaceFlag('wrongWay', ww));
    }
    // ---- checkpoint
    final nx = next;
    final c = track.cps[nx];
    final reach = t.cpRadiusM + c.halfWidth;
    if (raceLayerGroup(car.layer) == raceLayerGroup(c.layer) &&
        math.pow(car.x - c.x, 2) + math.pow(car.y - c.y, 2) <= reach * reach) {
      final prevLapMs = e.lapMs;
      host.cp(e.lap, nx, m);
      if (race.last == 'ok') {
        final me2 = me!;
        final cps = me2.lap * ncp + me2.cp;
        int? split;
        String? vs;
        final leader = rows.isEmpty ? null : rows.first;
        if (leader != null && leader.id != host.me) {
          final lt = cpTimes[leader.id]?[cps];
          if (lt != null) {
            split = m - lt;
            vs = 'leader';
          }
        } else if (record != null) {
          // Par of the personal record at this point: record × driven distance / race distance.
          final d = nx == 0 ? me2.lap * g.length : me2.lap * g.length + c.s;
          split = m - (record! * d / (race.laps * g.length)).floor();
          vs = 'best';
        }
        _emit(RaceCpEvent(me2.lap, nx, m, split, vs));
        if (nx == 0) _emit(RaceLapEvent(me2.lap, m - prevLapMs));
        if (missed) {
          missed = false;
          _emit(const RaceFlag('missed', false));
        }
      }
      return;
    }
    // ---- missed checkpoint: on the track and well past it in this lap
    if (!off && !missed) {
      final d = g.delta(c.s, p.s);
      if (d > t.missedCpM && d < g.length / 2) {
        missed = true;
        _emit(const RaceFlag('missed', true));
      }
    }
  }

  /// Results when the race is settled for the player (spec "Konec").
  void _finishIfSettled() {
    if (over) return;
    final st = race;
    final e = me;
    if (st.phase == 'done') {
      // Spolu: the server's end time (RaceEnd.end_ms), the same rows for every client.
      _end((host.endAt() ?? host.now()) - st.t0);
      return;
    }
    if (host.shared || e == null || st.phase != 'run') return;
    if (e.ms < 0 && e.out == '') return;
    // Alone against the computer: the end is known now (the drivers are on rails). No window
    // after the winner alone (specs/raceworld.md v4).
    var lastAi = 0;
    var all = true;
    for (final x in st.entries) {
      if (x.ai < 0) continue;
      final d = race.driver(x.ai);
      if (d == null) continue;
      final f = d.finish();
      if (f >= 0) {
        lastAi = math.max(lastAi, f);
      } else if (!d.wrecked) {
        all = false;
      }
    }
    var end = t.timeCapS * 1000;
    if (all) end = math.min(end, math.max(math.max(lastAi, e.ms >= 0 ? e.ms : 0), ms));
    end = math.max(end, ms);
    _end(end);
  }

  void _end(int at) {
    over = true;
    hold = false;
    endMs = at;
    rows = race.standings(race.t0 + at);
    _emit(RaceOver(rows, at));
  }
}

// ---------------------------------------------------------------- results

/// The player's outcome of one finished race session.
class RaceOutcome {
  const RaceOutcome({
    required this.trackId,
    required this.place,
    required this.finished,
    required this.ms,
    required this.best,
    required this.fastest,
    required this.takedowns,
    required this.collisions,
    required this.hp,
  });
  final String trackId;
  final int place, ms, best, takedowns, hp;
  final bool finished, fastest, collisions;
}

/// The player's outcome from the final rows.
RaceOutcome raceOutcome(List<RaceRow> rows, String me, String trackId, bool collisions) {
  RaceRow? r;
  var fastestMs = -1;
  var fastestId = '';
  for (final x in rows) {
    if (x.id == me) r = x;
    if (x.best >= 0 && (fastestMs < 0 || x.best < fastestMs)) {
      fastestMs = x.best;
      fastestId = x.id;
    }
  }
  return RaceOutcome(
    trackId: trackId,
    place: r?.place ?? rows.length,
    finished: r != null && r.ms >= 0,
    ms: r?.ms ?? -1,
    best: r?.best ?? -1,
    fastest: fastestId == me && fastestMs >= 0,
    takedowns: r?.td ?? 0,
    collisions: collisions,
    hp: r?.hp ?? 0,
  );
}

/// The licence: the sum of race.pts over the saves of all cities (specs/save.md v5).
int raceLicencePts(Iterable<Map<String, Object?>?> saves) {
  var a = 0;
  for (final r in saves) {
    final p = r?['pts'];
    if (p is int && p > 0) a += p;
  }
  return a;
}

/// The city's race part (save JSON, specs/save.md v5) after a race (spec "Uložení"): counters,
/// records and cups; [points] = the licence points of `award`. Returns the new part and whether a
/// personal record fell.
({Map<String, Object?> race, bool record}) raceApplyOutcome(
  Map<String, Object?> r,
  RaceOutcome o,
  int points,
  int cleanMax,
) {
  int c(String k) => r[k] is int ? r[k] as int : 0;
  final records = <String, Map<String, int>>{
    for (final MapEntry(:key, :value) in ((r['records'] as Map?) ?? const {}).entries)
      if (value is Map) key as String: {'ms': value['ms'] as int, 'lap': value['lap'] as int},
  };
  final cups = <String, int>{
    for (final MapEntry(:key, :value) in ((r['cups'] as Map?) ?? const {}).entries)
      if (value is int) key as String: value,
  };
  final n = <String, Object?>{...r};
  n['pts'] = c('pts') + points;
  n['starts'] = c('starts') + 1;
  if (o.finished) n['finishes'] = c('finishes') + 1;
  if (o.finished && o.place == 1) n['wins'] = c('wins') + 1;
  if (o.finished && o.place <= 3) n['podiums'] = c('podiums') + 1;
  if (o.fastest) n['fastest'] = c('fastest') + 1;
  n['takedowns'] = c('takedowns') + o.takedowns;
  if (o.collisions && o.finished && o.place == 1 && o.hp < cleanMax) n['clean'] = c('clean') + 1;
  var record = false;
  if (o.finished) {
    final old = records[o.trackId];
    if (old == null || o.ms < old['ms']!) record = true;
    records[o.trackId] = {
      'ms': old == null ? o.ms : math.min(old['ms']!, o.ms),
      'lap': old == null ? (o.best > 0 ? o.best : o.ms) : (o.best > 0 ? math.min(old['lap']!, o.best) : old['lap']!),
    };
  }
  if (o.finished && o.place <= 3) {
    final cup = cups[o.trackId];
    cups[o.trackId] = cup == null ? o.place : math.min(cup, o.place);
  }
  n['records'] = records;
  n['cups'] = cups;
  return (race: n, record: record);
}

/// The UTC day number of a wall-clock time (economy day caps).
int raceUtcDay(int ms) => ms ~/ 86400000;

/// Race time as m:ss.t.
String raceTime(int ms) {
  final t = math.max(0, ms ~/ 100);
  final tenths = t % 10, s = (t ~/ 10) % 60, m = t ~/ 600;
  return '$m:${s.toString().padLeft(2, '0')}.$tenths';
}

/// A signed gap "+1.2 s" / "−0.8 s".
String raceGapText(int ms) {
  final s = (ms.abs() / 1000).toStringAsFixed(1);
  final sign = ms > 0
      ? '+'
      : ms < 0
      ? '−'
      : '±';
  return '$sign$s s';
}

/// Which rows the tower shows (spec "Věž pořadí"): landscape all; portrait the first three and the
/// player with neighbours, at most [max] rows, in place order.
List<RaceRow> raceTowerRows(List<RaceRow> rows, String me, bool portrait, int max) {
  if (!portrait || rows.length <= max) return [...rows];
  final i = rows.indexWhere((r) => r.id == me);
  final keep = <int>{0, 1, 2};
  if (i >= 0) {
    for (final j in [i - 1, i, i + 1]) {
      if (j >= 0 && j < rows.length) keep.add(j);
    }
  }
  var list = keep.toList()..sort();
  // Too many: drop the top rows the player is not next to (keep the leader).
  while (list.length > max) {
    final drop = list.where((j) => j != 0 && (i < 0 || (j - i).abs() > 1)).firstOrNull;
    if (drop == null) break;
    list = [
      for (final j in list)
        if (j != drop) j,
    ];
  }
  return [for (final j in list.take(max)) rows[j]];
}

/// Gap of a row to the leader at their last common progress (spec "Věž pořadí"); [lapText] gives
/// the "+N kolo" text.
String raceGapToLeader(
  RaceRow row,
  RaceRow leader,
  int ncp,
  Map<String, Map<int, int>> times,
  String Function(int laps) lapText,
) {
  if (row.id == leader.id || row.out != '') return '';
  if (row.ms >= 0 && leader.ms >= 0) return raceGapText(row.ms - leader.ms);
  final behind = leader.cps - row.cps;
  if (behind >= ncp) return lapText(behind ~/ ncp);
  final lt = times[leader.id]?[row.cps];
  if (row.cps <= 0 || lt == null || row.cpMs < lt) return '';
  return raceGapText(row.cpMs - lt);
}

/// Names of the computer drivers (spec "Jméno jezdce"): raceAiName, and an adjective already taken
/// by a smaller k moves on to the next free one, so names do not repeat in one race. In k order.
List<({int adj, int noun})> raceNames(int seed, List<int> ks, int adjectives, int nouns) {
  final a = math.max(1, adjectives);
  final used = <int>{};
  return [
    for (final k in [...ks]..sort())
      if (raceAiName(seed, k, a, math.max(1, nouns)) case final n)
        () {
          var adj = n.adj;
          for (var i = 0; i < a && used.contains(adj); i++) {
            adj = (adj + 1) % a;
          }
          used.add(adj);
          return (adj: adj, noun: n.noun);
        }(),
  ];
}
