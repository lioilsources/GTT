import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show Vector2;
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:world_engine/core.dart';

/// Tank (specs/ram.md v1, F-167…F-169): the style draw vectors, the wake probe, the scenarios of
/// scenarios/ram on the synthetic track of specs/flow.md v2, and the visual arc.
/// RAM_RECORD=1 prints the metrics of every scenario.

final _yaml = File('../../content/tuning.yaml').readAsStringSync();
final tuning = Tuning.fromYaml(_yaml);
final sedan = parseCarSpec(File('../../content/cars/sedan_regent.json').readAsStringSync());

/// A fresh tuning with no spawned traffic (only the scenario's cars).
Tuning quiet() => Tuning.fromYaml(_yaml)..traffic.density = 0;

Uint8List _gz(List<int> b) => Uint8List.fromList(gzip.encode(b));

class _MemPack implements PackSource {
  _MemPack(this.files);
  final Map<String, Uint8List> files;
  @override
  Future<Uint8List> read(String path) async => files[path] ?? (throw StateError('no $path in the pack'));
}

/// The synthetic track of specs/flow.md v2, optionally with a straight tram track at y = [tramY].
Future<City> ramCity({double? tramY}) {
  pb.Node n(int x, int y) => pb.Node(x: x * 10, y: y * 10);
  pb.Edge e(int from, int to, List<int> pts) => pb.Edge(
    from: from,
    to: to,
    points: [for (final v in pts) v * 10],
    class_4: pb.RoadClass.PRIMARY,
    lanes: 2,
    oneway: 0,
    kept: true,
    widthM: 20,
  );
  final files = <String, Uint8List>{
    'manifest.pb': _gz(
      pb.Manifest(
        formatVersion: 1,
        cityId: 'test',
        chunkM: 256,
        driveSide: 'right',
        units: 'metric',
        start: pb.Spawn(x: -1500, y: 0, headingRad: 0),
      ).writeToBuffer(),
    ),
    'graph.pb': _gz(
      pb.Graph(
        names: [''],
        nodes: [n(-200, 0), n(0, 0), n(200, 0)],
        edges: [
          e(0, 1, [-200, 0, 0, 0]),
          e(1, 2, [0, 0, 200, 0]),
        ],
      ).writeToBuffer(),
    ),
    'landmarks.pb': _gz(pb.Landmarks().writeToBuffer()),
    'spots.pb': _gz(pb.Spots().writeToBuffer()),
  };
  if (tramY != null) {
    final y = (tramY * 10).round();
    files['trams.pb'] = _gz(
      pb.TramGraph(
        nodes: [
          pb.Node(x: -2000, y: y),
          pb.Node(x: 2000, y: y),
        ],
        edges: [
          pb.TramEdge(from: 0, to: 1, points: [-2000, y, 2000, y]),
        ],
      ).writeToBuffer(),
    );
  }
  return City.load(_MemPack(files));
}

BuildingData box(double x0, double y0, double x1, double y1) {
  final cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
  return BuildingData(
    xy: Float32List.fromList([x0, y0, x1, y0, x1, y1, x0, y1]),
    ringEnds: Int32List.fromList([4]),
    roof: Uint16List(0),
    height: 10,
    minHeight: 0,
    landmark: 0,
    collide: true,
    seed: 0,
    cx: cx,
    cy: cy,
    radius: math.sqrt((x1 - cx) * (x1 - cx) + (y1 - cy) * (y1 - cy)),
    wallU: Float32List(4),
  );
}

/// Wall W and block B of the track.
final buildings = [box(-100, 40, 60, 60), box(60, 15, 80, 60)];

bool inBuildings(double x, double y) =>
    (x >= -100 && x <= 60 && y >= 40 && y <= 60) || (x >= 60 && x <= 80 && y >= 15 && y <= 60);

double r3(double v) => (v * 1000).round() / 1000;

Map<String, Object?> scenarioFile(String name) =>
    jsonDecode(File('../../scenarios/ram/$name.json').readAsStringSync()) as Map<String, Object?>;

/// A drive world on the track; [tramY] adds trams; traffic spawns nothing.
Future<DriveWorld> world({double? tramY, Tuning? tu}) async {
  final d = DriveWorld(
    city: await ramCity(tramY: tramY),
    spec: sedan,
    tuning: tu ?? quiet(),
  );
  d.addChunk(ChunkData(0, 0, buildings, const []));
  d.props.clear();
  return d;
}

/// A standing car (specs/ram.md "Scénáře"): addCar + setPose + blocking.
TrafficCar stand(DriveWorld d, double x, double y, {double heading = 0, bool police = false}) {
  final tr = d.traffic!;
  final c = heading.abs() < 1 ? tr.addCar(0, 1, 100, 0)! : tr.addCar(0, -1, 100, 0)!;
  tr.setPose(c, x, y, heading);
  c
    ..blocking = true
    ..police = police;
  return c;
}

void applyInput(DriveWorld d, List<Object?> inputs) {
  Map<String, Object?>? cur;
  for (final i in inputs.cast<Map<String, Object?>>()) {
    if (((i['t'] ?? 0) as num) <= d.time + 1e-9) cur = i;
  }
  double n(String k) => ((cur?[k] ?? 0) as num).toDouble();
  d.input
    ..reset()
    ..throttle = n('throttle')
    ..steer = n('steer')
    ..brake = n('brake')
    ..boost = n('boost') > 0;
}

double speedOf(DriveWorld d) => d.car.body.linearVelocity.length;

/// Runs one scenario; returns its metrics.
Future<Map<String, double>> runScenario(String name) async {
  final sc = scenarioFile(name);
  final inputs = sc['inputs'] as List<Object?>;
  final tram = name == 'ram_tram';
  final d = await world(tramY: tram ? 12 : null);
  final tr = d.traffic!;
  final dt = 1 / d.tuning.drive.stepHz;
  final m = <String, double>{};
  final cars = <TrafficCar>[];
  // Lengths: long enough for the flight to end (fly_max_s) and the player to reach x = −60.
  var startX = -190.0, startY = -2.5, startH = 0.0, startV = 20.0, dur = 6.0;
  switch (name) {
    case 'ram_car_20':
      cars.add(stand(d, -150, -2));
    case 'ram_police_20':
      cars.add(stand(d, -150, -2, police: true));
    case 'ram_row_5':
    case 'ram_peds':
      startX = -200;
      dur = 7;
      for (var i = 0; i < 5; i++) {
        cars.add(stand(d, -160 + 15.0 * i, i.isEven ? -2 : -3));
      }
    case 'ram_tap_2':
      startX = -165;
      startV = 2;
      dur = 3;
      cars.add(stand(d, -150, -2));
    case 'ram_10s':
      startX = -200;
      dur = 16;
      cars
        ..add(stand(d, -160, -2))
        ..add(stand(d, -120, -2))
        ..add(stand(d, -80, -3))
        ..add(stand(d, -140, 2.5, heading: math.pi));
    case 'ram_tram':
      startX = -175;
      startY = -2;
      startH = 20 * math.pi / 180;
      dur = 6;
  }
  Tram? tm;
  if (tram) {
    final trams = d.trams!;
    final len =
        d.tuning.trams.carsPerTram * d.tuning.trams.carLengthM +
        (d.tuning.trams.carsPerTram - 1) * d.tuning.trams.jointGapM;
    // Track from x = −200; the nose at the rear end −165 plus the tram's length.
    tm = trams.addTram(0, 1, 35 + len)!..hitTimer = 1e9;
  }
  d.spawn(startX, startY, startH);
  d.car.body.linearVelocity = Vector2(startV * math.cos(startH), startV * math.sin(startH));
  if (tm != null) d.beforeStep = (_) => tm!.hitTimer = 1e9;
  final start = {for (final c in cars) c: (c.x, c.y)};
  var contactT = -1.0, before = 0.0, prev = speedOf(d), minAfter = double.infinity;
  double? cx0, cy0, clear1s, restM, movedM, keepEnd;
  final launched = <TrafficCar>{};
  final launchT = <TrafficCar, double>{};
  final checked = <TrafficCar>{};
  final gone = <TrafficCar>{};
  var firstLaunch = -1.0, strays = -1, inBuilding = 0, tramOff = 0.0, passed = 0;
  final steps = (dur / dt).round();
  for (var i = 0; i < steps; i++) {
    applyInput(d, inputs);
    if (name == 'ram_10s' && contactT >= 0 && d.time > 1) d.input.reset();
    final launchesBefore = d.ram.launches;
    d.update(dt);
    final sp = speedOf(d);
    final first = cars.isEmpty ? null : cars.first;
    final touched = tram
        ? (tm!.touching || tm.swayAge >= 0)
        : (cars.any((c) => c.touching) || d.ram.launches > launchesBefore);
    if (contactT < 0 && touched) {
      contactT = d.time;
      before = prev;
      if (first != null) {
        cx0 = first.x;
        cy0 = first.y;
      }
    }
    if (contactT >= 0 && d.time <= contactT + 0.5 + 1e-9) minAfter = math.min(minAfter, sp);
    for (final c in cars) {
      if (c.ram.airborne) {
        launched.add(c);
        launchT.putIfAbsent(c, () => d.time);
        if (firstLaunch < 0) firstLaunch = d.time;
        if (c.ram.flying && inBuildings(c.x, c.y)) inBuilding++;
      }
      if (!tr.cars.contains(c)) gone.add(c);
    }
    if (first != null && contactT >= 0) {
      if (clear1s == null && d.time >= contactT + 1 - 1e-9) {
        clear1s = (first.y + 2.5).abs() - (d.car.halfWidth + first.halfWidth);
      }
      if (restM == null && launched.contains(first) && !first.ram.flying) {
        restM = math.sqrt(math.pow(first.x - cx0!, 2) + math.pow(first.y - cy0!, 2));
        final s0 = start[first]!;
        movedM = math.sqrt(math.pow(first.x - s0.$1, 2) + math.pow(first.y - s0.$2, 2));
      }
    }
    if (keepEnd == null && d.car.x >= -60 && contactT >= 0) keepEnd = sp / before;
    // 10 s after each car's own launch (specs/ram.md "Scénáře"; see the report on PR).
    if (name == 'ram_10s') {
      if (strays < 0 && firstLaunch >= 0) strays = 0;
      for (final c in launched) {
        if (checked.contains(c) || d.time < launchT[c]! + 10 - 1e-9) continue;
        checked.add(c);
        if (gone.contains(c)) continue;
        final laneY = c.dir > 0 ? -2.5 : 2.5;
        if (c.loose || c.ram.airborne || (c.y - laneY).abs() > 1) {
          strays++;
          if (Platform.environment['RAM_RECORD'] != null) {
            // ignore: avoid_print
            print('stray ${c.id} x=${c.x.toStringAsFixed(1)} y=${c.y.toStringAsFixed(1)} mode=${c.ram.mode} hit=${c.hitTimer}');
          }
        }
      }
    }
    if (tm != null) {
      for (final a in tm.cars) {
        tramOff = math.max(tramOff, (a.y - 12).abs());
      }
      if (passed == 0 && d.car.x > tm.x) passed = 1;
    }
    prev = sp;
    if (Platform.environment['RAM_TRACE'] == name && i % 3 == 0 && i > 60 && i < 130) {
      // ignore: avoid_print
      print('${d.time.toStringAsFixed(2)} p=(${d.car.x.toStringAsFixed(1)}, ${d.car.y.toStringAsFixed(1)}) v=${sp.toStringAsFixed(2)} '
          'h=${d.car.heading.toStringAsFixed(2)} ${[for (final c in cars) '${c.id}:${c.ram.mode.name}(${c.x.toStringAsFixed(0)},${c.y.toStringAsFixed(0)} v${c.body.linearVelocity.length.toStringAsFixed(1)} m${c.body.mass.toStringAsFixed(0)} ${c.body.type.name})'].join(' ')}');
    }
  }
  final keep = before > 0 ? minAfter / before : 0.0;
  switch (name) {
    case 'ram_car_20':
      m['keep_ratio'] = keep;
      m['clear_1s_m'] = clear1s ?? -1;
      m['rest_m'] = restM ?? -1;
    case 'ram_police_20':
      m['keep_ratio'] = keep;
      m['moved_m'] = movedM ?? -1;
      m['clear_1s_m'] = clear1s ?? -1;
    case 'ram_row_5':
    case 'ram_peds':
      m['keep_end_ratio'] = keepEnd ?? -1;
      m['chain'] = d.ram.chains.toDouble();
      m['flying_max'] = d.ram.flyingMax.toDouble();
    case 'ram_tram':
      m['keep_ratio'] = keep;
      m['passed'] = passed.toDouble();
      m['tram_offset_m'] = tramOff;
    case 'ram_tap_2':
      final c = cars.first, s0 = start[c]!;
      m['launched'] = d.ram.launches.toDouble();
      m['flying_max'] = d.ram.flyingMax.toDouble();
      m['pushed_m'] = math.sqrt(math.pow(c.x - s0.$1, 2) + math.pow(c.y - s0.$2, 2));
    case 'ram_10s':
      m['stray_10s'] = (launched.length == checked.length ? strays : -1).toDouble();
      m['in_building'] = inBuilding.toDouble();
  }
  d.dispose();
  return {for (final e in m.entries) e.key: r3(e.value)};
}

void main() {
  setUpAll(initializeForge2D);

  group('style draw (specs/ram.md, P0, vectors/ram.json)', () {
    final v = jsonDecode(File('../../vectors/ram.json').readAsStringSync()) as Map<String, Object?>;
    test('specVersion 1', () => expect(v['specVersion'], 1));
    for (final c in (v['cases'] as List).cast<Map<String, Object?>>()) {
      test(c['name']! as String, () {
        final w = ((c['config'] as Map)['weights'] as List).cast<int>();
        final steps = (c['steps'] as List).cast<Map<String, Object?>>();
        final a0 = steps.first['action'] as Map;
        expect(ramSeed(a0['id'] as int, a0['tick'] as int), c['seed']);
        for (final s in steps) {
          final a = s['action'] as Map, st = s['state'] as Map;
          final r = ramStyle(a['id'] as int, a['tick'] as int, w);
          expect({'style': r.style.name, 'turns': r.turns, 'dir': r.dir}, st);
        }
      });
    }
    test('weights from tuning; all zero is an error', () {
      expect(ramWeights(tuning.ram), [50, 30, 20]);
      expect(() => ramStyle(1, 1, [0, 0, 0]), throwsArgumentError);
    });
  });

  group('wake before contact (specs/ram.md 1)', () {
    Future<(double, double)> hit({required bool ram}) async {
      final tu = quiet();
      if (!ram) tu.ram.launchMinMps = 1e9; // no wake, no launch: today's kinematic car
      if (!ram) tu.traffic.hitMarginM = -0.8; // and no loosening by the hit test before contact
      final d = await world(tu: tu);
      final c = stand(d, -100, -2);
      d.spawn(-150, -2, 0);
      d.car.body.linearVelocity = Vector2(20, 0);
      var before = 0.0, after = double.infinity, contact = -1;
      for (var i = 0; i < 180; i++) {
        d.input
          ..reset()
          ..boost = true;
        final v0 = speedOf(d);
        d.update(1 / 60);
        if (contact < 0 && (c.touching || c.ram.airborne || d.car.body.linearVelocity.x < v0 - 1)) {
          contact = i;
          before = v0;
        }
        if (contact >= 0 && i - contact <= 3) after = math.min(after, d.car.body.linearVelocity.x);
      }
      d.dispose();
      return (before, after);
    }

    test('kinematic car stops the player; a woken one does not', () async {
      final (b0, a0) = await hit(ram: false);
      expect(a0, lessThan(0.3 * b0));
      final (b1, a1) = await hit(ram: true);
      expect(a1, greaterThanOrEqualTo(0.95 * b1));
    });

    test('a car beside the path or a slow approach stays kinematic', () async {
      final d = await world();
      final side = stand(d, -100, 12);
      d.spawn(-150, -2.5, 0);
      d.car.body.linearVelocity = Vector2(20, 0);
      for (var i = 0; i < 120; i++) {
        d.input
          ..reset()
          ..boost = true;
        d.update(1 / 60);
        expect(side.ram.mode, RamMode.none);
      }
      d.dispose();
    });
  });

  group('scenarios/ram (specs/ram.md "Scénáře")', () {
    for (final f in Directory(
      '../../scenarios/ram',
    ).listSync().whereType<File>().toList()..sort((a, b) => a.path.compareTo(b.path))) {
      final name = f.uri.pathSegments.last.replaceAll('.json', '');
      test(name, () async {
        final m = await runScenario(name);
        if (Platform.environment['RAM_RECORD'] != null) {
          // ignore: avoid_print
          print('$name ${jsonEncode(m)}');
        }
        switch (name) {
          case 'ram_car_20':
            expect(m['keep_ratio'], greaterThanOrEqualTo(0.95));
            expect(m['clear_1s_m'], greaterThan(0));
            expect(m['rest_m'], greaterThanOrEqualTo(15));
          case 'ram_row_5':
            expect(m['keep_end_ratio'], greaterThanOrEqualTo(0.85));
            expect(m['chain'], greaterThanOrEqualTo(2));
          case 'ram_police_20':
            expect(m['keep_ratio'], greaterThanOrEqualTo(0.80));
            expect(m['moved_m'], greaterThanOrEqualTo(3));
            expect(m['clear_1s_m'], greaterThan(0));
          case 'ram_tram':
            expect(m['keep_ratio'], greaterThanOrEqualTo(0.80));
            expect(m['passed'], 1);
            expect(m['tram_offset_m'], lessThan(1e-6));
          case 'ram_tap_2':
            expect(m['launched'], 0);
            expect(m['flying_max'], 0);
            expect(m['pushed_m'], greaterThan(0));
          case 'ram_10s':
            expect(m['stray_10s'], 0);
            expect(m['in_building'], 0);
        }
        // Recorded values (lead client W): within the file's tolerance.
        final exp = (scenarioFile(name)['expect'] as Map).cast<String, Map<String, Object?>>();
        for (final e in exp.entries) {
          final v = e.value['value'];
          if (v == null) continue;
          final tol = (e.value['tol'] as num).toDouble(), want = (v as num).toDouble();
          expect((m[e.key]! - want).abs(), lessThanOrEqualTo(want.abs() * tol + 1e-9), reason: e.key);
        }
      });
    }
  });

  group('client scenarios', () {
    test('ram_peds: no pedestrian is hit by the player or a flying car', () async {
      final d = await world();
      final peds = PedestrianWorld(d.city, d.tuning);
      for (var i = 0; i < 5; i++) {
        stand(d, -160 + 15.0 * i, i.isEven ? -2 : -3);
      }
      d.spawn(-200, -2.5, 0);
      d.car.body.linearVelocity = Vector2(20, 0);
      var hits = 0, near = 0;
      for (var i = 0; i < 5 * 60; i++) {
        d.input
          ..reset()
          ..boost = true;
        d.update(1 / 60);
        final poses = [CarPose.of(d.car), ...ramPedCars(d)];
        peds.update(1 / 60, poses, 120, night: false);
        if (i == 0) near = peds.peds.where((p) => (p.x + 130).abs() < 60).length;
        for (final p in peds.peds) {
          for (final c in poses) {
            final dx = p.x - c.x, dy = p.y - c.y;
            final ch = math.cos(c.heading), sh = math.sin(c.heading);
            final lx = (dx * ch + dy * sh).abs(), ly = (-dx * sh + dy * ch).abs();
            if (lx < c.halfLength + peds.radius * 0.5 && ly < c.halfWidth + peds.radius * 0.5) hits++;
          }
        }
      }
      if (Platform.environment['RAM_RECORD'] != null) {
        // ignore: avoid_print
        print('ram_peds {"ped_hits":$hits,"ped_dodges":${peds.stats.dodges},"near":$near,"chain":${d.ram.chains}}');
      }
      expect(hits, 0);
      expect(peds.stats.dodges, greaterThanOrEqualTo(1));
      d.dispose();
    });

    test('ram_chase: a patrol can be thrown, the level rises, capture still works', () async {
      final d = await world();
      final p = Police(d, d.tuning);
      p.addChunk(ChunkData(0, 0, buildings, const []));
      final tr = d.traffic!;
      final cop = tr.addCar(0, 1, 60, 0)!..police = true;
      d.spawn(-190, -2.5, 0);
      d.car.body.linearVelocity = Vector2(20, 0);
      final levels = <int>[];
      final fines = <int>[];
      p.onWantedChanged.add((w) => levels.add(w.level));
      p.onFined.add(fines.add);
      var launched = 0;
      for (var i = 0; i < 4 * 60 && launched == 0; i++) {
        d.input
          ..reset()
          ..boost = true;
        d.update(1 / 60);
        p.update(1 / 60);
        if (cop.ram.airborne) launched = 1;
      }
      final up = p.wantedLevel >= 1 ? 1 : 0;
      for (var i = 0; i < 20 * 60 && fines.isEmpty; i++) {
        d.input
          ..reset()
          ..handbrake = true;
        d.update(1 / 60);
        p.update(1 / 60);
      }
      if (Platform.environment['RAM_RECORD'] != null) {
        // ignore: avoid_print
        print('ram_chase {"launched_police":$launched,"wanted_up":$up,"caught":${fines.isEmpty ? 0 : 1}}');
      }
      expect(launched, 1);
      expect(up, 1);
      expect(fines, hasLength(1));
      d.dispose();
    });
  });

  group('cap and arc', () {
    test('max_flying: the 13th hit is today\'s push', () async {
      final tu = quiet()
        ..ram.maxFlying = 2
        ..ram.chainFactor = 0;
      final d = await world(tu: tu);
      for (var i = 0; i < 4; i++) {
        stand(d, -150 + 20.0 * i, -2);
      }
      d.spawn(-190, -2.5, 0);
      d.car.body.linearVelocity = Vector2(25, 0);
      for (var i = 0; i < 3 * 60; i++) {
        d.input
          ..reset()
          ..boost = true;
        d.update(1 / 60);
        expect(d.ram.flyingCount(d.traffic), lessThanOrEqualTo(2));
      }
      expect(d.ram.flyingMax, 2);
      d.dispose();
    });

    RamState arc(RamStyle style, {int turns = 2, int dir = 0}) =>
        RamState()..startArc((style: style, turns: turns, dir: dir), 28, tuning.ram, 1 / 60);

    test('barrel lands on its wheels after the first arc', () {
      final s = arc(RamStyle.barrel);
      var maxRoll = 0.0;
      for (var i = 0; i < 4 * 60; i++) {
        s.stepArc(1 / 60, tuning.ram);
        maxRoll = math.max(maxRoll, s.roll.abs());
      }
      expect(maxRoll, greaterThan(2 * math.pi));
      expect(s.onWheels, isTrue);
    });

    test('flip lands on the roof, then rolls back after roof_s + flip_back_s', () {
      final s = arc(RamStyle.flip);
      var roofAt = -1.0;
      for (var i = 0; i < 6 * 60; i++) {
        s.stepArc(1 / 60, tuning.ram);
        if (roofAt < 0 && s.z == 0 && s.pitch.abs() == math.pi) roofAt = i / 60;
        if (roofAt >= 0 && i / 60 < roofAt + tuning.ram.roofS - 0.05) expect(s.underside, isTrue);
      }
      expect(roofAt, greaterThan(0));
      expect(s.onWheels, isTrue);
    });

    test('ball barely leaves the ground and never turns over', () {
      final s = arc(RamStyle.ball);
      var top = 0.0;
      for (var i = 0; i < 3 * 60; i++) {
        s.stepArc(1 / 60, tuning.ram);
        top = math.max(top, s.z);
        expect(s.roll, 0);
        expect(s.pitch, 0);
      }
      expect(top, greaterThan(0));
      expect(top, lessThan(1));
    });
  });

  test('12 flying cars: core step time (bench Tank, specs/bench.md v4)', () async {
    final tu = quiet()..traffic.maxCars = 40;
    final d = await world(tu: tu);
    for (var r = 0; r < 3; r++) {
      for (var k = 0; k < 5; k++) {
        stand(d, -150 + 14.0 * k, -2.0 - 6 * (r - 1));
      }
    }
    d.spawn(-195, -2.5, 0);
    d.car.body.linearVelocity = Vector2(25, 0);
    final sw = Stopwatch();
    var maxUs = 0, steps = 0, flyUs = 0;
    for (var i = 0; i < 6 * 60; i++) {
      d.input
        ..reset()
        ..boost = true;
      final t0 = sw.elapsedMicroseconds;
      sw.start();
      d.update(1 / 60);
      sw.stop();
      if (d.ram.flyingCount(d.traffic) > 0) {
        steps++;
        flyUs += sw.elapsedMicroseconds - t0;
        maxUs = math.max(maxUs, sw.elapsedMicroseconds - t0);
      }
    }
    if (Platform.environment['RAM_RECORD'] != null) {
      // ignore: avoid_print
      print(
        'bench_core {"flying_max":${d.ram.flyingMax},"steps":$steps,"avg_ms":${(flyUs / math.max(1, steps) / 1000).toStringAsFixed(3)},"max_ms":${(maxUs / 1000).toStringAsFixed(3)}}',
      );
    }
    expect(d.ram.flyingMax, greaterThanOrEqualTo(10));
    d.dispose();
  });
}
