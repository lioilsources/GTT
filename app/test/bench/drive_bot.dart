// Drive bot: a headless test driver that covers every street of a city on the real physics and maps
// and writes down where the road does not work. Run by hand:
//   (cd app && BOT_CITY=prague BOT_MODE=cover flutter test test/bench/drive_bot.dart)
// BOT_MODE: cover = follow the road axis over the whole street graph; wild = random player input.
// Output: run/drivebot/<city>-<mode>.json. No game rule lives here; every number is a test threshold.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

final _env = Platform.environment;
// Several cities or modes, comma separated, run one after another.
final _cities = (_env['BOT_CITY'] ?? 'prague').split(',');
final _modes = (_env['BOT_MODE'] ?? 'cover').split(',');
var _cityId = '', _mode = '';
final _limit = double.parse(_env['BOT_MINUTES'] ?? '100000'); // game minutes of a cover drive
final _wildMinutes = double.parse(_env['BOT_WILD_MINUTES'] ?? '120');
double get _maxMinutes => _mode == 'wild' ? _wildMinutes : _limit;
final _seed = int.parse(_env['BOT_SEED'] ?? '1');
final _traffic = _env['BOT_TRAFFIC'] == '1';
const _dt = 1 / 60;

double _wrap(double a) => math.atan2(math.sin(a), math.cos(a));
double _r(double v) => (v * 10).round() / 10;

/// One thing that went wrong, with what is needed to drive it again.
class Finding {
  Finding(this.type, this.x, this.y, this.edge, this.t, {this.note = '', this.leg, this.s = 0});
  final String type;
  final double x, y, t;
  final RoadEdge? edge;
  final String note;
  final Leg? leg;
  final double s;
  int count = 1;
  int tries = 0, repro = 0, carLayer = 0;

  Map<String, Object?> toJson() => {
    'type': type,
    'x': _r(x),
    'y': _r(y),
    't': _r(t),
    'street': edge?.name ?? '',
    'edge': edge?.index,
    'class': edge?.roadClass.name,
    'bridge': edge?.bridge,
    'tunnel': edge?.tunnel,
    'count': count,
    'tries': tries,
    'repro': repro,
    if (edge case final e?) 'layers': '${e.layerFrom}>${e.layerTo}',
    if (leg != null) 'along': _r(leg!.within(s)),
    if (edge case final e?) 'edge_m': _r(e.length),
    'car_layer': carLayer,
    if (note.isNotEmpty) 'note': note,
  };
}

/// A drive over consecutive edges: their axis as one polyline, and the edge under each distance.
class Leg {
  Leg(RoadGraph g, int node, this.edges) {
    final p = <double>[g.nodeXY[2 * node], g.nodeXY[2 * node + 1]];
    var at = 0.0;
    for (final ei in edges) {
      final e = g.edges[ei], fwd = e.from == node, k = e.pointCount;
      for (var j = 1; j < k; j++) {
        final i = fwd ? j : k - 1 - j;
        final x = e.pts[2 * i], y = e.pts[2 * i + 1];
        final dx = x - p[p.length - 2], dy = y - p[p.length - 1];
        if (dx * dx + dy * dy < 1e-6) continue;
        p.addAll([x, y]);
      }
      at += e.length;
      ends.add(at);
      node = fwd ? e.to : e.from;
    }
    path = RoutePath(Float64List.fromList(p), 1);
  }
  final List<int> edges;
  final List<double> ends = [];
  late final RoutePath path;

  int indexAt(double s) {
    for (var i = 0; i < ends.length; i++) {
      if (s < ends[i]) return i;
    }
    return ends.length - 1;
  }

  /// The nearest distance at or after [from] ([back]: at or before) on a plain ground street, 4 m
  /// clear of its ends; null = none. A spawn puts the car on the ground, never into a tunnel.
  double? ground(RoadGraph g, double from, {bool back = false}) {
    final n = ends.length;
    for (var k = 0; k < n; k++) {
      final i = back ? n - 1 - k : k;
      final a = (i == 0 ? 0.0 : ends[i - 1]) + 4, b = ends[i] - 4;
      if (!g.edges[edges[i]].isGround || g.edges[edges[i]].bridge || a > b) continue;
      if (back ? a <= from : b >= from) return back ? math.min(from, b) : math.max(from, a);
    }
    return null;
  }

  /// Distance driven on the edge under [s].
  double within(double s) => s - (indexAt(s) == 0 ? 0 : ends[indexAt(s) - 1]);

  /// Distance from [s] to the nearest node of the leg.
  double toNode(double s) {
    final i = indexAt(s);
    final a = i == 0 ? 0.0 : ends[i - 1];
    return math.min((s - a).abs(), (ends[i] - s).abs());
  }
}

class Bot {
  Bot(this.city, this.source, this.tuning, this.specs) {
    final spec = specs[tuning.cars.startCar]!;
    drive = DriveWorld(city: city, spec: spec, tuning: tuning)..trafficOn = _traffic;
    drive.tramsOn = _traffic;
    streamer = ChunkStreamer(
      city,
      source,
      tuning,
      onLoaded: (c) => drive.addChunk(c.data),
      onUnloaded: (c) => drive.removeChunk(c.data),
    );
    drive
      ..onWall = ((v) => _wallAt = drive.time)
      ..onRescue = ((k) {
        _teleported = true;
        _add(k == StuckKind.road ? 'stuck_hard' : 'stuck', note: k.name);
      })
      ..onWater = (() => _add('water'))
      ..onSunk = ((_) => _teleported = true);
  }
  final City city;
  final PackSource source;
  final Tuning tuning;
  final Map<String, CarSpec> specs;
  late final DriveWorld drive;
  late final ChunkStreamer streamer;

  final findings = <Finding>[];
  List<Finding>? _sink; // replays collect here instead
  Leg? leg;
  double s = 0, offset = 0;
  double metres = 0;
  int steps = 0;
  double _wallAt = -1;
  RoadEdge? _ride;
  String _surf(RoadEdge? e) => e == null ? 'terrain' : '${e.bridge ? 'bridge' : e.tunnel ? 'tunnel' : 'road'} ${e.index}';
  bool _teleported = true;
  double _px = 0, _py = 0, _pg = 0, _air = 0, _wrongFor = 0;
  final _slow = <double>[];

  RoadEdge? get edge {
    final l = leg;
    return l == null ? drive.layers.edge : city.graph.edges[l.edges[l.indexAt(s)]];
  }

  void _add(String type, {String note = '', double? x, double? y, RoadEdge? on}) {
    final px = x ?? _px, py = y ?? _py;
    final list = _sink ?? findings;
    for (final f in list) {
      if (f.type == type && (f.x - px).abs() < 25 && (f.y - py).abs() < 25) {
        f.count++;
        return;
      }
    }
    list.add(Finding(type, px, py, on ?? edge, drive.time, note: note, leg: leg, s: s)..carLayer = drive.car.layer);
  }

  Future<void> stream() async {
    final c = drive.car;
    await streamer.preload(c.x, c.y, c.heading);
    streamer.update(c.x, c.y, c.heading);
  }

  Future<void> place(double x, double y, double heading) async {
    await streamer.preload(x, y, heading);
    drive.spawn(x, y, heading);
    streamer.update(x, y, heading);
    _teleported = true;
  }

  /// One physics step and every check that needs no route.
  Future<void> tick() async {
    if (steps % 20 == 0) await stream();
    steps++;
    final c = drive.car;
    drive.update(_dt);
    final x = c.x, y = c.y;
    if (!x.isFinite || !y.isFinite || !c.speed.isFinite) throw StateError('car position is not a number near $_px,$_py');
    final g = drive.jump.z - drive.jump.gap + drive.jump.lift; // as drawn
    if (!_teleported) {
      final d = math.sqrt((x - _px) * (x - _px) + (y - _py) * (y - _py));
      metres += d;
      if (d > tuning.drive.maxBodyMps * _dt + 2) _add('teleport', note: '${_r(d)} m in one step');
      final dz = (g - _pg).abs();
      if (dz > 0.8) _add('height_step', note: '${_r(g - _pg)} m, ${_surf(_ride)} > ${_surf(drive.rideEdge)}');
      if (drive.jump.airborne) {
        _air += _dt;
      } else {
        if (_air > 0.5) _add('launch', note: '${_r(_air)} s in the air at ${_r(c.speed)} m/s');
        _air = 0;
      }
    } else {
      _air = 0;
      _wrongFor = 0;
      _slow.clear();
    }
    _px = x;
    _py = y;
    _pg = g;
    _ride = drive.rideEdge;
    _teleported = false;
    if (steps % 6 == 0 && c.layer == 0 && !c.airborne && drive.ram.inBuilding(x, y)) _add('car_in_building');
  }

  /// Checks along the route: walls on the axis, buildings over the carriageway, wrong level.
  void routeChecks() {
    final l = leg!, e = edge!, c = drive.car;
    final p = l.path.at(s);
    final side = -(c.x - p.x) * math.sin(p.dir) + (c.y - p.y) * math.cos(p.dir);
    final half = carriageHalfWidth(e, tuning.sidewalkWidthM, tuning.laneWidthM);
    if (drive.wallContact && c.layer == 0 && side.abs() < math.max(1.5, half - c.halfWidth - 0.5)) {
      _add(drive.time - _wallAt < 0.1 ? 'wall_on_road' : 'barrier_on_road', note: 'side ${_r(side)} m of ${_r(half)}');
    }
    if (steps % 6 == 0 && e.isGround && l.toNode(s) > 8) {
      for (var o = -half + 0.5; o <= half - 0.5; o += 1) {
        final bx = p.x - math.sin(p.dir) * o, by = p.y + math.cos(p.dir) * o;
        if (drive.ram.inBuilding(bx, by)) {
          _add('building_over_road', x: bx, y: by, note: '${_r(o.abs())} m off the axis, half width ${_r(half)}');
          break;
        }
      }
    }
    // Well inside a bridge or tunnel the car must be on it.
    final off = l.toNode(s) > 25 && side.abs() < half;
    final z = drive.jump.z - drive.jump.gap;
    final ez = e.z == null ? null : drive.terrain.edgeZ(e, c.x, c.y);
    final wrong = off && !c.airborne && !drive.jump.airborne && (ez != null ? (z - ez).abs() > 2.5 : (e.layerFrom == e.layerTo && (c.layer == 0) != (e.layerFrom == 0)));
    _wrongFor = wrong ? _wrongFor + _dt : 0;
    if (_wrongFor > 0.5) {
      _add(
        e.bridge || e.tunnel || e.layerFrom != 0 ? 'fell_through' : 'wrong_level',
        note: ez == null ? 'layer ${c.layer}, road ${e.layerFrom}' : 'car ${_r(z)} m, road ${_r(ez)} m',
      );
      _lost = true;
    }
  }

  /// Off the level of the route: what follows on this stretch would only be a consequence.
  bool _lost = false;

  /// Steers along [leg] (the autopilot of specs/bench.md with the car kept [offset] m beside the
  /// axis). Returns the progress reached; stops at [until], the end, or after 6 s without progress.
  Future<bool> follow(double until) async {
    final b = tuning.bench, l = leg!;
    var best = s, bestT = drive.time;
    _lost = false;
    _wrongFor = 0;
    while (s < until) {
      final c = drive.car, v = c.speed;
      s = l.path.project(c.x, c.y, s - b.searchBackM, s + b.searchAheadM);
      if (s > best + 1) {
        best = s;
        bestT = drive.time;
      }
      if (drive.time - bestT > 6) {
        final p = l.path.at(s);
        _add('no_progress', note: '${_r(math.sqrt((c.x - p.x) * (c.x - p.x) + (c.y - p.y) * (c.y - p.y)))} m from the axis');
        return false;
      }
      final tgt = l.path.at(s + b.lookaheadM * 0.7 + b.lookaheadPerMps * v);
      final tx = tgt.x - math.sin(tgt.dir) * offset, ty = tgt.y + math.cos(tgt.dir) * offset;
      final e = _wrap(math.atan2(ty - c.y, tx - c.x) - c.heading);
      final turn = l.path.maxTurn(s, s + b.cornerLookaheadM);
      final want = turn > 1.2 ? 6.0 : (turn > b.cornerTurnRad ? b.cornerSpeedMps : tuning.speedMps.cruise);
      drive.input
        ..reset()
        ..steer = (-b.steerGain * e).clamp(-1.0, 1.0)
        ..brake = v > want ? ((v - want) * b.brakePerMps).clamp(0.0, 1.0) : 0;
      final hill = drive.input.brake == 0 && turn < 0.3 && drive.time - bestT < 3;
      await tick();
      routeChecks();
      if (_lost) return false;
      _slow.add(hill ? c.speed : 99);
      if (_slow.length > 240) _slow.removeAt(0);
      if (_slow.length == 240 && _slow.every((q) => q < 5)) {
        _add('too_slow', note: '${_r(c.speed)} m/s with the engine on, slope ${_r(100 * math.sqrt(drive.gradX * drive.gradX + drive.gradY * drive.gradY))} %');
        _slow.clear();
      }
    }
    return true;
  }

  // ── cover ──

  late final List<bool> _todo = [for (final e in city.graph.edges) e.kept && !e.stairs && e.length > 1];

  double _dirOut(RoadEdge e, int node) {
    final p = e.pts, k = p.length;
    return e.from == node ? math.atan2(p[3] - p[1], p[2] - p[0]) : math.atan2(p[k - 3] - p[k - 1], p[k - 4] - p[k - 2]);
  }

  bool _open(RoadEdge e, int node) => e.kept && !e.stairs && !(e.oneway == 1 && e.from != node) && !(e.oneway == -1 && e.to != node);

  /// The next edges from [node] arriving in direction [dir]: straight on over an undriven edge, else
  /// the shortest way (at most 12 edges) to one. Empty = nowhere to go on.
  List<int> _next(int node, double? dir) {
    final g = city.graph;
    final prev = <int, (int, int)>{}; // edge → (previous edge or −1, node at its far end)
    var front = <(int, int, double?)>[(-1, node, dir)];
    for (var depth = 0; depth < 12 && front.isNotEmpty; depth++) {
      final next = <(int, int, double?)>[];
      int? hit;
      var hitTurn = 9.0;
      for (final (pe, n, d) in front) {
        for (final ei in g.nodeEdges[n]) {
          final e = g.edges[ei];
          if (prev.containsKey(ei) || !_open(e, n) || e.length <= 1) continue;
          final turn = d == null ? 0.0 : _wrap(_dirOut(e, n) - d).abs();
          if (turn > 2.2) continue;
          final far = e.from == n ? e.to : e.from;
          prev[ei] = (pe, far);
          if (_todo[ei] && turn < hitTurn) {
            hit = ei;
            hitTurn = turn;
          }
          next.add((ei, far, _dirOut(e, far) + math.pi));
        }
      }
      if (hit != null) {
        final out = <int>[];
        for (var e = hit; e >= 0; e = prev[e]!.$1) {
          out.add(e);
        }
        return out.reversed.toList();
      }
      front = next;
    }
    return const [];
  }

  Future<void> cover() async {
    final g = city.graph;
    while (drive.time < _maxMinutes * 60) {
      // Start of a leg: the undriven edge nearest to the car.
      final c = drive.car;
      var bi = -1, bd = double.infinity;
      for (final e in g.edges) {
        if (!_todo[e.index] || !(e.isGround && !e.bridge && e.length > 10)) continue;
        final n = e.oneway == -1 ? e.to : e.from;
        final dx = g.nodeXY[2 * n] - c.x, dy = g.nodeXY[2 * n + 1] - c.y, d = dx * dx + dy * dy;
        if (d < bd) {
          bd = d;
          bi = e.index;
        }
      }
      final int n0;
      final List<int> es;
      if (bi >= 0) {
        n0 = g.edges[bi].oneway == -1 ? g.edges[bi].to : g.edges[bi].from;
        es = [bi];
      } else {
        // Only bridges, tunnels and stubs are left: come to them from a ground street.
        final left = _todo.indexOf(true);
        if (left < 0) break;
        final way = _approach(g.edges[left]);
        if (way == null) {
          _todo[left] = false;
          unreached.add(left);
          continue;
        }
        (n0, es) = way;
      }
      var node = n0;
      for (final ei in es) {
        _todo[ei] = false;
        node = g.edges[ei].from == node ? g.edges[ei].to : g.edges[ei].from;
      }
      final e0 = g.edges[es.last];
      var dir = _dirOut(e0, node) + math.pi;
      while (es.length < 60) {
        final more = _next(node, dir);
        if (more.isEmpty) break;
        for (final ei in more) {
          final e = g.edges[ei];
          _todo[ei] = false;
          es.add(ei);
          node = e.from == node ? e.to : e.from;
          dir = _dirOut(e, node) + math.pi;
        }
      }
      leg = Leg(g, n0, es);
      s = leg!.ground(g, 0) ?? 0;
      final p = leg!.path.at(s);
      await place(p.x, p.y, p.dir);
      final end = leg!.path.length - 3;
      var from = 0.0;
      while (!await follow(end)) {
        // Blocked: go on 25 m further so the rest of the leg is still driven (a rescue may have
        // moved the car back, so never restart where a restart already was).
        final next = leg!.ground(g, math.max(s, from) + 25);
        if (next == null || next >= end) break;
        s = from = next;
        final q = leg!.path.at(s);
        await place(q.x, q.y, q.dir);
      }
      legs++;
      if (legs % 50 == 0) _log();
    }
  }

  /// Edges no drive from a ground street reaches (one-way traps, cut-off pieces of the map).
  final unreached = <int>[];

  /// A ground street of at least 15 m and the edges from it to [goal]: (start node, edges).
  (int, List<int>)? _approach(RoadEdge goal) {
    final g = city.graph;
    for (final rev in [goal.oneway == -1, if (goal.oneway == 0) true]) {
      final start = rev ? goal.to : goal.from;
      final seen = <int>{goal.index};
      var front = <(int, double, List<int>)>[(start, _dirOut(goal, start), [goal.index])];
      for (var depth = 0; depth < 15 && front.isNotEmpty; depth++) {
        final next = <(int, double, List<int>)>[];
        for (final (n, out, way) in front) {
          for (final ei in g.nodeEdges[n]) {
            final e = g.edges[ei], far = e.from == n ? e.to : e.from;
            if (seen.contains(ei) || !_open(e, far) || e.length <= 1) continue;
            if (_wrap(_dirOut(e, n) + math.pi - out).abs() > 1.6) continue;
            seen.add(ei);
            final w = [ei, ...way];
            if (e.isGround && !e.bridge && e.length > 15) return (far, w);
            next.add((far, _dirOut(e, far), w));
          }
        }
        front = next;
      }
    }
    return null;
  }

  int legs = 0;
  void _log() {
    final left = _todo.where((v) => v).length;
    // ignore: avoid_print
    print('BOT $_cityId legs $legs left $left km ${_r(metres / 1000)} min ${_r(drive.time / 60)} findings ${findings.length}');
  }

  /// Drives every finding again from 40 m before it, on the axis and 1.5 m to either side.
  Future<void> replay() async {
    for (final f in findings) {
      final l = f.leg;
      if (l == null) continue;
      for (final o in const [0.0, -1.5, 1.5]) {
        _sink = [];
        leg = l;
        offset = o;
        final from = l.ground(city.graph, math.max(0, f.s - 40), back: true) ?? l.ground(city.graph, 0);
        if (from == null || from > f.s) continue;
        s = from;
        final p = l.path.at(s);
        final e = city.graph.edges[l.edges[l.indexAt(s)]];
        await place(p.x - math.sin(p.dir) * (e.isGround ? o : 0), p.y + math.cos(p.dir) * (e.isGround ? o : 0), p.dir);
        await follow(math.min(f.s + 25, l.path.length - 1));
        f.tries++;
        if (_sink!.any((g) => g.type == f.type && (g.x - f.x).abs() < 30 && (g.y - f.y).abs() < 30)) f.repro++;
      }
    }
    _sink = null;
    offset = 0;
    leg = null;
  }

  // ── wild ──

  /// Random player: full throttle, hard turns, handbrake, reversing, over kerbs and through yards.
  Future<void> wild() async {
    final rng = math.Random(_seed), g = city.graph;
    final kept = [for (final e in g.edges) if (e.kept && e.isGround && !e.stairs) e];
    while (drive.time < _maxMinutes * 60) {
      final e = kept[rng.nextInt(kept.length)];
      await place(e.pts[0], e.pts[1], math.atan2(e.pts[3] - e.pts[1], e.pts[2] - e.pts[0]));
      final until = drive.time + 60;
      var change = 0.0, steer = 0.0, brake = 0.0, boost = false, hand = false;
      while (drive.time < until) {
        if (drive.time >= change) {
          change = drive.time + 0.3 + rng.nextDouble() * 2;
          steer = rng.nextDouble() < 0.4 ? 0 : rng.nextDouble() * 2 - 1;
          boost = rng.nextDouble() < 0.5;
          hand = rng.nextDouble() < 0.12;
          brake = rng.nextDouble() < 0.12 ? 1 : 0;
        }
        drive.input
          ..reset()
          ..steer = steer
          ..boost = boost
          ..handbrake = hand
          ..brake = brake;
        await tick();
      }
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final c in _cities) {
    for (final m in _modes) {
      _run(c, m);
    }
  }
}

void _run(String cityId, String mode) {
  final root = '../build/packs/$cityId/';
  test('drive bot $cityId $mode', () async {
    _cityId = cityId;
    _mode = mode;
    await initializeForge2D();
    final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
    final cars = {
      for (final f in Directory('../content/cars').listSync().whereType<File>())
        for (final s in [parseCarSpec(f.readAsStringSync())]) s.id: s,
    };
    final src = _FilePack(root);
    final city = await City.load(src);
    final bot = Bot(city, src, tuning, cars);
    final sw = Stopwatch()..start();
    String? crash;
    try {
      _mode == 'wild' ? await bot.wild() : await bot.cover();
      if (_mode != 'wild') await bot.replay();
    } catch (e, st) {
      crash = '$e\n${st.toString().split('\n').take(8).join('\n')}';
    }
    final g = city.graph;
    final kept = g.edges.where((e) => e.kept && !e.stairs);
    final out = {
      'city': _cityId,
      'mode': _mode,
      'game_min': _r(bot.drive.time / 60),
      'km': _r(bot.metres / 1000),
      'streets_km': _r(kept.fold(0.0, (a, e) => a + e.length) / 1000),
      'edges': kept.length,
      'edges_left': bot._todo.where((v) => v).length,
      'unreached': [
        for (final i in bot.unreached)
          {'edge': i, 'street': g.edges[i].name, 'x': g.edges[i].pts[0].round(), 'y': g.edges[i].pts[1].round(), 'm': g.edges[i].length.round()},
      ],
      'wall_s': sw.elapsed.inSeconds,
      'crash': crash,
      'findings': [for (final f in bot.findings) f.toJson()],
      // Street axes for the map in the report.
      if (_mode != 'wild') 'roads': [for (final e in kept) [for (final v in e.pts) v.round()]],
    };
    Directory('../run/drivebot').createSync(recursive: true);
    File('../run/drivebot/$_cityId-$_mode.json').writeAsStringSync(jsonEncode(out));
    final by = <String, int>{};
    for (final f in bot.findings) {
      by[f.type] = (by[f.type] ?? 0) + 1;
    }
    // ignore: avoid_print
    print('BOT_DONE $_cityId $_mode km ${out['km']}/${out['streets_km']} game_min ${out['game_min']} wall ${out['wall_s']}s crash ${crash != null} $by');
    if (crash != null) print(crash); // ignore: avoid_print
    bot.streamer.dispose();
    bot.drive.dispose();
  }, skip: !File('${root}manifest.pb').existsSync(), timeout: const Timeout(Duration(hours: 4)));
}
