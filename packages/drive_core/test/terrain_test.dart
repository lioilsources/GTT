import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show Vector2;
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:world_engine/core.dart';

/// specs/terrain.md (F-070): the pure jump model, the slope helpers and the synthetic track
/// scenarios of scenarios/terrain (the same track, starts and metrics as
/// web/test/terrainScenarios.test.ts).

final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
final sedan = parseCarSpec(File('../../content/cars/sedan_regent.json').readAsStringSync());
TuningSlopePhysics get sp => tuning.slopePhysics;

/// The pure jump model over a ground profile at constant horizontal speed (no drag).
({double air, double dist, double? landing, double maxGap}) fly(
  double v,
  double Function(double x) g, {
  double x0 = -30,
  double s = 4,
}) {
  const dt = 1 / 60;
  final j = JumpState()..reset(g(x0));
  var x = x0, air = 0.0, maxGap = 0.0;
  double? landing;
  for (var i = 0; i < s * 60; i++) {
    x += v * dt;
    final l = j.step(g(x), dt, sp.gravity, sp.suspensionTravel);
    if (j.airborne) air += dt;
    maxGap = math.max(maxGap, j.gap);
    if (l != null && landing == null) landing = l;
  }
  return (air: air, dist: air * v, landing: landing, maxGap: maxGap);
}

double Function(double) crest(double up, double down) => (x) => x < 0 ? up * x : -down * x;

void near(double a, double b, [double tol = 0.02]) => expect((a - b).abs(), lessThanOrEqualTo(b.abs() * tol), reason: '$a vs $b');

// ---------- synthetic track (specs/terrain.md "Scénáře")

Uint8List _gz(List<int> b) => Uint8List.fromList(gzip.encode(b));

class _MemPack implements PackSource {
  _MemPack(this.files);
  final Map<String, Uint8List> files;
  @override
  Future<Uint8List> read(String path) async => files[path] ?? (throw StateError('no $path in the pack'));
}

/// A straight road along y = 0: node x positions with heights, layers per edge.
class Track {
  const Track(this.terrain, this.nodes, this.edges);
  final double Function(double x) terrain;
  final List<({double x, double z})> nodes;
  final List<({int lf, int lt, bool bridge})> edges;
}

pb.Graph graphOf(Track t) {
  final nodes = [for (final n in t.nodes) pb.Node(x: (n.x * 10).round(), y: 0, zDm: (n.z * 10).round())];
  final edges = <pb.Edge>[];
  for (var i = 0; i < t.edges.length; i++) {
    final e = t.edges[i];
    final a = t.nodes[i], b = t.nodes[i + 1];
    final k = math.max(1, ((b.x - a.x) / 16).ceil());
    final points = <int>[], zDm = <int>[];
    for (var s = 0; s <= k; s++) {
      points.addAll([((a.x + (b.x - a.x) * s / k) * 10).round(), 0]);
      zDm.add(((a.z + (b.z - a.z) * s / k) * 10).round());
    }
    edges.add(
      pb.Edge(
        from: i,
        to: i + 1,
        points: points,
        zDm: zDm,
        class_4: pb.RoadClass.PRIMARY,
        lanes: 2,
        oneway: 0,
        kept: true,
        widthM: 20,
        layerFrom: e.lf,
        layerTo: e.lt,
        bridge: e.bridge,
      ),
    );
  }
  return pb.Graph(names: [''], nodes: nodes, edges: edges);
}

Future<City> trackCity(Track t) => City.load(
  _MemPack({
    'manifest.pb': _gz(
      pb.Manifest(
        formatVersion: 1,
        cityId: 'test',
        chunkM: 256,
        driveSide: 'right',
        units: 'metric',
        terrainVersion: 1,
        z0M: 0,
        exaggeration: 1,
        terrainGridM: 8,
        start: pb.Spawn(x: 0, y: 0, headingRad: 0),
      ).writeToBuffer(),
    ),
    'graph.pb': _gz(graphOf(t).writeToBuffer()),
    'landmarks.pb': _gz(pb.Landmarks().writeToBuffer()),
    'spots.pb': _gz(pb.Spots().writeToBuffer()),
  }),
);

/// A ground road on a profile: nodes every 64 m from −512 to 512 m, all on layer 0.
Track ground(double Function(double) z) {
  final xs = [for (var x = -512; x <= 512; x += 64) x.toDouble()];
  return Track(z, [for (final x in xs) (x: x, z: z(x))], [for (var i = 1; i < xs.length; i++) (lf: 0, lt: 0, bridge: false)]);
}

final bridgeTrack = Track(
  (_) => 0,
  const [(x: -400, z: 0), (x: -100, z: 0), (x: 0, z: 7), (x: 100, z: 7), (x: 200, z: 0), (x: 500, z: 0)],
  const [
    (lf: 0, lt: 0, bridge: false),
    (lf: 0, lt: 1, bridge: true),
    (lf: 1, lt: 1, bridge: true),
    (lf: 1, lt: 0, bridge: true),
    (lf: 0, lt: 0, bridge: false),
  ],
);

final setups = <String, ({Track track, double x, double v, double s})>{
  // From rest the car would hold (below stop_speed without throttle): it starts at stop_speed.
  'downhill_coast': (track: ground((x) => -0.1 * x), x: -100, v: 0.5, s: 40),
  'uphill_launch': (track: ground((x) => 0.15 * x), x: -100, v: 0, s: 30),
  'jump_30_15': (track: ground(crest(0.15, 0.15)), x: -2, v: 30.3, s: 3),
  'jump_40_20': (track: ground(crest(0.2, 0.2)), x: -2, v: 40.4, s: 3),
  'hold_20': (track: ground((x) => 0.2 * x), x: 0, v: 0, s: 5),
  // Rio's steep streets (plans/M10_RIO.md point 11): the alley ceiling of terrain.max_grade.
  'climb_33': (track: ground((x) => 0.33 * x), x: -150, v: 0, s: 20),
  'hold_33': (track: ground((x) => 0.33 * x), x: 0, v: 0, s: 5),
  'bridge_7': (track: bridgeTrack, x: -300, v: tuning.speedMps.cruise, s: 50),
};

double round3(double v) => (v * 1000).round() / 1000;

Future<Map<String, double>> runScenario(String name, List<Map<String, Object?>> inputs) async {
  final st = setups[name]!;
  final city = await trackCity(st.track);
  final d = DriveWorld(city: city, spec: sedan, tuning: tuning);
  const n = terrainN;
  final cm = city.chunkM, step = cm / (n - 1);
  for (var cx = -3; cx <= 2; cx++) {
    for (var cy = -1; cy <= 0; cy++) {
      final h = Float32List(n * n);
      for (var j = 0; j < n; j++) {
        for (var i = 0; i < n; i++) {
          h[j * n + i] = st.track.terrain(cx * cm + i * step);
        }
      }
      d.addChunk(ChunkData(cx, cy, const [], const [], const [], h));
    }
  }
  d.props.clear(); // the track has no street furniture
  d.traffic?.solid = false;
  d.traffic?.cars.clear();
  d.spawn(st.x, 0, 0);
  d.car.body.linearVelocity = Vector2(st.v, 0);
  final dt = 1 / tuning.drive.stepHz;
  final m = <String, double>{};
  var k = 0, airS = 0.0, airM = 0.0, takeoff = -1.0, t20 = -1.0, t10 = -1.0, maxGap = 0.0;
  final marks = name == 'bridge_7' ? const [-100, 0, 100, 200, 300] : const <int>[];
  final seen = <int>{};
  final steps = (st.s / dt).round();
  num inp(String key) => (inputs[k][key] as num?) ?? 0;
  for (var i = 0; i < steps; i++) {
    while (k + 1 < inputs.length && (inputs[k + 1]['t'] as num) <= d.time + 1e-9) {
      k++;
    }
    d.input
      ..reset()
      ..throttle = inp('throttle').toDouble()
      ..steer = inp('steer').toDouble()
      ..brake = inp('brake').toDouble()
      ..boost = inp('boost') > 0
      ..coast = inp('coast') > 0;
    final px = d.car.x, py = d.car.y;
    final wasAir = d.jump.airborne;
    d.update(dt);
    if (d.jump.airborne) {
      if (!wasAir && takeoff < 0) takeoff = d.car.speed;
      airS += dt;
      airM += math.sqrt((d.car.x - px) * (d.car.x - px) + (d.car.y - py) * (d.car.y - py));
    }
    maxGap = math.max(maxGap, d.jump.gap);
    if (t20 < 0 && d.car.speed >= 20) t20 = d.time;
    if (t10 < 0 && d.car.speed >= 10) t10 = d.time;
    for (final x in marks) {
      if (!seen.contains(x) && d.car.x >= x) {
        seen.add(x);
        m['v_at_${x < 0 ? 'm' : ''}${x.abs()}_mps'] = round3(d.car.speed);
      }
    }
    if (name == 'downhill_coast' && d.car.x >= st.x + 200) {
      m['end_speed_mps'] = round3(d.car.speed);
      m['time_s'] = round3(d.time);
      break;
    }
  }
  if (name == 'uphill_launch') m['t_20_mps_s'] = round3(t20);
  if (name.startsWith('jump_')) {
    m['takeoff_mps'] = round3(takeoff);
    m['air_s'] = round3(airS);
    m['air_m'] = round3(airM);
    m['landing_mps'] = round3(d.lastLanding);
    m['after_mps'] = round3(d.car.speed);
  }
  if (name == 'hold_20' || name == 'hold_33') {
    m['drift_m'] = round3(math.sqrt((d.car.x - st.x) * (d.car.x - st.x) + d.car.y * d.car.y));
  }
  if (name == 'climb_33') {
    m['t_10_mps_s'] = round3(t10);
    m['v_end_mps'] = round3(d.car.speed);
  }
  if (name == 'bridge_7') m['max_gap_m'] = round3(maxGap);
  d.dispose();
  return m;
}

void main() {
  setUpAll(initializeForge2D);

  group('jump model control table (specs/terrain.md "Kontrolní hodnoty", ±2 %)', () {
    test('uses the table tuning (gravity 20, suspension 0.5)', () {
      expect(sp.gravity, 20);
      expect(sp.suspensionTravel, 0.5);
    });
    test('30 m/s, 15 % / 15 %: 0.77 s, 23 m, landing 8.7 m/s', () {
      final r = fly(30, crest(0.15, 0.15));
      near(r.air, 0.77);
      near(r.dist, 23);
      near(r.landing!, 8.7);
    });
    test('40 m/s, 20 % / 20 %: 1.53 s, 61 m, landing 15.7 m/s (hard)', () {
      final r = fly(40, crest(0.2, 0.2));
      near(r.air, 1.53);
      near(r.dist, 61);
      near(r.landing!, 15.7);
      expect(r.landing!, greaterThan(sp.hardLanding));
    });
    test('15 m/s, 5 % / 5 %: no jump (gap 0.04 m)', () {
      final r = fly(15, crest(0.05, 0.05));
      expect(r.air, 0);
      expect(r.maxGap, lessThan(0.06));
      expect(r.maxGap, greaterThan(0.03));
    });
    test('30 m/s, 5 cm step down: no jump', () {
      expect(fly(30, (x) => x < 0 ? 0 : -0.05).air, 0);
    });
    test('30 m/s, waves ±0.3 m with a 19 m period: no jump', () {
      expect(fly(30, (x) => 0.3 * math.sin(2 * math.pi * x / 19), x0: 0, s: 6).air, 0);
    });
  });

  group('slope force and helpers (specs/terrain.md)', () {
    test('a = −g · scale · grad · k, grip factor k', () {
      final a = slopeAccel(0.1, 0, sp);
      expect(a.k, closeTo(1 / math.sqrt(1.01), 1e-12));
      expect(a.ax, closeTo(-sp.gravity * sp.slopeForceScale * 0.1 * a.k, 1e-12));
      expect(a.ay, 0);
    });
    test('shadow scale and the F projection (hill 30 m up at 100 m moves 13.6 m, H 250)', () {
      expect(shadowScale(0), 1);
      expect(shadowScale(4), 0.5);
      expect(100 * projectionScale(30, 250) - 100, closeTo(13.636, 0.01));
      expect(projectionScale(1000, 250), closeTo(5, 1e-9));
    });
    test('decodeTerrain: 33 × 33 int16 LE dm → m, wrong size = null', () {
      final b = ByteData(terrainN * terrainN * 2)..setInt16(2 * 34, -123, Endian.little);
      final h = decodeTerrain(b.buffer.asUint8List())!;
      expect(h[34], closeTo(-12.3, 1e-6));
      expect(decodeTerrain([1, 2, 3]), isNull);
    });
  });

  group('step between two ride surfaces (specs/terrain.md v8)', () {
    test('the car takes a small step with it and only the drawn height eases', () {
      for (final d in [1.9, -1.9]) {
        final j = JumpState()..reset(10);
        j.rebase(10 + d, 2.5);
        expect(j.shownZ, closeTo(10, 1e-9));
        j.step(10 + d, 1 / 60, 20, 0.5);
        expect(j.airborne, isFalse);
        expect(j.z, closeTo(10 + d, 1e-6));
        var last = j.shownZ, most = 0.0;
        for (var i = 0; i < 120; i++) {
          j.ease(1 / 60, 0.3);
          most = math.max(most, (j.shownZ - last).abs());
          last = j.shownZ;
        }
        expect(most, lessThan(0.15));
        expect(j.shownZ, closeTo(10 + d, 1e-9));
      }
    });
    test('a higher step is a real drop', () {
      final j = JumpState()..reset(10);
      j.rebase(6, 2.5);
      j.step(6, 1 / 60, 20, 0.5);
      expect(j.airborne, isTrue);
      expect(j.lift, 0);
    });
    test('a higher step up eases too, a car never falls upwards (v10)', () {
      final j = JumpState()..reset(10);
      j.rebase(12.8, 2.5);
      expect(j.shownZ, closeTo(10, 1e-9));
      j.step(12.8, 1 / 60, 20, 0.5);
      expect(j.airborne, isFalse);
    });
  });

  test('a ground road above the terrain carries the car from half a metre, one under it from the clearance (v10)', () {
    bool rides(double dz, [bool on = false]) => leavesTerrain(dz, on, 0.5, 2);
    expect([rides(0.4), rides(0.6), rides(1.9)], [false, true, true]);
    expect([rides(0.3, true), rides(0.2, true)], [true, false]); // no flicker at the limit
    expect([rides(-1.9), rides(-2.1)], [false, true]);
  });

  test('a road height moving faster than a road can climb is a jump of the projection (v10)', () {
    expect(axisJumps(0.05, 0.25, 0.5), isFalse); // 20 % at 15 m/s
    expect([axisJumps(0.2, 0.25, 0.5), axisJumps(-3, 0.25, 0.5)], [true, true]);
  });

  group('structure layer (specs/terrain.md v3 "Konstrukce")', () {
    RoadEdge edge({bool bridge = true, bool tunnel = false, int lf = 0, int lt = 0}) => RoadEdge(
      index: 0,
      from: 0,
      to: 1,
      pts: Float32List.fromList([0, 0, 100, 0]),
      roadClass: pb.RoadClass.PRIMARY,
      name: '',
      lanes: 2,
      oneway: 0,
      layerFrom: lf,
      layerTo: lt,
      bridge: bridge,
      tunnel: tunnel,
      kept: true,
      width: 20,
      z: Float32List.fromList([0, 10]),
    );
    test('a deck above the terrain is +1 only for a car at its height', () {
      final e = edge();
      expect(structureLayer(e, 0, 2, 1, 8, 0, 8, 2.5), 1);
      expect(structureLayer(e, 0, 2, 1, 8, 0, 0, 2.5), 0, reason: 'a car on the road under the deck');
      expect(structureLayer(e, 0, 30, 1, 8, 0, 8, 2.5), 0, reason: 'beside the deck');
      expect(structureLayer(edge(bridge: false), 0, 2, 1, 8, 0, 8, 2.5), 0, reason: 'a ground road');
    });
    test('a shallow tunnel holds the car between its walls (v8)', () {
      final e = edge(bridge: false, tunnel: true);
      bool holds(double along, double dist, {bool was = false, double car = 5}) =>
          tunnelHolds(e, along, dist, 2, 4, was, 5, 5.5, car, 2);
      expect(holds(3, 0), isFalse, reason: 'at the mouth');
      expect(holds(5, 0), isTrue);
      expect(holds(98, 0), isFalse, reason: 'entered beside the far mouth');
      expect(holds(98, 0, was: true), isTrue, reason: 'held to the end');
      expect(holds(50, 11), isFalse, reason: 'beside the road');
      expect(holds(50, 0, car: 1), isFalse, reason: 'on a road under it');
      expect(tunnelHolds(edge(), 50, 0, 2, 4, false, 5, 5.5, 5, 2), isFalse, reason: 'a bridge');
    });
    test('flat pack: the layer-0 half of a ramp only when linked', () {
      final e = edge(lt: 1);
      expect(flatStructureLayer(e, 0, 2, 1, true), 1);
      expect(flatStructureLayer(e, 0, 2, 1, false), 0);
    });
  });

  group('terrain scenarios on the synthetic track (scenarios/terrain, ±5 %)', () {
    for (final name in setups.keys) {
      test(name, () async {
        final sc = jsonDecode(File('../../scenarios/terrain/$name.json').readAsStringSync()) as Map<String, Object?>;
        final inputs = [for (final i in sc['inputs'] as List) (i as Map).cast<String, Object?>()];
        final m = await runScenario(name, inputs);
        void tol(String k, double b, double t) =>
            expect((m[k]! - b).abs(), lessThanOrEqualTo(b * t), reason: '$k ${m[k]} vs $b');
        if (name == 'jump_30_15') {
          tol('air_s', 0.77, 0.06);
          tol('air_m', 23, 0.12);
          tol('landing_mps', 8.7, 0.06);
        } else if (name == 'jump_40_20') {
          tol('air_s', 1.53, 0.06);
          tol('air_m', 61, 0.12);
          tol('landing_mps', 15.7, 0.06);
          expect(m['after_mps'], lessThan(m['takeoff_mps']! * 0.85));
        } else if (name == 'hold_20' || name == 'hold_33') {
          expect(m['drift_m'], lessThanOrEqualTo(0.05));
        } else if (name == 'bridge_7') {
          expect(m['max_gap_m'], lessThan(sp.suspensionTravel));
        }
        final expectMap = (sc['expect'] as Map).cast<String, Object?>();
        for (final e in expectMap.entries) {
          final spec = (e.value as Map).cast<String, Object?>();
          final v = (spec['value'] as num?)?.toDouble();
          if (v == null) continue;
          final t = (spec['tol'] as num).toDouble();
          expect(m[e.key], isNotNull, reason: e.key);
          expect((m[e.key]! - v).abs(), lessThanOrEqualTo(v.abs() * t + (v == 0 ? t : 1e-9)), reason: '${e.key}: ${m[e.key]} vs $v');
        }
      });
    }
  });
}
