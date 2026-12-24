import 'dart:typed_data';

import 'package:shared_gen/shared_gen.dart';

/// Surface textures (specs/style.md v3 "Textury povrchů"): the pure part (no dart:ui).
///
/// A detail map `d` (0..1, grey 512²) darkens a surface colour: `c = colour × (1 − k × (1 − d))`,
/// UV in world metres (`u = x / tile`, `v = y / tile`), repeated.
enum SurfaceKind { road, sidewalk, roof }

/// File name of a kind's detail map in `assets/cities/<city>/surface/`.
String surfaceFile(SurfaceKind k) => '${k.name}.png';

/// Offset of the surface marks in u: far from facade coordinates (never negative) and from the
/// texture coordinates of landmark models (around 0..1, a little beyond with repeat).
const double surfaceUBase = 1000;

/// Texture coordinate u that marks a vertex of the 3D views as surface [k] (road −1001,
/// sidewalk −1002, roof −1003), so the vertex format stays as it is (world.frag decodes it).
double surfaceU(SurfaceKind k) => -(surfaceUBase + k.index + 1);

/// The kind a 3D vertex u coordinate marks, null for any other coordinate.
SurfaceKind? surfaceKindOfU(double u) {
  final i = (-u - surfaceUBase).round() - 1;
  if ((-u - surfaceUBase - (i + 1)).abs() > 0.5) return null;
  return i >= 0 && i < SurfaceKind.values.length ? SurfaceKind.values[i] : null;
}

/// Whether city [city] draws surface textures (`surface.enabled` and `surface.cities.<city>`).
bool surfaceOn(Tuning t, String city) => t.surface.enabled && t.surface.cities.toJson()[city] == true;

/// The strength k of [kind] in [city]: `surface.intensity.<kind>`, × `night_scale` at night;
/// 0 while textures are off (the v2 picture).
double surfaceK(Tuning t, String city, SurfaceKind kind, {required bool night}) {
  if (!surfaceOn(t, city)) return 0;
  final s = t.surface;
  final k = s.intensity[kind.name] ?? 0;
  return night ? k * s.nightScale : k;
}

/// One texture tile of [kind] in [city], metres (`surface.<kind>_tile_m.<city>`; 8 m if the city
/// has no entry).
double surfaceTileM(Tuning t, String city, SurfaceKind kind) {
  final s = t.surface;
  final v = switch (kind) {
    SurfaceKind.road => s.roadTileM[city],
    SurfaceKind.sidewalk => s.sidewalkTileM[city],
    SurfaceKind.roof => s.roofTileM[city],
  };
  return v == null || v <= 0 ? 8 : v;
}

/// 3D views: k fades out with the distance from the eye,
/// `1 − smoothstep(fade_start_m, fade_end_m, dist)` (the fragment shader does the same).
double surfaceFade(double dist, double start, double end) {
  if (end <= start) return dist < start ? 1 : 0;
  final x = ((dist - start) / (end - start)).clamp(0.0, 1.0);
  return 1 - x * x * (3 - 2 * x);
}

/// Shrinks a [size]² grey map to [target]² (box filter, any whole-number factor); returns [gray]
/// itself when [target] is not smaller.
Uint8List resizeGray(Uint8List gray, int size, int target) {
  if (target >= size || target <= 0) return gray;
  final f = size ~/ target;
  final out = Uint8List(target * target);
  final n = f * f;
  for (var y = 0; y < target; y++) {
    for (var x = 0; x < target; x++) {
      var s = 0;
      for (var j = 0; j < f; j++) {
        final row = (y * f + j) * size + x * f;
        for (var i = 0; i < f; i++) {
          s += gray[row + i];
        }
      }
      out[y * target + x] = (s / n).round();
    }
  }
  return out;
}

/// The top view's texture of a grey map at strength [k]: every texel `255 × (1 − k × (1 − d))`,
/// grey RGBA, so that it multiplies the surface colour (ColorFilter modulate) into the formula.
/// [whiteCorner] > 0 keeps a [whiteCorner]² block at texel (0, 0) at 255: the roof pass points
/// walls there (factor 1).
Uint8List bakeDetail(Uint8List gray, int size, double k, {int whiteCorner = 0}) {
  final lut = Uint8List(256);
  for (var d = 0; d < 256; d++) {
    lut[d] = (255 * (1 - k * (1 - d / 255))).round().clamp(0, 255);
  }
  final out = Uint8List(size * size * 4);
  for (var i = 0; i < size * size; i++) {
    final v = lut[gray[i]];
    out[4 * i] = v;
    out[4 * i + 1] = v;
    out[4 * i + 2] = v;
    out[4 * i + 3] = 255;
  }
  for (var y = 0; y < whiteCorner && y < size; y++) {
    for (var x = 0; x < whiteCorner && x < size; x++) {
      final o = 4 * (y * size + x);
      out[o] = 255;
      out[o + 1] = 255;
      out[o + 2] = 255;
    }
  }
  return out;
}

/// The ImageShader matrix (column-major 4×4) that lays a [sizePx]² image over [tileM] metres of
/// world: image pixel p lands on world point p × tile / size, so world (x, y) samples pixel
/// (x, y) × size / tile, i.e. UV = world / tile.
Float64List surfaceMatrix(double tileM, int sizePx) {
  final s = tileM / sizePx;
  return Float64List.fromList([s, 0, 0, 0, 0, s, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
}

/// The three maps of the 3D views in one RGBA texture: R road, G sidewalk, B roof (a missing map
/// is white, factor 1), A 255.
Uint8List packSurfaceRgba(int size, Uint8List? road, Uint8List? sidewalk, Uint8List? roof) {
  final out = Uint8List(size * size * 4);
  for (var i = 0; i < size * size; i++) {
    out[4 * i] = road?[i] ?? 255;
    out[4 * i + 1] = sidewalk?[i] ?? 255;
    out[4 * i + 2] = roof?[i] ?? 255;
    out[4 * i + 3] = 255;
  }
  return out;
}

/// Mip chain of a [size]² RGBA image (2 × 2 box filter per level) down to 1², level 0 first.
List<Uint8List> mipChainRgba(Uint8List rgba, int size) {
  final out = [rgba];
  var s = size, src = rgba;
  while (s > 1) {
    final h = s ~/ 2;
    final dst = Uint8List(h * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < h; x++) {
        final a = 4 * ((2 * y) * s + 2 * x), b = a + 4 * s;
        final o = 4 * (y * h + x);
        for (var c = 0; c < 4; c++) {
          dst[o + c] = (src[a + c] + src[a + 4 + c] + src[b + c] + src[b + 4 + c] + 2) >> 2;
        }
      }
    }
    out.add(dst);
    src = dst;
    s = h;
  }
  return out;
}

/// [rgba] (w × h) at half the size: every pixel the mean of 2 × 2.
Uint8List halfRgba(Uint8List rgba, int w, int h) {
  final w2 = w ~/ 2, h2 = h ~/ 2, out = Uint8List(w2 * h2 * 4);
  for (var y = 0; y < h2; y++) {
    for (var x = 0; x < w2; x++) {
      final a = 4 * (2 * y * w + 2 * x), b = a + 4 * w, o = 4 * (y * w2 + x);
      for (var k = 0; k < 4; k++) {
        out[o + k] = (rgba[a + k] + rgba[a + 4 + k] + rgba[b + k] + rgba[b + 4 + k] + 2) >> 2;
      }
    }
  }
  return out;
}
