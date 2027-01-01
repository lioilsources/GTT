import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:world_engine/world_engine.dart';

// specs/models.md, client F in the 3D views (parity F-085): models.pb parts decode in the pure
// part, the full model splits into window walls, stone walls and roofs exactly as W
// (web/src/render/modelGeometry.ts), max_full and the hysteresis as W. The pack checks need
// build/packs/<city> and are skipped without it; the rendered PNGs land in run/ (not in git).

Tuning loadTuning() => Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

class FilePackSource implements PackSource {
  FilePackSource(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) => File('$root$path').readAsBytes();
}

const roleWall = 0, roleRoof = 1, roleCopper = 2, roleStone = 3;

/// A 10 × 10 × 20 m box part at (100, 200) with its roof as the plan; v2 surfaces, [wallRole] on
/// the walls (the fixture of web/test/models.test.ts).
pb.Models boxModels({int wallRole = roleWall, bool surfaces = true}) {
  final pos = <int>[];
  for (final z in [0, 200]) {
    for (final (x, y) in [(0, 0), (100, 0), (100, 100), (0, 100)]) {
      pos.addAll([x, y, z]);
    }
  }
  const tri = [0, 1, 5, 0, 5, 4, 1, 2, 6, 1, 6, 5, 2, 3, 7, 2, 7, 6, 3, 0, 4, 3, 4, 7, 4, 5, 6, 4, 6, 7];
  return pb.Models(
    models: [
      pb.Model(
        landmarkId: 'box',
        tris: 10,
        parts: [
          pb.ModelPart(
            anchorX: 1000,
            anchorY: 2000,
            baseZDm: 55,
            positions: pos,
            triangles: tri,
            roles: [...List.filled(8, wallRole), roleCopper, roleCopper],
            surfaces: surfaces ? [...List.filled(8, 0), 1, 1] : const <int>[],
          ),
        ],
        roofPlan: [
          pb.PlanPoly(
            points: [1000, 2000, 1100, 2000, 1100, 2100, 1000, 2100],
            ringEnds: [4],
            triangles: [0, 1, 2, 0, 2, 3],
            heightM: 20,
            shade: 2,
            baseZDm: 55,
          ),
        ],
        replaces: [pb.BuildingRef(chunkX: 0, chunkY: 0, index: 3), pb.BuildingRef(chunkX: 0, chunkY: 0, index: 5)],
      ),
    ],
  );
}

ModelLight lightOf(Palette p) => (ambient: p.ambient, sunX: p.sunX, sunY: p.sunY, roofLight: p.roofLight);

List<int> counts(Map<ModelMeshKind, ModelTriList> g) => [for (final k in ModelMeshKind.values) g[k]!.triangles];

Iterable<double> zs(Map<ModelMeshKind, ModelTriList> g) sync* {
  for (final l in g.values) {
    for (var i = 2; i < l.v.length; i += modelVertexStride) {
      yield l.v[i];
    }
  }
}

double displayed(double h, Tuning t) {
  final camH = 1 / t.extrusion.k;
  return camH * (1 - 1 / extrusionScale(h, t));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final t = loadTuning();

  group('models data', () {
    final m = prepareModels(boxModels()).single;
    test('decodes parts in world metres, the plan box', () {
      final p = m.parts.single;
      expect((p.ax, p.ay, p.baseZ), (100.0, 200.0, 5.5));
      expect(p.pos.sublist(0, 3), [100, 200, 0]);
      expect(p.pos.sublist(21, 24), [100, 210, 20]);
      expect(p.tris.length, 30);
      expect(p.roles.length, 10);
      expect(p.surfaces.length, 10);
      expect((m.minX, m.minY, m.maxX, m.maxY), (100.0, 200.0, 110.0, 210.0));
    });
    test('distance is to the plan box', () {
      expect(modelDistance(m, 105, 205), 0);
      expect(modelDistance(m, 113, 214), closeTo(5, 1e-9));
    });
    test('switches on within near_m and off only beyond near_m + hysteresis_m', () {
      var shown = fullModels([590], {}, 600, 50, 3);
      expect(shown, {0});
      shown = fullModels([640], shown, 600, 50, 3);
      expect(shown, {0});
      shown = fullModels([660], shown, 600, 50, 3);
      expect(shown, isEmpty);
      expect(fullModels([640], shown, 600, 50, 3), isEmpty);
    });
    test('at most max_full, the nearest win (ties by index)', () {
      expect(fullModels([300, 100, 200, 100, 50], {}, 600, 50, 3), {4, 1, 3});
      expect(fullModels([1, 2], {}, 600, 50, 0), isEmpty);
      final n = t.models.maxFull;
      expect(fullModels(List.generate(n + 2, (i) => 10.0 * i), {}, 600, 50, n), Set.of(List.generate(n, (i) => i)));
    });
  });

  group('model geometry (W modelTris)', () {
    final pal = Palette.forCity('prague');
    test('one triangle per source triangle at the display height on base_z', () {
      final m = prepareModels(boxModels()).single;
      final g = modelTriangles(m, t, lightOf(pal));
      expect(counts(g).reduce((a, b) => a + b), 10);
      expect(zs(g).reduce(math.min), closeTo(5.5, 1e-6));
      expect(zs(g).reduce(math.max), closeTo(5.5 + displayed(20, t), 1e-6));
      final flat = modelTriangles(m, t, lightOf(pal), relief: false);
      expect(zs(flat).reduce(math.min), closeTo(0, 1e-6));
    });
    test('splits by surface and role: window walls, stone walls, roofs', () {
      expect(counts(modelTriangles(prepareModels(boxModels()).single, t, lightOf(pal))), [8, 0, 2]);
      expect(counts(modelTriangles(prepareModels(boxModels(wallRole: roleStone)).single, t, lightOf(pal))), [0, 8, 2]);
      // A v1 pack (no surfaces): roofs by role.
      expect(counts(modelTriangles(prepareModels(boxModels(surfaces: false)).single, t, lightOf(pal))), [8, 0, 2]);
    });
    test('stone walls tile one bay across and one storey up; roofs stripe down the slope', () {
      expect(
        modelUV(ModelMeshKind.stone, 110, 200, 0, 1, 0, t).$1 - modelUV(ModelMeshKind.stone, 100, 200, 0, 1, 0, t).$1,
        closeTo(10 / t.models.facadeBayM, 1e-9),
      );
      expect(modelUV(ModelMeshKind.stone, 0, 0, 7, 1, 0, t).$2, closeTo(7 / t.models.facadeStoreyM, 1e-9));
      final r0 = modelUV(ModelMeshKind.roofs, 100, 200, 3, 1, 0, t),
          r1 = modelUV(ModelMeshKind.roofs, 100, 205, 9, 1, 0, t);
      expect(r0, r1);
      expect(modelUV(ModelMeshKind.roofs, 100 + 4 * t.models.roofSeamM, 200, 0, 1, 0, t).$1 - r0.$1, closeTo(1, 1e-9));
      // Plaster walls: the window texture of buildings, 16 px per metre across, 20 px up.
      expect(modelUV(ModelMeshKind.walls, 16, 0, 12.8, 1, 0, t), (1.0, 1.0));
    });
    test('roles take color.model, by day the city override, at night their own', () {
      final day = modelRoleColors('prague', night: false);
      expect(day[roleWall], const ui.Color(Tokens.colorModelDayWall));
      expect(day[roleWall], isNot(pal.landmark));
      expect(day[roleStone], const ui.Color(Tokens.colorModelDayStone));
      expect(modelRoleColors('moscow', night: false)[roleWall], const ui.Color(Tokens.colorCityMoscowModelWall));
      expect(modelRoleColors('tokyo', night: false)[roleCopper], const ui.Color(Tokens.colorCityTokyoModelCopper));
      expect(modelRoleColors('istanbul', night: false)[roleRoof], const ui.Color(Tokens.colorModelDayRoof));
      expect(modelRoleColors('moscow', night: true)[roleWall], const ui.Color(Tokens.colorModelNightWall));
      expect(modelRoleColors('moscow', night: false).length, pb.ModelRole.values.length);
    });
    test('the meshes carry the role colour times the light, stone v runs upwards', () {
      final m = prepareModels(boxModels(wallRole: roleStone)).single;
      final mm = buildModelMeshes(m, pal, 'prague', t);
      expect([mm.walls.indexCount, mm.stone.indexCount, mm.roofs.indexCount], [0, 24, 6]);
      final v = mm.roofs.vertices;
      final c = const ui.Color(Tokens.colorModelDayCopper);
      // A flat roof: roofLight.
      expect(v[4], closeTo(math.min(1, c.r * pal.roofLight), 1e-6));
      // Stone: v = 1 − h / storey at a vertex h above the foot.
      final s = mm.stone.vertices;
      for (var i = 0; i < mm.stone.vertexCount; i++) {
        final h = s[i * Mesh3.stride + 2] - 5.5;
        expect(s[i * Mesh3.stride + 9], closeTo(1 - h / t.models.facadeStoreyM, 1e-5));
      }
    });
  });

  // Triangles per mesh (window walls, stone walls, roofs) and the sum of all vertex heights of W
  // modelTris on the same packs (web, cityPalette by day), per landmark: before and after the packs of
  // specs/terrain.md v7, whose roads moved the ground under the feet.
  const wRef = <String, Map<String, List<(List<int>, double)>>>{
    'prague': {
      'prague_castle': [([3116, 529, 2333], 2695507.6), ([3115, 529, 2333], 2692880.9), ([3115, 529, 2333], 2800467.5)],
      'bridge_tower': [([0, 243, 3959], 262532.4), ([0, 242, 3922], 258607.8), ([0, 241, 3963], 350456.8)],
      'tyn_church': [([0, 301, 265], 126281.3), ([0, 301, 265], 126281.3), ([0, 301, 265], 136469.3)],
      'zizkov_tower': [([445, 0, 391], 569727.3), ([445, 0, 391], 569726.0), ([445, 0, 391], 584774.0)],
    },
    'nyc': {
      'empire_state': [([936, 0, 811], 642260.9), ([936, 0, 811], 643305.4)],
      'st_patricks': [([0, 388, 241], 127083.0), ([0, 388, 241], 126684.8)],
      'woolworth': [([510, 0, 461], 284438.9), ([510, 0, 461], 284725.4)],
      'trinity_church': [([384, 0, 241], 88576.3), ([384, 0, 241], 88390.8)],
    },
    'tokyo': {
      'skytree': [([1169, 0, 874], 301196.5), ([1169, 0, 874], 299989.9), ([1169, 0, 874], 299993.7)],
      'kaminarimon': [([154, 0, 120], 20903.4), ([154, 0, 120], 20936.9)],
      'zojoji': [([464, 0, 309], 55701.3), ([464, 0, 309], 54945.7), ([464, 0, 309], 54910.0)],
      'kabukiza': [([309, 0, 254], 64393.3), ([309, 0, 254], 65218.3), ([309, 0, 254], 65216.7)],
    },
    'moscow': {
      'st_basils': [([370, 32, 1675], 458044.8), ([370, 32, 1675], 455392.7), ([370, 32, 1675], 467855.9)],
      'spasskaya_tower': [([382, 44, 201], 140647.6), ([382, 44, 201], 140629.7), ([382, 44, 201], 144391.3)],
    },
    'istanbul': {
      'blue_mosque': [([378, 296, 3309], 1130346.3), ([378, 296, 3309], 1130320.6)],
      'hagia_sophia': [([382, 80, 699], 382684.2), ([382, 80, 699], 382684.2)],
      'suleymaniye': [([50, 80, 656], 325090.3), ([50, 80, 656], 325087.8)],
      'dolmabahce_palace': [([266, 0, 243], 49124.0), ([266, 0, 243], 49124.0)],
    },
    'hongkong': {
      'space_museum': [([22, 0, 227], 25840.6), ([22, 0, 227], 24765.9), ([22, 0, 227], 26655.6)],
      'old_supreme_court': [([74, 0, 152], 35752.1), ([74, 0, 152], 39173.1), ([74, 0, 152], 39235.6)],
    },
    'rio': {
      'museum_of_tomorrow': [([18, 0, 32], 3651.3), ([18, 0, 32], 3651.3)],
      'national_library': [([238, 0, 142], 83186.4), ([238, 0, 142], 83187.9)],
    },
  };

  for (final MapEntry(key: city, value: ref) in wRef.entries) {
    final root = '../../build/packs/$city/';
    test('$city: triangles of the full models = W', () async {
      if (!File('${root}models.pb').existsSync()) return; // pack not built
      final c = await City.load(FilePackSource(root));
      final pal = Palette.forCity(city);
      for (final MapEntry(key: id, value: refs) in ref.entries) {
        final m = c.models.firstWhere((m) => m.landmarkId == id);
        final g = modelTriangles(m, t, lightOf(pal));
        final z = zs(g).fold(0.0, (a, b) => a + b);
        final got = (counts(g), z);
        expect(
          refs.any((r) => listEquals(r.$1, got.$1) && (r.$2 - z).abs() <= 1),
          isTrue,
          reason: '$id: $got is none of $refs',
        );
        expect(counts(g).reduce((a, b) => a + b), lessThanOrEqualTo(m.tris), reason: id);
      }
    });
  }

  // Render test: the full models of the heaviest places, painter-sorted on the CPU (vertex colours;
  // the app draws them with depth and textures through Flutter GPU), day and night, into run/.
  const scenes = <(String, String, List<String>, double)>[
    ('prague', 'castle_bridge', ['prague_castle', 'bridge_tower', 'st_nicholas'], 225),
    ('prague', 'bridge', ['bridge_tower'], 200),
    ('moscow', 'red_square', ['spasskaya_tower', 'st_basils', 'upper_trading_rows', 'historical_museum'], 225),
    ('istanbul', 'sultanahmet', ['blue_mosque', 'hagia_sophia'], 200),
    ('istanbul', 'suleymaniye', ['suleymaniye'], 200),
    ('nyc', 'woolworth', ['woolworth'], 200),
    ('tokyo', 'zojoji', ['zojoji'], 200),
    ('hongkong', 'supreme_court', ['old_supreme_court'], 200),
    ('rio', 'library', ['national_library'], 200),
  ];
  for (final (city, name, ids, az) in scenes) {
    test('render $city $name', () async {
      final root = '../../build/packs/$city/';
      if (!File('${root}models.pb').existsSync()) return; // pack not built
      final c = await City.load(FilePackSource(root));
      final models = [for (final id in ids) c.models.firstWhere((m) => m.landmarkId == id)];
      for (final night in [false, true]) {
        final pal = night ? Palette.nightPalette : Palette.forCity(city);
        final img = await renderModels(models, pal, city, t, azimuthDeg: az);
        expect(img.width, 960);
        final dir = Directory('../../run/models3d')..createSync(recursive: true);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('${dir.path}/${city}_${name}_${night ? 'night' : 'day'}.png').writeAsBytesSync(png!.buffer.asUint8List());
      }
    });
  }
}

/// The models' meshes seen from [azimuthDeg] (0 = from the east, counter-clockwise) and above,
/// far to near (no depth buffer in tests).
Future<ui.Image> renderModels(
  List<ModelData> models,
  Palette pal,
  String city,
  Tuning t, {
  required double azimuthDeg,
}) {
  var x0 = double.infinity, y0 = double.infinity, x1 = -double.infinity, y1 = -double.infinity, z = 0.0;
  for (final m in models) {
    x0 = math.min(x0, m.minX);
    y0 = math.min(y0, m.minY);
    x1 = math.max(x1, m.maxX);
    y1 = math.max(y1, m.maxY);
    z += m.parts.isEmpty ? 0 : m.parts.first.baseZ;
  }
  z /= models.length;
  final cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
  final r = math.max(x1 - x0, y1 - y0) * 0.75 + 60;
  final a = azimuthDeg * math.pi / 180;
  final eye = P3(cx + math.cos(a) * r, cy + math.sin(a) * r, z + r * 0.45);
  final view = View3(Pose3(eye, P3(cx, cy, z + 20)), 960, 640, 50, far: 6000);
  final tris = <(double, List<double>, List<int>)>[];
  for (final m in models) {
    final mm = buildModelMeshes(m, pal, city, t);
    for (final mesh in [mm.walls, mm.stone, mm.roofs]) {
      final v = mesh.vertices, idx = mesh.indices;
      for (var k = 0; k + 2 < idx.length; k += 3) {
        final pts = <double>[];
        final cols = <int>[];
        var d = 0.0;
        var ok = true;
        for (var j = 0; j < 3; j++) {
          final o = idx[k + j] * Mesh3.stride;
          final s = view.toScreen(v[o], v[o + 1], v[o + 2]);
          if (s == null) {
            ok = false;
            break;
          }
          pts.addAll([s.$1, s.$2]);
          d += view.depth(v[o], v[o + 1], v[o + 2]);
          cols.add(ui.Color.from(alpha: 1, red: v[o + 4], green: v[o + 5], blue: v[o + 6]).toARGB32());
        }
        if (ok) tris.add((d, pts, cols));
      }
    }
  }
  tris.sort((p, q) => q.$1.compareTo(p.$1));
  final rec = ui.PictureRecorder();
  final canvas = ui.Canvas(rec);
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 0, 960, 640),
    ui.Paint()..color = ui.Color(pal.night ? Tokens.colorWorldSkyNightHorizon : Tokens.colorWorldSkyHorizon),
  );
  final pos = Float32List(tris.length * 6);
  final col = Int32List(tris.length * 3);
  for (var i = 0; i < tris.length; i++) {
    pos.setAll(i * 6, tris[i].$2);
    col.setAll(i * 3, tris[i].$3);
  }
  canvas.drawVertices(ui.Vertices.raw(ui.VertexMode.triangles, pos, colors: col), ui.BlendMode.dst, ui.Paint());
  return rec.endRecording().toImage(960, 640);
}
