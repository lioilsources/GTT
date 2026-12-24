import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:shared_gen/shared_gen.dart';

import 'chunk.dart';
import 'roofs.dart';

/// Painted facades of a city (specs/citylook.md v3 "Fasády"), port of web/src/render/facades.ts: the
/// atlas layout, which archetype a building gets and the bands of its walls. The atlas repeats along
/// the wall; its strips (body, ground, crown of every wall colour) lie above each other.
enum FacadeClass { low, mid, high, hall }

/// Atlas rows (px from the top) of one strip.
typedef FacadeStrip = ({double top, double bottom});
/// A strip `[top, bottom]` of layout.json.
FacadeStrip facadeStrip(Object? v) {
  final l = (v! as List).cast<num>();
  return (top: l[0].toDouble(), bottom: l[1].toDouble());
}

typedef FacadeVariant = ({FacadeStrip body, FacadeStrip ground, FacadeStrip crown});

class FacadeArchetype {
  const FacadeArchetype({
    required this.id,
    required this.classes,
    required this.weight,
    required this.districts,
    required this.tileM,
    required this.bays,
    required this.bodyM,
    required this.groundM,
    required this.crownM,
    required this.variants,
  });

  factory FacadeArchetype.fromJson(Map<String, Object?> j) {
    double d(String k) => (j[k]! as num).toDouble();
    const strip = facadeStrip;
    return FacadeArchetype(
      id: j['id']! as String,
      classes: {for (final c in j['classes']! as List) FacadeClass.values.byName(c as String)},
      weight: d('weight'),
      districts: (j['districts']! as List).cast<String>(),
      tileM: d('tileM'),
      bays: (j['bays']! as num).toInt(),
      bodyM: d('bodyM'),
      groundM: d('groundM'),
      crownM: d('crownM'),
      variants: [
        for (final v in (j['variants']! as List).cast<Map<String, Object?>>())
          (body: strip(v['body']), ground: strip(v['ground']), crown: strip(v['crown'])),
      ],
    );
  }

  final String id;
  final Set<FacadeClass> classes;
  final double weight;
  final List<String> districts;

  /// Width of the whole picture in metres and the bays in it; heights of the pieces.
  final double tileM;
  final int bays;
  final double bodyM, groundM, crownM;
  final List<FacadeVariant> variants;
}

class FacadeLayout {
  const FacadeLayout({required this.width, required this.height, required this.plain, required this.archetypes, this.roofs = const [], this.items = const {}});

  /// Null for another version, without archetypes or for broken JSON: the window texture stays.
  static FacadeLayout? parse(String json) {
    try {
      final j = jsonDecode(json) as Map<String, Object?>;
      final p = (j['plain']! as List).cast<num>();
      final all = [
        for (final a in (j['archetypes']! as List).cast<Map<String, Object?>>()) FacadeArchetype.fromJson(a),
      ];
      if (j['version'] != 1 || all.isEmpty || all.any((a) => a.variants.isEmpty)) return null;
      return FacadeLayout(
        width: (j['width']! as num).toDouble(),
        height: (j['height']! as num).toDouble(),
        plain: (top: p[0].toDouble(), bottom: p[1].toDouble()),
        archetypes: all,
        roofs: [for (final k in ((j['roofs'] as List?) ?? const []).cast<Map<String, Object?>>()) RoofKind.fromJson(k)],
        items: {
          for (final e in ((j['items'] as Map<String, Object?>?) ?? const {}).entries)
            e.key: roofItemFromJson(e.value! as Map<String, Object?>),
        },
      );
    } catch (_) {
      return null;
    }
  }

  final double width, height;
  final FacadeStrip plain;
  final List<FacadeArchetype> archetypes;

  /// Painted roofs (specs/citylook.md v5), empty = the plain roof colour.
  final List<RoofKind> roofs;
  final Map<String, RoofItem> items;

  /// A white pixel, by day and at night (roofs, parapets, neon).
  double get plainX => width / 4;
  double get plainY => (plain.top + plain.bottom) / 2;
}

/// Area (m²) of the outer ring and the centre of its box.
({double area, double cx, double cy}) facadeFootprint(BuildingData b) {
  final n = b.ringEnds.isEmpty ? 0 : b.ringEnds[0], xy = b.xy;
  var a = 0.0, x0 = double.infinity, y0 = double.infinity, x1 = -double.infinity, y1 = -double.infinity;
  for (var i = 0; i < n; i++) {
    final j = (i + 1) % n, x = xy[2 * i], y = xy[2 * i + 1];
    a += x * xy[2 * j + 1] - xy[2 * j] * y;
    x0 = math.min(x0, x);
    y0 = math.min(y0, y);
    x1 = math.max(x1, x);
    y1 = math.max(y1, y);
  }
  return (area: a.abs() / 2, cx: (x0 + x1) / 2, cy: (y0 + y1) / 2);
}

FacadeClass facadeClass(TuningLookFacade t, double area, double h) {
  if (area >= t.hallAreaM2 && h <= t.hallMaxHM) return FacadeClass.hall;
  return h < t.lowM
      ? FacadeClass.low
      : h >= t.highM
      ? FacadeClass.high
      : FacadeClass.mid;
}

/// Weighted draw among the archetypes of the class and district by bits 24–31 of the seed.
FacadeArchetype pickArchetype(List<FacadeArchetype> all, FacadeClass cls, String? district, int seed) {
  bool here(FacadeArchetype a) => a.districts.isEmpty || (district != null && a.districts.contains(district));
  var c = [
    for (final a in all)
      if (a.classes.contains(cls) && here(a)) a,
  ];
  if (c.isEmpty) c = [for (final a in all) if (a.districts.isEmpty) a];
  if (c.isEmpty) return all.first;
  final total = c.fold(0.0, (s, a) => s + a.weight);
  var r = ((seed >> 24) & 255) * total / 256;
  for (final a in c) {
    if (r < a.weight) return a;
    r -= a.weight;
  }
  return c.last;
}

/// One band of a wall from the foot up: fractions of its height, its strip.
typedef FacadeBand = ({double f0, double f1, FacadeStrip strip});

List<FacadeBand> wallBands(FacadeArchetype a, FacadeVariant v, double h, {required bool onGround}) {
  final tall = h >= a.groundM + a.crownM + a.bodyM / 2;
  final g = tall && onGround ? a.groundM : 0.0, c = tall ? a.crownM : 0.0, body = h - g - c;
  final n = math.max(1, (body / a.bodyM).round());
  return [
    if (g > 0) (f0: 0, f1: g / h, strip: v.ground),
    for (var i = 0; i < n; i++) (f0: (g + body * i / n) / h, f1: (g + body * (i + 1) / n) / h, strip: v.body),
    if (c > 0) (f0: (h - c) / h, f1: 1, strip: v.crown),
  ];
}

/// Texture u (in widths of the atlas) of a wall's ends: a whole number of bays, short pieces run on.
(double, double) facadeU(FacadeArchetype a, TuningLookFacade t, double len, double along, int seed) {
  final bay = a.tileM / a.bays;
  if (len < t.snapMin * bay) return (along / a.tileM, (along + len) / a.tileM);
  final from = (seed >> 16) & 3, n = math.max(1, (len / bay).round());
  return (from / a.bays, (from + n) / a.bays);
}

/// The atlas of a loaded city: layout, the day and night picture, the choice per building (cached).
class FacadeAtlas {
  FacadeAtlas({
    required this.layout,
    required this.t,
    required this.roofT,
    required this._day,
    required this._loadNight,
    required this.districtAt,
  });

  final FacadeLayout layout;
  final TuningLookFacade t;
  final TuningLookRoof roofT;
  final ui.Image _day;
  final Future<ui.Image?> Function() _loadNight;
  Future<ui.Image?>? _night;
  final String? Function(double x, double y) districtAt;

  /// The picture of a side; the night one is decoded when first asked for (memory).
  Future<ui.Image?> image({required bool night}) {
    if (!night) return Future.value(_day);
    return _night ??= _loadNight().then((i) {
      if (i != null) _nightPaint = _paint(i);
      return i;
    });
  }

  late final ui.Paint _dayPaint = _paint(_day);
  ui.Paint? _nightPaint;

  /// Paint of the top view; null while the night picture is still loading (then the window texture).
  ui.Paint? paint({required bool night}) {
    if (!night) return _dayPaint;
    if (_night == null) unawaited(image(night: true));
    return _nightPaint;
  }

  static ui.Paint _paint(ui.Image img) => ui.Paint()
    ..shader = ui.ImageShader(
      img,
      ui.TileMode.repeated,
      ui.TileMode.clamp,
      Float64List.fromList(const [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
      filterQuality: ui.FilterQuality.medium,
    );

  final _walls = Expando<({FacadeArchetype a, List<FacadeBand> bands})>();

  /// Archetype and bands of [b]; the choice depends only on the building, so it is made once.
  ({FacadeArchetype a, List<FacadeBand> bands}) of(BuildingData b) => _walls[b] ??= _choose(b);

  ({FacadeArchetype a, List<FacadeBand> bands}) _choose(BuildingData b) {
    final f = facadeFootprint(b);
    final a = pickArchetype(layout.archetypes, facadeClass(t, f.area, b.height), districtAt(f.cx, f.cy), b.seed);
    final onGround = b.minHeight <= 0.5;
    final h = math.max(b.height - (onGround ? 0 : b.minHeight), 0.1);
    return (a: a, bands: wallBands(a, a.variants[b.seed % a.variants.length], h, onGround: onGround));
  }

  /// Buildings whose choice and roof are still to be made, by chunk: cutting the roofs of a dense chunk
  /// takes tens of ms, so the game does it in small steps ([warm]) before the chunk is drawn with them.
  final _pending = <Object, List<BuildingData>>{};

  void enqueue(Object chunk, Iterable<BuildingData> buildings) => _pending[chunk] = buildings.toList();
  void forget(Object chunk) => _pending.remove(chunk);
  bool ready(Object chunk) => !_pending.containsKey(chunk);

  /// Prepares queued buildings for about [budgetUs] microseconds (null = all of them).
  void warm(double sunX, double sunY, {int? budgetUs}) {
    if (_pending.isEmpty) return;
    final sw = Stopwatch()..start();
    while (_pending.isNotEmpty) {
      final e = _pending.entries.first;
      while (e.value.isNotEmpty) {
        final b = e.value.removeLast();
        of(b);
        roofOf(b, sunX, sunY);
        if (budgetUs != null && sw.elapsedMicroseconds > budgetUs) return;
      }
      _pending.remove(e.key);
    }
  }

  /// [roofOf] without making it: null also while the chunk waits in [warm] and [lazy] is on (the game).
  bool lazy = false;
  ({RoofMesh mesh, List<PlacedItem> items})? roofNow(BuildingData b, double sunX, double sunY) =>
      lazy && _roofs[b] == null && _pending.isNotEmpty ? null : roofOf(b, sunX, sunY);

  final _roofs = Expando<({RoofMesh mesh, List<PlacedItem> items})>();
  double _sunX = double.nan, _sunY = double.nan;

  /// Roof of [b] cut to its material and the items on it; null = the plain roof (landmarks, no roofs in
  /// the atlas, switched off).
  ({RoofMesh mesh, List<PlacedItem> items})? roofOf(BuildingData b, double sunX, double sunY) {
    if (!roofT.enabled || layout.roofs.isEmpty || b.landmark > 0 || b.planShade >= 0) return null;
    assert(_sunX.isNaN || (_sunX == sunX && _sunY == sunY), 'the sun direction is one for all palettes');
    _sunX = sunX;
    _sunY = sunY;
    return _roofs[b] ??= _roof(b, sunX, sunY);
  }

  ({RoofMesh mesh, List<PlacedItem> items}) _roof(BuildingData b, double sunX, double sunY) {
    final f = facadeFootprint(b);
    final k = pickRoof(layout.roofs, facadeClass(t, f.area, b.height), districtAt(f.cx, f.cy), b.seed);
    final m = roofMesh(b, k, roofT, sunX, sunY);
    return (mesh: m, items: m.ridge ? const [] : roofItems(b, k, layout.items, roofT, m.box));
  }

  /// `assets/cities/<city>/facade/` through [read] (null = no such file); null without a whole atlas.
  static Future<FacadeAtlas?> load(
    Future<Uint8List?> Function(String file) read,
    TuningLook look,
    String? Function(double x, double y) districtAt,
  ) async {
    if (!look.enabled || !look.facade.enabled) return null;
    final j = await read('layout.json');
    final layout = j == null ? null : FacadeLayout.parse(utf8.decode(j));
    if (layout == null) return null;
    Future<ui.Image?> image(String f) async {
      final b = await read(f);
      if (b == null) return null;
      final codec = await ui.instantiateImageCodec(b);
      return (await codec.getNextFrame()).image;
    }

    try {
      final day = await image('day.webp');
      if (day == null) return null;
      return FacadeAtlas(layout: layout, t: look.facade, roofT: look.roof, day: day, loadNight: () => image('night.webp').catchError((_) => null), districtAt: districtAt);
    } catch (_) {
      return null;
    }
  }
}
