import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

// Tank in 3D (specs/ram.md "Podívaná"): a car box turned by pitch and roll about its centre.

void main() {
  (double, double, double) range(Mesh3 m, int axis) {
    final v = m.vertices;
    var lo = double.infinity, hi = -double.infinity;
    for (var i = 0; i < m.vertexCount; i++) {
      final x = v[i * Mesh3.stride + axis];
      lo = math.min(lo, x);
      hi = math.max(hi, x);
    }
    return (lo, hi, hi - lo);
  }

  test('without pitch and roll it is the upright box', () {
    final m = Mesh3()..turnedBox(10, 5, 2, 0, 0, 0, 0, 0, 0, 3, 1, 0.5, const ui.Color(0xFF808080));
    expect(m.vertexCount, 24);
    final (x0, x1, _) = range(m, 0);
    final (y0, y1, _) = range(m, 1);
    final (z0, z1, _) = range(m, 2);
    expect([x0, x1, y0, y1, z0, z1], [7, 13, 4, 6, 1.5, 2.5].map((e) => closeTo(e, 1e-5)).toList());
  });

  test('a quarter roll stands the box on its side; a half pitch keeps its size', () {
    final m = Mesh3()..turnedBox(0, 0, 0, 0, 0, math.pi / 2, 0, 0, 0, 3, 1, 0.5, const ui.Color(0xFF808080));
    final (_, _, dy) = range(m, 1);
    final (_, _, dz) = range(m, 2);
    expect(dy, closeTo(1, 1e-5));
    expect(dz, closeTo(2, 1e-5));
    final p = Mesh3()..turnedBox(0, 0, 0, 0, math.pi, 0, 0, 0, 0.4, 3, 1, 0.5, const ui.Color(0xFF808080));
    final (z0, z1, _) = range(p, 2);
    // Upside down the offset above the centre points down.
    expect(z0, closeTo(-0.9, 1e-5));
    expect(z1, closeTo(0.1, 1e-5));
  });

  test('turnMatrix: heading turns the long axis', () {
    final m = turnMatrix(math.pi / 2, 0, 0);
    expect(m[0], closeTo(0, 1e-9));
    expect(m[3], closeTo(1, 1e-9));
    expect(m[8], closeTo(1, 1e-9));
  });
}
