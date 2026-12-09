import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:world_engine/world_engine.dart';

// Far scenery (specs/models.md v10 "Vzdálená silueta", "Lanovka", parity F-126, F-127): the cabin
// table of "Scénář", the cable sag, the pull-in of far vertices and the loading of models.pb.

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) => File('$root$path').readAsBytes();
}

pb.Models _models() => pb.Models(
  silhouettes: [
    pb.Silhouette(
      landmarkId: 'statue',
      part: pb.ModelPart(
        anchorX: 1000,
        anchorY: -2000,
        baseZDm: 500,
        // A triangle standing 30 m tall.
        positions: [-50, 0, 0, 50, 0, 0, 0, 0, 300],
        triangles: [0, 1, 2],
      ),
      massif: [10, 20, 30, 40, 50, 60, 70, 80, 90],
      massifN: 3,
      massifStepDm: 800,
    ),
  ],
  cableways: [
    pb.Cableway(id: 'cw', stations: [0, 0, 100, 4000, 0, 900, 4000, 3000, 2000]),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('cabinU (run 100 s, dwell 20 s, T 240 s)', () {
    test('span 0', () {
      for (final (t, u) in [(0.0, 0.0), (70.0, 0.5), (125.0, 1.0), (180.0, 0.6), (240.0, 0.0)]) {
        expect(cabinU(0, t, 100, 20), closeTo(u, 1e-9), reason: 't = $t');
      }
    });
    test('span 1: phase frac(0.618034) · 240', () {
      expect(cabinU(1, 0, 100, 20), closeTo(0.9167184, 1e-7));
    });
  });

  test('cable: sag_frac · L below the chord at mid-span, anchors at the ends', () {
    final sp = CableSpan(0, 0, 0, 10, 300, 400, 50);
    expect(sp.length, 500);
    expect(sp.cableZ(0, 0.03), 10);
    expect(sp.cableZ(1, 0.03), 50);
    expect(sp.cableZ(0.5, 0.03), closeTo(30 - 0.03 * 500, 1e-9));
    // Left cable to the left of a → b (north-west of a north-east span), gauge apart.
    final (lx, ly) = sp.cableXY(0, 1, 8);
    final (rx, ry) = sp.cableXY(0, -1, 8);
    expect(math.sqrt((lx - rx) * (lx - rx) + (ly - ry) * (ly - ry)), closeTo(8, 1e-9));
    expect(sp.dirX * ly - sp.dirY * lx, greaterThan(0));
  });

  test('far enlargement: real size near, d / ref beyond, capped far', () {
    expect(farScale(0, 800, 4), 1);
    expect(farScale(800, 800, 4), 1);
    expect(farScale(2000, 800, 4), closeTo(2.5, 1e-12));
    expect(farScale(10000, 800, 4), 4);
    expect(farScale(1500, 500, 4), closeTo(3, 1e-12));
    expect(farScale(5000, 500, 4), 4);
  });

  test('spans count over all cableways', () {
    final a = CablewayData('a', Float64List.fromList([0, 0, 0, 100, 0, 0, 200, 0, 0]));
    final b = CablewayData('b', Float64List.fromList([0, 0, 0, 0, 100, 0]));
    expect(
      [
        for (final s in cableSpans([a, b])) s.index,
      ],
      [0, 1, 2],
    );
  });

  test('pull-in: direction from the eye unchanged, nothing within r of the anchor past draw_m', () {
    const drawM = 1850.0;
    const e = P3(10, -20, 30);
    final view = View3(const Pose3(e, P3(1000, 3000, 300)), 400, 800, 60);
    double dist(P3 p) => math.sqrt(math.pow(p.x - e.x, 2) + math.pow(p.y - e.y, 2) + math.pow(p.z - e.z, 2));
    for (final a in const [P3(1500, 4000, 900), P3(-200, 5200, 1400), P3(300, 600, 40)]) {
      for (final r in const [0.0, 400.0, 1200.0]) {
        final d = dist(a);
        final k = pullInK(drawM, d, r);
        expect(k, closeTo(math.min(1, drawM / (d + r)), 1e-12));
        // The anchor and vertices r away from it in all axis directions.
        for (final (ox, oy, oz) in [
          (0.0, 0.0, 0.0),
          (r, 0.0, 0.0),
          (-r, 0.0, 0.0),
          (0.0, r, 0.0),
          (0.0, -r, 0.0),
          (0.0, 0.0, r),
        ]) {
          final p = P3(a.x + ox, a.y + oy, a.z + oz);
          final q = P3(e.x + (p.x - e.x) * k, e.y + (p.y - e.y) * k, e.z + (p.z - e.z) * k);
          expect(dist(q), lessThanOrEqualTo(math.max(drawM, dist(p)) + 1e-6));
          if (d + r > drawM) expect(dist(q), lessThanOrEqualTo(drawM + 1e-6));
          final s0 = view.toScreen(p.x, p.y, p.z), s1 = view.toScreen(q.x, q.y, q.z);
          if (s0 == null) continue;
          expect(s1!.$1, closeTo(s0.$1, 1e-6));
          expect(s1.$2, closeTo(s0.$2, 1e-6));
        }
        if (d + r > drawM) expect(d * k, closeTo(drawM * d / (d + r), 1e-6));
      }
    }
    expect(farHaze(200, 0.3), 0);
    expect(farHaze(1000, 0.3), closeTo(0.25, 1e-9));
    expect(farHaze(5000, 0.3), 0.3);
  });

  test('models.pb: silhouettes and cableways in metres; an older pack has none', () {
    final mp = modelsPackOf(_models());
    final s = mp.silhouettes.single;
    expect(s.landmarkId, 'statue');
    expect((s.ax, s.ay, s.baseZ), (100.0, -200.0, 50.0));
    // Absolute x, y; z = base + real height.
    expect(s.pos.sublist(6), [100.0, -200.0, 80.0]);
    expect(s.massifN, 3);
    expect(s.massifStepM, 80);
    expect(s.massif[4], 5);
    final c = mp.cableways.single;
    expect(c.id, 'cw');
    expect(c.stations, [0, 0, 10, 400, 0, 90, 400, 300, 200]);
    const light = (ambient: 0.7, sunX: -0.6, sunY: 0.8, roofLight: 1.0);
    expect(statueTris(s, light).vertexCount, 3);
    expect(massifTris(s, light).vertexCount, 2 * 4 * 3);

    final old = modelsPackOf(pb.Models());
    expect(old.silhouettes, isEmpty);
    expect(old.cableways, isEmpty);
    expect(loadModelsPack(0, null).cableways, isEmpty);
  });

  test('FarScenery: statue always, massif only far, cable car only within view_m', () {
    final t = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final mp = modelsPackOf(_models());
    final far = FarScenery(mp.silhouettes, mp.cableways, t.models);
    final pal = Palette.forCity('rio');
    final m = Mesh3();
    const horizon = ui.Color(Tokens.colorWorldSkyHorizon);
    double? ground(double x, double y) => 0;
    // Near the statue: statue (1 tri) + cable car (stations, 2 × 2 cables × segments, cabins).
    final near = far.build(m, pal, const P3(0, 0, 2), 0, 0, 0, horizon, ground);
    final ct = t.models.cableway;
    final cabled = 3 * 10 + 2 * 2 * ct.segments * 8 + 2 * 2 * (10 + 8);
    expect(near, 1 + cabled);
    // Far: massif too, statue pulled in to draw_m; the cable car out of view.
    m.clear();
    final eye = P3(100 + 4 * t.models.silhouette.drawM, -200, 50);
    final n = far.build(m, pal, eye, eye.x, eye.y, 0, horizon, ground);
    expect(n, 1 + 8);
    final v = m.vertices;
    var maxD = 0.0;
    for (var o = 0; o < v.length; o += Mesh3.stride) {
      final dx = v[o] - eye.x, dy = v[o + 1] - eye.y, dz = v[o + 2] - eye.z;
      maxD = math.max(maxD, math.sqrt(dx * dx + dy * dy + dz * dz));
    }
    expect(maxD, lessThanOrEqualTo(t.models.silhouette.drawM + 1e-3));
  });

  const rio = '../../build/packs/rio/';
  final hasRio = File('${rio}manifest.pb').existsSync();
  test('Rio: the Corcovado statue and the Sugarloaf cable car', () async {
    final city = await City.load(_FilePack(rio));
    expect(city.silhouettes.map((s) => s.landmarkId), contains('corcovado_summit'));
    final cw = city.cableways.singleWhere((c) => c.id == 'sugarloaf');
    expect(cw.stationCount, 3);
  }, skip: hasRio ? false : 'no Rio pack in build/packs');
}
