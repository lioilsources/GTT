/** Where one tile of the line lies, in half-tile units; a vertical tile shows `a` on top. */
export interface Piece {
  x: number;
  y: number;
  vertical: boolean;
  a: number;
  b: number;
}

/**
 * UI-only layout of the line (specs/minigames/domino.md "UI"): the first tile in the middle, the right
 * arm runs right and turns down, the left arm runs left and turns up; doubles lie across. `width` is
 * the widest row in half tiles.
 */
export function layoutLine(line: ReadonlyArray<readonly number[]>, first: number, width: number): Piece[] {
  if (!line.length) return [];
  const [a, b] = line[first] as [number, number];
  const half = a === b ? 0.5 : 1;
  const out = new Array<Piece>(line.length);
  out[first] = a === b ? { x: -0.5, y: -1, vertical: true, a, b } : { x: -1, y: -0.5, vertical: false, a, b };
  arm(1);
  arm(-1);
  return out;

  /** `s` = 1 the right arm (right, then down), −1 the left arm (left, then up). */
  function arm(s: 1 | -1): void {
    const tiles = s > 0 ? line.slice(first + 1) : line.slice(0, first).reverse();
    let dir = s;
    let x = half * s; // the free edge of the last tile
    let y = 0; // centre of the row
    let corner = 0;
    tiles.forEach((t, k) => {
      const i = s > 0 ? first + 1 + k : first - 1 - k;
      // `near` touches the line before, `far` is the open half.
      const near = s > 0 ? t[0]! : t[1]!;
      const far = s > 0 ? t[1]! : t[0]!;
      const len = near === far ? 1 : 2;
      if (corner === 0 && Math.abs(x + len * dir) > width / 2 - 1 && x * dir > 0) corner = 1;
      if (corner > 0) {
        // Two upright tiles make the turn; the second one starts the next row with its far half.
        const top = s > 0 ? y - 0.5 + (corner - 1) * 2 : y + 0.5 - corner * 2;
        out[i] = { x: dir > 0 ? x : x - 1, y: top, vertical: true, a: s > 0 ? near : far, b: s > 0 ? far : near };
        if (corner === 2) {
          y += 3 * s;
          dir = -dir as 1 | -1;
          corner = 0;
        } else corner = 2;
        return;
      }
      if (len === 1) out[i] = { x: dir > 0 ? x : x - 1, y: y - 1, vertical: true, a: near, b: far };
      else out[i] = { x: dir > 0 ? x : x - 2, y: y - 0.5, vertical: false, a: dir > 0 ? near : far, b: dir > 0 ? far : near };
      x += len * dir;
    });
  }
}

/** Bounding box of the pieces: [x0, y0, x1, y1]. */
export function bounds(p: readonly Piece[]): [number, number, number, number] {
  return p.reduce<[number, number, number, number]>((b, t) => [
    Math.min(b[0], t.x), Math.min(b[1], t.y),
    Math.max(b[2], t.x + (t.vertical ? 1 : 2)), Math.max(b[3], t.y + (t.vertical ? 2 : 1)),
  ], [-1, -1, 1, 1]);
}
