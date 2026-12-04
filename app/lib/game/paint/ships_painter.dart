import 'dart:typed_data';
import 'dart:ui';

import 'package:world_engine/core.dart';

import 'relief.dart';

/// Ships from above (specs/nature.md v2 "Lodě"): hull, deck 1 m inside it, centred cabin; no
/// shadow, no night variant. Canvas in world metres, y north. Shapes are built once.
class ShipsPainter {
  ShipsPainter(TuningNatureShips t)
    : _hull = _path(shipHull(t.lengthM, t.beamM)),
      _deck = _path(insetOutline(shipHull(t.lengthM, t.beamM), 1)),
      _cabin = Rect.fromCenter(center: Offset.zero, width: t.cabinLengthM, height: t.cabinBeamM);

  final Path _hull;
  final Path _deck;
  final Rect _cabin;
  final _p = Paint()..isAntiAlias = true;

  static Path _path(Float64List o) {
    final p = Path()..moveTo(o[0], o[1]);
    for (var k = 2; k < o.length; k += 2) {
      p.lineTo(o[k], o[k + 1]);
    }
    return p..close();
  }

  /// The ships placed by the last [Ships.update], at their water level in the relief projection.
  void paint(Canvas canvas, Ships ships) {
    for (var k = 0; k < ships.count; k++) {
      final s = ships[k];
      final (x, y) = mapRelief.at(s.x, s.y, s.z);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(s.heading);
      _p.color = const Color(Tokens.colorShipHull);
      canvas.drawPath(_hull, _p);
      _p.color = const Color(Tokens.colorShipDeck);
      canvas.drawPath(_deck, _p);
      _p.color = const Color(Tokens.colorShipCabin);
      canvas.drawRect(_cabin, _p);
      canvas.restore();
    }
  }
}
