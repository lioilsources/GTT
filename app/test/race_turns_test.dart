import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_loop/game_loop.dart';
import 'package:metropole/race/race_turns.dart';
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';
import 'package:world_engine/core.dart';

/// specs/raceworld.md v5 "Odbočky" (F-236) and specs/traffic.md v10 heights by pose (F-237); the same
/// expectations as web/test/raceTurns.test.ts. `TURNS_W=<file>` compares every track with the dump of
/// the web test (TURNS_DUMP).
class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

final _tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
final _rt = _tuning.race;
bool _has(String c) => File('../build/packs/$c/races.pb').existsSync();

Future<City> _city(String c) => City.load(_FilePack('../build/packs/$c/'));

List<RaceTrackDef> _tracks(String c) {
  final races = pb.Races.fromBuffer(gzip.decode(File('../build/packs/$c/races.pb').readAsBytesSync()));
  return [
    for (final (i, r) in races.items.indexed)
      raceTrackDef(
        id: r.id,
        kind: r.kind,
        index: i,
        fp: r.fp,
        laps: r.laps,
        lengthDm: r.lengthDm,
        points: r.points,
        layers: r.layers,
        cpsDm: [for (final k in r.checkpoints) k.sDm],
        grid: const [],
        staging: null,
        rt: _rt,
      ),
  ];
}

RaceTurn _turn(double s, TurnDir dir, [double? end]) => RaceTurn(s, end ?? s, 0, dir, const []);

void main() {
  test('the arrow: nearest junction that is not straight, within reach, before the finish', () {
    final ts = [_turn(50, TurnDir.left), _turn(300, TurnDir.straight), _turn(400, TurnDir.right)];
    expect(nextTurn(ts, 1000, 260, 200, 1e6), (dir: TurnDir.right, dist: 140));
    expect(nextTurn(ts, 1000, 100, 200, 1e6), (dir: TurnDir.straight, dist: null));
    expect(nextTurn(ts, 1000, 950, 200, 1e6), (dir: TurnDir.left, dist: 100));
    expect(nextTurn([_turn(100, TurnDir.left, 130)], 1000, 120, 200, 1e6), (dir: TurnDir.left, dist: 0));
    expect(nextTurn([_turn(50, TurnDir.left)], 1000, 950, 200, 50), (dir: TurnDir.straight, dist: null));
  });

  test('the way to the finish on both sides of the start line', () {
    expect(trackLeft(2, 0, 1, 990, 1000), 2010);
    expect(trackLeft(2, 0, 1, 10, 1000), 1990);
    expect(trackLeft(2, 1, 0, 900, 1000), 100);
    expect(trackLeft(2, 1, 0, 5, 1000), 0);
  });

  test('nyc_midtown: the four corners of the block are right turns', () async {
    final g = (await _city('nyc')).graph;
    final ts = raceTurns(_tracks('nyc').first.geom, g, _rt).where((u) => u.dir != TurnDir.straight);
    expect(
      [for (final u in ts) (u.dir, u.s.round())],
      [(TurnDir.right, 0), (TurnDir.right, 644), (TurnDir.right, 1421), (TurnDir.right, 2064)],
    );
  }, skip: _has('nyc') ? null : 'no nyc races.pb');

  final dump = Platform.environment['TURNS_W'];
  test('every track has the junctions and barriers of client W', () async {
    final w = jsonDecode(File(dump!).readAsStringSync()) as Map<String, dynamic>;
    final diff = <String>[];
    var n = 0;
    for (final d in Directory('../build/packs').listSync().whereType<Directory>()) {
      final c = d.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
      if (!_has(c)) continue;
      final g = (await _city(c)).graph;
      for (final tr in _tracks(c)) {
        final ts = raceTurns(tr.geom, g, _rt), ws = w[tr.id] as List;
        n++;
        if (ts.length != ws.length) {
          diff.add('${tr.id}: ${ts.length} != ${ws.length}');
          continue;
        }
        for (final (i, u) in ts.indexed) {
          final [String dir, num s, List ex] = ws[i] as List;
          if (u.dir.name != dir || (u.s * 10 - s).abs() > 2 || u.exits.length != ex.length) {
            diff.add('${tr.id} #$i ${u.dir.name} ${u.s} ${u.exits.length} != $dir $s ${ex.length}');
          } else if (u.exits.indexed.any(
            (e) => (e.$2.x * 10 - (ex[e.$1] as List)[0]).abs() > 2 || (e.$2.y * 10 - (ex[e.$1] as List)[1]).abs() > 2,
          )) {
            diff.add('${tr.id} #$i barriers moved');
          }
        }
      }
    }
    expect(n, w.length);
    expect(diff, isEmpty);
  }, skip: dump == null ? 'set TURNS_W' : null);

  test('mumbai: a vehicle known by its pose stands on its layer-0 structure', () async {
    final city = await _city('mumbai');
    var n = 0, off = 0;
    for (final e in city.graph.edges) {
      if (!e.bridge || e.z == null || e.length < 10) continue;
      for (var d = 5.0; d < e.length; d += 10) {
        if (e.layerAt(d / e.length) != 0) continue;
        var i = 0;
        while (i < e.pointCount - 2 && e.cum[i + 1] < d) {
          i++;
        }
        final f = (d - e.cum[i]) / (e.cum[i + 1] - e.cum[i]);
        final dx = e.pts[2 * i + 2] - e.pts[2 * i], dy = e.pts[2 * i + 3] - e.pts[2 * i + 1];
        final z = city.terrain.vehicleZ(e.pts[2 * i] + dx * f, e.pts[2 * i + 1] + dy * f, math.atan2(dy, dx), 0);
        n++;
        if ((z - e.zAt(d)).abs() > 0.3) off++;
      }
    }
    expect(n, greaterThan(100));
    expect(off / n, lessThan(0.02));
  }, skip: _has('mumbai') ? null : 'no mumbai pack');
}
