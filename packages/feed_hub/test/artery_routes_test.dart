import 'dart:io';
import 'dart:math' as math;

import 'package:drive_core/drive_core.dart';
import 'package:feed_hub/feed_hub.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:world_engine/core.dart';

/// The faster and the shorter route (specs/artery.md v2); same graph as web/test/arteryTraffic.test.ts.
final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

/// Node 0 and 1 are 2 km apart: straight by a street, or round by a fast road (3 km).
pb.Graph graph(bool artery) {
  const n = [(0, 0), (20000, 0), (0, 5000), (20000, 5000)];
  pb.Edge e(int from, int to, {bool art = false}) => pb.Edge(
    from: from,
    to: to,
    points: [n[from].$1, n[from].$2, n[to].$1, n[to].$2],
    class_4: art ? pb.RoadClass.TRUNK : pb.RoadClass.PRIMARY,
    name: 0,
    lanes: 4,
    kept: true,
    widthM: 30,
    artery: art && artery,
  );
  return pb.Graph(
    nodes: [for (final (x, y) in n) pb.Node(x: x, y: y)],
    edges: [e(0, 1), e(0, 2, art: true), e(2, 3, art: true), e(3, 1, art: true)],
    names: [''],
  );
}

void main() {
  Navigator nav(RoadGraph g, pb.Graph p, {required bool artery}) => Navigator(
    g,
    RouteGraph.fromPb(p, tuning.route.classCost, arteryCost: tuning.route.fast.arteryCost),
    tuning.route,
    tuning.nav,
    short: artery ? RouteGraph.fromPb(p, [for (final _ in tuning.route.classCost) tuning.route.fast.shortCost]) : null,
  );
  const target = NavTarget(id: 't', name: 't', edge: 3, parkX: 20000, parkY: 100);
  const down = -math.pi / 2;

  test('the faster one takes the fast road, the shorter one the street, both with minutes', () {
    final p = graph(true), g = RoadGraph.fromPb(p), v = nav(g, p, artery: true);
    final hit = g.project(g.edges[1], 0, 0, 60);
    v.start(target, 0, 60, down, hit);
    final fast = v.remaining, c = v.choices(0, 60, down, hit)!;
    expect(c.fast, lessThan(c.short));
    v.setShorter(true, 0, 60, down, hit);
    expect(v.remaining, lessThan(fast));
  });

  test('without fast roads there is nothing to choose', () {
    final p = graph(false), g = RoadGraph.fromPb(p), v = nav(g, p, artery: false);
    final hit = g.project(g.edges[1], 0, 0, 60);
    v.start(target, 0, 60, down, hit);
    expect(v.choices(0, 60, down, hit), isNull);
  });
}
