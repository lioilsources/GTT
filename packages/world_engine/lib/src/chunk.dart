import 'dart:math' as math;
import 'dart:typed_data';

import 'citypack.dart';
import 'nature.dart';
import 'package:shared_gen/citypack_pb.dart';

/// Render- and physics-ready building mass, in world metres.
class BuildingData {
  BuildingData({
    required this.xy,
    required this.ringEnds,
    required this.roof,
    required this.height,
    required this.minHeight,
    required this.landmark,
    required this.collide,
    required this.seed,
    required this.cx,
    required this.cy,
    required this.radius,
    required this.wallU,
    this.index = -1,
    this.planShade = -1,
    this.baseZ = 0,
  });

  /// Interleaved footprint vertices of all rings.
  final Float32List xy;

  /// Exclusive end vertex index per ring; ring 0 is the CCW outer ring.
  final Int32List ringEnds;
  final Uint16List roof;
  final double height;
  final double minHeight;
  final int landmark;
  final bool collide;
  final int seed;
  final double cx;
  final double cy;
  final double radius;

  /// Cumulative wall length at each vertex (texture u), per ring.
  final Float32List wallU;

  /// Index into `Chunk.buildings` of the source pack (what `Model.replaces` points at); −1 for
  /// buildings that do not come from a chunk.
  final int index;

  /// A landmark roof-plan polygon (specs/models.md "Pohled shora"): its `shade` 0–3; −1 = a building.
  final int planShade;

  /// Lowest game height under the footprint (m, specs/terrain.md); 0 in a flat pack.
  final double baseZ;

  int get vertexCount => xy.length ~/ 2;

  /// Cache of `roofBand(this, roofBandW)` (style_geometry.dart), filled on first draw.
  Float32List? roofBandXY;
  double roofBandW = -1;
}

/// Ground polygons of one kind merged into a single mesh.
class GroundData {
  GroundData(this.kind, this.xy, this.indices);
  final GroundKind kind;
  final Float32List xy;
  final Uint16List indices;
}

/// Samples per terrain row (33 for a 256 m chunk at 8 m, specs/terrain.md).
const int terrainN = 33;

class ChunkData {
  ChunkData(
    this.x,
    this.y,
    this.buildings,
    this.ground, [
    this.barriers = const [],
    this.terrain,
    this.shade,
    this.nature,
  ]);
  final int x;
  final int y;
  final List<BuildingData> buildings;
  final List<GroundData> ground;

  /// Bollard lines of pedestrian zones on layer 0 (specs/zones.md): interleaved x, y in metres.
  final List<Float32List> barriers;

  /// Terrain (specs/terrain.md): [terrainN]² game heights in metres, rows from the south, step
  /// chunk_m / 32; null in a flat pack.
  final Float32List? terrain;

  /// Hillshade per terrain sample, 0–255 (128 = flat); null in a flat pack.
  final Uint8List? shade;

  /// Water and green classes, trees and labels (specs/nature.md); used only when the pack has
  /// `nature_version` ([NatureMap.enabled]).
  final NatureChunk? nature;
}

/// `Chunk.terrain`: 33 × 33 int16 LE decimetres → metres; null when absent or malformed.
Float32List? decodeTerrain(List<int> bytes) {
  if (bytes.length != terrainN * terrainN * 2) return null;
  final b = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  final bd = ByteData.sublistView(b);
  final out = Float32List(terrainN * terrainN);
  for (var i = 0; i < out.length; i++) {
    out[i] = bd.getInt16(2 * i, Endian.little) / 10;
  }
  return out;
}

/// [prepareChunk] with the chunk side for the tree positions, for `compute`.
ChunkData prepareChunkOf((Uint8List, double) a) => prepareChunk(a.$1, a.$2);

/// Decodes and prepares one chunk. Pure function so it can run in an isolate.
ChunkData prepareChunk(Uint8List gz, [double chunkM = 256]) {
  final c = decodeChunk(gz);
  final buildings = <BuildingData>[];
  for (var bi = 0; bi < c.buildings.length; bi++) {
    final b = c.buildings[bi];
    final n = b.rings.length ~/ 2;
    if (n < 3 || n > 65535) continue;
    final xy = Float32List(b.rings.length);
    var sx = 0.0, sy = 0.0;
    for (var i = 0; i < n; i++) {
      xy[2 * i] = b.rings[2 * i] / 10;
      xy[2 * i + 1] = b.rings[2 * i + 1] / 10;
    }
    final outerEnd = b.ringEnds.isEmpty ? n : b.ringEnds.first;
    for (var i = 0; i < outerEnd; i++) {
      sx += xy[2 * i];
      sy += xy[2 * i + 1];
    }
    final cx = sx / outerEnd, cy = sy / outerEnd;
    var r2 = 0.0;
    for (var i = 0; i < outerEnd; i++) {
      final dx = xy[2 * i] - cx, dy = xy[2 * i + 1] - cy;
      r2 = math.max(r2, dx * dx + dy * dy);
    }
    final ends = Int32List.fromList(b.ringEnds.isEmpty ? [n] : b.ringEnds);
    final wallU = Float32List(n);
    var start = 0;
    for (final end in ends) {
      var u = 0.0;
      for (var i = start; i < end; i++) {
        wallU[i] = u;
        final j = i + 1 < end ? i + 1 : start;
        final dx = xy[2 * j] - xy[2 * i], dy = xy[2 * j + 1] - xy[2 * i + 1];
        u += math.sqrt(dx * dx + dy * dy);
      }
      start = end;
    }
    buildings.add(BuildingData(
      xy: xy,
      ringEnds: ends,
      roof: Uint16List.fromList(b.roof),
      height: b.heightM,
      minHeight: b.minHeightM,
      landmark: b.landmark,
      collide: b.collide,
      seed: b.wallSeed,
      cx: cx,
      cy: cy,
      radius: math.sqrt(r2),
      wallU: wallU,
      index: bi,
      baseZ: b.baseZDm / 10,
    ));
  }
  final byKind = <GroundKind, ({List<double> xy, List<int> idx})>{};
  for (final m in c.ground) {
    final acc = byKind.putIfAbsent(m.kind, () => (xy: <double>[], idx: <int>[]));
    final base = acc.xy.length ~/ 2;
    if (base + m.vertices.length ~/ 2 > 65535) continue;
    for (final v in m.vertices) {
      acc.xy.add(v / 10);
    }
    for (final i in m.indices) {
      acc.idx.add(base + i);
    }
  }
  final ground = [
    for (final e in byKind.entries) GroundData(e.key, Float32List.fromList(e.value.xy), Uint16List.fromList(e.value.idx)),
  ];
  final barriers = [
    for (final b in c.barriers)
      if (b.points.length >= 4) Float32List.fromList([for (final v in b.points) v / 10]),
  ];
  final terrain = decodeTerrain(c.terrain);
  final shade = terrain != null && c.shade.length == terrainN * terrainN ? Uint8List.fromList(c.shade) : null;
  return ChunkData(c.x, c.y, buildings, ground, barriers, terrain, shade, prepareNature(c, chunkM));
}
