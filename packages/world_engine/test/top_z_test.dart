import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

/// specs/traffic.md v11 (F-244) on a real pack: vehicles stand on the upper of overlapping ground roads.
class _Pack implements PackSource {
  _Pack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) => File('$root$path').readAsBytes();
}

void main() {
  const root = '../../build/packs/havana/';
  test('havana: on the axis of a ground road topZ is the highest road over it within 1.5 m', () async {
    final city = await City.load(_Pack(root));
    final t = city.terrain;
    var lifted = 0, n = 0;
    for (final e in city.graph.edges) {
      if (!e.kept || e.bridge || e.tunnel || e.z == null || e.layerFrom != 0 || e.layerTo != 0 || e.length < 20) continue;
      final x = e.pts[0] + (e.pts[2] - e.pts[0]) / 2, y = e.pts[1] + (e.pts[3] - e.pts[1]) / 2;
      final hit = city.graph.near(x, y, 20).where((h) => identical(h.edge, e)).firstOrNull;
      if (hit == null) continue;
      final z = e.zAt(hit.t * e.length), top = t.topZ(x, y, z, 0);
      n++;
      expect(top, greaterThanOrEqualTo(z));
      expect(top, lessThanOrEqualTo(z + 1.5 + 1e-9));
      if (top > z + 0.3) lifted++;
      // Standing on the top already: nothing to add. Other layers keep their height.
      expect(t.topZ(x, y, top, 0), closeTo(top, 1.5));
      expect(t.topZ(x, y, z, 1), z);
    }
    expect(n, greaterThan(500));
    expect(lifted, greaterThan(20), reason: 'the pack has overlapping roads at different heights');
  }, skip: File('${root}manifest.pb').existsSync() ? null : 'no havana pack');
}
