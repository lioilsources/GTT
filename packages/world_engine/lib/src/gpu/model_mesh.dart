import 'dart:ui' as ui;

import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';

import '../models.dart';
import '../palette.dart';
import 'mesh3.dart';

/// Role colours of landmark models (specs/models.md v2 "Role a barvy"): `color.model.*` of the day
/// or night, by day the city's `color.city.*.model*` override (W `roleColors`). Indexed by
/// `ModelRole`.
List<ui.Color> modelRoleColors(String cityId, {required bool night}) {
  if (night) {
    return const [
      ui.Color(Tokens.colorModelNightWall),
      ui.Color(Tokens.colorModelNightRoof),
      ui.Color(Tokens.colorModelNightCopper),
      ui.Color(Tokens.colorModelNightStone),
      ui.Color(Tokens.colorModelNightGlass),
      ui.Color(Tokens.colorModelNightGold),
      ui.Color(Tokens.colorModelNightSlate),
    ];
  }
  // City overrides (null = the shared colour); `roof` is never overridden (the roof plan colour).
  final (int? wall, int? copper, int? stone, int? glass, int? gold) = switch (cityId) {
    'nyc' => (
      Tokens.colorCityNycModelWall,
      null,
      Tokens.colorCityNycModelStone,
      Tokens.colorCityNycModelGlass,
      Tokens.colorCityNycModelGold,
    ),
    'tokyo' => (
      Tokens.colorCityTokyoModelWall,
      Tokens.colorCityTokyoModelCopper,
      null,
      Tokens.colorCityTokyoModelGlass,
      Tokens.colorCityTokyoModelGold,
    ),
    'moscow' => (
      Tokens.colorCityMoscowModelWall,
      Tokens.colorCityMoscowModelCopper,
      Tokens.colorCityMoscowModelStone,
      Tokens.colorCityMoscowModelGlass,
      Tokens.colorCityMoscowModelGold,
    ),
    'istanbul' => (
      Tokens.colorCityIstanbulModelWall,
      Tokens.colorCityIstanbulModelCopper,
      Tokens.colorCityIstanbulModelStone,
      Tokens.colorCityIstanbulModelGlass,
      Tokens.colorCityIstanbulModelGold,
    ),
    'rio' => (
      Tokens.colorCityRioModelWall,
      Tokens.colorCityRioModelCopper,
      Tokens.colorCityRioModelStone,
      Tokens.colorCityRioModelGlass,
      Tokens.colorCityRioModelGold,
    ),
    _ => (null, null, null, null, null),
  };
  return [
    ui.Color(wall ?? Tokens.colorModelDayWall),
    const ui.Color(Tokens.colorModelDayRoof),
    ui.Color(copper ?? Tokens.colorModelDayCopper),
    ui.Color(stone ?? Tokens.colorModelDayStone),
    ui.Color(glass ?? Tokens.colorModelDayGlass),
    ui.Color(gold ?? Tokens.colorModelDayGold),
    const ui.Color(Tokens.colorModelDaySlate),
  ];
}

/// The three meshes of a full model (specs/models.md v2 "Fasáda"): window walls (facade texture
/// of buildings), stone walls (lancet bays) and roofs (seams).
typedef ModelMeshes3 = ({Mesh3 walls, Mesh3 stone, Mesh3 roofs});

/// Builds the meshes of model [m] in palette [pal] of city [cityId] (port of W `modelTris`).
ModelMeshes3 buildModelMeshes(ModelData m, Palette pal, String cityId, Tuning t, {bool relief = true}) {
  final cols = modelRoleColors(cityId, night: pal.night);
  final g = modelTriangles(m, t, (
    ambient: pal.ambient,
    sunX: pal.sunX,
    sunY: pal.sunY,
    roofLight: pal.roofLight,
  ), relief: relief);
  Mesh3 mesh(ModelMeshKind k) {
    final v = g[k]!.v;
    final n = v.length ~/ modelVertexStride;
    final out = Mesh3(n + 1, n + 1);
    // The stone texture is drawn top down (arch at the top of the image) and sampled with v = 0 at
    // the image top, so the storey runs upwards as 1 − v.
    final flip = k == ModelMeshKind.stone;
    for (var i = 0; i < n; i++) {
      final o = i * modelVertexStride;
      final role = v[o + 6].toInt();
      final c = role < cols.length ? cols[role] : cols[pb.ModelRole.ROLE_WALL.value];
      final l = v[o + 5];
      double ch(double x) => x * l > 1 ? 1 : x * l;
      out.vert(v[o], v[o + 1], v[o + 2], 0, ch(c.r), ch(c.g), ch(c.b), 1, v[o + 3], flip ? 1 - v[o + 4] : v[o + 4]);
    }
    for (var i = 0; i + 2 < n; i += 3) {
      out.tri(i, i + 1, i + 2);
    }
    return out;
  }

  return (walls: mesh(ModelMeshKind.walls), stone: mesh(ModelMeshKind.stone), roofs: mesh(ModelMeshKind.roofs));
}

/// Procedural textures of landmark models (specs/models.md v2 "Fasáda", W textures.ts
/// `modelStoneTexture` / `modelRoofTexture`), day and night: multiplied with the vertex colour,
/// white keeps it.
class ModelTextures {
  ModelTextures._(this.stoneDay, this.stoneNight, this.roofDay, this.roofNight);

  final ui.Image stoneDay;
  final ui.Image stoneNight;
  final ui.Image roofDay;
  final ui.Image roofNight;

  static Future<ModelTextures> create() async => ModelTextures._(
    await _stone(night: false),
    await _stone(night: true),
    await _roof(night: false),
    await _roof(night: true),
  );

  /// One bay (buttress, lancet window with tracery, sill and string course), 128 × 256 px.
  static Future<ui.Image> _stone({required bool night}) {
    const w = 128.0, h = 256.0;
    final base = night ? Tokens.colorModelFacadeNightBase : Tokens.colorModelFacadeDayBase;
    final window = night ? Tokens.colorModelFacadeNightLit : Tokens.colorModelFacadeDayWindow;
    final tracery = night ? Tokens.colorModelFacadeNightWindow : Tokens.colorModelFacadeDayTracery;
    final buttress = night ? Tokens.colorModelFacadeNightButtress : Tokens.colorModelFacadeDayButtress;
    final course = night ? Tokens.colorModelFacadeNightCourse : Tokens.colorModelFacadeDayCourse;
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec);
    ui.Paint fill(int argb) => ui.Paint()..color = ui.Color(argb);
    c.drawRect(const ui.Rect.fromLTWH(0, 0, w, h), fill(base));
    // Buttress with a set-off half way up (wider below).
    c.drawRect(const ui.Rect.fromLTWH(0, 0, 14, h), fill(buttress));
    c.drawRect(const ui.Rect.fromLTWH(0, 120, 20, h - 120), fill(buttress));
    // Lancet window: straight jambs, a pointed arch of two arcs.
    const cx = 72.0, hw = 18.0, top = 34.0, spring = 72.0, bottom = 214.0;
    final arch = ui.Path()
      ..moveTo(cx - hw, bottom)
      ..lineTo(cx - hw, spring)
      ..quadraticBezierTo(cx - hw, top + 10, cx, top)
      ..quadraticBezierTo(cx + hw, top + 10, cx + hw, spring)
      ..lineTo(cx + hw, bottom)
      ..close();
    c.drawPath(arch, fill(window));
    // Tracery: a mullion, a transom and a small rose in the arch.
    c.drawRect(const ui.Rect.fromLTWH(cx - 2, spring, 4, bottom - spring), fill(tracery));
    c.drawRect(const ui.Rect.fromLTWH(cx - hw, 142, 2 * hw, 3), fill(tracery));
    c.drawCircle(
      const ui.Offset(cx, spring - 6),
      7,
      fill(tracery)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    // Sill and string course.
    c.drawRect(const ui.Rect.fromLTWH(cx - hw - 4, bottom, 2 * hw + 8, 5), fill(course));
    c.drawRect(const ui.Rect.fromLTWH(0, h - 14, w, 8), fill(course));
    return rec.endRecording().toImage(w.toInt(), h.toInt());
  }

  /// Four seams across, stripes down the slope; one tile = 4 × models.roof_seam_m.
  static Future<ui.Image> _roof({required bool night}) {
    const w = 256, h = 4;
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec);
    c.drawRect(
      const ui.Rect.fromLTWH(0, 0, 256, 4),
      ui.Paint()..color = ui.Color(night ? Tokens.colorModelFacadeNightBase : Tokens.colorModelFacadeDayBase),
    );
    final seam = ui.Paint()
      ..color = ui.Color(night ? Tokens.colorModelFacadeNightSeam : Tokens.colorModelFacadeDaySeam);
    for (var i = 0; i < 4; i++) {
      c.drawRect(ui.Rect.fromLTWH(i * 64.0, 0, 10, 4), seam);
    }
    return rec.endRecording().toImage(w, h);
  }
}
