/// Spanish-deck art as plain shapes, drawn the same way by both clients (specs/minigames/truco.md
/// "UI"): a suit symbol lives in a 20 × 20 box, a card face in 60 × 92. Colour names are tokens of
/// color.truco; `suit` = the suit's colour.
class TrucoShape {
  const TrucoShape.poly(this.points, this.fill) : cx = 0, cy = 0, r = 0;
  const TrucoShape.circle(this.cx, this.cy, this.r, this.fill) : points = const [];

  /// Polygon as x, y pairs; empty = a circle.
  final List<double> points;
  final double cx, cy, r;
  final String fill;
}

/// Symbols by suit: swords, clubs, coins, cups.
const trucoSymbols = <List<TrucoShape>>[
  // Sword, point up: blade, guard, grip, pommel.
  [
    TrucoShape.poly([10, 0, 12, 3, 12, 13, 8, 13, 8, 3], 'swords'),
    TrucoShape.poly([4.5, 13, 15.5, 13, 15.5, 15, 4.5, 15], 'coins'),
    TrucoShape.poly([9, 15, 11, 15, 11, 18.5, 9, 18.5], 'ink'),
    TrucoShape.circle(10, 18.8, 1.2, 'coins'),
  ],
  // Club: a knotty cudgel, thick rounded end up, with a light band and a cut end.
  [
    TrucoShape.circle(10, 4.6, 4.4, 'clubs'),
    TrucoShape.poly([5.6, 4.6, 14.4, 4.6, 12, 18.8, 8, 18.8], 'clubs'),
    TrucoShape.circle(6, 9.4, 1.7, 'clubs'),
    TrucoShape.circle(13.4, 12.2, 1.6, 'clubs'),
    TrucoShape.circle(10, 4.4, 2, 'coins'),
    TrucoShape.poly([7.6, 15.4, 12.4, 15.4, 12.2, 16.8, 7.8, 16.8], 'coins'),
  ],
  // Coin: a gold disc with a ring and a star of dots.
  [
    TrucoShape.circle(10, 10, 9, 'coins'),
    TrucoShape.circle(10, 10, 6.6, 'card'),
    TrucoShape.circle(10, 10, 5.4, 'coins'),
    TrucoShape.circle(10, 10, 1.6, 'cups'),
  ],
  // Cup: bowl, rim, stem and foot.
  [
    TrucoShape.poly([3, 2, 17, 2, 15.5, 8.5, 12, 11.5, 8, 11.5, 4.5, 8.5], 'cups'),
    TrucoShape.poly([2.5, 1, 17.5, 1, 17.5, 3.2, 2.5, 3.2], 'coins'),
    TrucoShape.poly([9, 11.5, 11, 11.5, 11, 16.5, 9, 16.5], 'cups'),
    TrucoShape.poly([5.5, 16.5, 14.5, 16.5, 15.5, 19, 4.5, 19], 'coins'),
  ],
];

/// Symbol places on the card face for 1–7: centre x, centre y, size.
const trucoPlaces = <List<List<double>>>[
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
const trucoFigures = <List<TrucoShape>>[
  // Page: cap with a feather, tunic, legs.
  [
    TrucoShape.poly([22, 70, 28, 70, 28, 82, 20, 82], 'ink'),
    TrucoShape.poly([32, 70, 38, 70, 40, 82, 32, 82], 'ink'),
    TrucoShape.poly([23, 41, 37, 41, 42, 71, 18, 71], 'suit'),
    TrucoShape.poly([20, 56, 40, 56, 40.6, 60, 19.4, 60], 'coins'),
    TrucoShape.circle(30, 33, 7.5, 'cardEdge'),
    TrucoShape.poly([21, 29, 39, 29, 35, 22, 25, 22], 'suit'),
    TrucoShape.poly([36, 24, 45, 15, 39, 28], 'coins'),
  ],
  // Knight: a horse's head and neck with the rider's helmet above.
  [
    TrucoShape.poly([15, 82, 18, 56, 28, 46, 40, 50, 48, 62, 43, 67, 34, 62, 37, 82], 'ink'),
    TrucoShape.poly([26, 47, 29, 40, 33, 48], 'ink'),
    TrucoShape.circle(36, 55, 1.6, 'card'),
    TrucoShape.poly([18, 57, 23, 52, 26, 82, 15, 82], 'coins'),
    TrucoShape.circle(24, 33, 7, 'cardEdge'),
    TrucoShape.poly([16, 33, 17, 25, 24, 21, 31, 25, 32, 31], 'suit'),
    TrucoShape.poly([23, 21, 26, 12, 32, 16, 27, 22], 'cups'),
    TrucoShape.poly([17, 41, 31, 41, 29, 47, 19, 55], 'suit'),
  ],
  // King: crown, beard, long robe.
  [
    TrucoShape.poly([21, 43, 39, 43, 46, 82, 14, 82], 'suit'),
    TrucoShape.poly([27, 43, 33, 43, 35, 82, 25, 82], 'coins'),
    TrucoShape.circle(30, 33, 8, 'cardEdge'),
    TrucoShape.poly([22.5, 35, 37.5, 35, 34, 46, 30, 49, 26, 46], 'ink'),
    TrucoShape.poly([20, 28, 18, 14, 25, 20, 30, 12, 35, 20, 42, 14, 40, 28], 'coins'),
    TrucoShape.circle(30, 24, 1.8, 'cups'),
  ],
];
