import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Growable triangle mesh of the 3D views (specs/camera.md v2 "Klient F (3D)"): per vertex
/// x, y, z (m), layer (a depth bias towards the eye), colour r, g, b, a (0..1) and the facade
/// texture coordinate u, v (walls: windows; everything else a plain wall pixel, [plainU]).
class Mesh3 {
  Mesh3([int verts = 1024, int indices = 3072])
    : _v = Float32List(verts * stride),
      _i = Uint32List(indices);

  static const int stride = 10;

  /// Texture coordinate of a plain wall pixel of the 256 px facade texture (roofTexU / V).
  static const double plainU = 2 / 256;

  Float32List _v;
  Uint32List _i;
  int _nv = 0;
  int _ni = 0;

  int get vertexCount => _nv;
  int get indexCount => _ni;
  bool get isEmpty => _ni == 0;

  /// The vertex data so far (a view, valid until the next add).
  Float32List get vertices => Float32List.sublistView(_v, 0, _nv * stride);
  Uint32List get indices => Uint32List.sublistView(_i, 0, _ni);

  void clear() {
    _nv = 0;
    _ni = 0;
  }

  void _growV(int n) {
    if ((_nv + n) * stride <= _v.length) return;
    final c = math.max(_v.length * 2, (_nv + n) * stride);
    _v = Float32List(c)..setRange(0, _nv * stride, _v);
  }

  void _growI(int n) {
    if (_ni + n <= _i.length) return;
    final c = math.max(_i.length * 2, _ni + n);
    _i = Uint32List(c)..setRange(0, _ni, _i);
  }

  /// Adds a vertex and returns its index.
  int vert(
    double x,
    double y,
    double z,
    double layer,
    double r,
    double g,
    double b, [
    double a = 1,
    double u = plainU,
    double v = plainU,
  ]) {
    _growV(1);
    final o = _nv * stride;
    final buf = _v;
    buf[o] = x;
    buf[o + 1] = y;
    buf[o + 2] = z;
    buf[o + 3] = layer;
    buf[o + 4] = r;
    buf[o + 5] = g;
    buf[o + 6] = b;
    buf[o + 7] = a;
    buf[o + 8] = u;
    buf[o + 9] = v;
    return _nv++;
  }

  void tri(int a, int b, int c) {
    _growI(3);
    _i[_ni++] = a;
    _i[_ni++] = b;
    _i[_ni++] = c;
  }

  void quad(int a, int b, int c, int d) {
    tri(a, b, c);
    tri(a, c, d);
  }

  /// Appends a 2D mesh with heights: [xy] pairs, [z] per vertex, [idx] triangles, one colour
  /// [c] times [shade] per vertex (null = 1) on [layer], lifted by [lift] metres; [u] marks a
  /// surface texture (surfaceU, specs/style.md v3), the default a plain wall pixel.
  void addRelief(
    Float32List xy,
    Float32List z,
    List<int> idx,
    ui.Color c,
    double layer, {
    double Function(double x, double y)? shade,
    Int32List? colors,
    double lift = 0,
    double u = plainU,
  }) {
    final n = z.length;
    _growV(n);
    _growI(idx.length);
    final base = _nv;
    for (var k = 0; k < n; k++) {
      final x = xy[2 * k], y = xy[2 * k + 1];
      var r = c.r, g = c.g, b = c.b;
      if (colors != null) {
        final cc = colors[k];
        r = ((cc >> 16) & 0xff) / 255;
        g = ((cc >> 8) & 0xff) / 255;
        b = (cc & 0xff) / 255;
      }
      final s = shade?.call(x, y) ?? 1;
      vert(x, y, z[k] + lift, layer, r * s, g * s, b * s, c.a, u);
    }
    for (final i in idx) {
      _i[_ni++] = base + i;
    }
  }

  /// An upright box on its base: centre ([x], [y]) at height [z], [heading] (rad, 0 = east),
  /// half length [hl] along the heading, half width [hw], height [h]; lit from ([sunX], [sunY]).
  void box(
    double x,
    double y,
    double z,
    double heading,
    double hl,
    double hw,
    double h,
    ui.Color c, {
    double sunX = -0.6,
    double sunY = 0.8,
    double layer = 0,
    double a = 1,
    double topLight = 1.08,
  }) {
    final ca = math.cos(heading), sa = math.sin(heading);
    // Corners counter-clockwise: rear-right, front-right, front-left, rear-left.
    final px = [x - ca * hl + sa * hw, x + ca * hl + sa * hw, x + ca * hl - sa * hw, x - ca * hl - sa * hw];
    final py = [y - sa * hl - ca * hw, y + sa * hl - ca * hw, y + sa * hl + ca * hw, y - sa * hl + ca * hw];
    final sl = math.sqrt(sunX * sunX + sunY * sunY);
    final ux = sl > 1e-6 ? sunX / sl : 0.0, uy = sl > 1e-6 ? sunY / sl : 0.0;
    for (var k = 0; k < 4; k++) {
      final j = (k + 1) & 3;
      final ex = px[j] - px[k], ey = py[j] - py[k];
      final el = math.sqrt(ex * ex + ey * ey);
      final nx = el > 1e-9 ? ey / el : 0.0, ny = el > 1e-9 ? -ex / el : 0.0;
      final l = wallLight(nx * ux + ny * uy);
      final r = c.r * l, g = c.g * l, b = c.b * l;
      final v0 = vert(px[k], py[k], z, layer, r, g, b, a);
      final v1 = vert(px[j], py[j], z, layer, r, g, b, a);
      final v2 = vert(px[j], py[j], z + h, layer, r, g, b, a);
      final v3 = vert(px[k], py[k], z + h, layer, r, g, b, a);
      quad(v0, v1, v2, v3);
    }
    final r = c.r * topLight, g = c.g * topLight, b = c.b * topLight;
    final t0 = vert(px[0], py[0], z + h, layer, r, g, b, a);
    final t1 = vert(px[1], py[1], z + h, layer, r, g, b, a);
    final t2 = vert(px[2], py[2], z + h, layer, r, g, b, a);
    final t3 = vert(px[3], py[3], z + h, layer, r, g, b, a);
    quad(t0, t1, t2, t3);
  }

  /// An upright prism on its base: the convex counter-clockwise outline [outline] (x, y pairs in
  /// metres, x along the heading) placed at ([x], [y]) turned by [heading], at height [z], [h]
  /// tall; walls lit from ([sunX], [sunY]) like [box], the top in [top] (null = [c]).
  void prism(
    double x,
    double y,
    double z,
    double heading,
    Float64List outline,
    double h,
    ui.Color c, {
    ui.Color? top,
    double sunX = -0.6,
    double sunY = 0.8,
    double layer = 0,
    double topLight = 1.08,
  }) {
    final n = outline.length ~/ 2;
    if (n < 3) return;
    final ca = math.cos(heading), sa = math.sin(heading);
    final sl = math.sqrt(sunX * sunX + sunY * sunY);
    final ux = sl > 1e-6 ? sunX / sl : 0.0, uy = sl > 1e-6 ? sunY / sl : 0.0;
    double wx(int k) => x + ca * outline[2 * k] - sa * outline[2 * k + 1];
    double wy(int k) => y + sa * outline[2 * k] + ca * outline[2 * k + 1];
    for (var k = 0; k < n; k++) {
      final j = k + 1 == n ? 0 : k + 1;
      final ax = wx(k), ay = wy(k), bx = wx(j), by = wy(j);
      final ex = bx - ax, ey = by - ay;
      final el = math.sqrt(ex * ex + ey * ey);
      final nx = el > 1e-9 ? ey / el : 0.0, ny = el > 1e-9 ? -ex / el : 0.0;
      final l = wallLight(nx * ux + ny * uy);
      final r = c.r * l, g = c.g * l, b = c.b * l;
      final v0 = vert(ax, ay, z, layer, r, g, b, c.a);
      final v1 = vert(bx, by, z, layer, r, g, b, c.a);
      final v2 = vert(bx, by, z + h, layer, r, g, b, c.a);
      final v3 = vert(ax, ay, z + h, layer, r, g, b, c.a);
      quad(v0, v1, v2, v3);
    }
    final tc = top ?? c;
    final r = tc.r * topLight, g = tc.g * topLight, b = tc.b * topLight;
    final base = vert(wx(0), wy(0), z + h, layer, r, g, b, tc.a);
    for (var k = 1; k < n; k++) {
      vert(wx(k), wy(k), z + h, layer, r, g, b, tc.a);
    }
    for (var k = 1; k + 1 < n; k++) {
      tri(base, base + k, base + k + 1);
    }
  }
}

/// Brightness of a wall whose outward normal makes cosine [d] with the sun direction.
double wallLight(double d) => 0.74 + 0.26 * d.clamp(-1.0, 1.0);
