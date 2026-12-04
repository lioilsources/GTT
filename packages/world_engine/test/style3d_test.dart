import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

// specs/style.md "Šikmé pohledy" (F-039): the city skin of style A also in the 3D views of
// client F – the parapet band on flat roofs, cast shadows in their own ground slot (drawn with a
// strict depth test so overlaps do not add up) and rails above the shadows.

Tuning loadTuning() => Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

class FilePackSource implements PackSource {
  FilePackSource(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) => File('$root$path').readAsBytes();
}

BuildingData box({int landmark = 0}) => BuildingData(
  xy: Float32List.fromList([0, 0, 10, 0, 10, 10, 0, 10]),
  ringEnds: Int32List.fromList([4]),
  roof: Uint16List.fromList([0, 1, 2, 0, 2, 3]),
  height: 20,
  minHeight: 0,
  landmark: landmark,
  collide: true,
  seed: 7,
  cx: 5,
  cy: 5,
  radius: 7.1,
  wallU: Float32List(4),
  baseZ: 0,
);

void main() {
  final t = loadTuning();

  test('shadow slot sits between the road passes and the rails', () {
    expect(groundSlots, 5 + 6 + 1 + 1);
    expect(shadowSlot, groundSlots - 2);
    expect(railLiftM, greaterThan(castShadowLiftM));
  });

  test('flat roofs get the roofEdge parapet band in 3D; landmarks and plain palettes do not', () {
    final nyc = Palette.forCity('nyc');
    expect(nyc.flatRoofs, isTrue);
    final m = Mesh3();
    addBuildings(m, [box()], nyc, t, t.camera.topdown.heightM);
    // 4 walls + roof + 4 band quads.
    expect(m.indexCount, 4 * 6 + 6 + 4 * 6);
    final v = m.vertices;
    final top = displayHeight(20, t, t.camera.topdown.heightM);
    final edge = nyc.roofEdge!;
    var band = 0;
    for (var i = 0; i < m.vertexCount; i++) {
      final o = i * Mesh3.stride;
      if ((v[o + 2] - (top + roofBandLiftM)).abs() < 1e-4) {
        band++;
        expect(v[o + 4], closeTo(edge.r, 1e-6));
        expect(v[o + 6], closeTo(edge.b, 1e-6));
        // Inside the outline, at most roof_edge_m from its edge.
        final x = v[o], y = v[o + 1];
        final d = math.min(math.min(x, 10 - x), math.min(y, 10 - y));
        expect(d, inInclusiveRange(-1e-4, t.style.roofEdgeM + 1e-4));
      }
    }
    expect(band, 16);
    for (final (pal, lm) in [(nyc, 1), (Palette.day, 0), (Palette.nightPalette, 0)]) {
      final p = Mesh3();
      addBuildings(p, [box(landmark: lm)], pal, t, t.camera.topdown.heightM);
      expect(p.indexCount, 4 * 6 + 6, reason: 'no band');
    }
  });

  const root = '../../build/packs/nyc/';
  test('NYC by day: cast shadows fill the shadow slot in castShadow, none at night (pack built)', () async {
    if (!File('${root}manifest.pb').existsSync()) return; // pack not built
    final city = await City.load(FilePackSource(root));
    final streamer = ChunkStreamer(city, FilePackSource(root), t);
    await streamer.preload(city.startX, city.startY, city.startHeading);
    final roads = RoadMeshes.build(city.graph, city.chunkM, sidewalkM: t.sidewalkWidthM, laneM: t.laneWidthM);
    final pal = Palette.forCity('nyc');
    expect(castShadowOn(t.style, 'nyc', night: false), isTrue);
    expect(castShadowOn(t.style, 'nyc', night: true), isFalse);
    final (dx, dy) = shadowDirection(pal.sunX, pal.sunY);
    var shaded = 0;
    for (final c in streamer.chunks) {
      final sh = c.shadows(dirX: dx, dirY: dy, ratio: t.style.shadowRatio, maxM: t.style.shadowMaxM);
      final g = buildGround(c, roads, pal, city.terrain, nature: city.nature.enabled, castShadows: sh, castShadowColor: pal.castShadow);
      final plain = buildGround(c, roads, pal, city.terrain, nature: city.nature.enabled);
      expect(plain.stack.count[shadowSlot], 0);
      // Every other slot is unchanged by the shadows.
      for (var s = 0; s < groundSlots; s++) {
        if (s != shadowSlot) expect(g.stack.count[s], plain.stack.count[s]);
      }
      final n = g.stack.count[shadowSlot];
      if (n == 0) continue;
      shaded++;
      final v = g.stack.mesh.vertices, idx = g.stack.mesh.indices;
      final first = idx[g.stack.start[shadowSlot]];
      expect(v[first * Mesh3.stride + 7], closeTo(pal.castShadow!.a, 1e-6), reason: 'shadow alpha');
      expect(v[first * Mesh3.stride + 4], closeTo(pal.castShadow!.r, 1e-6));
    }
    expect(shaded, greaterThan(0));
    streamer.dispose();
  });
}
