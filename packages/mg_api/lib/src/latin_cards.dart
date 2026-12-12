/// Cards with the Latin suits (swords, clubs, coins, cups) of truco and scopa, drawn as plain shapes
/// the same way by both clients (web `latinCards.ts`).
library;

import 'package:flutter/material.dart';

/// A suit symbol lives in a 20 × 20 box, a card face in 60 × 92. Colour names are keys of
/// [LatinColors]; `suit` = the suit's colour.
class LatinShape {
  const LatinShape.poly(this.points, this.fill) : cx = 0, cy = 0, r = 0;
  const LatinShape.circle(this.cx, this.cy, this.r, this.fill) : points = const [];

  /// Polygon as x, y pairs; empty = a circle.
  final List<double> points;
  final double cx, cy, r;
  final String fill;
}

/// Symbols by suit: swords, clubs, coins, cups.
const latinSymbols = <List<LatinShape>>[
  // Sword, point up: blade, guard, grip, pommel.
  [
    LatinShape.poly([10, 0, 12, 3, 12, 13, 8, 13, 8, 3], 'swords'),
    LatinShape.poly([4.5, 13, 15.5, 13, 15.5, 15, 4.5, 15], 'coins'),
    LatinShape.poly([9, 15, 11, 15, 11, 18.5, 9, 18.5], 'ink'),
    LatinShape.circle(10, 18.8, 1.2, 'coins'),
  ],
  // Club: a knotty cudgel, thick rounded end up, with a light band and a cut end.
  [
    LatinShape.circle(10, 4.6, 4.4, 'clubs'),
    LatinShape.poly([5.6, 4.6, 14.4, 4.6, 12, 18.8, 8, 18.8], 'clubs'),
    LatinShape.circle(6, 9.4, 1.7, 'clubs'),
    LatinShape.circle(13.4, 12.2, 1.6, 'clubs'),
    LatinShape.circle(10, 4.4, 2, 'coins'),
    LatinShape.poly([7.6, 15.4, 12.4, 15.4, 12.2, 16.8, 7.8, 16.8], 'coins'),
  ],
  // Coin: a gold disc with a ring and a star of dots.
  [
    LatinShape.circle(10, 10, 9, 'coins'),
    LatinShape.circle(10, 10, 6.6, 'card'),
    LatinShape.circle(10, 10, 5.4, 'coins'),
    LatinShape.circle(10, 10, 1.6, 'cups'),
  ],
  // Cup: bowl, rim, stem and foot.
  [
    LatinShape.poly([3, 2, 17, 2, 15.5, 8.5, 12, 11.5, 8, 11.5, 4.5, 8.5], 'cups'),
    LatinShape.poly([2.5, 1, 17.5, 1, 17.5, 3.2, 2.5, 3.2], 'coins'),
    LatinShape.poly([9, 11.5, 11, 11.5, 11, 16.5, 9, 16.5], 'cups'),
    LatinShape.poly([5.5, 16.5, 14.5, 16.5, 15.5, 19, 4.5, 19], 'coins'),
  ],
];

/// Symbol places on the card face for 1–7: centre x, centre y, size.
const latinPlaces = <List<List<double>>>[
  [
    [30, 48, 36],
  ],
  [
    [30, 31, 24],
    [30, 64, 24],
  ],
  [
    [30, 26, 20],
    [30, 48, 20],
    [30, 70, 20],
  ],
  [
    [19, 34, 18],
    [41, 34, 18],
    [19, 64, 18],
    [41, 64, 18],
  ],
  [
    [18, 30, 17],
    [42, 30, 17],
    [30, 48, 17],
    [18, 67, 17],
    [42, 67, 17],
  ],
  [
    [19, 27, 16],
    [41, 27, 16],
    [19, 48, 16],
    [41, 48, 16],
    [19, 69, 16],
    [41, 69, 16],
  ],
  [
    [17, 27, 15],
    [43, 27, 15],
    [30, 37, 15],
    [17, 49, 15],
    [43, 49, 15],
    [19, 70, 15],
    [41, 70, 15],
  ],
];

/// The three figures (page 10, knight 11, king 12) in the 60 × 92 box.
const latinFigures = <List<LatinShape>>[
  // Page: cap with a feather, tunic, legs.
  [
    LatinShape.poly([22, 70, 28, 70, 28, 82, 20, 82], 'ink'),
    LatinShape.poly([32, 70, 38, 70, 40, 82, 32, 82], 'ink'),
    LatinShape.poly([23, 41, 37, 41, 42, 71, 18, 71], 'suit'),
    LatinShape.poly([20, 56, 40, 56, 40.6, 60, 19.4, 60], 'coins'),
    LatinShape.circle(30, 33, 7.5, 'cardEdge'),
    LatinShape.poly([21, 29, 39, 29, 35, 22, 25, 22], 'suit'),
    LatinShape.poly([36, 24, 45, 15, 39, 28], 'coins'),
  ],
  // Knight: a horse's head and neck with the rider's helmet above.
  [
    LatinShape.poly([15, 82, 18, 56, 28, 46, 40, 50, 48, 62, 43, 67, 34, 62, 37, 82], 'ink'),
    LatinShape.poly([26, 47, 29, 40, 33, 48], 'ink'),
    LatinShape.circle(36, 55, 1.6, 'card'),
    LatinShape.poly([18, 57, 23, 52, 26, 82, 15, 82], 'coins'),
    LatinShape.circle(24, 33, 7, 'cardEdge'),
    LatinShape.poly([16, 33, 17, 25, 24, 21, 31, 25, 32, 31], 'suit'),
    LatinShape.poly([23, 21, 26, 12, 32, 16, 27, 22], 'cups'),
    LatinShape.poly([17, 41, 31, 41, 29, 47, 19, 55], 'suit'),
  ],
  // King: crown, beard, long robe.
  [
    LatinShape.poly([21, 43, 39, 43, 46, 82, 14, 82], 'suit'),
    LatinShape.poly([27, 43, 33, 43, 35, 82, 25, 82], 'coins'),
    LatinShape.circle(30, 33, 8, 'cardEdge'),
    LatinShape.poly([22.5, 35, 37.5, 35, 34, 46, 30, 49, 26, 46], 'ink'),
    LatinShape.poly([20, 28, 18, 14, 25, 20, 30, 12, 35, 20, 42, 14, 40, 28], 'coins'),
    LatinShape.circle(30, 24, 1.8, 'cups'),
  ],
];

/// Colours of one game's deck: card, cardEdge, ink, swords, clubs, coins, cups, highlight.
class LatinColors {
  const LatinColors(this._map);

  final Map<String, int> _map;

  Color operator [](String name) => Color(_map[name]!);
}

const _suits = ['swords', 'clubs', 'coins', 'cups'];

/// One card: [label] in two corners, symbols for the [face]s 1–7, a figure for 10–12.
class LatinCard extends StatelessWidget {
  const LatinCard({
    super.key,
    required this.suit,
    required this.face,
    required this.label,
    required this.colors,
    this.ring = false,
  });

  final int suit, face, label;
  final LatinColors colors;

  /// Outlined with the highlight colour.
  final bool ring;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 60 / 92,
    child: LayoutBuilder(
      builder: (context, c) => Container(
        decoration: BoxDecoration(
          color: colors['card'],
          borderRadius: BorderRadius.circular(c.maxWidth < 40 ? 4 : 6),
          border: Border.all(color: colors[ring ? 'highlight' : 'cardEdge'], width: ring ? 3 : 1.5),
        ),
        child: CustomPaint(
          size: Size.infinite,
          painter: _FacePainter(suit, face, label, colors, DefaultTextStyle.of(context).style.fontFamily),
        ),
      ),
    ),
  );
}

class _FacePainter extends CustomPainter {
  const _FacePainter(this.suit, this.face, this.label, this.colors, this.font);

  final int suit, face, label;
  final LatinColors colors;
  final String? font;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 60, size.height / 92);
    for (final top in const [true, false]) {
      final p = TextPainter(
        text: TextSpan(
          text: '$label',
          style: TextStyle(
            color: colors[_suits[suit]],
            fontFamily: font,
            fontSize: 13,
            height: 1,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(canvas, top ? const Offset(4, 3) : Offset(56 - p.width, 89 - p.height));
      p.dispose();
    }
    if (face >= 10) {
      _shapes(canvas, latinFigures[face - 10]);
      _symbol(canvas, 47, 15, 17);
    } else {
      for (final p in latinPlaces[face - 1]) {
        _symbol(canvas, p[0], p[1], p[2]);
      }
    }
  }

  void _symbol(Canvas canvas, double x, double y, double size) {
    canvas
      ..save()
      ..translate(x - size / 2, y - size / 2)
      ..scale(size / 20);
    _shapes(canvas, latinSymbols[suit]);
    canvas.restore();
  }

  void _shapes(Canvas canvas, List<LatinShape> shapes) {
    for (final s in shapes) {
      final paint = Paint()..color = colors[s.fill == 'suit' ? _suits[suit] : s.fill];
      if (s.points.isEmpty) {
        canvas.drawCircle(Offset(s.cx, s.cy), s.r, paint);
        continue;
      }
      final path = Path()
        ..addPolygon([for (var i = 0; i < s.points.length; i += 2) Offset(s.points[i], s.points[i + 1])], true);
      canvas
        ..drawPath(path, paint)
        ..drawPath(
          path,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6
            ..strokeJoin = StrokeJoin.round,
        );
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.suit != suit || old.face != face || old.label != label || old.font != font;
}
