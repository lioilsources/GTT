import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

/// specs/citylook.md v3 "Fasády" (F-241); the same examples as web/test/facades.test.ts.
void main() {
  final t = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync()).look.facade;
  FacadeVariant v(double y) => (
    body: (top: y, bottom: y + 100),
    ground: (top: y + 110, bottom: y + 160),
    crown: (top: y + 170, bottom: y + 190),
  );
  FacadeArchetype arch(String id, {double weight = 1, List<String> districts = const [], Set<FacadeClass>? classes}) =>
      FacadeArchetype(
        id: id,
        classes: classes ?? {FacadeClass.low, FacadeClass.mid},
        weight: weight,
        districts: districts,
        tileM: 12,
        bays: 4,
        bodyM: 8,
        groundM: 5,
        crownM: 2,
        variants: [v(20), v(220)],
      );
  final all = [
    arch('a', weight: 3),
    arch('b'),
    arch('fort', districts: ['Fort'], weight: 4),
    arch('tower', classes: {FacadeClass.high}),
  ];

  test('class by height and footprint', () {
    expect(
      [facadeClass(t, 100, 8), facadeClass(t, 100, 20), facadeClass(t, 100, 45), facadeClass(t, 2000, 10), facadeClass(t, 2000, 20)],
      [FacadeClass.low, FacadeClass.mid, FacadeClass.high, FacadeClass.hall, FacadeClass.mid],
    );
    final b = BuildingData(
      xy: Float32List.fromList([0, 0, 10, 0, 10, 20, 0, 20]),
      ringEnds: Int32List.fromList([4]),
      roof: Uint16List(0),
      height: 20,
      minHeight: 0,
      landmark: 0,
      collide: false,
      seed: 1,
      cx: 0,
      cy: 0,
      radius: 0,
      wallU: Float32List(4),
    );
    expect(facadeFootprint(b), (area: 200.0, cx: 5.0, cy: 10.0));
  });

  test('weighted draw by the top byte of the seed, district archetypes only at home', () {
    String at(int b, String? d, [FacadeClass c = FacadeClass.low]) => pickArchetype(all, c, d, b << 24).id;
    expect([at(0, null), at(191, null), at(192, null), at(255, null)], ['a', 'a', 'b', 'b']);
    expect([at(0, 'Fort'), at(127, 'Fort'), at(128, 'Fort'), at(255, 'Colaba')], ['a', 'b', 'fort', 'b']);
    expect(at(10, null, FacadeClass.high), 'tower');
    expect(at(0, 'Fort', FacadeClass.hall), 'a');
  });

  test('bands: ground, whole bodies, crown; a low wall is body only; a part in the air has no ground', () {
    final a = all.first, x = a.variants.first;
    final b = wallBands(a, x, 23, onGround: true);
    expect([for (final q in b) (q.strip.bottom, q.strip.top)], [(180, 130), (120, 20), (120, 20), (210, 190)]);
    expect(b[0].f1, closeTo(5 / 23, 1e-9));
    expect(b[2].f1, closeTo(21 / 23, 1e-9));
    expect(b[3].f1, 1);
    expect(wallBands(a, x, 9, onGround: true), hasLength(1));
    expect(wallBands(a, x, 18, onGround: false), hasLength(3));
  });

  test('a wall holds a whole number of bays', () {
    final a = all.first;
    expect(facadeU(a, t, 9.4, 100, 0), (0, 0.75));
    expect(facadeU(a, t, 2, 100, 2 << 16), (0.5, 0.75));
    final (u0, u1) = facadeU(a, t, 1, 6, 0);
    expect(u0, closeTo(0.5, 1e-9));
    expect(u1, closeTo(7 / 12, 1e-9));
  });

  test('layout: another version or broken JSON is none', () {
    const strip = '"body":[20,120],"ground":[130,180],"crown":[190,210]';
    String j(int ver) =>
        '{"version":$ver,"width":512,"height":500,"plain":[8,16],"archetypes":[{"id":"a","classes":["low"],"weight":1,'
        '"districts":[],"tileM":12,"bays":4,"bodyM":8,"groundM":5,"crownM":2,"variants":[{$strip}]}]}';
    final l = FacadeLayout.parse(j(1))!;
    expect((l.plainX, l.plainY), (128, 12));
    expect(l.archetypes.single.variants.single.ground, (top: 130.0, bottom: 180.0));
    expect(FacadeLayout.parse(j(2)), isNull);
    expect(FacadeLayout.parse('{'), isNull);
    expect(halfRgba(Uint8List.fromList(List.filled(4 * 4 * 2, 8)), 4, 2), List.filled(2 * 4, 8));
  });

  test('havana: facades and roofs of a chunk are prepared in steps, then the same as at once', () async {
    const dir = '../../assets/cities/havana/facade/', root = '../../build/packs/havana/';
    if (!File('${dir}layout.json').existsSync() || !File('${root}manifest.pb').existsSync()) return;
    TestWidgetsFlutterBinding.ensureInitialized();
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final city = await City.load(_Pack(root));
    Future<FacadeAtlas> atlas() async =>
        (await FacadeAtlas.load((f) async => File('$dir$f').readAsBytes(), tuning.look, city.districtAt))!;
    final at = city.manifest.chunks.firstWhere(
      (c) => c.x == (city.startX / city.chunkM).floor() && c.y == (city.startY / city.chunkM).floor(),
    );
    final b = prepareChunk(await File('$root${chunkPath(at.x, at.y)}').readAsBytes()).buildings;
    final steps = (await atlas())..lazy = true, once = await atlas();
    steps.enqueue('c', b);
    expect(steps.ready('c'), isFalse);
    expect(steps.roofNow(b.first, -0.6, 0.8), isNull);
    var n = 0;
    while (!steps.ready('c')) {
      steps.warm(-0.6, 0.8, budgetUs: 200);
      n++;
    }
    expect(n, greaterThan(1));
    for (final x in b) {
      final p = steps.roofNow(x, -0.6, 0.8), q = once.roofOf(x, -0.6, 0.8);
      expect(p?.mesh.v, q?.mesh.v);
    }
  });
}

class _Pack implements PackSource {
  _Pack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) => File('$root$path').readAsBytes();
}
