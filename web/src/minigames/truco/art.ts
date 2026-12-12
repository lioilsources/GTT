/**
 * Spanish-deck art as plain shapes, drawn the same way by both clients (specs/minigames/truco.md "UI"):
 * a suit symbol lives in a 20 × 20 box, a card face in 60 × 92. Colour names are tokens of color.truco.
 */
export type Shape =
  | { c: [number, number, number]; f: string }
  | { p: number[]; f: string };

/** Symbols by suit: swords, clubs, coins, cups. */
export const SYMBOLS: Shape[][] = [
  // Sword, point up: blade, guard, grip, pommel.
  [
    { p: [10, 0, 12, 3, 12, 13, 8, 13, 8, 3], f: 'swords' },
    { p: [4.5, 13, 15.5, 13, 15.5, 15, 4.5, 15], f: 'coins' },
    { p: [9, 15, 11, 15, 11, 18.5, 9, 18.5], f: 'ink' },
    { c: [10, 18.8, 1.2], f: 'coins' },
  ],
  // Club: a knotty cudgel, thick rounded end up, with a light band and a cut end.
  [
    { c: [10, 4.6, 4.4], f: 'clubs' },
    { p: [5.6, 4.6, 14.4, 4.6, 12, 18.8, 8, 18.8], f: 'clubs' },
    { c: [6, 9.4, 1.7], f: 'clubs' },
    { c: [13.4, 12.2, 1.6], f: 'clubs' },
    { c: [10, 4.4, 2], f: 'coins' },
    { p: [7.6, 15.4, 12.4, 15.4, 12.2, 16.8, 7.8, 16.8], f: 'coins' },
  ],
  // Coin: a gold disc with a ring and a star of dots.
  [
    { c: [10, 10, 9], f: 'coins' },
    { c: [10, 10, 6.6], f: 'card' },
    { c: [10, 10, 5.4], f: 'coins' },
    { c: [10, 10, 1.6], f: 'cups' },
  ],
  // Cup: bowl, rim, stem and foot.
  [
    { p: [3, 2, 17, 2, 15.5, 8.5, 12, 11.5, 8, 11.5, 4.5, 8.5], f: 'cups' },
    { p: [2.5, 1, 17.5, 1, 17.5, 3.2, 2.5, 3.2], f: 'coins' },
    { p: [9, 11.5, 11, 11.5, 11, 16.5, 9, 16.5], f: 'cups' },
    { p: [5.5, 16.5, 14.5, 16.5, 15.5, 19, 4.5, 19], f: 'coins' },
  ],
];

/** Symbol places on the card face for 1–7: centre x, centre y, size. */
export const PLACES: number[][][] = [
  [[30, 48, 36]],
  [[30, 31, 24], [30, 64, 24]],
  [[30, 26, 20], [30, 48, 20], [30, 70, 20]],
  [[19, 34, 18], [41, 34, 18], [19, 64, 18], [41, 64, 18]],
  [[18, 30, 17], [42, 30, 17], [30, 48, 17], [18, 67, 17], [42, 67, 17]],
  [[19, 27, 16], [41, 27, 16], [19, 48, 16], [41, 48, 16], [19, 69, 16], [41, 69, 16]],
  [[17, 27, 15], [43, 27, 15], [30, 37, 15], [17, 49, 15], [43, 49, 15], [19, 70, 15], [41, 70, 15]],
];

/** The three figures (page 10, knight 11, king 12) in the 60 × 92 box; `suit` = the suit's colour. */
export const FIGURES: Shape[][] = [
  // Page: cap with a feather, tunic, legs.
  [
    { p: [22, 70, 28, 70, 28, 82, 20, 82], f: 'ink' },
    { p: [32, 70, 38, 70, 40, 82, 32, 82], f: 'ink' },
    { p: [23, 41, 37, 41, 42, 71, 18, 71], f: 'suit' },
    { p: [20, 56, 40, 56, 40.6, 60, 19.4, 60], f: 'coins' },
    { c: [30, 33, 7.5], f: 'cardEdge' },
    { p: [21, 29, 39, 29, 35, 22, 25, 22], f: 'suit' },
    { p: [36, 24, 45, 15, 39, 28], f: 'coins' },
  ],
  // Knight: a horse's head and neck with the rider's helmet above.
  [
    { p: [15, 82, 18, 56, 28, 46, 40, 50, 48, 62, 43, 67, 34, 62, 37, 82], f: 'ink' },
    { p: [26, 47, 29, 40, 33, 48], f: 'ink' },
    { c: [36, 55, 1.6], f: 'card' },
    { p: [18, 57, 23, 52, 26, 82, 15, 82], f: 'coins' },
    { c: [24, 33, 7], f: 'cardEdge' },
    { p: [16, 33, 17, 25, 24, 21, 31, 25, 32, 31], f: 'suit' },
    { p: [23, 21, 26, 12, 32, 16, 27, 22], f: 'cups' },
    { p: [17, 41, 31, 41, 29, 47, 19, 55], f: 'suit' },
  ],
  // King: crown, beard, long robe.
  [
    { p: [21, 43, 39, 43, 46, 82, 14, 82], f: 'suit' },
    { p: [27, 43, 33, 43, 35, 82, 25, 82], f: 'coins' },
    { c: [30, 33, 8], f: 'cardEdge' },
    { p: [22.5, 35, 37.5, 35, 34, 46, 30, 49, 26, 46], f: 'ink' },
    { p: [20, 28, 18, 14, 25, 20, 30, 12, 35, 20, 42, 14, 40, 28], f: 'coins' },
    { c: [30, 24, 1.8], f: 'cups' },
  ],
];
