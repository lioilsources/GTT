import 'dart:io';
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:world_engine/core.dart';

/// Race driver bodies of a derby race (specs/raceworld.md "Derby sám") and the damaged top speed.

final _src = File('../../content/tuning.yaml').readAsStringSync();
CarSpec spec() => parseCarSpec(File('../../content/cars/m0_coupe.json').readAsStringSync());

/// A small target so one straight road can hold it; wanted cap 3.
Tuning tuning() => Tuning.fromYaml(_src)
  ..traffic.density = 0.2
  ..police.maxLevel = 3;

Uint8List _gz(List<int> b) => Uint8List.fromList(gzip.encode(b));

class _MemPack implements PackSource {
  _MemPack(this.files);
  final Map<String, Uint8List> files;
  @override
  Future<Uint8List> read(String path) async => files[path] ?? (throw StateError('no $path in the pack'));
}

/// A straight two-way road along x from 0 to 2000 m and a tram track 60 m north of it;
/// the player stands at (1000, 0).
Map<String, Uint8List> pack() => {
  'manifest.pb': _gz(
    pb.Manifest(
      formatVersion: 1,
      cityId: 'test',
      driveSide: 'right',
      units: 'metric',
      chunkM: 256,
      start: pb.Spawn(x: 10000, y: 0),
    ).writeToBuffer(),
  ),
  'graph.pb': _gz(
    pb.Graph(
      names: [''],
      nodes: [pb.Node(x: 0, y: 0), pb.Node(x: 20000, y: 0)],
      edges: [
        pb.Edge(
          from: 0,
          to: 1,
          points: [0, 0, 20000, 0],
          class_4: pb.RoadClass.PRIMARY,
          lanes: 2,
          kept: true,
          widthM: 26,
        ),
      ],
    ).writeToBuffer(),
  ),
  'trams.pb': _gz(
    pb.TramGraph(
      nodes: [pb.Node(x: 0, y: 600), pb.Node(x: 20000, y: 600)],
      edges: [
        pb.TramEdge(from: 0, to: 1, points: [0, 600, 20000, 600]),
      ],
    ).writeToBuffer(),
  ),
  'landmarks.pb': _gz(pb.Landmarks().writeToBuffer()),
  'spots.pb': _gz(pb.Spots().writeToBuffer()),
};

void main() {
  late City city;
  setUpAll(() async {
    await initializeForge2D();
    city = await City.load(_MemPack(pack()));
  });

  Tuning quiet() => tuning()
    ..traffic.density = 0
    ..trams.enabled = false;

  test('a solid driver stops the player and reports one hit with the player as attacker', () {
    final t = quiet();
    final d = DriveWorld(city: city, spec: spec(), tuning: t)..spawn(1000, 0, 0);
    final b = RaceBodies(d, halfLength: 2.3, halfWidth: 1);
    b.set(0, 1030, 0, 0, 0, 0, solid: true);
    final hits = <RaceTouch>[];
    for (var i = 0; i < 240; i++) {
      d.input
        ..reset()
        ..boost = true;
      d.update(1 / 60);
      hits.addAll(b.drain());
    }
    expect(d.car.x, lessThan(1030 - 2.3));
    expect(hits, isNotEmpty);
    expect(hits.first.k, 0);
    expect(hits.first.attacker, isTrue);
    expect(hits.first.dv, greaterThan(0));
    // One contact counts once while it lasts.
    expect(hits.length, lessThan(6));
    b.dispose();
    expect(b.count, 0);
    expect(d.onTramTouch, isNull);
  });

  test('a driver without a mask is a ghost', () {
    final t = quiet();
    final d = DriveWorld(city: city, spec: spec(), tuning: t)..spawn(1000, 0, 0);
    final b = RaceBodies(d, halfLength: 2.3, halfWidth: 1);
    b.set(0, 1030, 0, 0, 0, 0, solid: false);
    for (var i = 0; i < 240; i++) {
      d.input
        ..reset()
        ..boost = true;
      d.update(1 / 60);
    }
    expect(d.car.x, greaterThan(1035));
    expect(b.drain(), isEmpty);
    b.dispose();
  });

  test('topScale caps the top speed', () {
    double top(double scale) {
      final d = DriveWorld(city: city, spec: spec(), tuning: quiet())..spawn(100, 0, 0);
      for (var i = 0; i < 60 * 25; i++) {
        d.car.topScale = scale;
        d.input
          ..reset()
          ..boost = true;
        d.update(1 / 60);
      }
      return d.car.speed;
    }

    final full = top(1), slow = top(0.5);
    expect(slow, lessThan(full * 0.6));
    expect(slow, greaterThan(full * 0.4));
  });
}
