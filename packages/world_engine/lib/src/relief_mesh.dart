import 'dart:typed_data';
import 'dart:ui' as ui;

import 'chunk.dart';
import 'terrain.dart';

/// A static triangle mesh with a height per vertex (specs/terrain.md "Jednotná zobrazená výška"):
/// drawn as built while the relief is off, re-projected once per frame while it is on.
class ReliefMesh {
  ReliefMesh(this.xy, this.z, this.indices, {this.colors, this.worldUv = false});

  final Float32List xy;
  final Float32List z;
  final Uint16List indices;
  final Int32List? colors;

  /// The projected vertices keep their world position as texture coordinates, so a surface
  /// texture (specs/style.md v3) stays on the ground under the relief projection. Built flat,
  /// the positions are the world positions already.
  final bool worldUv;

  ui.Vertices? _flat;
  ui.Vertices? _proj;
  Float32List? _buf;
  int _frame = -1;

  int get vertexCount => z.length;

  ui.Vertices get flat => _flat ??= ui.Vertices.raw(ui.VertexMode.triangles, xy, indices: indices, colors: colors);

  /// The vertices for this frame of [r] (built at most once per frame).
  ui.Vertices of(Relief r) {
    if (!r.on) return flat;
    final p = _proj;
    if (p != null && _frame == r.frame) return p;
    p?.dispose();
    final b = _buf ??= Float32List(xy.length);
    r.project(xy, z, b);
    _frame = r.frame;
    return _proj = ui.Vertices.raw(
      ui.VertexMode.triangles,
      b,
      textureCoordinates: worldUv ? xy : null,
      indices: indices,
      colors: colors,
    );
  }

  Int32List? _tint;
  int? _tintArgb;
  int _tintFrame = -2;
  ui.Vertices? _tinted;
  Float32List? _tintBuf;

  /// The vertices for this frame of [r] in one colour [argb], with the world position as texture
  /// coordinates: drawn with BlendMode.modulate under a surface texture (specs/style.md v3), the
  /// colour times the texture. (Impeller drops a paint's colour filter on textured vertices, so
  /// the colour rides in the vertices.)
  ui.Vertices tinted(Relief r, int argb) {
    final frame = r.on ? r.frame : -1;
    final t = _tinted;
    if (t != null && _tintArgb == argb && _tintFrame == frame) return t;
    t?.dispose();
    final c = _tint ??= Int32List(vertexCount);
    if (_tintArgb != argb) c.fillRange(0, c.length, argb);
    _tintArgb = argb;
    _tintFrame = frame;
    var pos = xy;
    if (r.on) {
      pos = _tintBuf ??= Float32List(xy.length);
      r.project(xy, z, pos);
    }
    return _tinted = ui.Vertices.raw(
      ui.VertexMode.triangles,
      pos,
      textureCoordinates: xy,
      colors: c,
      indices: indices,
    );
  }

  void dispose() {
    _flat?.dispose();
    _proj?.dispose();
    _tinted?.dispose();
    _flat = null;
    _proj = null;
    _tinted = null;
  }
}

/// Heights of [xy] pairs on the terrain grid [h] of the chunk whose south-west corner is
/// ([x0], [y0]), [step] metres per sample (clamped at the grid edges); all 0 without a grid.
Float32List gridHeights(Float32List xy, Float32List? h, double x0, double y0, double step) {
  final out = Float32List(xy.length ~/ 2);
  if (h == null) return out;
  for (var i = 0; i < out.length; i++) {
    out[i] = bilinear(h, (xy[2 * i] - x0) / step, (xy[2 * i + 1] - y0) / step);
  }
  return out;
}

/// Hillshade overlay of one chunk (specs/terrain.md "Nápovědy reliéfu shora"): the terrain and the
/// roads under it get `c × (0.75 + 0.5 × shade / 255)`. A factor below 1 is drawn with
/// [multiply] (BlendMode.multiply), above 1 with [dodge] (BlendMode.colorDodge, dst / (1 − src)).
class ShadeOverlay {
  ShadeOverlay._(this.multiply, this.dodge);

  final ReliefMesh multiply;
  final ReliefMesh? dodge;

  static ShadeOverlay? of(ChunkData c, double chunkM) {
    final h = c.terrain, sh = c.shade;
    if (h == null || sh == null) return null;
    const n = terrainN;
    final step = chunkM / (n - 1);
    final x0 = c.x * chunkM, y0 = c.y * chunkM;
    final xy = Float32List(2 * n * n);
    final z = Float32List(n * n);
    final mul = Int32List(n * n), dod = Int32List(n * n);
    var bright = false;
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < n; i++) {
        final k = j * n + i;
        xy[2 * k] = x0 + i * step;
        xy[2 * k + 1] = y0 + j * step;
        z[k] = h[k];
        final f = shadeFactor(sh[k]);
        mul[k] = _grey(f < 1 ? f : 1);
        if (f > 1) bright = true;
        dod[k] = _grey(f > 1 ? 1 - 1 / f : 0);
      }
    }
    final idx = Uint16List(6 * (n - 1) * (n - 1));
    var q = 0;
    for (var j = 0; j + 1 < n; j++) {
      for (var i = 0; i + 1 < n; i++) {
        final a = j * n + i, b = a + 1, c2 = a + n, d = c2 + 1;
        idx.setAll(q, [a, b, d, a, d, c2]);
        q += 6;
      }
    }
    return ShadeOverlay._(
      ReliefMesh(xy, z, idx, colors: mul),
      bright ? ReliefMesh(xy, z, idx, colors: dod) : null,
    );
  }

  static int _grey(double v) {
    final c = (v * 255).round().clamp(0, 255);
    return 0xff000000 | c << 16 | c << 8 | c;
  }

  void dispose() {
    multiply.dispose();
    dodge?.dispose();
  }
}

/// Colour factor of hillshade [shade] 0–255 (128 ≈ flat).
double shadeFactor(num shade) => 0.75 + 0.5 * shade / 255;
