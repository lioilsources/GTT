import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

/// Roof (near) over a floor (far), 2 m tall, in the file format (specs/cars3d.md).
const _json =
    '{"colors":["paint","tail"],"cars":{"a":{"far":1,"h":2000,"q":['
    '-1000,-1000,0,1000,-1000,0,1000,1000,0,-1000,1000,0,0,0,-100,1,'
    '-1000,-1000,2000,1000,-1000,2000,1000,1000,2000,-1000,1000,2000,0,0,100,0]}},'
    '"traffic":[{"far":0,"h":0,"q":[]}],"police":{"far":0,"h":0,"q":[]}}';

Mesh3 _draw({
  double heading = 0,
  bool detail = true,
  bool braking = false,
  bool night = false,
  double pitch = 0,
  double roll = 0,
  double lift = 0,
}) {
  final s = CarShapes.parse(_json), m = Mesh3();
  s.add(m, s.cars['a']!, 100, 50, 7, heading, 5, 2, const ui.Color(0xFFFF8040),
      sunX: 1, sunY: 0, detail: detail, braking: braking, night: night, pitch: pitch, roll: roll, lift: lift);
  return m;
}

void main() {
  test('corners on the collision box turned by the heading, the height up', () {
    final m = _draw(heading: math.pi / 2), v = m.vertices;
    expect(m.vertexCount, 8);
    expect(m.indexCount, 12);
    // Roof corner front left (x 5, y 2) of a car heading north: west 2, north 5.
    const o = 6 * Mesh3.stride;
    expect(v[o], closeTo(98, 1e-4));
    expect(v[o + 1], closeTo(55, 1e-4));
    expect(v[o + 2], closeTo(9, 1e-4));
    expect(v[o + 4], closeTo(1.08, 1e-4));
  });

  test('far cars only with the far quads; brakes and night light the tail', () {
    expect(_draw(detail: false).vertexCount, 4);
    final off = _draw().vertices[4], on = _draw(braking: true).vertices[4];
    expect(on, greaterThan(off));
    expect(_draw(night: true).vertices[4], on);
  });

  test('a thrown car never sinks into the ground', () {
    for (final (roll, pitch) in const [(math.pi, 0.0), (0.0, math.pi), (1.2, 0.4), (-2.5, 0.9)]) {
      final m = _draw(heading: 0.6, roll: roll, pitch: pitch), v = m.vertices;
      final low = [for (var k = 0; k < 8; k++) v[k * Mesh3.stride + 2]].reduce(math.min);
      expect(low, greaterThan(7 - 1e-3), reason: 'roll $roll pitch $pitch');
      if (math.cos(roll) * math.cos(pitch) < -0.99) expect(v[2], greaterThan(v[4 * Mesh3.stride + 2]));
    }
  });

  final f = File('../../app/assets/shared/content/car_meshes.json');
  test('the synced file holds a shape of every car', () {
    final s = CarShapes.parse(f.readAsStringSync());
    final cars = Directory('../../content/cars').listSync().where((e) => e.path.endsWith('.json'));
    expect(s.cars.length, cars.length);
    expect(s.colors, containsAll(['head', 'tail', 'lampRed', 'lampBlue']));
    // What a full street costs (specs/cars3d.md "Rozpočet").
    final m = Mesh3(), sw = Stopwatch();
    for (var k = 0; k < 300; k++) {
      if (k == 100) sw.start();
      m.clear();
      for (var i = 0; i < 45; i++) {
        s.add(m, s.cars.values.elementAt(i), 0, 0, 0, 1, 5, 2, const ui.Color(0xFFFFFFFF), sunX: 1, sunY: 0, detail: i < 15);
      }
    }
    // ignore: avoid_print
    print('45 cars (15 near): ${m.vertexCount} vertices, ${sw.elapsedMicroseconds / 200} us (JIT)');
  }, skip: f.existsSync() ? false : 'metro sync');
}
