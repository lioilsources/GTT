import 'dart:ui';

import 'package:shared_gen/shared_gen.dart';

/// Night of a city (specs/citylook.md v2 "Noc"): tint of the shared night, glowing windows, lamps, neon.
class NightLook {
  const NightLook({
    required this.tint,
    required this.lit,
    required this.litA,
    required this.litB,
    required this.lamp,
    required this.neon,
    required this.neonShare,
    required this.neonMaxH,
    required this.neonEdge,
  });

  final Color tint;

  /// Share of glowing windows and their colours.
  final double lit;
  final Color litA, litB;

  /// Glow of a street lamp.
  final Color lamp;
  final List<Color> neon;
  final double neonShare, neonMaxH, neonEdge;

  Color tinted(Color c) => Color.from(alpha: c.a, red: c.r * tint.r, green: c.g * tint.g, blue: c.b * tint.b);

  /// Neon colour of a building's crown; null = none (landmarks, tall buildings, the rest of the share).
  Color? neonOf({required int seed, required double height, required int landmark}) {
    if (neon.isEmpty || landmark > 0 || height >= neonMaxH) return null;
    return ((seed >> 24) & 255) / 256 < neonShare ? neon[seed % neon.length] : null;
  }

  /// The night of [cityId]; null when the look or its night is off, or the city has none.
  static NightLook? of(String cityId, TuningLook look) {
    final n = look.night, c = _colours[cityId];
    final lit = n.lit.toJson()[cityId], share = n.neonShare.toJson()[cityId];
    if (!look.enabled || !n.enabled || c == null || lit is! num || share is! num) return null;
    return NightLook(
      tint: Color(c.tint),
      lit: lit.toDouble(),
      litA: Color(c.litA),
      litB: Color(c.litB),
      lamp: Color(c.lamp),
      neon: [for (final v in c.neon) Color(v)],
      neonShare: share.toDouble(),
      neonMaxH: n.neonMaxHM,
      neonEdge: n.neonEdgeM,
    );
  }
}

/// `color.city.<id>` keys of the night.
const _colours = <String, ({int tint, int litA, int litB, int lamp, List<int> neon})>{
  'nyc': (
    tint: Tokens.colorCityNycNightTint,
    litA: Tokens.colorCityNycNightLitA,
    litB: Tokens.colorCityNycNightLitB,
    lamp: Tokens.colorCityNycNightLamp,
    neon: Tokens.colorCityNycNeon,
  ),
  'prague': (
    tint: Tokens.colorCityPragueNightTint,
    litA: Tokens.colorCityPragueNightLitA,
    litB: Tokens.colorCityPragueNightLitB,
    lamp: Tokens.colorCityPragueNightLamp,
    neon: Tokens.colorCityPragueNeon,
  ),
  'tokyo': (
    tint: Tokens.colorCityTokyoNightTint,
    litA: Tokens.colorCityTokyoNightLitA,
    litB: Tokens.colorCityTokyoNightLitB,
    lamp: Tokens.colorCityTokyoNightLamp,
    neon: Tokens.colorCityTokyoNeon,
  ),
  'moscow': (
    tint: Tokens.colorCityMoscowNightTint,
    litA: Tokens.colorCityMoscowNightLitA,
    litB: Tokens.colorCityMoscowNightLitB,
    lamp: Tokens.colorCityMoscowNightLamp,
    neon: Tokens.colorCityMoscowNeon,
  ),
  'istanbul': (
    tint: Tokens.colorCityIstanbulNightTint,
    litA: Tokens.colorCityIstanbulNightLitA,
    litB: Tokens.colorCityIstanbulNightLitB,
    lamp: Tokens.colorCityIstanbulNightLamp,
    neon: Tokens.colorCityIstanbulNeon,
  ),
  'rio': (
    tint: Tokens.colorCityRioNightTint,
    litA: Tokens.colorCityRioNightLitA,
    litB: Tokens.colorCityRioNightLitB,
    lamp: Tokens.colorCityRioNightLamp,
    neon: Tokens.colorCityRioNeon,
  ),
  'hongkong': (
    tint: Tokens.colorCityHongkongNightTint,
    litA: Tokens.colorCityHongkongNightLitA,
    litB: Tokens.colorCityHongkongNightLitB,
    lamp: Tokens.colorCityHongkongNightLamp,
    neon: Tokens.colorCityHongkongNeon,
  ),
  'havana': (
    tint: Tokens.colorCityHavanaNightTint,
    litA: Tokens.colorCityHavanaNightLitA,
    litB: Tokens.colorCityHavanaNightLitB,
    lamp: Tokens.colorCityHavanaNightLamp,
    neon: Tokens.colorCityHavanaNeon,
  ),
  'paris': (
    tint: Tokens.colorCityParisNightTint,
    litA: Tokens.colorCityParisNightLitA,
    litB: Tokens.colorCityParisNightLitB,
    lamp: Tokens.colorCityParisNightLamp,
    neon: Tokens.colorCityParisNeon,
  ),
  'london': (
    tint: Tokens.colorCityLondonNightTint,
    litA: Tokens.colorCityLondonNightLitA,
    litB: Tokens.colorCityLondonNightLitB,
    lamp: Tokens.colorCityLondonNightLamp,
    neon: Tokens.colorCityLondonNeon,
  ),
  'berlin': (
    tint: Tokens.colorCityBerlinNightTint,
    litA: Tokens.colorCityBerlinNightLitA,
    litB: Tokens.colorCityBerlinNightLitB,
    lamp: Tokens.colorCityBerlinNightLamp,
    neon: Tokens.colorCityBerlinNeon,
  ),
  'rome': (
    tint: Tokens.colorCityRomeNightTint,
    litA: Tokens.colorCityRomeNightLitA,
    litB: Tokens.colorCityRomeNightLitB,
    lamp: Tokens.colorCityRomeNightLamp,
    neon: Tokens.colorCityRomeNeon,
  ),
  'tehran': (
    tint: Tokens.colorCityTehranNightTint,
    litA: Tokens.colorCityTehranNightLitA,
    litB: Tokens.colorCityTehranNightLitB,
    lamp: Tokens.colorCityTehranNightLamp,
    neon: Tokens.colorCityTehranNeon,
  ),
  'jakarta': (
    tint: Tokens.colorCityJakartaNightTint,
    litA: Tokens.colorCityJakartaNightLitA,
    litB: Tokens.colorCityJakartaNightLitB,
    lamp: Tokens.colorCityJakartaNightLamp,
    neon: Tokens.colorCityJakartaNeon,
  ),
  'buenosaires': (
    tint: Tokens.colorCityBuenosairesNightTint,
    litA: Tokens.colorCityBuenosairesNightLitA,
    litB: Tokens.colorCityBuenosairesNightLitB,
    lamp: Tokens.colorCityBuenosairesNightLamp,
    neon: Tokens.colorCityBuenosairesNeon,
  ),
  'mexicocity': (
    tint: Tokens.colorCityMexicocityNightTint,
    litA: Tokens.colorCityMexicocityNightLitA,
    litB: Tokens.colorCityMexicocityNightLitB,
    lamp: Tokens.colorCityMexicocityNightLamp,
    neon: Tokens.colorCityMexicocityNeon,
  ),
  'bangkok': (
    tint: Tokens.colorCityBangkokNightTint,
    litA: Tokens.colorCityBangkokNightLitA,
    litB: Tokens.colorCityBangkokNightLitB,
    lamp: Tokens.colorCityBangkokNightLamp,
    neon: Tokens.colorCityBangkokNeon,
  ),
  'mumbai': (
    tint: Tokens.colorCityMumbaiNightTint,
    litA: Tokens.colorCityMumbaiNightLitA,
    litB: Tokens.colorCityMumbaiNightLitB,
    lamp: Tokens.colorCityMumbaiNightLamp,
    neon: Tokens.colorCityMumbaiNeon,
  ),
  'sydney': (
    tint: Tokens.colorCitySydneyNightTint,
    litA: Tokens.colorCitySydneyNightLitA,
    litB: Tokens.colorCitySydneyNightLitB,
    lamp: Tokens.colorCitySydneyNightLamp,
    neon: Tokens.colorCitySydneyNeon,
  ),
  'miami': (
    tint: Tokens.colorCityMiamiNightTint,
    litA: Tokens.colorCityMiamiNightLitA,
    litB: Tokens.colorCityMiamiNightLitB,
    lamp: Tokens.colorCityMiamiNightLamp,
    neon: Tokens.colorCityMiamiNeon,
  ),
  'cairo': (
    tint: Tokens.colorCityCairoNightTint,
    litA: Tokens.colorCityCairoNightLitA,
    litB: Tokens.colorCityCairoNightLitB,
    lamp: Tokens.colorCityCairoNightLamp,
    neon: Tokens.colorCityCairoNeon,
  ),
  'seoul': (
    tint: Tokens.colorCitySeoulNightTint,
    litA: Tokens.colorCitySeoulNightLitA,
    litB: Tokens.colorCitySeoulNightLitB,
    lamp: Tokens.colorCitySeoulNightLamp,
    neon: Tokens.colorCitySeoulNeon,
  ),
};
