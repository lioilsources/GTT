import { colorOf, effKind, isWild } from './rules';

/** UI-only rack layout (specs/minigames/okey.md "UI"): slots[i] = tile or −1, two rows of `cols`. */
export type Slots = number[];

/** Keeps the player's arrangement: drops tiles that left the rack, puts new ones in the first gap. */
export function syncSlots(slots: Slots, rack: readonly number[], cols: number): Slots {
  const out = slots.length === 2 * cols ? slots.map((t) => (rack.includes(t) ? t : -1)) : new Array<number>(2 * cols).fill(-1);
  for (const t of rack) {
    if (out.includes(t)) continue;
    const free = out.indexOf(-1);
    if (free >= 0) out[free] = t;
  }
  return out;
}

/** Moves a tile to a slot, swapping with the tile there. */
export function moveTile(slots: Slots, tile: number, to: number): Slots {
  const out = [...slots];
  const from = out.indexOf(tile);
  if (from < 0 || to < 0 || to >= out.length || from === to) return out;
  out[from] = out[to]!;
  out[to] = tile;
  return out;
}

/**
 * "Sort runs" (colour, then number) or "Sort groups" (number, then colour): blocks of two or more
 * tiles that belong together, a gap between blocks, then the single tiles, then the wild tiles; a block
 * that would break over the row end starts the second row. Without room the tiles go in order.
 */
export function sortSlots(rack: readonly number[], okey: number, mode: 'runs' | 'groups', cols: number): Slots {
  const wild = rack.filter((t) => isWild(t, okey));
  const real = rack.filter((t) => !isWild(t, okey));
  const key = (t: number): number => {
    const k = effKind(t, okey);
    return mode === 'runs' ? k * 256 + t : ((k % 13) * 4 + colorOf(k)) * 256 + t;
  };
  real.sort((a, b) => key(a) - key(b));
  const blocks: number[][] = [];
  for (const t of real) {
    const last = blocks[blocks.length - 1];
    const prev = last?.[last.length - 1];
    const k = effKind(t, okey);
    const pk = prev === undefined ? -1 : effKind(prev, okey);
    const joined = prev !== undefined && (mode === 'runs'
      ? colorOf(k) === colorOf(pk) && k - pk === 1
      : k % 13 === pk % 13 && k !== pk);
    if (joined) last!.push(t);
    else blocks.push([t]);
  }
  // Blocks of two or more first, the single tiles together after them, the wilds last.
  const singles = blocks.filter((b) => b.length === 1).flat();
  const ordered = [...blocks.filter((b) => b.length > 1), ...(singles.length ? [singles] : []), ...(wild.length ? [wild] : [])];
  const out = new Array<number>(2 * cols).fill(-1);
  let at = 0;
  for (const b of ordered) {
    if (at > 0 && at % cols !== 0) at++;
    if (at < cols && at + b.length > cols && b.length <= cols) at = cols;
    if (at + b.length > 2 * cols) return plain(rack, real, wild, cols);
    for (const t of b) out[at++] = t;
  }
  return out;
}

function plain(rack: readonly number[], real: number[], wild: number[], cols: number): Slots {
  const out = new Array<number>(2 * cols).fill(-1);
  [...real, ...wild].slice(0, rack.length).forEach((t, i) => (out[i] = t));
  return out;
}
