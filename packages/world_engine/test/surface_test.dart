import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

// specs/style.md v3 "Textury povrchů": the pure part (kinds, k, baking, matrix, mips), the 3D
// vertex marks, and the top view's surface paint on a real canvas. With the NYC and Prague packs
// built, a render of the start (textures on / off) lands in run/ for a look by eye.

Tuning loadTuning() => Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

class FilePackSource implements PackSource {
  FilePackSource(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) => File('$root$path').readAsBytes();
}

Future<Uint8List> rgba(ui.Image img) async =>
    (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();

BuildingData box({int landmark = 0, int planShade = -1}) => BuildingData(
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
  planShade: planShade,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('surface core', () {
    test('a kind round-trips through the 3D u coordinate; facade u is no kind', () {
      for (final k in SurfaceKind.values) {
        expect(surfaceU(k), lessThan(0));
        expect(surfaceKindOfU(surfaceU(k)), k);
      }
      expect(surfaceKindOfU(Mesh3.plainU), isNull);
      expect(surfaceKindOfU(0), isNull);
      expect(surfaceKindOfU(37.5), isNull);
      expect(surfaceKindOfU(-1), isNull); // a model's repeated texture coordinate
    });

    test('k: intensity by day, × night_scale at night, 0 when off or the city is off', () {
      final t = loadTuning();
      final s = t.surface;
      expect(surfaceK(t, 'prague', SurfaceKind.road, night: false), s.intensity.road);
      expect(surfaceK(t, 'prague', SurfaceKind.roof, night: true), closeTo(s.intensity.roof * s.nightScale, 1e-12));
      expect(surfaceK(t, 'atlantis', SurfaceKind.road, night: false), 0);
      s.cities.prague = false;
      expect(surfaceK(t, 'prague', SurfaceKind.road, night: false), 0);
      expect(surfaceK(t, 'nyc', SurfaceKind.road, night: false), s.intensity.road);
      s.enabled = false;
      expect(surfaceK(t, 'nyc', SurfaceKind.sidewalk, night: false), 0);
    });

    test('tile per kind and city, 8 m for an unknown city', () {
      final t = loadTuning();
      expect(surfaceTileM(t, 'prague', SurfaceKind.sidewalk), t.surface.sidewalkTileM.prague);
      expect(surfaceTileM(t, 'tokyo', SurfaceKind.roof), t.surface.roofTileM.tokyo);
      expect(surfaceTileM(t, 'atlantis', SurfaceKind.road), 8);
    });

    test('baked texel = 255 × (1 − k × (1 − d)); white stays white, k = 0 is plain', () {
      final g = Uint8List.fromList([255, 0, 128, 51]);
      final b = bakeDetail(g, 2, 0.4);
      expect([b[0], b[4], b[8], b[12]], [255, 153, (255 * (1 - 0.4 * (1 - 128 / 255))).round(), 173]);
      expect(b[3], 255);
      expect(b[5], b[4]);
      expect(bakeDetail(g, 2, 0).where((v) => v != 255), isEmpty);
      final w = bakeDetail(Uint8List(16), 4, 0.5, whiteCorner: 2);
      expect([w[0], w[4], w[16], w[20]], [255, 255, 255, 255]);
      expect(w[8], 128);
    });

    test('resize: box average to a smaller size, unchanged otherwise', () {
      final g = Uint8List.fromList([0, 100, 200, 255, 50, 150, 250, 255, 0, 0, 0, 0, 10, 20, 30, 40]);
      final r = resizeGray(g, 4, 2);
      expect(r, [(0 + 100 + 50 + 150) / 4, (200 + 255 + 250 + 255) / 4, (0 + 0 + 10 + 20) / 4, (0 + 0 + 30 + 40) / 4].map((v) => v.round()));
      expect(identical(resizeGray(g, 4, 4), g), isTrue);
    });

    test('matrix: world point (x, y) samples pixel (x, y) × size / tile', () {
      final m = surfaceMatrix(8, 512);
      // Image pixel 512 (one tile) lands on world 8 m.
      expect(m[0] * 512, 8);
      expect(m[5] * 512, 8);
      expect(m[12], 0);
      expect(m[15], 1);
    });

    test('pack and mips: channels per kind, missing = white, chain down to 1²', () {
      final p = packSurfaceRgba(2, Uint8List.fromList([1, 2, 3, 4]), null, Uint8List.fromList([9, 9, 9, 9]));
      expect(p.sublist(0, 8), [1, 255, 9, 255, 2, 255, 9, 255]);
      final mips = mipChainRgba(Uint8List(8 * 8 * 4)..fillRange(0, 8 * 8 * 4, 200), 8);
      expect(mips.map((m) => m.length), [256, 64, 16, 4]);
      expect(mips.last, [200, 200, 200, 200]);
    });

    test('fade: full near, none past fade_end, smooth between', () {
      expect(surfaceFade(10, 60, 180), 1);
      expect(surfaceFade(200, 60, 180), 0);
      expect(surfaceFade(120, 60, 180), closeTo(0.5, 1e-12));
    });

    test('road passes: carriageway and sidewalk only', () {
      expect(passSurface(RoadPass.asphalt), SurfaceKind.road);
      expect(passSurface(RoadPass.alley), SurfaceKind.road);
      expect(passSurface(RoadPass.bridgeDeck), SurfaceKind.road);
      expect(passSurface(RoadPass.sidewalk), SurfaceKind.sidewalk);
      for (final p in [
        RoadPass.laneLines,
        RoadPass.centerLines,
        RoadPass.crosswalks,
        RoadPass.bridgeEdge,
        RoadPass.tunnel,
        RoadPass.tunnelLaneLines,
      ]) {
        expect(passSurface(p), isNull, reason: p.name);
      }
    });
  });

  test('3D: plain roofs carry the roof mark, landmarks and roof plans do not, walls never', () {
    final t = loadTuning();
    List<SurfaceKind?> kinds(BuildingData b) {
      final m = Mesh3();
      addBuildings(m, [b], Palette.day, t, t.camera.topdown.heightM);
      final v = m.vertices;
      return [for (var i = 0; i < m.vertexCount; i++) surfaceKindOfU(v[i * Mesh3.stride + 8])];
    }

    final plain = kinds(box());
    expect(plain.sublist(0, 16), everyElement(isNull)); // 4 walls
    expect(plain.sublist(16), everyElement(SurfaceKind.roof));
    expect(kinds(box(landmark: 1)), everyElement(isNull));
    expect(kinds(box(planShade: 1)), everyElement(isNull));
  });

  test('top view: the surface paint repeats in world metres and multiplies the colour', () async {
    // A 4² map: left half d = 255, right half d = 0; k = 0.5, tile 4 m (1 texel = 1 m).
    final g = Uint8List(16);
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 2; x++) {
        g[y * 4 + x] = 255;
      }
    }
    final maps = SurfaceMaps(4, {SurfaceKind.road: g});
    await maps.prebake(SurfaceKind.road, 0.5);
    final img = maps.baked(SurfaceKind.road, 0.5)!;
    final paint = SurfacePaints().of('road', img, 4, null)
      ..filterQuality = ui.FilterQuality.none
      ..shader = ui.ImageShader(img, ui.TileMode.repeated, ui.TileMode.repeated, surfaceMatrix(4, 4));
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec);
    // World metres scaled ×4 onto pixels; 8 m = two tiles; the colour rides in the vertices.
    c.scale(4);
    final xy = Float32List.fromList([0, 0, 8, 0, 8, 4, 0, 4]);
    final mesh = ReliefMesh(xy, Float32List(4), Uint16List.fromList([0, 1, 2, 0, 2, 3]), worldUv: true);
    c.drawVertices(mesh.tinted(Relief(), 0xFF808080), ui.BlendMode.modulate, paint);
    // The same quad projected elsewhere keeps its world texture coordinates.
    c.translate(0, 4);
    final moved = ui.Vertices.raw(ui.VertexMode.triangles, Float32List.fromList([1, 0, 9, 0, 9, 4, 1, 4]),
        textureCoordinates: xy,
        colors: Int32List.fromList(List.filled(4, 0xFF808080)),
        indices: Uint16List.fromList([0, 1, 2, 0, 2, 3]));
    c.drawVertices(moved, ui.BlendMode.modulate, paint);
    final out = await rec.endRecording().toImage(40, 32);
    final px = await rgba(out);
    int at(int x, int y) => px[4 * (y * 40 + x)];
    expect(at(2, 2), closeTo(128, 2)); // world x 0.5: d = 1, colour unchanged
    expect(at(14, 2), closeTo(64, 2)); // world x 3.5: d = 0, colour × (1 − k)
    expect(at(18, 2), closeTo(128, 2)); // world x 4.5: the next tile
    expect(at(30, 2), closeTo(64, 2));
    // Moved 1 m right: pixel x 6 (screen 1.5 m) samples world 0.5 m (white), x 18 world 3.5.
    expect(at(6, 18), closeTo(128, 2));
    expect(at(18, 18), closeTo(64, 2));
    maps.dispose();
  });

  test('city renders with textures on and off (packs built)', () async {
    for (final id in ['nyc', 'prague']) {
      final root = '../../build/packs/$id/';
      if (!File('${root}manifest.pb').existsSync()) continue; // pack not built
      final t = loadTuning();
      final city = await City.load(FilePackSource(root));
      final streamer = ChunkStreamer(city, FilePackSource(root), t);
      await streamer.preload(city.startX, city.startY, city.startHeading);
      final maps = await SurfaceMaps.load((f) async {
        final file = File('../../assets/cities/$id/surface/$f');
        return file.existsSync() ? file.readAsBytes() : null;
      }, t.surface.sizePx);
      expect(maps.gray.keys, unorderedEquals(SurfaceKind.values));
      for (final k in SurfaceKind.values) {
        await maps.prebake(k, surfaceK(t, id, k, night: false));
      }
      final r = WorldRenderer(
        city: city,
        roads: RoadMeshes.build(city.graph, city.chunkM, sidewalkM: t.sidewalkWidthM, laneM: t.laneWidthM),
        streamer: streamer,
        tuning: t,
        textures: await FacadeTextures.create(),
      )
        ..palette = Palette.forCity(id)
        ..surface = maps;
      final cam = CameraRig()..snap(city.startX, city.startY, city.startHeading, t);
      Future<ui.Image> shot() async {
        const size = ui.Size(540, 960);
        final rec = ui.PictureRecorder();
        r.render(ui.Canvas(rec), size, cam, playerLayer: 0, drawDynamic: (_, _) {});
        return rec.endRecording().toImage(540, 960);
      }

      final on = await shot();
      t.surface.enabled = false;
      final off = await shot();
      final a = await rgba(on), b = await rgba(off);
      var darker = 0, lighter = 0;
      for (var i = 0; i < a.length; i += 4) {
        if (a[i] + a[i + 1] + a[i + 2] < b[i] + b[i + 1] + b[i + 2] - 3) darker++;
        if (a[i] + a[i + 1] + a[i + 2] > b[i] + b[i + 1] + b[i + 2] + 3) lighter++;
      }
      // Textures only darken (the antialiased edges aside).
      expect(darker, greaterThan(a.length ~/ 4 ~/ 50), reason: id);
      expect(lighter, lessThan(darker ~/ 20), reason: id);
      final dir = Directory('../../run')..createSync(recursive: true);
      for (final (img, name) in [(on, 'on'), (off, 'off')]) {
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('${dir.path}/surface_${id}_$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      }
      maps.dispose();
      streamer.dispose();
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
