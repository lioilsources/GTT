import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:world_engine/world_engine.dart' show Air;

/// Veil of the city's air over the world and the cars, in every view (specs/citylook.md "Závoj"):
/// one radial gradient, rebuilt only on a resize or another air.
class AirPainter {
  final _paint = ui.Paint();
  ui.Size _size = ui.Size.zero;
  Air? _air;

  /// Gradient stops sampling the smoothstep ramp.
  static const _stops = 16;

  void paint(ui.Canvas c, ui.Size size, Air? air) {
    if (air == null || air.tint + air.veil <= 0 || size.isEmpty) return;
    if (air.haze != _air?.haze || air.tint != _air?.tint || air.veil != _air?.veil || size != _size) {
      _air = air;
      _size = size;
      _paint.shader = ui.Gradient.radial(
        ui.Offset(size.width / 2, size.height / 2),
        math.sqrt(size.width * size.width + size.height * size.height) / 2,
        [for (var i = 0; i <= _stops; i++) air.haze.withValues(alpha: air.veilAt(i / _stops))],
        [for (var i = 0; i <= _stops; i++) i / _stops],
      );
    }
    c.drawRect(ui.Offset.zero & size, _paint);
  }
}
