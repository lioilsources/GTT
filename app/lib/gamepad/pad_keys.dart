/// Raw element keys of the `gamepads` package (iOS / macOS: SF Symbol names of GCController
/// elements, plans/M12_GAMEPAD.md J0) to the elements of specs/gamepad.md: buttons 0..15 in W3C
/// standard order (a b x y l1 r1 l2 r2 options menu l3 r3 up down left right) and the stick axes
/// lx, ly, rx, ry. Pure Dart; the same substring patterns as the package's AppleMapping, but
/// analog face buttons are kept (the package's normaliser drops them).
library;

/// What one raw key drives.
sealed class PadKey {
  const PadKey();
}

/// Button [index] 0..15; the value 0..1 goes to per mille.
class PadButtonKey extends PadKey {
  const PadButtonKey(this.index);
  final int index;
  @override
  bool operator ==(Object other) => other is PadButtonKey && other.index == index;
  @override
  int get hashCode => index;
  @override
  String toString() => 'button($index)';
}

/// Stick axis 0..3 (lx, ly, rx, ry); right and up positive, −1..1.
class PadAxisKey extends PadKey {
  const PadAxisKey(this.axis);
  final int axis;
  @override
  bool operator ==(Object other) => other is PadAxisKey && other.axis == axis;
  @override
  int get hashCode => 16 + axis;
  @override
  String toString() => 'axis($axis)';
}

/// One axis of the d-pad ([x]: left / right, else down / up), split into two buttons.
class PadDpadKey extends PadKey {
  const PadDpadKey({required this.x});
  final bool x;
  @override
  bool operator ==(Object other) => other is PadDpadKey && other.x == x;
  @override
  int get hashCode => x ? 32 : 33;
  @override
  String toString() => 'dpad(${x ? 'x' : 'y'})';
}

/// Button indices (specs/gamepad.md "Tlačítka").
abstract final class PadIdx {
  static const a = 0, b = 1, x = 2, y = 3, l1 = 4, r1 = 5, l2 = 6, r2 = 7;
  static const options = 8, menu = 9, l3 = 10, r3 = 11, up = 12, down = 13, left = 14, right = 15;
}

// Longest pattern wins (e.g. 'rb.rectangle' over 'b.circle' never collide, but 'circle.circle'
// must beat shorter ones). Home ('buttonHome', 'house') and Capture / Share are never read.
const _buttonPatterns = <String, int>{
  'buttonMenu': PadIdx.menu,
  'buttonOptions': PadIdx.options,
  'a.circle': PadIdx.a,
  'b.circle': PadIdx.b,
  'x.circle': PadIdx.x,
  'y.circle': PadIdx.y,
  'xmark.circle': PadIdx.a,
  'circle.circle': PadIdx.b,
  'square.circle': PadIdx.x,
  'triangle.circle': PadIdx.y,
  'l1.rectangle': PadIdx.l1,
  'r1.rectangle': PadIdx.r1,
  'lb.rectangle': PadIdx.l1,
  'rb.rectangle': PadIdx.r1,
  'l.rectangle.roundedbottom': PadIdx.l1,
  'r.rectangle.roundedbottom': PadIdx.r1,
  'l2.rectangle': PadIdx.l2,
  'r2.rectangle': PadIdx.r2,
  'lt.rectangle': PadIdx.l2,
  'rt.rectangle': PadIdx.r2,
  'zl.rectangle': PadIdx.l2,
  'zr.rectangle': PadIdx.r2,
  'line.3.horizontal': PadIdx.menu,
  'line.horizontal.3': PadIdx.menu,
  'plus.circle': PadIdx.menu,
  'capsule.portrait': PadIdx.options,
  'minus.circle': PadIdx.options,
  'l.joystick.press': PadIdx.l3,
  'r.joystick.press': PadIdx.r3,
  'l.joystick.down': PadIdx.l3,
  'r.joystick.down': PadIdx.r3,
};

const _ignored = ['buttonHome', 'house', 'rectangle.fill.on.rectangle.fill', 'square.and.arrow.up'];

/// The element of raw key [key], null for an unknown or never-read key (Home, Capture).
PadKey? padKey(String key) {
  final xAxis = key.endsWith('xAxis'), yAxis = key.endsWith('yAxis');
  if (xAxis || yAxis) {
    if (key.contains('dpad')) return PadDpadKey(x: xAxis);
    if (key.contains('l.joystick')) return PadAxisKey(xAxis ? 0 : 1);
    if (key.contains('r.joystick')) return PadAxisKey(xAxis ? 2 : 3);
    return null;
  }
  for (final i in _ignored) {
    if (key.contains(i)) return null;
  }
  int? best;
  var bestLength = 0;
  for (final e in _buttonPatterns.entries) {
    if (e.key.length > bestLength && key.contains(e.key)) {
      best = e.value;
      bestLength = e.key.length;
    }
  }
  return best == null ? null : PadButtonKey(best);
}

/// Per mille of a raw value: `round(v · 1000)` clipped to [lo] .. 1000 (spec "Tlačítka").
int perMille(double v, {int lo = -1000}) {
  if (v.isNaN) return 0;
  final r = (v * 1000).round();
  return r < lo ? lo : (r > 1000 ? 1000 : r);
}
