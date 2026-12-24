import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

/// specs/citylook.md v5 "Střechy" (F-243); the same examples as web/test/roofs.test.ts.
void main() {
  final t = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync()).look.roof;
  RoofKind kind({String id = 'tile', double weight = 1, bool ridge = true}) => RoofKind(
    id: id,
    classes: {FacadeClass.low},
    weight: weight,
    districts: const [],
    ridge: ridge,
    tileM: 10,
    stripM: 5,
    strip: (top: 100, bottom: 200),
    items: const {'ac': 1},
  );
  BuildingData box(double w, double h, [int seed = 1]) => BuildingData(
    xy: Float32List.fromList([0, 0, w, 0, w, h, 0, h]),
    ringEnds: Int32List.fromList([4]),
    roof: Uint16List.fromList([0, 1, 2, 0, 2, 3]),
    height: 8,
    minHeight: 0,
    landmark: 0,
    collide: false,
    seed: seed,
    cx: 0,
    cy: 0,
    radius: 0,
    wallU: Float32List(4),
  );
  double area(RoofMesh m) {
    var a = 0.0;
    for (var i = 0; i < m.idx.length; i += 3) {
      final p = m.idx[i] * 5, q = m.idx[i + 1] * 5, r = m.idx[i + 2] * 5, v = m.v;
      a += ((v[q] - v[p]) * (v[r + 1] - v[p + 1]) - (v[r] - v[p]) * (v[q + 1] - v[p + 1])) / 2;
    }
    return a;
  }

  test('the box lies along the longer side; a ridge needs a narrow full footprint without courtyards', () {
    final b = roofBox(box(10, 30));
    expect((b.cx, b.cy, b.hl, b.hw, b.area), (5.0, 15.0, 15.0, 5.0, 300.0));
    expect(b.dy.abs(), 1);
    expect(hasRidge(kind(), t, b, 1), isTrue);
    expect(hasRidge(kind(), t, roofBox(box(20, 30)), 1), isFalse);
    expect(hasRidge(kind(), t, b, 2), isFalse);
    expect(hasRidge(kind(ridge: false), t, b, 1), isFalse);
  });

  test('pieces cover the roof exactly, stay in the strip and keep the winding', () {
    for (final (w, h) in [(10.0, 30.0), (33.0, 47.0), (80.0, 90.0)]) {
      final m = roofMesh(box(w, h), kind(), t, -0.6, 0.8);
      expect(area(m), closeTo(w * h, 1e-3));
      for (var i = 3; i < m.v.length; i += 5) {
        expect(m.v[i], inInclusiveRange(100, 200));
      }
    }
  });

  test('the side of the ridge to the sun is lighter', () {
    final m = roofMesh(box(10, 30), kind(), t, -1, 0);
    for (var i = 0; i < m.v.length; i += 5) {
      if (m.v[i] < 4.9) expect(m.v[i + 4], t.ridgeLight);
      if (m.v[i] > 5.1) expect(m.v[i + 4], t.ridgeDark);
    }
  });

  test('draw by bits 16–23; items as on the web', () {
    final all = [kind(id: 'a', weight: 3), kind(id: 'b')];
    expect([for (final b in [0, 191, 192]) pickRoof(all, FacadeClass.low, null, b << 16).id], ['a', 'a', 'b']);
    const ac = (u0: 0.0, u1: 0.25, strip: (top: 0.0, bottom: 10.0), w: 2.4, h: 2.4);
    final b = box(20, 20, 12345), x = roofBox(b), a = roofItems(b, kind(), const {'ac': ac}, t, x);
    expect([for (final o in a) ((o.x * 100).round(), (o.y * 100).round())], [(1327, 846), (847, 1351), (1705, 623), (700, 716)]);
    for (final o in a) {
      expect(insideBy(b, o.x, o.y), greaterThanOrEqualTo(math.sqrt(2 * 2.4 * 2.4) / 2 + t.insetM));
    }
    expect(insideBy(b, -3, 10), closeTo(-3, 1e-9));
  });
}
