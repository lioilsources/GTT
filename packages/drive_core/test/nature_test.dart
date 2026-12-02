import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show Vector2;
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:world_engine/core.dart';

/// specs/nature.md "Jízda" (F-072, driving part) and specs/flow.md v2 "Strom jako měkká překážka",
/// "Les" (F-073): surfaces, soft trees, water fall, and the synthetic track scenarios of
/// scenarios/nature and scenarios/flow (forest_200, tree_head_on) as in web/test/nature.test.ts.

final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
final sedan = parseCarSpec(File('../../content/cars/sedan_regent.json').readAsStringSync());
TuningFlowTreeHit get th => tuning.flow.treeHit;
const double cm = 256;

Uint8List _gz(List<int> b) => Uint8List.fromList(gzip.encode(b));

class _MemPack implements PackSource {
  _MemPack(this.files);
  final Map<String, Uint8List> files;
  @override
  Future<Uint8List> read(String path) async => files[path] ?? (throw StateError('no $path in the pack'));
}

/// 0 (−200,0) ──e0── 1 (0,0) ──e1── 2 (200,0): primary, 2 lanes, kept, 20 m wide; nature_version 1.
Future<City> trackCity() {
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
  return City.load(
    _MemPack({
      'manifest.pb': _gz(
        pb.Manifest(
          formatVersion: 1,
          cityId: 'test',
          chunkM: cm.toInt(),
          driveSide: 'right',
          units: 'metric',
          natureVersion: 1,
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
    }),
  );
}

pb.Mesh rectMesh(
  pb.GroundKind kind,
  double x0,
  double y0,
  double x1,
  double y1, {
  pb.WaterClass? waterClass,
  pb.GreenClass? greenClass,
  pb.Surface? surface,
  String? name,
}) => pb.Mesh(
  kind: kind,
  vertices: [x0, y0, x1, y0, x1, y1, x0, y1].map((v) => (v * 10).round()),
  indices: const [0, 1, 2, 0, 2, 3],
  waterClass: waterClass,
  greenClass: greenClass,
  surface: surface,
  name: name,
);

class Rect {
  const Rect(this.kind, this.x0, this.y0, this.x1, this.y1, {this.waterClass, this.greenClass, this.surface, this.name});
  final pb.GroundKind kind;
  final double x0, y0, x1, y1;
  final pb.WaterClass? waterClass;
  final pb.GreenClass? greenClass;
  final pb.Surface? surface;
  final String? name;
}

typedef TreeAt = ({double x, double y, int size});

/// Chunks of the scenario: rectangles clipped to the chunk grid, trees in the chunk of their trunk
/// (in list order).
List<ChunkData> natureChunks(List<Rect> rects, List<TreeAt> trees) {
  final out = <ChunkData>[];
  for (var cx = -2; cx <= 1; cx++) {
    for (var cy = -2; cy <= 1; cy++) {
      final ground = <pb.Mesh>[];
      for (final r in rects) {
        final x0 = math.max(r.x0, cx * cm), x1 = math.min(r.x1, (cx + 1) * cm);
        final y0 = math.max(r.y0, cy * cm), y1 = math.min(r.y1, (cy + 1) * cm);
        if (x1 > x0 && y1 > y0) {
          ground.add(
            rectMesh(r.kind, x0, y0, x1, y1, waterClass: r.waterClass, greenClass: r.greenClass, surface: r.surface, name: r.name),
          );
        }
      }
      final tb = <int>[];
      for (final t in trees) {
        if ((t.x / cm).floor() != cx || (t.y / cm).floor() != cy) continue;
        tb.addAll([(t.x - cx * cm).round(), (t.y - cy * cm).round(), t.size]);
      }
      final c = pb.Chunk(x: cx, y: cy, ground: ground, trees: tb);
      out.add(ChunkData(cx, cy, const [], const [], const [], null, null, prepareNature(c, cm)));
    }
  }
  return out;
}

typedef Setup = ({double x, double y, double deg, double v, double s, List<Rect> rects, List<TreeAt> trees});

Rect grass(pb.Surface s, pb.GreenClass cls) => Rect(pb.GroundKind.PARK, -200, 80, 200, 120, greenClass: cls, surface: s);

/// Parkland trees: a 10 × 10 grid at 9 m from (−100, 60), sizes (i + j) mod 3.
final parkTrees = <TreeAt>[
  for (var k = 0; k < 100; k++) (x: -100.0 + 9 * (k % 10), y: 60.0 + 9 * (k ~/ 10), size: ((k % 10) + k ~/ 10) % 3),
];

/// Forest lane: medium trees every 11 m on y = 100 from x = 11 to 198.
final forestTrees = <TreeAt>[for (var k = 0; k < 18; k++) (x: 11.0 * (k + 1), y: 100.0, size: 1)];

final setups = <String, Setup>{
  'nature/brake_asphalt': (x: -100, y: 100, deg: 0, v: 20, s: 4, rects: const [], trees: const []),
  'nature/brake_grass': (
    x: -100,
    y: 100,
    deg: 0,
    v: 20,
    s: 4,
    rects: [grass(pb.Surface.SURFACE_GRASS, pb.GreenClass.GREEN_GRASS)],
    trees: const [],
  ),
  'nature/brake_sand': (
    x: -100,
    y: 100,
    deg: 0,
    v: 20,
    s: 4,
    rects: [grass(pb.Surface.SURFACE_SAND, pb.GreenClass.GREEN_SAND)],
    trees: const [],
  ),
  'nature/water_fall': (
    x: 60,
    y: 0,
    deg: 90,
    v: 10,
    s: 5,
    rects: const [Rect(pb.GroundKind.WATER, -200, 30, 200, 200, waterClass: pb.WaterClass.WATER_RIVER, name: 'Řeka')],
    trees: const [],
  ),
  'nature/parkland_trees': (
    x: -120,
    y: 100,
    deg: 0,
    v: 12,
    s: 8,
    rects: const [
      Rect(
        pb.GroundKind.PARK,
        -200,
        40,
        200,
        200,
        greenClass: pb.GreenClass.GREEN_PARKLAND,
        surface: pb.Surface.SURFACE_GRASS,
        name: 'Park',
      ),
    ],
    trees: parkTrees,
  ),
  'flow/forest_200': (
    x: 0,
    y: 100,
    deg: 0,
    v: 15,
    s: 20,
    rects: const [
      Rect(pb.GroundKind.PARK, -50, 60, 250, 140, greenClass: pb.GreenClass.GREEN_WOOD, surface: pb.Surface.SURFACE_FOREST),
    ],
    trees: forestTrees,
  ),
  'flow/tree_head_on': (x: -3, y: 100, deg: 0, v: 20, s: 2, rects: const [], trees: const [(x: 0, y: 100, size: 1)]),
};

double round3(double v) => (v * 1000).round() / 1000;

/// Runs one scenario on the synthetic track; returns its metrics (the same as web/test/nature.test.ts).
Future<Map<String, double>> runScenario(String id, List<Map<String, Object?>> inputs) async {
  final st = setups[id]!;
  final city = await trackCity();
  final d = DriveWorld(city: city, spec: sedan, tuning: tuning);
  for (final c in natureChunks(st.rects, st.trees)) {
    d.addChunk(c);
  }
  d.props.clear(); // the track has no street furniture
  d.traffic?.solid = false;
  final h = st.deg * math.pi / 180;
  d.spawn(st.x, st.y, h);
  d.car.body.linearVelocity = Vector2(st.v * math.cos(h), st.v * math.sin(h));
  final dt = 1 / tuning.drive.stepHz;
  final steps = (st.s / dt).round();
  var rescues = 0;
  ({double t, int node, double heading})? sunk;
  var entry = -1.0, entryY = 0.0;
  d.onRescue = (_) => rescues++;
  d.onWater = () {
    entry = d.time;
    entryY = d.car.y;
  };
  d.onSunk = (node) => sunk = (t: d.time, node: node, heading: d.car.heading);
  double inNum(Map<String, Object?> m, String key) => ((m[key] ?? 0) as num).toDouble();
  var k = 0, brakeM = -1.0, brakeS = -1.0, minSpeed = double.infinity, t200 = -1.0;
  var minTrunk = double.infinity, before = 0.0, after = -1.0;
  for (var i = 0; i < steps; i++) {
    while (k + 1 < inputs.length && inNum(inputs[k + 1], 't') <= d.time + 1e-9) {
      k++;
    }
    final inp = inputs[k];
    d.input
      ..reset()
      ..throttle = inNum(inp, 'throttle')
      ..steer = inNum(inp, 'steer')
      ..brake = inNum(inp, 'brake')
      ..boost = inNum(inp, 'boost') > 0;
    final hits0 = d.trees.hits;
    final v0 = d.car.velocity.clone();
    d.update(dt);
    final c = d.car, sp = c.speed;
    if (brakeM < 0 && inNum(inp, 'brake') > 0 && sp < tuning.drive.brakeMinMps) {
      brakeM = round3(math.sqrt(math.pow(c.x - st.x, 2) + math.pow(c.y - st.y, 2)));
      brakeS = round3(d.time);
    }
    if (id == 'flow/forest_200' && t200 < 0) {
      minSpeed = math.min(minSpeed, sp);
      if (c.x >= 200) t200 = round3(d.time);
    }
    if (id == 'flow/tree_head_on') {
      minTrunk = math.min(minTrunk, math.sqrt(c.x * c.x + (c.y - 100) * (c.y - 100)));
      if (d.trees.hits > hits0 && after < 0) {
        final s0 = v0.length;
        before = s0;
        final v = c.velocity;
        after = (v.x * v0.x + v.y * v0.y) / s0;
      }
    }
    if (id == 'nature/parkland_trees') minSpeed = math.min(minSpeed, sp);
  }
  final m = <String, double>{};
  if (id.startsWith('nature/brake_')) {
    m['brake_m'] = brakeM;
    m['brake_s'] = brakeS;
  } else if (id == 'nature/water_fall') {
    final s = sunk;
    m['falls'] = d.water.falls.toDouble();
    m['entry_y_m'] = round3(entryY);
    m['sink_s'] = s == null ? -1 : round3(s.t - entry);
    m['respawn_node'] = s == null ? -1 : s.node.toDouble();
    m['respawn_heading_deg'] = s == null ? -1 : round3(((s.heading * 180 / math.pi) % 360 + 360) % 360);
    m['rescues'] = rescues.toDouble();
  } else if (id == 'nature/parkland_trees') {
    m['tree_hits'] = d.trees.hits.toDouble();
    m['saplings_fallen'] = d.trees.fallen.length.toDouble();
    m['min_speed_mps'] = round3(minSpeed);
    m['rescues'] = rescues.toDouble();
  } else if (id == 'flow/forest_200') {
    m['min_speed_mps'] = round3(minSpeed);
    m['time_200_s'] = t200;
    m['tree_hits'] = d.trees.hits.toDouble();
    m['rescues'] = rescues.toDouble();
  } else {
    m['speed_before_mps'] = round3(before);
    m['speed_after_mps'] = round3(after);
    m['min_trunk_dist_m'] = round3(minTrunk);
    m['passed'] = d.car.x > 5 ? 1 : 0;
    m['tree_hits'] = d.trees.hits.toDouble();
  }
  d.dispose();
  return m;
}

void main() {
  setUpAll(initializeForge2D);

  group('soft trees (specs/flow.md "Strom jako měkká překážka")', () {
    test('M/L: speed × speed_keep, side from the cross product, yaw away, push away from the trunk', () {
      final h = treeHit(20, 0, 0, 0, 2, 1, 1, th); // trunk ahead-left
      expect(h.vx, closeTo(20 * th.speedKeep, 1e-9));
      expect(h.side, 1);
      expect(h.yaw, closeTo(-th.yawKickDeg * math.pi / 180, 1e-9));
      expect([h.ax, h.ay], [0, -1]);
      final r = treeHit(20, 0, 0, 0, 2, -1, 2, th);
      expect(r.side, -1);
      expect([r.ax, r.ay], [0, 1]);
      // Dead ahead counts as left (+1): pushed to the right.
      expect(treeHit(0, 10, 0, 0, 0, 3, 1, th).side, 1);
    });

    test('never below min_speed_mps when it was above; a sapling only slows and falls', () {
      expect(treeHit(5, 0, 0, 0, 1, 0, 1, th).vx, closeTo(th.minSpeedMps, 1e-9));
      expect(treeHit(3, 0, 0, 0, 1, 0, 1, th).vx, closeTo(3 * th.speedKeep, 1e-9));
      final s = treeHit(10, 0, 0, 0, 1, 0, 0, th);
      expect([s.vx, s.fell, s.side, s.yaw], [10 * th.saplingSpeedKeep, true, 0, 0]);
    });

    test('push keeps the away component at push_mps, never adds on top', () {
      expect(treePush(15, 0, 0, -1, 8), (15.0, -8.0));
      expect(treePush(15, -9, 0, -1, 8), (15.0, -9.0));
    });

    test('cooldown per tree, one hit per overlap, sapling stays down 60 s', () {
      final m = NatureMap(cm)..add(prepareNature(pb.Chunk(x: 0, y: 0, trees: [50, 50, 1, 60, 50, 0]), cm));
      final tc = TreeContacts();
      TreeStep? at(double dt, double time, double x, {double vx = 10, double vy = 0}) =>
          tc.step(dt, time, m, x, 50, vx, vy, 0.9, tuning);
      final r1 = at(1 / 60, 0, 49)!;
      expect(r1.vx, closeTo(10 * th.speedKeep, 1e-9));
      expect(tc.hits, 1);
      // Still overlapping: pushed, not hit again.
      final r2 = at(1 / 60, 1 / 60, 49, vx: r1.vx)!;
      expect(r2.vy, closeTo(-th.pushMps, 1e-9));
      expect(tc.hits, 1);
      // Leave and come back within the cooldown: no hit.
      at(1 / 60, 0.05, 40);
      at(1 / 60, 0.1, 49);
      expect(tc.hits, 1);
      // The sapling falls once and is ignored afterwards.
      at(1 / 60, 1, 59.5);
      expect(tc.hits, 2);
      expect(tc.fallen.containsKey('0_0/1'), isTrue);
      at(1, 2, 300);
      at(1, 3, 59.5);
      expect(tc.hits, 2);
      at(1, 62, 300);
      expect(tc.fallen.containsKey('0_0/1'), isFalse);
    });

    test('surfaces: nature.grip; forest grip and speed factor from flow.forest', () {
      final a = surfaceEffect(SurfaceName.asphalt, tuning);
      expect([a.grip, a.speed], [tuning.nature.grip.asphalt, 1]);
      expect(surfaceEffect(SurfaceName.sand, tuning).grip, tuning.nature.grip.sand);
      final f = surfaceEffect(SurfaceName.forest, tuning);
      expect([f.grip, f.speed], [tuning.flow.forest.grip, tuning.flow.forest.speedFactor]);
    });

    test('water fall: velocity runs out linearly over sink_s', () {
      final w = WaterFall()..start(10, 0);
      expect(w.step(0.6, 1.2), isFalse);
      expect(w.velocity(1.2).$1, closeTo(5, 1e-9));
      expect(w.step(0.6, 1.2), isTrue);
    });
  });

  group('nature and forest scenarios on the synthetic track (scenarios/nature, scenarios/flow, ±5 %)', () {
    final results = <String, Map<String, double>>{};
    for (final id in setups.keys) {
      test(id, () async {
        final sc = jsonDecode(File('../../scenarios/$id.json').readAsStringSync()) as Map<String, Object?>;
        final inputs = (sc['inputs']! as List).cast<Map<String, Object?>>();
        final m = results[id] = await runScenario(id, inputs);
        // ignore: avoid_print
        if (Platform.environment['NATURE_RECORD'] != null) print('$id ${jsonEncode(m)}');
        // Acceptance (specs/nature.md, specs/flow.md "Scénáře").
        if (id == 'nature/water_fall') {
          expect(m['falls'], 1);
          expect(m['respawn_node'], 1);
          expect(m['sink_s'], closeTo(tuning.nature.waterFall.sinkS, 0.05));
          expect(m['rescues'], 0);
        } else if (id == 'flow/forest_200') {
          expect(m['min_speed_mps'], greaterThanOrEqualTo(th.minSpeedMps));
          expect(m['time_200_s'], greaterThan(0));
          expect(m['rescues'], 0);
        } else if (id == 'flow/tree_head_on') {
          expect(m['speed_after_mps'], inInclusiveRange(15 * 0.95, 15 * 1.05));
          expect(m['passed'], 1);
          expect(m['min_trunk_dist_m'], greaterThan(tuning.nature.trunkRadiusM));
        } else if (id == 'nature/parkland_trees') {
          expect(m['tree_hits'], greaterThan(0));
          expect(m['rescues'], 0);
        }
        // Recorded values (client W): within the scenario's tolerance (relative, P1 ±5 %).
        for (final MapEntry(:key, :value) in (sc['expect']! as Map<String, Object?>).entries) {
          final e = value! as Map<String, Object?>;
          final want = e['value'] as num?;
          if (want == null) continue;
          final tol = (e['tol']! as num).toDouble();
          expect(m[key], isNotNull, reason: key);
          expect((m[key]! - want).abs(), lessThanOrEqualTo(want.abs() * tol + 1e-9), reason: '$key ${m[key]} vs $want');
        }
      });
    }

    test('brake distance: grass and sand longer than asphalt', () {
      final a = results['nature/brake_asphalt']?['brake_m'] ?? 0;
      expect(results['nature/brake_grass']!['brake_m'], greaterThan(a));
      expect(results['nature/brake_sand']!['brake_m'], greaterThan(results['nature/brake_grass']!['brake_m']!));
    });
  });

  group('drive world wiring', () {
    test('addChunk fills city.nature, removeChunk empties it; asphalt off the green', () async {
      final city = await trackCity();
      final d = DriveWorld(city: city, spec: sedan, tuning: tuning);
      final chunks = natureChunks([grass(pb.Surface.SURFACE_SAND, pb.GreenClass.GREEN_SAND)], const [(x: 10, y: 100, size: 0)]);
      for (final c in chunks) {
        d.addChunk(c);
      }
      expect(city.nature.surfaceAt(0, 100), SurfaceName.sand);
      expect(city.nature.treesNear(10, 100, 1, []).single.key, '0_0/0');
      final t = city.nature.treesNear(10, 100, 1, []).single;
      expect(d.treeFallen(t), isFalse);
      d.spawn(0, 100, 0);
      d.car.body.linearVelocity = Vector2(10, 0);
      for (var i = 0; i < 180 && !d.treeFallen(t); i++) {
        d.update(1 / tuning.drive.stepHz);
      }
      expect(d.treeFallen(t), isTrue);
      expect(d.surface, SurfaceName.sand);
      for (final c in chunks) {
        d.removeChunk(c);
      }
      expect(city.nature.isEmpty, isTrue);
      d.dispose();
    });
  });
}
