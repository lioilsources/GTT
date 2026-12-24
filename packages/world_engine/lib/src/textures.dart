import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:shared_gen/shared_gen.dart';

import 'night_look.dart';

/// Middle of the first window of the city's night texture (px): a white speck, so a neon band drawn
/// with it keeps its colour.
const double neonTexPx = 32;

/// Procedural facade textures: a 4×4 grid of 64 px window cells, tiled over every wall.
/// White wall pixels keep the vertex colour (modulate), windows darken it; at night some
/// windows glow.
class FacadeTextures {
  FacadeTextures._(this.day, this.night, this.cityNight);

  final ui.Image day;
  final ui.Image night;

  /// Night windows of the city (specs/citylook.md v2), null = [night].
  final ui.Image? cityNight;

  late final ui.Paint dayPaint = _paint(day);
  late final ui.Paint nightPaint = _paint(night);
  late final ui.Paint cityNightPaint = _paint(cityNight ?? night);

  static ui.Paint _paint(ui.Image img) => ui.Paint()
    ..shader = ui.ImageShader(img, ui.TileMode.repeated, ui.TileMode.repeated, Float64List.fromList(_identity))
    ..filterQuality = ui.FilterQuality.low;

  static const _identity = <double>[1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];

  static Future<FacadeTextures> create([NightLook? look]) async {
    return FacadeTextures._(
      await _draw(night: false),
      await _draw(night: true),
      look == null ? null : await _draw(night: true, look: look),
    );
  }

  /// Which of the 16 windows glow: round(16 × [share]) of them, never the first (it carries the white
  /// speck of the neon bands, [neonTexPx]).
  static Set<int> litWindows(double share, math.Random rnd) {
    final order = [for (var i = 1; i < 16; i++) i]..shuffle(rnd);
    return order.take((16 * share).round()).toSet();
  }

  static Future<ui.Image> _draw({required bool night, NightLook? look}) {
    const cell = 64.0, size = 256;
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec);
    final rnd = math.Random(night ? 7 : 3);
    final on = look == null ? null : litWindows(look.lit, rnd);
    c.drawRect(const ui.Rect.fromLTWH(0, 0, 256, 256),
        ui.Paint()..color = night ? const ui.Color(Tokens.colorFacadeNightWall) : const ui.Color(Tokens.colorFacadeDayWall));
    for (var i = 0; i < 4; i++) {
      for (var j = 0; j < 4; j++) {
        final r = ui.Rect.fromLTWH(i * cell + 12, j * cell + 14, cell - 24, cell - 26);
        ui.Color col;
        if (night) {
          final lit = on == null ? rnd.nextDouble() < 0.45 : on.contains(4 * i + j);
          col = lit
              ? ui.Color.lerp(
                  look?.litA ?? const ui.Color(Tokens.colorFacadeNightLitA),
                  look?.litB ?? const ui.Color(Tokens.colorFacadeNightLitB),
                  rnd.nextDouble() * (look == null ? 0.4 : 1),
                )!
              : const ui.Color(Tokens.colorFacadeNightDark);
        } else {
          col = ui.Color.lerp(const ui.Color(Tokens.colorFacadeDayGlassA), const ui.Color(Tokens.colorFacadeDayGlassB), rnd.nextDouble())!;
        }
        c.drawRect(r, ui.Paint()..color = col);
        if (!night) {
          // Mullion.
          c.drawRect(ui.Rect.fromLTWH(r.center.dx - 1.5, r.top, 3, r.height), ui.Paint()..color = const ui.Color(Tokens.colorFacadeDayMullion));
        }
      }
    }
    if (look != null) {
      c.drawRect(const ui.Rect.fromLTWH(neonTexPx - 1, neonTexPx - 1, 2, 2), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
    }
    return rec.endRecording().toImage(size, size);
  }
}
