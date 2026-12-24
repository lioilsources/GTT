import 'dart:math' as math;
import 'dart:ui';

import 'package:shared_gen/shared_gen.dart';

import 'view3d.dart' show fogEndM, fogStartM;

/// Air of a city by day (specs/citylook.md): sky, haze over the 3D world and the veil of all views.
class Air {
  const Air({
    required this.zenith,
    required this.horizon,
    required this.haze,
    required this.start,
    required this.end,
    required this.tint,
    required this.veil,
    required this.veilInner,
    required this.ambient,
    required this.sun,
    required this.shadowRatio,
  });

  final Color zenith, horizon, haze;

  /// The haze ramp of the 3D views, metres from the eye.
  final double start, end;

  /// Veil opacity: [tint] everywhere plus [veil] towards the screen edge from [veilInner].
  final double tint, veil, veilInner;

  /// Light: the shaded part of a wall, the colour of the sun, shadow length per metre of height.
  final double ambient;
  final Color sun;
  final double shadowRatio;

  /// Veil opacity at [r] (distance from the screen middle ÷ half the diagonal).
  double veilAt(double r) {
    final x = ((r - veilInner) / math.max(1 - veilInner, 1e-6)).clamp(0.0, 1.0);
    return tint + veil * x * x * (3 - 2 * x);
  }

  /// The air of [cityId]; null when the look or its air is off, or the city has none.
  static Air? of(String cityId, TuningLook look) {
    final a = look.air, c = _colours[cityId];
    final h = a.hazeK.toJson()[cityId], amb = a.ambient.toJson()[cityId], sh = a.shadowRatio.toJson()[cityId];
    if (!look.enabled || !a.enabled || c == null || h is! num || amb is! num || sh is! num) return null;
    final k = h.toDouble();
    return Air(
      zenith: Color(c.zenith),
      horizon: Color(c.horizon),
      haze: Color(c.haze),
      start: fogStartM + (a.nearStartM - fogStartM) * k,
      end: fogEndM + (a.nearEndM - fogEndM) * k,
      tint: a.tint * k,
      veil: a.veil * k,
      veilInner: a.veilInner,
      ambient: amb.toDouble(),
      sun: Color(c.sun),
      shadowRatio: sh.toDouble(),
    );
  }
}

/// `color.city.<id>` keys of the air.
const _colours = <String, ({int zenith, int horizon, int haze, int sun})>{
  'nyc': (
    zenith: Tokens.colorCityNycSkyZenith,
    horizon: Tokens.colorCityNycSkyHorizon,
    haze: Tokens.colorCityNycHaze,
    sun: Tokens.colorCityNycSun,
  ),
  'prague': (
    zenith: Tokens.colorCityPragueSkyZenith,
    horizon: Tokens.colorCityPragueSkyHorizon,
    haze: Tokens.colorCityPragueHaze,
    sun: Tokens.colorCityPragueSun,
  ),
  'tokyo': (
    zenith: Tokens.colorCityTokyoSkyZenith,
    horizon: Tokens.colorCityTokyoSkyHorizon,
    haze: Tokens.colorCityTokyoHaze,
    sun: Tokens.colorCityTokyoSun,
  ),
  'moscow': (
    zenith: Tokens.colorCityMoscowSkyZenith,
    horizon: Tokens.colorCityMoscowSkyHorizon,
    haze: Tokens.colorCityMoscowHaze,
    sun: Tokens.colorCityMoscowSun,
  ),
  'istanbul': (
    zenith: Tokens.colorCityIstanbulSkyZenith,
    horizon: Tokens.colorCityIstanbulSkyHorizon,
    haze: Tokens.colorCityIstanbulHaze,
    sun: Tokens.colorCityIstanbulSun,
  ),
  'rio': (
    zenith: Tokens.colorCityRioSkyZenith,
    horizon: Tokens.colorCityRioSkyHorizon,
    haze: Tokens.colorCityRioHaze,
    sun: Tokens.colorCityRioSun,
  ),
  'hongkong': (
    zenith: Tokens.colorCityHongkongSkyZenith,
    horizon: Tokens.colorCityHongkongSkyHorizon,
    haze: Tokens.colorCityHongkongHaze,
    sun: Tokens.colorCityHongkongSun,
  ),
  'havana': (
    zenith: Tokens.colorCityHavanaSkyZenith,
    horizon: Tokens.colorCityHavanaSkyHorizon,
    haze: Tokens.colorCityHavanaHaze,
    sun: Tokens.colorCityHavanaSun,
  ),
  'paris': (
    zenith: Tokens.colorCityParisSkyZenith,
    horizon: Tokens.colorCityParisSkyHorizon,
    haze: Tokens.colorCityParisHaze,
    sun: Tokens.colorCityParisSun,
  ),
  'london': (
    zenith: Tokens.colorCityLondonSkyZenith,
    horizon: Tokens.colorCityLondonSkyHorizon,
    haze: Tokens.colorCityLondonHaze,
    sun: Tokens.colorCityLondonSun,
  ),
  'berlin': (
    zenith: Tokens.colorCityBerlinSkyZenith,
    horizon: Tokens.colorCityBerlinSkyHorizon,
    haze: Tokens.colorCityBerlinHaze,
    sun: Tokens.colorCityBerlinSun,
  ),
  'rome': (
    zenith: Tokens.colorCityRomeSkyZenith,
    horizon: Tokens.colorCityRomeSkyHorizon,
    haze: Tokens.colorCityRomeHaze,
    sun: Tokens.colorCityRomeSun,
  ),
  'tehran': (
    zenith: Tokens.colorCityTehranSkyZenith,
    horizon: Tokens.colorCityTehranSkyHorizon,
    haze: Tokens.colorCityTehranHaze,
    sun: Tokens.colorCityTehranSun,
  ),
  'jakarta': (
    zenith: Tokens.colorCityJakartaSkyZenith,
    horizon: Tokens.colorCityJakartaSkyHorizon,
    haze: Tokens.colorCityJakartaHaze,
    sun: Tokens.colorCityJakartaSun,
  ),
  'buenosaires': (
    zenith: Tokens.colorCityBuenosairesSkyZenith,
    horizon: Tokens.colorCityBuenosairesSkyHorizon,
    haze: Tokens.colorCityBuenosairesHaze,
    sun: Tokens.colorCityBuenosairesSun,
  ),
  'mexicocity': (
    zenith: Tokens.colorCityMexicocitySkyZenith,
    horizon: Tokens.colorCityMexicocitySkyHorizon,
    haze: Tokens.colorCityMexicocityHaze,
    sun: Tokens.colorCityMexicocitySun,
  ),
  'bangkok': (
    zenith: Tokens.colorCityBangkokSkyZenith,
    horizon: Tokens.colorCityBangkokSkyHorizon,
    haze: Tokens.colorCityBangkokHaze,
    sun: Tokens.colorCityBangkokSun,
  ),
  'mumbai': (
    zenith: Tokens.colorCityMumbaiSkyZenith,
    horizon: Tokens.colorCityMumbaiSkyHorizon,
    haze: Tokens.colorCityMumbaiHaze,
    sun: Tokens.colorCityMumbaiSun,
  ),
  'sydney': (
    zenith: Tokens.colorCitySydneySkyZenith,
    horizon: Tokens.colorCitySydneySkyHorizon,
    haze: Tokens.colorCitySydneyHaze,
    sun: Tokens.colorCitySydneySun,
  ),
  'miami': (
    zenith: Tokens.colorCityMiamiSkyZenith,
    horizon: Tokens.colorCityMiamiSkyHorizon,
    haze: Tokens.colorCityMiamiHaze,
    sun: Tokens.colorCityMiamiSun,
  ),
  'cairo': (
    zenith: Tokens.colorCityCairoSkyZenith,
    horizon: Tokens.colorCityCairoSkyHorizon,
    haze: Tokens.colorCityCairoHaze,
    sun: Tokens.colorCityCairoSun,
  ),
  'seoul': (
    zenith: Tokens.colorCitySeoulSkyZenith,
    horizon: Tokens.colorCitySeoulSkyHorizon,
    haze: Tokens.colorCitySeoulHaze,
    sun: Tokens.colorCitySeoulSun,
  ),
};
