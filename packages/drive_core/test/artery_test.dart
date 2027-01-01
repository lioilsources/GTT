import 'dart:io';

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:world_engine/core.dart';

/// Fast roads (specs/artery.md); same numbers as web/test/arteries.test.ts.
final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
final cars = [
  for (final f in Directory('../../content/cars').listSync().whereType<File>())
    if (f.path.endsWith('.json')) parseCarSpec(f.readAsStringSync()),
];

/// Speed after 60 s straight ahead, km/h.
double settle(CarSpec spec, double mix, {required bool boost}) {
  final w = World(gravity: Vector2.zero()), t = tuning.drive, dt = 1 / t.stepHz;
  final c = Car(w, spec, t, x: 0, y: 0, heading: 0, scale: tuning.carScale)..arteryMix = mix;
  final input = ControlInput()..boost = boost;
  for (var i = 0; i < 60 * t.stepHz; i++) {
    c.drive(input, dt, cruise: mix > 0 ? t.artery.cruiseMps : tuning.speedMps.cruise, top: tuning.speedMps.topDefault);
    w.step(dt, subStepCount: t.substeps);
  }
  final v = c.speed * 3.6;
  w.destroy();
  return v;
}

/// A straight kept street along x = 0..600 and a fast road beside it at y = 10.
RoadGraph twoRoads() {
  pb.Edge edge(int from, int to, int y, {bool artery = false}) => pb.Edge(
    from: from,
    to: to,
    points: [0, y, 3000, y, 6000, y],
    class_4: artery ? pb.RoadClass.TRUNK : pb.RoadClass.TERTIARY,
    name: 0,
    lanes: 2,
    kept: true,
    widthM: 24,
    artery: artery,
  );
  return RoadGraph.fromPb(pb.Graph(
    nodes: [pb.Node(x: 0, y: 0), pb.Node(x: 6000, y: 0), pb.Node(x: 0, y: 100), pb.Node(x: 6000, y: 100)],
    edges: [edge(0, 1, 0), edge(2, 3, 100, artery: true)],
    names: [''],
  ));
}

void main() {
  setUpAll(() async => initializeForge2D());

  test('100 km/h without boost', () {
    expect(settle(cars.firstWhere((c) => c.id == 'sedan_regent'), 1, boost: false), inInclusiveRange(96, 104));
  });

  test('the fastest car reaches 220 km/h with boost, every car is faster than in the city', () {
    var best = 0.0;
    for (final c in cars) {
      final city = settle(c, 0, boost: true), artery = settle(c, 1, boost: true);
      expect(artery, greaterThan(city), reason: c.id);
      if (artery > best) best = artery;
    }
    expect(best, inInclusiveRange(215, 222));
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('no street furniture on a fast road, not even from the street beside it', () {
    final g = twoRoads();
    var n = 0;
    for (var cx = 0; cx < 3; cx++) {
      for (var cy = -1; cy <= 0; cy++) {
        for (final p in generateProps(g, cx, cy, tuning).props) {
          n++;
          expect(p.y, lessThan(10 - 12), reason: 'the corridor of the fast road starts at y = -2');
        }
      }
    }
    expect(n, greaterThan(0));
  });

  test('edgesIn gives every edge with a segment in the chunk', () {
    final g = twoRoads();
    expect(g.edgesIn(0, 0, 256), [0, 1]);
    expect(g.edgesIn(2, 0, 256), [0, 1]);
    expect(g.edgesIn(5, 0, 256), isEmpty);
  });

  test('v2: no lights at a fast road, the passing lane of a one-way one stays free', () {
    pb.Edge e(int from, int to, List<int> pts, {bool artery = false, int oneway = 0}) => pb.Edge(
      from: from,
      to: to,
      points: pts,
      class_4: pb.RoadClass.PRIMARY,
      name: 0,
      lanes: 4,
      oneway: oneway,
      kept: true,
      widthM: 30,
      artery: artery,
    );
    RoadGraph cross(bool artery) => RoadGraph.fromPb(pb.Graph(
      nodes: [pb.Node(), pb.Node(x: 2000), pb.Node(x: -2000), pb.Node(y: 2000), pb.Node(y: -2000)],
      edges: [
        e(0, 1, [0, 0, 2000, 0], artery: artery, oneway: 1),
        e(2, 0, [-2000, 0, 0, 0], artery: artery, oneway: 1),
        e(0, 3, [0, 0, 0, 2000]),
        e(0, 4, [0, 0, 0, -2000]),
      ],
      names: [''],
    ));
    expect(buildSignals(cross(false), tuning, leftHand: false).nodes, [0]);
    expect(buildSignals(cross(true), tuning, leftHand: false).nodes, isEmpty);
    expect(trafficLanes(cross(true).edges[0], tuning), trafficLanes(cross(false).edges[0], tuning) - 1);
    expect(trafficLanes(cross(true).edges[2], tuning), lanesPerDir(cross(true).edges[2], tuning));
  });
}
