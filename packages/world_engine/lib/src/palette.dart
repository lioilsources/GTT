import 'dart:ui';

import 'package:shared_gen/citypack_pb.dart';
import 'package:shared_gen/shared_gen.dart';

/// World colours and lighting, read from design/tokens.json through shared_gen.
class Palette {
  const Palette._({
    required this.land,
    required this.water,
    required this.park,
    required this.plaza,
    required this.rail,
    required this.pedestrian,
    required this.sidewalk,
    required this.asphalt,
    required this.alley,
    required this.marking,
    required this.centerLine,
    required this.bridgeDeck,
    required this.bridgeEdge,
    required this.tunnel,
    required this.facades,
    required this.landmark,
    required this.modelRoof,
    required this.roofLight,
    required this.sunX,
    required this.sunY,
    required this.ambient,
    required this.night,
    required this.shadow,
    this.inks = const [],
    this.roof,
    this.roofEdge,
    this.castShadow,
  });

  final Color land, water, park, plaza, rail, pedestrian, sidewalk, asphalt, alley, marking, centerLine;
  final Color bridgeDeck, bridgeEdge, tunnel, landmark;
  final List<Color> facades;

  /// Landmark roof plans (specs/models.md "Pohled shora"): `color.model.<day|night>.roof`, times
  /// 0.7 + 0.1 × shade. No city has a `color.city.<id>.modelRoof` override yet; one would go here.
  final Color modelRoof;

  /// Roof brightness relative to the facade.
  final double roofLight;

  /// Horizontal direction towards the sun in world space (lights walls facing it).
  final double sunX;
  final double sunY;
  final double ambient;
  final bool night;

  /// Ground shadow under the player's car, traffic and patrols (specs/style.md "shadow").
  final Color shadow;

  /// Risograph inks of the city (`color.city.<id>.inks`), empty when the city has none.
  final List<Color> inks;

  /// Flat roof colour (`color.city.<id>.roof`, specs/style.md v2); null = facade × [roofLight].
  final Color? roof;

  /// Parapet band along the roof outline; null = no band. Used only together with [roof].
  final Color? roofEdge;

  /// Building cast shadow on the ground (with alpha); null = no cast shadows.
  final Color? castShadow;

  /// Style A flat roofs: both `roof` and `roofEdge` are set (otherwise roofs stay v1).
  bool get flatRoofs => roof != null && roofEdge != null;

  /// The wet look of rain (specs/weather.md): road, sidewalk and alley colours × (1 − [k]),
  /// everything else as it is. [k] = `weather.wet_darken` × the rain amount of the blend.
  Palette wet(double k) {
    if (k <= 0) return this;
    final f = (1 - k).clamp(0.0, 1.0);
    Color dark(Color c) => Color.from(alpha: c.a, red: c.r * f, green: c.g * f, blue: c.b * f);
    return Palette._(
      land: land,
      water: water,
      park: park,
      plaza: plaza,
      rail: rail,
      pedestrian: pedestrian,
      sidewalk: dark(sidewalk),
      asphalt: dark(asphalt),
      alley: dark(alley),
      marking: marking,
      centerLine: centerLine,
      bridgeDeck: bridgeDeck,
      bridgeEdge: bridgeEdge,
      tunnel: tunnel,
      facades: facades,
      landmark: landmark,
      modelRoof: modelRoof,
      roofLight: roofLight,
      sunX: sunX,
      sunY: sunY,
      ambient: ambient,
      night: night,
      shadow: shadow,
      inks: inks,
      roof: roof,
      roofEdge: roofEdge,
      castShadow: castShadow,
    );
  }

  Color ground(GroundKind k) => switch (k) {
    GroundKind.WATER => water,
    GroundKind.PARK => park,
    GroundKind.PLAZA => plaza,
    GroundKind.RAIL => rail,
    GroundKind.PEDESTRIAN => pedestrian,
    _ => land,
  };

  static final day = Palette._(
    land: const Color(Tokens.colorWorldDayLand),
    water: const Color(Tokens.colorWorldDayWater),
    park: const Color(Tokens.colorWorldDayPark),
    plaza: const Color(Tokens.colorWorldDayPlaza),
    rail: const Color(Tokens.colorWorldDayRail),
    pedestrian: const Color(Tokens.colorWorldDayPedestrian),
    sidewalk: const Color(Tokens.colorWorldDaySidewalk),
    asphalt: const Color(Tokens.colorWorldDayAsphalt),
    alley: const Color(Tokens.colorWorldDayAlley),
    marking: const Color(Tokens.colorWorldDayMarking),
    centerLine: const Color(Tokens.colorWorldDayCenterLine),
    bridgeDeck: const Color(Tokens.colorWorldDayBridgeDeck),
    bridgeEdge: const Color(Tokens.colorWorldDayBridgeEdge),
    tunnel: const Color(Tokens.colorWorldDayTunnel),
    landmark: const Color(Tokens.colorWorldDayLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorWorldDayFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCarShadow),
  );

  static final _nyc = Palette._(
    land: const Color(Tokens.colorCityNycLand),
    water: const Color(Tokens.colorCityNycWater),
    park: const Color(Tokens.colorCityNycPark),
    plaza: const Color(Tokens.colorCityNycPlaza),
    rail: const Color(Tokens.colorCityNycRail),
    pedestrian: const Color(Tokens.colorCityNycPedestrian),
    sidewalk: const Color(Tokens.colorCityNycSidewalk),
    asphalt: const Color(Tokens.colorCityNycAsphalt),
    alley: const Color(Tokens.colorCityNycAlley),
    marking: const Color(Tokens.colorCityNycMarking),
    centerLine: const Color(Tokens.colorCityNycCenterLine),
    bridgeDeck: const Color(Tokens.colorCityNycBridgeDeck),
    bridgeEdge: const Color(Tokens.colorCityNycBridgeEdge),
    tunnel: const Color(Tokens.colorCityNycTunnel),
    landmark: const Color(Tokens.colorCityNycLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorCityNycFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCityNycShadow),
    roof: const Color(Tokens.colorCityNycRoof),
    roofEdge: const Color(Tokens.colorCityNycRoofEdge),
    castShadow: const Color(Tokens.colorCityNycCastShadow),
  );

  static final _prague = Palette._(
    land: const Color(Tokens.colorCityPragueLand),
    water: const Color(Tokens.colorCityPragueWater),
    park: const Color(Tokens.colorCityPraguePark),
    plaza: const Color(Tokens.colorCityPraguePlaza),
    rail: const Color(Tokens.colorCityPragueRail),
    pedestrian: const Color(Tokens.colorCityPraguePedestrian),
    sidewalk: const Color(Tokens.colorCityPragueSidewalk),
    asphalt: const Color(Tokens.colorCityPragueAsphalt),
    alley: const Color(Tokens.colorCityPragueAlley),
    marking: const Color(Tokens.colorCityPragueMarking),
    centerLine: const Color(Tokens.colorCityPragueCenterLine),
    bridgeDeck: const Color(Tokens.colorCityPragueBridgeDeck),
    bridgeEdge: const Color(Tokens.colorCityPragueBridgeEdge),
    tunnel: const Color(Tokens.colorCityPragueTunnel),
    landmark: const Color(Tokens.colorCityPragueLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorCityPragueFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCityPragueShadow),
    inks: [for (final c in Tokens.colorCityPragueInks) Color(c)],
  );

  static final _tokyo = Palette._(
    land: const Color(Tokens.colorCityTokyoLand),
    water: const Color(Tokens.colorCityTokyoWater),
    park: const Color(Tokens.colorCityTokyoPark),
    plaza: const Color(Tokens.colorCityTokyoPlaza),
    rail: const Color(Tokens.colorCityTokyoRail),
    pedestrian: const Color(Tokens.colorCityTokyoPedestrian),
    sidewalk: const Color(Tokens.colorCityTokyoSidewalk),
    asphalt: const Color(Tokens.colorCityTokyoAsphalt),
    alley: const Color(Tokens.colorCityTokyoAlley),
    marking: const Color(Tokens.colorCityTokyoMarking),
    centerLine: const Color(Tokens.colorCityTokyoCenterLine),
    bridgeDeck: const Color(Tokens.colorCityTokyoBridgeDeck),
    bridgeEdge: const Color(Tokens.colorCityTokyoBridgeEdge),
    tunnel: const Color(Tokens.colorCityTokyoTunnel),
    landmark: const Color(Tokens.colorCityTokyoLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorCityTokyoFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCityTokyoShadow),
    roof: const Color(Tokens.colorCityTokyoRoof),
    roofEdge: const Color(Tokens.colorCityTokyoRoofEdge),
    castShadow: const Color(Tokens.colorCityTokyoCastShadow),
  );

  static final _moscow = Palette._(
    land: const Color(Tokens.colorCityMoscowLand),
    water: const Color(Tokens.colorCityMoscowWater),
    park: const Color(Tokens.colorCityMoscowPark),
    plaza: const Color(Tokens.colorCityMoscowPlaza),
    rail: const Color(Tokens.colorCityMoscowRail),
    pedestrian: const Color(Tokens.colorCityMoscowPedestrian),
    sidewalk: const Color(Tokens.colorCityMoscowSidewalk),
    asphalt: const Color(Tokens.colorCityMoscowAsphalt),
    alley: const Color(Tokens.colorCityMoscowAlley),
    marking: const Color(Tokens.colorCityMoscowMarking),
    centerLine: const Color(Tokens.colorCityMoscowCenterLine),
    bridgeDeck: const Color(Tokens.colorCityMoscowBridgeDeck),
    bridgeEdge: const Color(Tokens.colorCityMoscowBridgeEdge),
    tunnel: const Color(Tokens.colorCityMoscowTunnel),
    landmark: const Color(Tokens.colorCityMoscowLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorCityMoscowFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCityMoscowShadow),
    roof: const Color(Tokens.colorCityMoscowRoof),
    roofEdge: const Color(Tokens.colorCityMoscowRoofEdge),
    castShadow: const Color(Tokens.colorCityMoscowCastShadow),
  );

  static final _istanbul = Palette._(
    land: const Color(Tokens.colorCityIstanbulLand),
    water: const Color(Tokens.colorCityIstanbulWater),
    park: const Color(Tokens.colorCityIstanbulPark),
    plaza: const Color(Tokens.colorCityIstanbulPlaza),
    rail: const Color(Tokens.colorCityIstanbulRail),
    pedestrian: const Color(Tokens.colorCityIstanbulPedestrian),
    sidewalk: const Color(Tokens.colorCityIstanbulSidewalk),
    asphalt: const Color(Tokens.colorCityIstanbulAsphalt),
    alley: const Color(Tokens.colorCityIstanbulAlley),
    marking: const Color(Tokens.colorCityIstanbulMarking),
    centerLine: const Color(Tokens.colorCityIstanbulCenterLine),
    bridgeDeck: const Color(Tokens.colorCityIstanbulBridgeDeck),
    bridgeEdge: const Color(Tokens.colorCityIstanbulBridgeEdge),
    tunnel: const Color(Tokens.colorCityIstanbulTunnel),
    landmark: const Color(Tokens.colorCityIstanbulLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorCityIstanbulFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCityIstanbulShadow),
    roof: const Color(Tokens.colorCityIstanbulRoof),
    roofEdge: const Color(Tokens.colorCityIstanbulRoofEdge),
    castShadow: const Color(Tokens.colorCityIstanbulCastShadow),
  );

  static final _rio = Palette._(
    land: const Color(Tokens.colorCityRioLand),
    water: const Color(Tokens.colorCityRioWater),
    park: const Color(Tokens.colorCityRioPark),
    plaza: const Color(Tokens.colorCityRioPlaza),
    rail: const Color(Tokens.colorCityRioRail),
    pedestrian: const Color(Tokens.colorCityRioPedestrian),
    sidewalk: const Color(Tokens.colorCityRioSidewalk),
    asphalt: const Color(Tokens.colorCityRioAsphalt),
    alley: const Color(Tokens.colorCityRioAlley),
    marking: const Color(Tokens.colorCityRioMarking),
    centerLine: const Color(Tokens.colorCityRioCenterLine),
    bridgeDeck: const Color(Tokens.colorCityRioBridgeDeck),
    bridgeEdge: const Color(Tokens.colorCityRioBridgeEdge),
    tunnel: const Color(Tokens.colorCityRioTunnel),
    landmark: const Color(Tokens.colorCityRioLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorCityRioFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCityRioShadow),
    roof: const Color(Tokens.colorCityRioRoof),
    roofEdge: const Color(Tokens.colorCityRioRoofEdge),
    castShadow: const Color(Tokens.colorCityRioCastShadow),
  );

  static final _hongkong = Palette._(
    land: const Color(Tokens.colorCityHongkongLand),
    water: const Color(Tokens.colorCityHongkongWater),
    park: const Color(Tokens.colorCityHongkongPark),
    plaza: const Color(Tokens.colorCityHongkongPlaza),
    rail: const Color(Tokens.colorCityHongkongRail),
    pedestrian: const Color(Tokens.colorCityHongkongPedestrian),
    sidewalk: const Color(Tokens.colorCityHongkongSidewalk),
    asphalt: const Color(Tokens.colorCityHongkongAsphalt),
    alley: const Color(Tokens.colorCityHongkongAlley),
    marking: const Color(Tokens.colorCityHongkongMarking),
    centerLine: const Color(Tokens.colorCityHongkongCenterLine),
    bridgeDeck: const Color(Tokens.colorCityHongkongBridgeDeck),
    bridgeEdge: const Color(Tokens.colorCityHongkongBridgeEdge),
    tunnel: const Color(Tokens.colorCityHongkongTunnel),
    landmark: const Color(Tokens.colorCityHongkongLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorCityHongkongFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCityHongkongShadow),
    roof: const Color(Tokens.colorCityHongkongRoof),
    roofEdge: const Color(Tokens.colorCityHongkongRoofEdge),
    castShadow: const Color(Tokens.colorCityHongkongCastShadow),
  );

  static final _havana = Palette._(
    land: const Color(Tokens.colorCityHavanaLand),
    water: const Color(Tokens.colorCityHavanaWater),
    park: const Color(Tokens.colorCityHavanaPark),
    plaza: const Color(Tokens.colorCityHavanaPlaza),
    rail: const Color(Tokens.colorCityHavanaRail),
    pedestrian: const Color(Tokens.colorCityHavanaPedestrian),
    sidewalk: const Color(Tokens.colorCityHavanaSidewalk),
    asphalt: const Color(Tokens.colorCityHavanaAsphalt),
    alley: const Color(Tokens.colorCityHavanaAlley),
    marking: const Color(Tokens.colorCityHavanaMarking),
    centerLine: const Color(Tokens.colorCityHavanaCenterLine),
    bridgeDeck: const Color(Tokens.colorCityHavanaBridgeDeck),
    bridgeEdge: const Color(Tokens.colorCityHavanaBridgeEdge),
    tunnel: const Color(Tokens.colorCityHavanaTunnel),
    landmark: const Color(Tokens.colorCityHavanaLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorCityHavanaFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCityHavanaShadow),
    roof: const Color(Tokens.colorCityHavanaRoof),
    roofEdge: const Color(Tokens.colorCityHavanaRoofEdge),
    castShadow: const Color(Tokens.colorCityHavanaCastShadow),
  );

  static final _paris = Palette._(
    land: const Color(Tokens.colorCityParisLand),
    water: const Color(Tokens.colorCityParisWater),
    park: const Color(Tokens.colorCityParisPark),
    plaza: const Color(Tokens.colorCityParisPlaza),
    rail: const Color(Tokens.colorCityParisRail),
    pedestrian: const Color(Tokens.colorCityParisPedestrian),
    sidewalk: const Color(Tokens.colorCityParisSidewalk),
    asphalt: const Color(Tokens.colorCityParisAsphalt),
    alley: const Color(Tokens.colorCityParisAlley),
    marking: const Color(Tokens.colorCityParisMarking),
    centerLine: const Color(Tokens.colorCityParisCenterLine),
    bridgeDeck: const Color(Tokens.colorCityParisBridgeDeck),
    bridgeEdge: const Color(Tokens.colorCityParisBridgeEdge),
    tunnel: const Color(Tokens.colorCityParisTunnel),
    landmark: const Color(Tokens.colorCityParisLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorCityParisFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCityParisShadow),
    roof: const Color(Tokens.colorCityParisRoof),
    roofEdge: const Color(Tokens.colorCityParisRoofEdge),
    castShadow: const Color(Tokens.colorCityParisCastShadow),
  );

  static final _london = Palette._(
    land: const Color(Tokens.colorCityLondonLand),
    water: const Color(Tokens.colorCityLondonWater),
    park: const Color(Tokens.colorCityLondonPark),
    plaza: const Color(Tokens.colorCityLondonPlaza),
    rail: const Color(Tokens.colorCityLondonRail),
    pedestrian: const Color(Tokens.colorCityLondonPedestrian),
    sidewalk: const Color(Tokens.colorCityLondonSidewalk),
    asphalt: const Color(Tokens.colorCityLondonAsphalt),
    alley: const Color(Tokens.colorCityLondonAlley),
    marking: const Color(Tokens.colorCityLondonMarking),
    centerLine: const Color(Tokens.colorCityLondonCenterLine),
    bridgeDeck: const Color(Tokens.colorCityLondonBridgeDeck),
    bridgeEdge: const Color(Tokens.colorCityLondonBridgeEdge),
    tunnel: const Color(Tokens.colorCityLondonTunnel),
    landmark: const Color(Tokens.colorCityLondonLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorCityLondonFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCityLondonShadow),
    roof: const Color(Tokens.colorCityLondonRoof),
    roofEdge: const Color(Tokens.colorCityLondonRoofEdge),
    castShadow: const Color(Tokens.colorCityLondonCastShadow),
  );

  static final _berlin = Palette._(
    land: const Color(Tokens.colorCityBerlinLand),
    water: const Color(Tokens.colorCityBerlinWater),
    park: const Color(Tokens.colorCityBerlinPark),
    plaza: const Color(Tokens.colorCityBerlinPlaza),
    rail: const Color(Tokens.colorCityBerlinRail),
    pedestrian: const Color(Tokens.colorCityBerlinPedestrian),
    sidewalk: const Color(Tokens.colorCityBerlinSidewalk),
    asphalt: const Color(Tokens.colorCityBerlinAsphalt),
    alley: const Color(Tokens.colorCityBerlinAlley),
    marking: const Color(Tokens.colorCityBerlinMarking),
    centerLine: const Color(Tokens.colorCityBerlinCenterLine),
    bridgeDeck: const Color(Tokens.colorCityBerlinBridgeDeck),
    bridgeEdge: const Color(Tokens.colorCityBerlinBridgeEdge),
    tunnel: const Color(Tokens.colorCityBerlinTunnel),
    landmark: const Color(Tokens.colorCityBerlinLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorCityBerlinFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCityBerlinShadow),
    roof: const Color(Tokens.colorCityBerlinRoof),
    roofEdge: const Color(Tokens.colorCityBerlinRoofEdge),
    castShadow: const Color(Tokens.colorCityBerlinCastShadow),
  );

  static final _rome = Palette._(
    land: const Color(Tokens.colorCityRomeLand),
    water: const Color(Tokens.colorCityRomeWater),
    park: const Color(Tokens.colorCityRomePark),
    plaza: const Color(Tokens.colorCityRomePlaza),
    rail: const Color(Tokens.colorCityRomeRail),
    pedestrian: const Color(Tokens.colorCityRomePedestrian),
    sidewalk: const Color(Tokens.colorCityRomeSidewalk),
    asphalt: const Color(Tokens.colorCityRomeAsphalt),
    alley: const Color(Tokens.colorCityRomeAlley),
    marking: const Color(Tokens.colorCityRomeMarking),
    centerLine: const Color(Tokens.colorCityRomeCenterLine),
    bridgeDeck: const Color(Tokens.colorCityRomeBridgeDeck),
    bridgeEdge: const Color(Tokens.colorCityRomeBridgeEdge),
    tunnel: const Color(Tokens.colorCityRomeTunnel),
    landmark: const Color(Tokens.colorCityRomeLandmark),
    modelRoof: const Color(Tokens.colorModelDayRoof),
    facades: [for (final c in Tokens.colorCityRomeFacades) Color(c)],
    roofLight: Tokens.lightDayRoofLight,
    sunX: Tokens.lightDaySunX,
    sunY: Tokens.lightDaySunY,
    ambient: Tokens.lightDayAmbient,
    night: false,
    shadow: const Color(Tokens.colorCityRomeShadow),
    roof: const Color(Tokens.colorCityRomeRoof),
    roofEdge: const Color(Tokens.colorCityRomeRoofEdge),
    castShadow: const Color(Tokens.colorCityRomeCastShadow),
  );

  /// Day palette of the city [cityId] (manifest id, specs/style.md): `color.city.<id>` with the
  /// shared `light.day`; a city without a skin gets [day]. Night stays [nightPalette] for all.
  static Palette forCity(String cityId) => switch (cityId) {
    'nyc' => _nyc,
    'prague' => _prague,
    'tokyo' => _tokyo,
    'moscow' => _moscow,
    'istanbul' => _istanbul,
    'rio' => _rio,
    'hongkong' => _hongkong,
    'havana' => _havana,
    'paris' => _paris,
    'london' => _london,
    'berlin' => _berlin,
    'rome' => _rome,
    _ => day,
  };

  static final nightPalette = Palette._(
    land: const Color(Tokens.colorWorldNightLand),
    water: const Color(Tokens.colorWorldNightWater),
    park: const Color(Tokens.colorWorldNightPark),
    plaza: const Color(Tokens.colorWorldNightPlaza),
    rail: const Color(Tokens.colorWorldNightRail),
    pedestrian: const Color(Tokens.colorWorldNightPedestrian),
    sidewalk: const Color(Tokens.colorWorldNightSidewalk),
    asphalt: const Color(Tokens.colorWorldNightAsphalt),
    alley: const Color(Tokens.colorWorldNightAlley),
    marking: const Color(Tokens.colorWorldNightMarking),
    centerLine: const Color(Tokens.colorWorldNightCenterLine),
    bridgeDeck: const Color(Tokens.colorWorldNightBridgeDeck),
    bridgeEdge: const Color(Tokens.colorWorldNightBridgeEdge),
    tunnel: const Color(Tokens.colorWorldNightTunnel),
    landmark: const Color(Tokens.colorWorldNightLandmark),
    modelRoof: const Color(Tokens.colorModelNightRoof),
    facades: [for (final c in Tokens.colorWorldNightFacades) Color(c)],
    roofLight: Tokens.lightNightRoofLight,
    sunX: Tokens.lightNightSunX,
    sunY: Tokens.lightNightSunY,
    ambient: Tokens.lightNightAmbient,
    night: true,
    shadow: const Color(Tokens.colorCarShadow),
  );
}

/// Whether the risograph pass runs (specs/style.md "Risograf"): `style.risograph.<city>` is true,
/// it is day, and the city has inks to print with. Unknown cities never get it.
bool risographEnabled(TuningStyle style, String cityId, {required bool night}) {
  if (night) return false;
  return style.risograph.toJson()[cityId] == true && Palette.forCity(cityId).inks.isNotEmpty;
}
