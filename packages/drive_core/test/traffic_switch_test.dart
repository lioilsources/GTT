import 'dart:io';
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:world_engine/core.dart';

/// Traffic switch (specs/traffic.md v8, trams v7, police v2, roadblock v2).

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
  group('trafficLive', () {
    test('truth table: a race closes the track, bench and demo ignore the setting', () {
      for (final u in [false, true]) {
        for (final s in [false, true]) {
          for (final i in [false, true]) {
            expect(
              trafficLive(userOn: u, suppressed: s, ignoreUser: i),
              !s && (u || i),
              reason: '$u $s $i',
            );
          }
        }
      }
    });

    test('TrafficSwitch calls its listeners only when live changes', () {
      final sw = TrafficSwitch();
      final seen = <bool>[];
      sw.listeners.add(seen.add);
      expect(sw.live, isTrue);
      sw.userOn = false;
      sw.ignoreUser = true; // bench: back on
      sw.suppressed = true; // race: off whatever the rest
      sw.userOn = true; // still suppressed, no call
      sw.suppressed = false;
      expect(seen, [false, true, false, true]);
      expect(sw.live, isTrue);
    });
  });

  group('switch in the game', () {
    late City city;
    setUpAll(() async {
      await initializeForge2D();
      city = await City.load(_MemPack(pack()));
    });

    test('off: no cars, trams, patrols or wanted level after off_clear_s; on: as before', () {
      final t = tuning();
      final d = DriveWorld(city: city, spec: spec(), tuning: t);
      d.spawn(1000, 0, 0);
      final p = Police(d, t);
      final sw = TrafficSwitch();
      sw.listeners.add((live) {
        d.traffic?.live = live;
        d.trams?.live = live;
        p.live = live;
      });
      var hold = 0;
      void run(double s) {
        for (var i = 0; i < (s * 60).round(); i++) {
          if (hold > 0) {
            p.state
              ..level = hold
              ..unseen = 0;
          }
          d.input
            ..reset()
            ..handbrake = true;
          d.update(1 / 60);
          p.update(1 / 60);
        }
      }

      int patrols() => d.traffic!.cars.where((c) => c.police).length;
      final tr = d.traffic!, trams = d.trams!;
      expect(tr.target, greaterThan(0));
      hold = 2;
      run(8);
      expect(tr.cars.length, tr.target);
      expect(trams.trams, isNotEmpty);
      expect(patrols(), greaterThan(0));
      expect(p.wantedLevel, 2);

      final changes = <WantedChange>[];
      var fined = 0;
      p.onWantedChanged.add(changes.add);
      p.onFined.add((_) => fined++);
      hold = 0;
      sw.userOn = false;
      expect(p.wantedLevel, 0);
      expect(changes.single, (level: 0, prev: 2, reason: 'escape'));
      expect(fined, 0);
      expect(tr.target, 0);
      expect(tr.addCar(0, 1, 500, 0), isNull);
      expect(trams.addTram(0, 1, 500), isNull);
      run(t.traffic.offClearS + 0.1);
      expect(tr.cars, isEmpty);
      expect(trams.trams, isEmpty);
      expect(patrols(), 0);
      // Offences do not count while off; the rules do not tick.
      p.offence('crash');
      p.offence('theft');
      run(3);
      expect(p.wantedLevel, 0);
      expect(p.state.offences, 0);
      expect(tr.cars, isEmpty);

      sw.userOn = true;
      // Back on: no fill in the shot, the ring refills.
      d.update(1 / 60);
      for (final c in tr.cars) {
        expect((c.x - d.car.x).abs(), greaterThanOrEqualTo(t.traffic.spawnMinM - 30));
      }
      hold = 1;
      run(10);
      expect(tr.cars.length, tr.target);
      expect(trams.trams, isNotEmpty);
      expect(patrols(), greaterThan(0));
      expect(p.wantedLevel, 1);
      p.dispose();
      d.dispose();
    });

    test('a standing roadblock vanishes at once when the switch goes off', () {
      final t = tuning()
        ..traffic.initialTries = 0
        ..traffic.spawnTries = 0
        ..trams.maxTrams = 0
        ..police.patrols = [0, 0, 0, 0];
      final d = DriveWorld(city: city, spec: spec(), tuning: t);
      d.spawn(400, 0, 0);
      final p = Police(d, t);
      for (var i = 0; i < 30; i++) {
        p.state
          ..level = 3
          ..unseen = 0;
        d.input
          ..reset()
          ..handbrake = true;
        d.update(1 / 60);
        p.update(1 / 60);
      }
      expect(p.roadblock, hasLength(2));
      d.traffic!.live = false;
      p.live = false;
      expect(p.roadblock, isEmpty);
      expect(d.traffic!.cars, isEmpty);
      p.dispose();
      d.dispose();
    });
  });
}
