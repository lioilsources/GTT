import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/gamepad/focus_pick.dart';

// The pure focus picker of the overlays (specs/gamepad.md v2 "Překryvy ovladačem").
void main() {
  // A 3 × 2 grid, 100 px apart, plus a far element below the middle column.
  const grid = <FocusPoint>[
    (x: 0, y: 0),
    (x: 100, y: 0),
    (x: 200, y: 0),
    (x: 0, y: 100),
    (x: 100, y: 100),
    (x: 200, y: 100),
    (x: 100, y: 400),
  ];

  group('pickFocus', () {
    final cases = <(String, FocusPoint, String, int?)>[
      ('right in the row', (x: 0, y: 0), 'right', 1),
      ('left in the row', (x: 200, y: 0), 'left', 1),
      ('down in the column', (x: 100, y: 0), 'down', 4),
      ('up in the column', (x: 100, y: 100), 'up', 1),
      ('nothing above the top row', (x: 100, y: 0), 'up', null),
      ('nothing left of the left column', (x: 0, y: 100), 'left', null),
      ('down from the bottom row reaches the far one', (x: 0, y: 100), 'down', 6),
      ('nothing right of the right column', (x: 200, y: 100), 'right', null),
    ];
    for (final (name, from, dir, want) in cases) {
      test(name, () {
        // The element at [from] itself is not a candidate (along = 0).
        expect(pickFocus(from, grid, dir), want);
      });
    }

    test('score = along + 2 × cross: a near diagonal loses to a farther straight one', () {
      // Along 50, cross 40 → 130; along 120, cross 0 → 120.
      const pts = <FocusPoint>[(x: 40, y: 50), (x: 0, y: 120)];
      expect(pickFocus((x: 0, y: 0), pts, 'down'), 1);
      // Along 50, cross 30 → 110 beats 120.
      const pts2 = <FocusPoint>[(x: 30, y: 50), (x: 0, y: 120)];
      expect(pickFocus((x: 0, y: 0), pts2, 'down'), 0);
    });

    test('elements level with the focus are not in the direction; ties keep the first', () {
      const pts = <FocusPoint>[(x: 50, y: 0), (x: -50, y: 30), (x: 50, y: 30)];
      expect(pickFocus((x: 0, y: 0), pts, 'down'), 1);
      expect(pickFocus((x: 0, y: 0), const [], 'down'), isNull);
      expect(pickFocus((x: 0, y: 0), pts, 'sideways'), isNull);
    });
  });

  test('readingOrder: rows top to bottom, left to right within a row tolerance', () {
    const pts = <FocusPoint>[(x: 200, y: 3), (x: 0, y: 100), (x: 100, y: 0), (x: 0, y: 2)];
    expect(readingOrder(pts), [3, 2, 0, 1]);
  });
}
