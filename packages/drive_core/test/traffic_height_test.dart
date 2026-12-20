import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/core.dart';

/// specs/traffic.md v9 (F-235) on a real pack: traffic stands on the surface of its edge, where the
/// road is drawn, also on the layer-0 part of bridges and ramps, where the terrain is metres off.

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

void main() {
  const root = '../../build/packs/mumbai/';
  final has = File('${root}manifest.pb').existsSync();
  final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

  test('mumbai: cars on layer-0 structures stand on the road', () async {
    await initializeForge2D();
    final src = _FilePack(root);
    final city = await City.load(src);
    // The busiest place of layer-0 structures: the edge with the most of them within 200 m.
    final edges = [
      for (final e in city.graph.edges)
        if (e.kept && !e.isGround && e.layerFrom == 0 && e.length > 40) e,
    ];
    double near(RoadEdge a) {
      var sum = 0.0;
      for (final b in edges) {
        if (math.sqrt(math.pow(a.pts[0] - b.pts[0], 2) + math.pow(a.pts[1] - b.pts[1], 2)) < 200) sum += b.length;
      }
      return sum;
    }

    final at = edges.reduce((a, b) => near(a) >= near(b) ? a : b);
    final d = DriveWorld(
      city: city,
      spec: parseCarSpec(File('../../content/cars/m0_coupe.json').readAsStringSync()),
      tuning: tuning,
    );
    final cx = (at.pts[0] / city.chunkM).floor(), cy = (at.pts[1] / city.chunkM).floor();
    for (final c in city.manifest.chunks) {
      if ((c.x - cx).abs() > 2 || (c.y - cy).abs() > 2) continue;
      d.addChunk(prepareChunk(await src.read(chunkPath(c.x, c.y))));
    }
    d
      ..spawn(at.pts[0], at.pts[1], 0)
      ..input.brake = 1;
    final t = d.city.terrain;
    var off = 0;
    for (var i = 0; i < 60 * 60; i++) {
      d.update(1 / 60);
      if (i % 30 != 0) continue;
      for (final c in d.traffic!.cars) {
        if (c.loose || t.terrainAt(c.x, c.y) == null) continue;
        final road = t.edgeZ(c.edge, c.x, c.y);
        // The pose trails the lane point a little; a steep ramp moves the height by that much.
        expect(c.surfaceZ(t), closeTo(road, 0.6), reason: 'car at ${c.x}, ${c.y} on edge ${c.edge.index}');
        if ((t.heightAt(c.x, c.y, c.layer) - road).abs() > 1) off++;
      }
    }
    // Cars did pass where the old height (the terrain) was more than a metre off the road.
    expect(off, greaterThan(0));
    d.dispose();
  }, skip: has ? false : 'no mumbai pack');
}
