import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/core.dart';

// Ships as scenery (specs/nature.md v2 "Lodě", F-106): motion, selection, ferries.pb loading.

class FilePackSource implements PackSource {
  FilePackSource(this.root, {this.missing = const {}});
  final String root;
  final Set<String> missing;
  @override
  Future<Uint8List> read(String path) {
    if (missing.contains(path)) throw FileSystemException('missing', path);
    return File('$root$path').readAsBytes();
  }
}

Tuning loadTuning() => Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

FerryRoute route(List<double> pts, {double z = 0}) => FerryRoute('r', Float64List.fromList(pts), z);

void main() {
  final t = loadTuning().nature.ships;

  test('tuning: 6 ships, 6 m/s, 30 s at each end', () {
    expect(t.maxVisible, 6);
    expect(t.speedMps, 6.0);
    expect(t.dwellS, 30.0);
    expect(t.lengthM, 34.0);
  });

  group('shipAlong (period T = 2·(L/v + w), phase frac(i·0.618034)·T)', () {
    // L = 400 m, v = 6, w = 30: L/v = 66.667 s, T = 193.333 s.
    const len = 400.0, v = 6.0, w = 30.0;
    test('ship 0: moored at the start, out, moored at the end, back', () {
      expect(shipAlong(0, len, 0, v, w), (s: 0.0, forward: false));
      expect(shipAlong(0, len, 29.9, v, w), (s: 0.0, forward: false));
      final a = shipAlong(0, len, 40, v, w);
      expect(a.s, closeTo(60, 1e-9));
      expect(a.forward, isTrue);
      expect(shipAlong(0, len, 100, v, w), (s: len, forward: true));
      final b = shipAlong(0, len, 150, v, w);
      expect(b.s, closeTo(400 - 6 * (150 - 30 - 30 - 400 / 6), 1e-9));
      expect(b.s, closeTo(260, 1e-9));
      expect(b.forward, isFalse);
      // One period later the same.
      final c = shipAlong(0, len, 150 + 2 * (len / v + w), v, w);
      expect(c.s, closeTo(260, 1e-6));
    });
    test('ship 1 is shifted by 0.618034·T (moored at the end at t = 0)', () {
      expect(shipAlong(1, len, 0, v, w), (s: len, forward: true));
      // τ = 0.618034·T + 10 = 129.487 s: back for 2.82 s (16.9 m).
      final a = shipAlong(1, len, 10, v, w);
      final period = 2 * (len / v + w);
      expect(a.s, closeTo(len - v * (0.618034 * period + 10 - 2 * w - len / v), 1e-9));
      expect(a.s, closeTo(383.081, 1e-3));
      expect(a.forward, isFalse);
    });
    test('ship 2: frac(1.236068) = 0.236068', () {
      final a = shipAlong(2, len, 0, v, w);
      expect(a.s, closeTo(v * (0.236068 * 2 * (len / v + w) - w), 1e-9));
      expect(a.s, closeTo(93.838, 1e-3));
      expect(a.forward, isTrue);
    });
  });

  group('Ships.update', () {
    test('position on the polyline and the bow direction', () {
      // 300 m east, then 100 m north: L = 400 m.
      final s = Ships([
        route([0, 0, 300, 0, 300, 100], z: 1.5),
      ], t);
      s.update(0, 0, 0);
      expect(s.count, 1);
      expect((s[0].x, s[0].y, s[0].z), (0.0, 0.0, 1.5));
      expect(s[0].heading, closeTo(math.pi, 1e-12), reason: 'moored at the start: bow against the route');
      s.update(40, 0, 0);
      expect(s[0].x, closeTo(60, 1e-9));
      expect(s[0].heading, closeTo(0, 1e-12));
      s.update(80, 0, 0);
      // s = 300 exactly: the vertex, the next segment (north).
      expect((s[0].x, s[0].y), (300.0, 0.0));
      expect(s[0].heading, closeTo(math.pi / 2, 1e-12));
      s.update(100, 0, 0);
      expect((s[0].x, s[0].y), (300.0, 100.0));
      expect(s[0].heading, closeTo(math.pi / 2, 1e-12), reason: 'moored at the end: bow along');
      s.update(150, 0, 0);
      expect(s[0].x, closeTo(260, 1e-9));
      expect(s[0].y, 0.0);
      expect(s[0].heading, closeTo(math.pi, 1e-12));
      expect(s[0].dist, closeTo(260, 1e-9));
    });

    test('a route shorter than two hulls has no ship, its index stays', () {
      final s = Ships([
        route([0, 0, 2 * t.lengthM - 1, 0]),
        route([0, 0, 400, 0]),
      ], t);
      s.update(0, 0, 0);
      expect(s.count, 1);
      expect(s[0].route, 1);
      // Ship 1's phase: moored at the end of its route.
      expect(s[0].x, 400.0);
    });

    test('nearest max_visible within view_m, nearest first', () {
      final routes = [
        for (var k = 0; k < 10; k++) route([0, 1000.0 * k, 400, 1000.0 * k]),
      ];
      final s = Ships(routes, t);
      s.update(0, 0, 0);
      // Route 3 and farther are beyond 2500 m.
      expect(s.count, 3);
      expect([for (var k = 0; k < s.count; k++) s[k].route], [0, 1, 2]);
      final near = [
        for (var k = 0; k < 10; k++) route([0, 10.0 * k, 400, 10.0 * k]),
      ];
      final n = Ships(near, t)..update(0, 0, 0);
      expect(n.count, 6);
      for (var k = 1; k < n.count; k++) {
        expect(n[k].dist, greaterThanOrEqualTo(n[k - 1].dist));
      }
      // The four farthest of the ten are left out.
      final all = [
        for (var k = 0; k < 10; k++)
          () {
            final a = shipAlong(k, 400, 0, t.speedMps, t.dwellS);
            return math.sqrt(a.s * a.s + 100.0 * k * k);
          }(),
      ];
      final want = List.generate(10, (k) => k)..sort((a, b) => all[a].compareTo(all[b]));
      expect([for (var k = 0; k < n.count; k++) n[k].route], want.take(6).toList());
    });

    test('a tie goes to the lower index', () {
      // Ship 0 moored at the start of its route at (100, 0); ship 1 (L = 200, τ = 78.3 s) moored
      // at the end of its route at (−100, 0): both 100 m from the car.
      final routes = [
        route([100, 0, 300, 0]),
        route([-300, 0, -100, 0]),
      ];
      final one = loadTuning().nature.ships..maxVisible = 1;
      final s = Ships(routes, one)..update(0, 0, 0);
      expect(s.count, 1);
      expect((s[0].route, s[0].dist), (0, 100.0));
      final two = Ships(routes, t)..update(0, 0, 0);
      expect([two[0].route, two[1].route], [0, 1]);
      expect(two[1].x, -100.0);
    });
  });

  test('hull hexagon and the deck 1 m inside', () {
    final h = shipHull(34, 9);
    expect(h, [17, 0, 8.5, 4.5, -8.5, 4.5, -17, 0, -8.5, -4.5, 8.5, -4.5]);
    final sq = insetOutline(Float64List.fromList([0, 0, 10, 0, 10, 10, 0, 10]), 1);
    for (var k = 0; k < 8; k++) {
      expect(sq[k], closeTo([1, 1, 9, 1, 9, 9, 1, 9][k].toDouble(), 1e-12));
    }
    final d = insetOutline(h, 1);
    // Straight sides 1 m in; the bow 1 m from both bow edges.
    expect(d[3], closeTo(3.5, 1e-12));
    expect(d[9], closeTo(-3.5, 1e-12));
    final ex = h[2] - h[0], ey = h[3] - h[1], el = math.sqrt(ex * ex + ey * ey);
    expect(((d[0] - h[0]) * ey - (d[1] - h[1]) * ex).abs() / el, closeTo(1, 1e-12));
    expect(d[0], lessThan(17));
  });

  group('ferries.pb', () {
    const root = '../../build/packs/istanbul/';
    final have = File('${root}ferries.pb').existsSync();
    test('Istanbul has ferry routes; a pack without the file has none', () async {
      final city = await City.load(FilePackSource(root));
      expect(city.ferries, isNotEmpty);
      for (final r in city.ferries) {
        expect(r.pts.length, greaterThanOrEqualTo(4));
        expect(r.length, greaterThan(0));
      }
      final s = Ships(city.ferries, t);
      // At the Galata Bridge (Eminönü) ships are in sight.
      final g = city.graph.edges.firstWhere((e) => e.name == 'Galata Köprüsü');
      s.update(0, g.pts[0], g.pts[1]);
      expect(s.count, greaterThan(0));
      expect(s.count, lessThanOrEqualTo(t.maxVisible));
      final old = await City.load(FilePackSource(root, missing: {'ferries.pb'}));
      expect(old.ferries, isEmpty);
      expect(Ships(old.ferries, t).isEmpty, isTrue);
    }, skip: have ? false : 'no build/packs/istanbul/ferries.pb');
  });
}
