import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:world_engine/world_engine.dart';

import 'relief.dart';

/// Names of water and parks over the world (specs/nature.md "Vykreslení shora"): water along its
/// label axis in italics, a park name at the centre of the park; street-name style (white, shadow,
/// capitals). One label per name, at the axis point nearest the view centre. Port of
/// web/src/render/natureLabels.ts.
class NatureLabelPainter {
  final Map<(String, bool), TextPainter> _cache = {};

  void paint(Canvas canvas, Size size, NatureMap nature, CameraRig cam, Tuning t) {
    if (nature.isEmpty) return;
    final r = cam.visibleRadius(size, t);
    final best = <String, ({double x, double y, double dx, double dy, bool water, double d})>{};
    final axisDir = <String, (double, double, double)>{};
    for (final c in nature.chunks.values) {
      for (final l in c.labels) {
        final a = l.axis, n = a.length >> 1;
        var bx = a[0], by = a[1], bdx = 1.0, bdy = 0.0;
        var bd = math.sqrt((bx - cam.x) * (bx - cam.x) + (by - cam.y) * (by - cam.y));
        for (var i = 0; i + 1 < n; i++) {
          final ax = a[2 * i], ay = a[2 * i + 1], qx = a[2 * i + 2], qy = a[2 * i + 3];
          final dx = qx - ax, dy = qy - ay, l2 = dx * dx + dy * dy;
          if (l2 < 1e-6) continue;
          final f = (((cam.x - ax) * dx + (cam.y - ay) * dy) / l2).clamp(0.0, 1.0);
          final px = ax + dx * f, py = ay + dy * f;
          final d = math.sqrt((px - cam.x) * (px - cam.x) + (py - cam.y) * (py - cam.y));
          if (d < bd || i == 0) {
            bd = d;
            bx = px;
            by = py;
            final ll = math.sqrt(l2);
            bdx = dx / ll;
            bdy = dy / ll;
          }
        }
        final ad = axisDir[l.name];
        if (ad == null || bd < ad.$3) axisDir[l.name] = (bdx, bdy, bd);
        if (bd > r) continue;
        final prev = best[l.name];
        if (prev == null || bd < prev.d) best[l.name] = (x: bx, y: by, dx: bdx, dy: bdy, water: l.water, d: bd);
      }
    }
    // A river longer than the view: the name also sits on the named water nearest the view centre.
    for (final c in nature.chunks.values) {
      for (final w in c.water) {
        if (w.name.isEmpty) continue;
        final prev = best[w.name];
        if (prev != null && prev.d < r * 0.5) continue;
        if (w.x1 < cam.x - r || w.x0 > cam.x + r || w.y1 < cam.y - r || w.y0 > cam.y + r) continue;
        final xy = w.xy, idx = w.idx;
        for (var i = 0; i + 2 < idx.length; i += 3) {
          final a = 2 * idx[i], b = 2 * idx[i + 1], q = 2 * idx[i + 2];
          final cx = (xy[a] + xy[b] + xy[q]) / 3, cy = (xy[a + 1] + xy[b + 1] + xy[q + 1]) / 3;
          final d = math.sqrt((cx - cam.x) * (cx - cam.x) + (cy - cam.y) * (cy - cam.y));
          if (d > r * 0.7) continue;
          final cur = best[w.name];
          if (cur != null && cur.d <= d) continue;
          final wide = w.x1 - w.x0 >= w.y1 - w.y0, ad = axisDir[w.name];
          best[w.name] = (x: cx, y: cy, dx: ad?.$1 ?? (wide ? 1 : 0), dy: ad?.$2 ?? (wide ? 0 : 1), water: true, d: d);
        }
      }
    }
    for (final MapEntry(key: name, value: l) in best.entries) {
      final (wx, wy) = mapRelief.onMap(l.x, l.y);
      final p = cam.toScreen(wx, wy, size, t);
      if (p.dx < -50 || p.dy < -20 || p.dx > size.width + 50 || p.dy > size.height + 20) continue;
      final tp = _cache.putIfAbsent(
        (name, l.water),
        () => TextPainter(
          text: TextSpan(
            text: name.toUpperCase(),
            style: TextStyle(
              fontSize: Tokens.fontLabel,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w700,
              fontStyle: l.water ? FontStyle.italic : FontStyle.normal,
              color: const Color(Tokens.colorUiStreetLabel),
              shadows: const [Shadow(blurRadius: 3, color: Color(Tokens.colorUiLabelShadow))],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
      );
      var a = l.water ? cam.screenAngle(math.atan2(l.dy, l.dx)) : 0.0;
      while (a > math.pi / 2) {
        a -= math.pi;
      }
      while (a < -math.pi / 2) {
        a += math.pi;
      }
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(a);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }
}
