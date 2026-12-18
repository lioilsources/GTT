import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

// specs/style.md v1: city day palettes and the risograph switch.
void main() {
  test('nyc maps color.city.nyc with the shared light.day', () {
    final p = Palette.forCity('nyc');
    expect(p.land, const Color(Tokens.colorCityNycLand));
    expect(p.water, const Color(Tokens.colorCityNycWater));
    expect(p.asphalt, const Color(Tokens.colorCityNycAsphalt));
    expect(p.centerLine, const Color(Tokens.colorCityNycCenterLine));
    expect(p.landmark, const Color(Tokens.colorCityNycLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityNycFacades) Color(c)]);
    expect(p.shadow, const Color(Tokens.colorCityNycShadow));
    expect(p.roofLight, Tokens.lightDayRoofLight);
    expect(p.sunX, Tokens.lightDaySunX);
    expect(p.ambient, Tokens.lightDayAmbient);
    expect(p.night, isFalse);
    expect(p.inks, isEmpty);
  });

  test('prague maps color.city.prague including inks', () {
    final p = Palette.forCity('prague');
    expect(p.land, const Color(Tokens.colorCityPragueLand));
    expect(p.plaza, const Color(Tokens.colorCityPraguePlaza));
    expect(p.rail, const Color(Tokens.colorCityPragueRail));
    expect(p.bridgeEdge, const Color(Tokens.colorCityPragueBridgeEdge));
    expect(p.facades, [for (final c in Tokens.colorCityPragueFacades) Color(c)]);
    expect(p.shadow, const Color(Tokens.colorCityPragueShadow));
    expect(p.inks, [for (final c in Tokens.colorCityPragueInks) Color(c)]);
    expect(p.roofLight, Tokens.lightDayRoofLight);
  });

  test('tokyo maps color.city.tokyo with flat roofs and cast shadows, no inks', () {
    final p = Palette.forCity('tokyo');
    expect(p.land, const Color(Tokens.colorCityTokyoLand));
    expect(p.asphalt, const Color(Tokens.colorCityTokyoAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityTokyoLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityTokyoFacades) Color(c)]);
    expect(p.shadow, const Color(Tokens.colorCityTokyoShadow));
    expect(p.roof, const Color(Tokens.colorCityTokyoRoof));
    expect(p.castShadow, const Color(Tokens.colorCityTokyoCastShadow));
    expect(p.flatRoofs, isTrue);
    expect(p.inks, isEmpty);
  });

  test('moscow (style E) maps color.city.moscow: black roof edges, cast shadows, no inks', () {
    final p = Palette.forCity('moscow');
    expect(p.land, const Color(Tokens.colorCityMoscowLand));
    expect(p.asphalt, const Color(Tokens.colorCityMoscowAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityMoscowLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityMoscowFacades) Color(c)]);
    expect(p.shadow, const Color(Tokens.colorCityMoscowShadow));
    expect(p.roof, const Color(Tokens.colorCityMoscowRoof));
    expect(p.roofEdge, const Color(Tokens.colorCityMoscowRoofEdge));
    expect(p.castShadow, const Color(Tokens.colorCityMoscowCastShadow));
    expect(p.flatRoofs, isTrue);
    expect(p.inks, isEmpty);
  });

  test('istanbul (style F) maps color.city.istanbul: terracotta roofs, light roof edges, cast shadows, no inks', () {
    final p = Palette.forCity('istanbul');
    expect(p.land, const Color(Tokens.colorCityIstanbulLand));
    expect(p.asphalt, const Color(Tokens.colorCityIstanbulAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityIstanbulLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityIstanbulFacades) Color(c)]);
    expect(p.shadow, const Color(Tokens.colorCityIstanbulShadow));
    expect(p.roof, const Color(Tokens.colorCityIstanbulRoof));
    expect(p.roofEdge, const Color(Tokens.colorCityIstanbulRoofEdge));
    expect(p.castShadow, const Color(Tokens.colorCityIstanbulCastShadow));
    expect(p.flatRoofs, isTrue);
    expect(p.inks, isEmpty);
  });

  test('rio (style G) maps color.city.rio: terracotta roofs, lime white roof edges, cast shadows, no inks', () {
    final p = Palette.forCity('rio');
    expect(p.land, const Color(Tokens.colorCityRioLand));
    expect(p.asphalt, const Color(Tokens.colorCityRioAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityRioLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityRioFacades) Color(c)]);
    expect(p.shadow, const Color(Tokens.colorCityRioShadow));
    expect(p.roof, const Color(Tokens.colorCityRioRoof));
    expect(p.roofEdge, const Color(Tokens.colorCityRioRoofEdge));
    expect(p.castShadow, const Color(Tokens.colorCityRioCastShadow));
    expect(p.flatRoofs, isTrue);
    expect(p.inks, isEmpty);
  });

  test('hongkong (style H) maps color.city.hongkong: grey-green roofs, light roof edges, cast shadows, no inks', () {
    final p = Palette.forCity('hongkong');
    expect(p.land, const Color(Tokens.colorCityHongkongLand));
    expect(p.asphalt, const Color(Tokens.colorCityHongkongAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityHongkongLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityHongkongFacades) Color(c)]);
    expect(p.shadow, const Color(Tokens.colorCityHongkongShadow));
    expect(p.roof, const Color(Tokens.colorCityHongkongRoof));
    expect(p.roofEdge, const Color(Tokens.colorCityHongkongRoofEdge));
    expect(p.castShadow, const Color(Tokens.colorCityHongkongCastShadow));
    expect(p.flatRoofs, isTrue);
    expect(p.inks, isEmpty);
  });

  test('havana maps color.city.havana: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('havana');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityHavanaLand));
    expect(p.water, const Color(Tokens.colorCityHavanaWater));
    expect(p.asphalt, const Color(Tokens.colorCityHavanaAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityHavanaLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityHavanaFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityHavanaRoof));
    expect(p.castShadow, const Color(Tokens.colorCityHavanaCastShadow));
    expect(p.inks, isEmpty);
  });

  test('paris maps color.city.paris: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('paris');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityParisLand));
    expect(p.water, const Color(Tokens.colorCityParisWater));
    expect(p.asphalt, const Color(Tokens.colorCityParisAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityParisLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityParisFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityParisRoof));
    expect(p.castShadow, const Color(Tokens.colorCityParisCastShadow));
    expect(p.inks, isEmpty);
  });

  test('london maps color.city.london: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('london');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityLondonLand));
    expect(p.water, const Color(Tokens.colorCityLondonWater));
    expect(p.asphalt, const Color(Tokens.colorCityLondonAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityLondonLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityLondonFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityLondonRoof));
    expect(p.castShadow, const Color(Tokens.colorCityLondonCastShadow));
    expect(p.inks, isEmpty);
  });

  test('berlin maps color.city.berlin: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('berlin');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityBerlinLand));
    expect(p.water, const Color(Tokens.colorCityBerlinWater));
    expect(p.asphalt, const Color(Tokens.colorCityBerlinAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityBerlinLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityBerlinFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityBerlinRoof));
    expect(p.castShadow, const Color(Tokens.colorCityBerlinCastShadow));
    expect(p.inks, isEmpty);
  });

  test('rome maps color.city.rome: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('rome');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityRomeLand));
    expect(p.water, const Color(Tokens.colorCityRomeWater));
    expect(p.asphalt, const Color(Tokens.colorCityRomeAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityRomeLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityRomeFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityRomeRoof));
    expect(p.castShadow, const Color(Tokens.colorCityRomeCastShadow));
    expect(p.inks, isEmpty);
  });

  test('tehran maps color.city.tehran: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('tehran');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityTehranLand));
    expect(p.water, const Color(Tokens.colorCityTehranWater));
    expect(p.asphalt, const Color(Tokens.colorCityTehranAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityTehranLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityTehranFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityTehranRoof));
    expect(p.castShadow, const Color(Tokens.colorCityTehranCastShadow));
    expect(p.inks, isEmpty);
  });

  test('jakarta maps color.city.jakarta: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('jakarta');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityJakartaLand));
    expect(p.water, const Color(Tokens.colorCityJakartaWater));
    expect(p.asphalt, const Color(Tokens.colorCityJakartaAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityJakartaLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityJakartaFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityJakartaRoof));
    expect(p.castShadow, const Color(Tokens.colorCityJakartaCastShadow));
    expect(p.inks, isEmpty);
  });

  test('buenosaires maps color.city.buenosaires: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('buenosaires');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityBuenosairesLand));
    expect(p.water, const Color(Tokens.colorCityBuenosairesWater));
    expect(p.asphalt, const Color(Tokens.colorCityBuenosairesAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityBuenosairesLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityBuenosairesFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityBuenosairesRoof));
    expect(p.castShadow, const Color(Tokens.colorCityBuenosairesCastShadow));
    expect(p.inks, isEmpty);
  });

  test('mexicocity maps color.city.mexicocity: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('mexicocity');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityMexicocityLand));
    expect(p.water, const Color(Tokens.colorCityMexicocityWater));
    expect(p.asphalt, const Color(Tokens.colorCityMexicocityAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityMexicocityLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityMexicocityFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityMexicocityRoof));
    expect(p.castShadow, const Color(Tokens.colorCityMexicocityCastShadow));
    expect(p.inks, isEmpty);
  });

  test('bangkok maps color.city.bangkok: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('bangkok');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityBangkokLand));
    expect(p.water, const Color(Tokens.colorCityBangkokWater));
    expect(p.asphalt, const Color(Tokens.colorCityBangkokAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityBangkokLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityBangkokFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityBangkokRoof));
    expect(p.castShadow, const Color(Tokens.colorCityBangkokCastShadow));
    expect(p.inks, isEmpty);
  });

  test('mumbai maps color.city.mumbai: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('mumbai');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityMumbaiLand));
    expect(p.water, const Color(Tokens.colorCityMumbaiWater));
    expect(p.asphalt, const Color(Tokens.colorCityMumbaiAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityMumbaiLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityMumbaiFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityMumbaiRoof));
    expect(p.castShadow, const Color(Tokens.colorCityMumbaiCastShadow));
    expect(p.inks, isEmpty);
  });

  test('sydney maps color.city.sydney: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('sydney');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCitySydneyLand));
    expect(p.water, const Color(Tokens.colorCitySydneyWater));
    expect(p.asphalt, const Color(Tokens.colorCitySydneyAsphalt));
    expect(p.landmark, const Color(Tokens.colorCitySydneyLandmark));
    expect(p.facades, [for (final c in Tokens.colorCitySydneyFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCitySydneyRoof));
    expect(p.castShadow, const Color(Tokens.colorCitySydneyCastShadow));
    expect(p.inks, isEmpty);
  });

  test('miami maps color.city.miami: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('miami');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityMiamiLand));
    expect(p.water, const Color(Tokens.colorCityMiamiWater));
    expect(p.asphalt, const Color(Tokens.colorCityMiamiAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityMiamiLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityMiamiFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityMiamiRoof));
    expect(p.castShadow, const Color(Tokens.colorCityMiamiCastShadow));
    expect(p.inks, isEmpty);
  });

  test('cairo maps color.city.cairo: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('cairo');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCityCairoLand));
    expect(p.water, const Color(Tokens.colorCityCairoWater));
    expect(p.asphalt, const Color(Tokens.colorCityCairoAsphalt));
    expect(p.landmark, const Color(Tokens.colorCityCairoLandmark));
    expect(p.facades, [for (final c in Tokens.colorCityCairoFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCityCairoRoof));
    expect(p.castShadow, const Color(Tokens.colorCityCairoCastShadow));
    expect(p.inks, isEmpty);
  });

  test('seoul maps color.city.seoul: own skin, cast shadows, no inks', () {
    final p = Palette.forCity('seoul');
    expect(identical(p, Palette.day), isFalse);
    expect(p.land, const Color(Tokens.colorCitySeoulLand));
    expect(p.water, const Color(Tokens.colorCitySeoulWater));
    expect(p.asphalt, const Color(Tokens.colorCitySeoulAsphalt));
    expect(p.landmark, const Color(Tokens.colorCitySeoulLandmark));
    expect(p.facades, [for (final c in Tokens.colorCitySeoulFacades) Color(c)]);
    expect(p.roof, const Color(Tokens.colorCitySeoulRoof));
    expect(p.castShadow, const Color(Tokens.colorCitySeoulCastShadow));
    expect(p.inks, isEmpty);
  });

  test('unknown city falls back to color.world.day', () {
    final p = Palette.forCity('atlantis');
    expect(identical(p, Palette.day), isTrue);
    expect(p.land, const Color(Tokens.colorWorldDayLand));
    expect(p.shadow, const Color(Tokens.colorCarShadow));
  });

  test('v2: nyc has flat roofs and cast shadows, the others stay v1', () {
    final nyc = Palette.forCity('nyc');
    expect(nyc.roof, const Color(Tokens.colorCityNycRoof));
    expect(nyc.roofEdge, const Color(Tokens.colorCityNycRoofEdge));
    expect(nyc.castShadow, const Color(Tokens.colorCityNycCastShadow));
    expect(nyc.flatRoofs, isTrue);
    for (final p in [Palette.forCity('prague'), Palette.forCity('atlantis'), Palette.nightPalette]) {
      expect(p.flatRoofs, isFalse);
      expect(p.roofEdge, isNull);
      expect(p.castShadow, isNull);
    }
  });

  test('night keeps the shared palette and the old shadow', () {
    expect(Palette.nightPalette.night, isTrue);
    expect(Palette.nightPalette.shadow, const Color(Tokens.colorCarShadow));
  });

  group('risographEnabled', () {
    final style = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync()).style;

    test('follows style.risograph.<city> by day', () {
      style.risograph
        ..prague = true
        ..nyc = false;
      expect(risographEnabled(style, 'prague', night: false), isTrue);
      expect(risographEnabled(style, 'nyc', night: false), isFalse);
    });

    test('never at night', () {
      style.risograph.prague = true;
      expect(risographEnabled(style, 'prague', night: true), isFalse);
    });

    test('never for an unknown city or a city without inks', () {
      style.risograph.nyc = true;
      expect(risographEnabled(style, 'atlantis', night: false), isFalse);
      expect(risographEnabled(style, 'nyc', night: false), isFalse);
    });

    test('content: Prague on, NYC, Tokyo and Moscow off', () {
      final s = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync()).style;
      expect(risographEnabled(s, 'prague', night: false), isTrue);
      expect(risographEnabled(s, 'nyc', night: false), isFalse);
      expect(risographEnabled(s, 'tokyo', night: false), isFalse);
      expect(risographEnabled(s, 'moscow', night: false), isFalse);
      expect(risographEnabled(s, 'istanbul', night: false), isFalse);
    });
  });

  test('wet (specs/weather.md): road, sidewalk and alley × (1 − k), the rest unchanged', () {
    final p = Palette.forCity('nyc');
    expect(identical(p.wet(0), p), isTrue);
    final w = p.wet(0.25);
    for (final (a, b) in [(p.asphalt, w.asphalt), (p.sidewalk, w.sidewalk), (p.alley, w.alley)]) {
      expect(b.r, closeTo(a.r * 0.75, 1e-6));
      expect(b.g, closeTo(a.g * 0.75, 1e-6));
      expect(b.b, closeTo(a.b * 0.75, 1e-6));
      expect(b.a, a.a);
    }
    expect(
      [w.land, w.water, w.marking, w.bridgeDeck, w.roof, w.shadow, w.night],
      [p.land, p.water, p.marking, p.bridgeDeck, p.roof, p.shadow, p.night],
    );
    expect(Palette.forCity('prague').wet(0.2).inks, Palette.forCity('prague').inks);
  });
}
