import 'dart:math' as math;

import 'nav.dart' show mapFit;

/// Zoom and pan of the Map with the controller (specs/phone.md v11); mirrors
/// web/src/phone/mapCamera.ts. The wanted centre starts at the player and is clamped per axis so
/// the city keeps covering the view; zoom 1 = the whole city.
class MapCamera {
  MapCamera(this.ring, this.cx, this.cy, {required this.pad, required this.zoomMax, required this.zoomRate, required this.panPxS}) {
    for (var i = 0; i + 1 < ring.length; i += 2) {
      _x0 = math.min(_x0, ring[i]);
      _x1 = math.max(_x1, ring[i]);
      _y0 = math.min(_y0, ring[i + 1]);
      _y1 = math.max(_y1, ring[i + 1]);
    }
  }

  /// City area ring, metres (interleaved).
  final List<double> ring;
  final double pad, zoomMax, zoomRate, panPxS;
  double cx, cy;
  double zoom = 1;
  double _x0 = double.infinity, _y0 = double.infinity, _x1 = -double.infinity, _y1 = -double.infinity;

  static double _clamp(double c, double a, double b, double half) =>
      b - a <= 2 * half ? (a + b) / 2 : c.clamp(a + half, b - half);

  (double, double) _centre(double w, double h, double s) =>
      (_clamp(cx, _x0, _x1, (w / 2 - pad) / s), _clamp(cy, _y0, _y1, (h / 2 - pad) / s));

  /// The transform of a [w] × [h] view: screen = (x·s + ox, −y·s + oy), like [mapFit].
  ({double s, double ox, double oy}) fit(double w, double h) {
    final f = mapFit(ring, w, h, pad);
    if (zoom <= 1 || !_x0.isFinite) return f;
    final s = f.s * zoom;
    final (x, y) = _centre(w, h, s);
    return (s: s, ox: w / 2 - x * s, oy: h / 2 + y * s);
  }

  /// Fingers moved the map by ([dx], [dy]) px and stretched it [k] times round ([x], [y]) px: what was under
  /// them stays there (specs/phone.md "Přiblížení a posun prstem").
  void touch(double w, double h, double x, double y, double dx, double dy, double k) {
    if (!_x0.isFinite) return;
    final f = fit(w, h);
    final mx = (x - dx - f.ox) / f.s, my = -(y - dy - f.oy) / f.s;
    zoom = (zoom * k).clamp(1.0, zoomMax);
    final s = mapFit(ring, w, h, pad).s * zoom;
    cx = mx - (x - w / 2) / s;
    cy = my + (y - h / 2) / s;
    final (nx, ny) = _centre(w, h, s);
    cx = nx;
    cy = ny;
  }

  /// One frame: [zoomIn], [zoomOut] 0..1 (the triggers), the stick sum ([px] right, [py] up).
  /// Returns true when the view changed.
  bool step(double dt, double w, double h, {double zoomIn = 0, double zoomOut = 0, double px = 0, double py = 0}) {
    if (!_x0.isFinite || w <= 2 * pad || h <= 2 * pad) return false;
    final z0 = zoom, x0 = cx, y0 = cy;
    if (zoomIn != zoomOut) zoom = (zoom * math.pow(zoomRate, (zoomIn - zoomOut) * dt)).clamp(1.0, zoomMax);
    final l = math.sqrt(px * px + py * py);
    if (l > 0 && zoom > 1) {
      final k = panPxS * dt / math.max(1, l), s = mapFit(ring, w, h, pad).s * zoom;
      final (x, y) = _centre(w, h, s);
      cx = x + px * k / s;
      cy = y + py * k / s;
      final (nx, ny) = _centre(w, h, s);
      cx = nx;
      cy = ny;
    }
    return zoom != z0 || cx != x0 || cy != y0;
  }
}
