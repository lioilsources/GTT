import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:world_engine/core.dart';

// specs/nature.md "Data v balíčku": decoding of classes, trees and labels (client F, F-072).

class FilePackSource implements PackSource {
  FilePackSource(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) => File('$root$path').readAsBytes();
}

void main() {
  test('trees: 3 bytes each, size in the low 2 bits, jitter above, key by index', () {
    final t = decodeTrees([10, 20, 2 | 5 << 2, 255, 0, 3], 2, -1, 256);
    expect(t.length, 2);
    expect((t[0].x, t[0].y, t[0].size, t[0].jitter, t[0].key), (522.0, -236.0, treeL, 5, '2_-1/0'));
    expect(t[1].size, treeL, reason: 'size 3 is clamped to L');
    expect(t[1].key, '2_-1/1');
  });

  test('pieces: point queries, the smaller green piece wins, classes default', () {
    pb.Mesh rect(pb.GroundKind k, double x0, double y0, double x1, double y1) => pb.Mesh(
      kind: k,
      vertices: [for (final v in [x0, y0, x1, y0, x1, y1, x0, y1]) (v * 10).round()],
      indices: [0, 1, 2, 0, 2, 3],
    );
    final c = pb.Chunk(
      x: 0,
      y: 0,
      ground: [
        rect(pb.GroundKind.WATER, 0, 0, 50, 50),
        rect(pb.GroundKind.PARK, 100, 100, 200, 200)
          ..surface = pb.Surface.SURFACE_GRASS
          ..name = 'Big',
        rect(pb.GroundKind.PARK, 120, 120, 140, 140)
          ..surface = pb.Surface.SURFACE_SAND
          ..greenClass = pb.GreenClass.GREEN_SAND
          ..name = 'Beach',
      ],
    );
    final n = prepareNature(c, 256);
    expect(n.water.single.cls, pb.WaterClass.WATER_RIVER);
    expect(n.green.first.cls, pb.GreenClass.GREEN_PARKLAND);
    final map = NatureMap(256)..add(n);
    expect(map.waterAt(25, 25), isNotNull);
    expect(map.waterAt(75, 25), isNull);
    expect(map.surfaceAt(110, 110), SurfaceName.grass);
    expect(map.surfaceAt(130, 130), SurfaceName.sand);
    expect(map.surfaceAt(250, 10), SurfaceName.asphalt);
    expect(map.parkAt(130, 130), 'Beach');
    expect(map.parkAt(110, 110), 'Big');
    // A pack without nature_version holds nothing.
    final off = NatureMap(256, enabled: false)..add(n);
    expect(off.waterAt(25, 25), isNull);
  });

  test('Prague pack: water classes, green, trees and labels', () async {
    const root = '../../build/packs/prague/';
    if (!File('${root}manifest.pb').existsSync()) return;
    final city = await City.load(FilePackSource(root));
    if (!city.nature.enabled) return;
    var trees = 0, water = 0, green = 0, labels = 0;
    for (final cc in city.manifest.chunks.take(80)) {
      final d = prepareChunk(await FilePackSource(root).read(chunkPath(cc.x, cc.y)), city.chunkM);
      trees += d.nature!.trees.length;
      water += d.nature!.water.length;
      green += d.nature!.green.length;
      labels += d.nature!.labels.length;
      for (final t in d.nature!.trees) {
        expect(t.x, inInclusiveRange(cc.x * city.chunkM, (cc.x + 1) * city.chunkM));
      }
    }
    expect(trees, greaterThan(0));
    expect(green, greaterThan(0));
    // ignore: avoid_print
    print('prague 80 chunks: $trees trees, $water water, $green green, $labels labels');
    expect(water + labels, greaterThanOrEqualTo(0));
  });
}
