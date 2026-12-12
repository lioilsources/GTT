import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:shared_gen/shared_gen.dart';

import 'mesh3.dart';

/// One compiled car shape (specs/cars3d.md): quads of [stride] integers, four corners
/// (x, y in 1/1000 of the half length and width, z in mm of game metres), the normal in 1/100 and
/// the colour index.
class CarShape {
  CarShape(this.far, this.heightM, this.quads);

  factory CarShape.fromJson(Map<String, Object?> j) =>
      CarShape(j['far']! as int, (j['h']! as int) / 1000, Int32List.fromList((j['q']! as List<Object?>).cast<int>()));

  static const int stride = 16;

  /// The first quads are drawn at any distance, the rest only within `cars.shape.detail_m`.
  final int far;
  final double heightM;
  final Int32List quads;

  int get length => quads.length ~/ stride;
}

/// `content/car_meshes.json` of `metro sync`: the geometry both clients share.
class CarShapes {
  CarShapes(this.colors, this.cars, this.traffic, this.police) : _rgb = Float32List(3 * colors.length) {
    for (var i = 1; i < colors.length; i++) {
      _set(i, _token(colors[i]));
    }
    _head = colors.indexOf('head');
    _tail = colors.indexOf('tail');
    _red = colors.indexOf('lampRed');
    _blue = colors.indexOf('lampBlue');
  }

  factory CarShapes.parse(String json) {
    final j = jsonDecode(json) as Map<String, Object?>;
    CarShape one(Object? o) => CarShape.fromJson(o! as Map<String, Object?>);
    return CarShapes(
      (j['colors']! as List<Object?>).cast<String>(),
      (j['cars']! as Map<String, Object?>).map((k, v) => MapEntry(k, one(v))),
      [for (final o in j['traffic']! as List<Object?>) one(o)],
      one(j['police']),
    );
  }

  final List<String> colors;
  final Map<String, CarShape> cars;
  final List<CarShape> traffic;
  final CarShape police;

  final Float32List _rgb;
  late final int _head, _tail, _red, _blue;

  static ui.Color _token(String name) => ui.Color(Tokens.colorCarShape[name] ?? 0xFFFF00FF);

  void _set(int i, ui.Color c) {
    if (i < 0) return;
    _rgb[3 * i] = c.r;
    _rgb[3 * i + 1] = c.g;
    _rgb[3 * i + 2] = c.b;
  }

  /// Appends [s] standing at ([x], [y]) on the surface [z], turned by [heading], in [paint]; lit
  /// from the unit ([sunX], [sunY]). [detail] = with the small parts. [lamp]: −1 the light bar is
  /// off, 0 red, 1 blue. [pitch], [roll] turn a car the tank threw about its middle, [lift]
  /// metres up, never below the ground (specs/ram.md "3D pohledy").
  void add(
    Mesh3 m,
    CarShape s,
    double x,
    double y,
    double z,
    double heading,
    double hl,
    double hw,
    ui.Color paint, {
    required double sunX,
    required double sunY,
    bool detail = true,
    bool braking = false,
    bool night = false,
    int lamp = -1,
    double a = 1,
    double pitch = 0,
    double roll = 0,
    double lift = 0,
  }) {
    if (a <= 0) return;
    _set(0, paint);
    _set(_head, _token(night ? 'headNight' : 'head'));
    _set(_tail, _token(braking || night ? 'brake' : 'tail'));
    _set(_red, _token(lamp == 0 ? 'lampRed' : 'lampOff'));
    _set(_blue, _token(lamp == 1 ? 'lampBlue' : 'lampOff'));
    final t = turnMatrix(heading, pitch, roll);
    final m0 = t[0], m1 = t[1], m2 = t[2], m3 = t[3], m4 = t[4], m5 = t[5], m6 = t[6], m7 = t[7], m8 = t[8];
    final turned = pitch != 0 || roll != 0;
    // A thrown car turns about its middle, a standing one sits on its base.
    final hz = turned ? s.heightM / 2 : 0.0;
    final base = turned ? z + lift + math.max(hz, m6.abs() * hl + m7.abs() * hw + m8.abs() * hz) : z + lift;
    final sx = hl / 1000, sy = hw / 1000, q = s.quads, rgb = _rgb;
    final end = (detail ? s.length : s.far) * CarShape.stride;
    for (var i = 0; i < end; i += CarShape.stride) {
      final nx = q[i + 12] / 100, ny = q[i + 13] / 100, nz = q[i + 14] / 100;
      final l = shapeLight(
        nx * m0 + ny * m1 + nz * m2,
        nx * m3 + ny * m4 + nz * m5,
        nx * m6 + ny * m7 + nz * m8,
        sunX,
        sunY,
      );
      final c = 3 * q[i + 15];
      final r = rgb[c] * l, g = rgb[c + 1] * l, b = rgb[c + 2] * l;
      final v = m.vertexCount;
      for (var k = 0; k < 12; k += 3) {
        final lx = q[i + k] * sx, ly = q[i + k + 1] * sy, lz = q[i + k + 2] / 1000 - hz;
        m.vert(x + m0 * lx + m1 * ly + m2 * lz, y + m3 * lx + m4 * ly + m5 * lz, base + m6 * lx + m7 * ly + m8 * lz, 0, r,
            g, b, a);
      }
      m.quad(v, v + 1, v + 2, v + 3);
    }
  }
}

/// Brightness of a face with the unit normal ([nx], [ny], [nz] up): walls like [wallLight], tops
/// 1.08, slopes between them.
double shapeLight(double nx, double ny, double nz, double sunX, double sunY) {
  final h = math.sqrt(nx * nx + ny * ny);
  final wall = h > 1e-6 ? wallLight((nx * sunX + ny * sunY) / h) : 0.74;
  return wall + (1.08 - wall) * math.max(0, nz);
}
