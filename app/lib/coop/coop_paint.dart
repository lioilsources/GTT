import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:shared_gen/shared_gen.dart';

/// Screen drawing of Spolu (specs/coop.md "Kreslení", P2): name tags, bubbles and edge arrows.
/// Text layouts are cached by content, so a steady scene lays nothing out per frame.

final Map<String, TextPainter> _cache = {};

TextPainter coopText(String text, double px, int color, {FontWeight weight = FontWeight.w700}) {
  final key = '$text|$px|$color|${weight.value}';
  final hit = _cache[key];
  if (hit != null) return hit;
  if (_cache.length > 400) _cache.clear();
  return _cache[key] = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(fontSize: px, color: Color(color), fontWeight: weight),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
}

int ringColour(int color, bool party) =>
    party ? Tokens.colorCoopParty : Tokens.colorCoopRings[color % Tokens.colorCoopRings.length];

/// A name tag centred at (x, y): name, status line, a colour bar; returns its rectangle.
Rect paintTag(
  ui.Canvas c,
  double x,
  double y,
  String name,
  String status,
  int ring,
  double alpha,
  double tagPx,
) {
  final a = coopText(name, tagPx, Tokens.colorCoopTagInk);
  final b = coopText(status, (tagPx * 0.85).roundToDouble(), Tokens.colorCoopTagMuted, weight: FontWeight.w500);
  final bw = math.max(a.width, b.width) + tagPx, bh = tagPx * 2.6;
  final r = Rect.fromCenter(center: Offset(x, y), width: bw, height: bh);
  final layer = alpha < 1;
  if (layer) c.saveLayer(r.inflate(2), Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
  c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(tagPx * 0.6)), Paint()..color = const Color(Tokens.colorCoopTagBg));
  c.drawRect(Rect.fromLTWH(r.left + tagPx * 0.3, r.top + bh * 0.2, 3, bh * 0.6), Paint()..color = Color(ring));
  a.paint(c, Offset(x - a.width / 2, y - tagPx * 0.55 - a.height / 2));
  b.paint(c, Offset(x - b.width / 2, y + tagPx * 0.6 - b.height / 2));
  if (layer) c.restore();
  return r;
}

/// A pill of text centred at (x, y) on [bg].
Rect paintPill(ui.Canvas c, double x, double y, String text, double px, int bg, int ink) {
  final t = coopText(text, px, ink);
  final r = Rect.fromCenter(center: Offset(x, y), width: t.width + px, height: px * 1.6);
  c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(px * 0.6)), Paint()..color = Color(bg));
  t.paint(c, Offset(x - t.width / 2, y - t.height / 2));
  return r;
}

/// An edge arrow at (x, y) pointing along [angle] (screen radians) in [fill].
void paintArrow(ui.Canvas c, double x, double y, double angle, double ap, int fill) {
  final path = ui.Path()
    ..moveTo(ap, 0)
    ..lineTo(-ap * 0.7, ap * 0.75)
    ..lineTo(-ap * 0.35, 0)
    ..lineTo(-ap * 0.7, -ap * 0.75)
    ..close();
  c.save();
  c.translate(x, y);
  c.rotate(angle);
  c.drawPath(
    path,
    Paint()
      ..color = const Color(Tokens.colorCoopTagBg)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );
  c.drawPath(path, Paint()..color = Color(fill));
  c.restore();
}

/// Where a ray from the car anchor (cx, cy) along [angle] meets the screen inset by [m].
Offset edgePoint(double cx, double cy, double angle, double w, double h, double m) {
  final ux = math.cos(angle), uy = math.sin(angle);
  final sx = ux > 0 ? (w - m - cx) / ux : (ux < 0 ? (m - cx) / ux : double.infinity);
  final sy = uy > 0 ? (h - m - cy) / uy : (uy < 0 ? (m - cy) / uy : double.infinity);
  final s = math.max(0.0, math.min(sx, sy));
  return Offset(cx + ux * s, cy + uy * s);
}
