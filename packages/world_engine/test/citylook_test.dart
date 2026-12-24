import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

/// specs/citylook.md v1 (F-238): air and light per city; the same expectations as
/// web/test/citylook.test.ts.
void main() {
  Tuning load() => Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
  final tuning = load();
  final cities = tuning.look.air.hazeK.toJson().keys.toList();
  Palette pal(String c) => Palette.forCity(c).withAir(c, tuning.look);

  test('every city has its own sky, haze and light', () {
    expect(cities.length, CityId.values.length);
    final seen = <(int, int, int)>{};
    for (final c in cities) {
      final a = pal(c).air;
      expect(a, isNotNull, reason: c);
      expect(a!.start, lessThan(a.end), reason: c);
      expect(pal(c).horizon, a.haze);
      seen.add((a.zenith.toARGB32(), a.horizon.toARGB32(), a.haze.toARGB32()));
    }
    expect(seen.length, cities.length);
  });

  test('the ramp and the veil follow haze_k', () {
    final t = tuning.look.air, p = pal('cairo').air!, h = t.hazeK.cairo;
    expect(p.start, closeTo(500 + (t.nearStartM - 500) * h, 1e-9));
    expect(p.end, closeTo(1500 + (t.nearEndM - 1500) * h, 1e-9));
    expect(p.veilAt(0), closeTo(t.tint * h, 1e-9));
    expect(p.veilAt(1), closeTo((t.tint + t.veil) * h, 1e-9));
  });

  test('off: the switches, night and an unknown city keep the palette', () {
    final t = load();
    t.look.air.enabled = false;
    expect(identical(Palette.forCity('rio').withAir('rio', t.look), Palette.forCity('rio')), isTrue);
    t.look.air.enabled = true;
    t.look.enabled = false;
    expect(Palette.forCity('rio').withAir('rio', t.look).air, isNull);
    expect(Palette.nightPalette.withAir('rio', tuning.look).air, isNull);
    expect(Palette.day.withAir('atlantis', tuning.look).air, isNull);
  });

  test('the sun colours the sunlit part of ordinary walls only, wet roads keep the air', () {
    final p = pal('cairo'), sun = p.air!.sun;
    final shade = p.wallLight(-p.sunX, -p.sunY), lit = p.wallLight(p.sunX, p.sunY);
    expect(shade.r, closeTo(shade.b, 1e-9));
    expect(shade.r, closeTo(p.ambient, 1e-9));
    expect(lit.b, closeTo(p.ambient + (1 - p.ambient) * sun.b, 1e-6));
    final lm = p.wallLight(p.sunX, p.sunY, landmark: true);
    expect(lm.r, closeTo(lm.b, 1e-9));
    expect(p.wet(0.2).air, same(p.air));
    expect(p.wet(0.2).ambient, p.ambient);
  });

  test('every city has its own night; by day and off nothing changes', () {
    Palette night(String c) => Palette.nightPalette.withNight(c, tuning.look);
    for (final c in cities) {
      expect(night(c).nightLook, isNotNull, reason: c);
    }
    expect(night('havana').land, isNot(night('sydney').land));
    final hav = night('havana');
    expect(hav.wet(0.1).nightLook, same(hav.nightLook));
    expect(Palette.day.withNight('rio', tuning.look).nightLook, isNull);
    final t = load()..look.night.enabled = false;
    expect(identical(Palette.nightPalette.withNight('rio', t.look), Palette.nightPalette), isTrue);
  });

  test('glowing windows and neon follow the shares', () {
    int lit(String c) => FacadeTextures.litWindows(NightLook.of(c, tuning.look)!.lit, math.Random(1)).length;
    for (final c in cities) {
      expect(lit(c), greaterThanOrEqualTo(lit('havana')), reason: c);
      expect(FacadeTextures.litWindows(0.9, math.Random(2)), isNot(contains(0)));
    }
    final hk = NightLook.of('hongkong', tuning.look)!;
    final k = [for (var i = 0; i < 256; i++) i].where((i) => hk.neonOf(seed: i << 24, height: 20, landmark: 0) != null).length;
    expect(k / 256, closeTo(hk.neonShare, 0.01));
    expect(hk.neonOf(seed: 0, height: 80, landmark: 0), isNull);
    expect(hk.neonOf(seed: 0, height: 20, landmark: 2), isNull);
  });
}
