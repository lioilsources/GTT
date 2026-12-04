import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show debugPrint;

import 'surface_core.dart';

/// Texels of the white block at (0, 0) of the baked roof map (the roof pass points walls there).
const int surfaceWhiteTexels = 4;

/// A city's surface detail maps (specs/style.md v3): grey [size]² per kind, a missing file = no
/// entry (that surface keeps its plain colour). The top view bakes one image per kind and k.
class SurfaceMaps {
  SurfaceMaps(this.size, this.gray);

  /// No maps: every surface plain.
  SurfaceMaps.none() : size = 0, gray = const {};

  final int size;
  final Map<SurfaceKind, Uint8List> gray;

  final _baked = <(SurfaceKind, int), ui.Image>{};
  final _pending = <(SurfaceKind, int)>{};
  bool _disposed = false;

  bool has(SurfaceKind k) => gray.containsKey(k);

  /// Loads `road.png`, `sidewalk.png`, `roof.png` through [read] (null or a throw = missing),
  /// shrunk to [sizePx] when that is smaller (`surface.size_px`).
  static Future<SurfaceMaps> load(Future<Uint8List?> Function(String file) read, int sizePx) async {
    final out = <SurfaceKind, Uint8List>{};
    var size = 0;
    for (final k in SurfaceKind.values) {
      try {
        final bytes = await read(surfaceFile(k));
        if (bytes == null) continue;
        final codec = await ui.instantiateImageCodec(bytes);
        final img = (await codec.getNextFrame()).image;
        codec.dispose();
        final w = img.width, h = img.height;
        final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
        img.dispose();
        if (data == null || w != h || w < 1) continue;
        var g = Uint8List(w * w);
        final px = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        for (var i = 0; i < w * w; i++) {
          g[i] = px[4 * i];
        }
        var s = w;
        if (sizePx > 0 && sizePx < w && w % sizePx == 0) {
          g = resizeGray(g, w, sizePx);
          s = sizePx;
        }
        if (size != 0 && s != size) continue; // the maps of one city share a size
        size = s;
        out[k] = g;
      } catch (e) {
        debugPrint('surface map ${k.name} unavailable: $e');
      }
    }
    return out.isEmpty ? SurfaceMaps.none() : SurfaceMaps(size, out);
  }

  static int _q(double k) => (k * 256).round();

  /// The baked image of [kind] at strength [k] (bakeDetail), null while it is being baked (the
  /// surface stays plain for those frames) or when the map is missing or k is 0.
  ui.Image? baked(SurfaceKind kind, double k) {
    final g = gray[kind];
    if (g == null || k <= 0 || _disposed) return null;
    final key = (kind, _q(k));
    final hit = _baked[key];
    if (hit != null || _pending.contains(key)) return hit;
    _pending.add(key);
    unawaited(_bake(kind, key.$2 / 256, key));
    return null;
  }

  /// Bakes [kind] at [k] now (e.g. day and night before the first frame).
  Future<void> prebake(SurfaceKind kind, double k) async {
    final g = gray[kind];
    if (g == null || k <= 0) return;
    final key = (kind, _q(k));
    if (_baked.containsKey(key)) return;
    _pending.add(key);
    await _bake(kind, key.$2 / 256, key);
  }

  Future<void> _bake(SurfaceKind kind, double k, (SurfaceKind, int) key) async {
    final rgba = bakeDetail(gray[kind]!, size, k, whiteCorner: kind == SurfaceKind.roof ? surfaceWhiteTexels : 0);
    final c = Completer<ui.Image>();
    ui.decodeImageFromPixels(rgba, size, size, ui.PixelFormat.rgba8888, c.complete);
    final img = await c.future;
    _pending.remove(key);
    if (_disposed) {
      img.dispose();
      return;
    }
    _baked[key]?.dispose();
    _baked[key] = img;
  }

  void dispose() {
    _disposed = true;
    for (final i in _baked.values) {
      i.dispose();
    }
    _baked.clear();
  }
}

/// A paint that draws [image] laid over the world with [tileM]-metre tiles, mipmapped; the
/// renderer multiplies it by the surface colour through [SurfacePaints.of].
ui.Paint surfacePaint(ui.Image image, double tileM) => ui.Paint()
  ..isAntiAlias = false
  ..shader = ui.ImageShader(image, ui.TileMode.repeated, ui.TileMode.repeated, surfaceMatrix(tileM, image.width),
      filterQuality: ui.FilterQuality.medium)
  ..filterQuality = ui.FilterQuality.medium;

/// Cached paints of the top view: one per key (a road pass, the roof pass), rebuilt when the image, the tile or the colour
/// changes (the colour as a modulate filter, so wet roads stay darker as before).
class SurfacePaints {
  final _cache = <Object, (ui.Image, double, ui.Color?, ui.Paint)>{};

  /// The paint of [key] with [image] over [tileM] m, multiplied by [color] (null = white).
  ui.Paint of(Object key, ui.Image image, double tileM, ui.Color? color) {
    final hit = _cache[key];
    if (hit != null && identical(hit.$1, image) && hit.$2 == tileM && hit.$3 == color) return hit.$4;
    final p = surfacePaint(image, tileM);
    if (color != null) p.colorFilter = ui.ColorFilter.mode(color, ui.BlendMode.modulate);
    _cache[key] = (image, tileM, color, p);
    return p;
  }
}
