import { tokens } from '../gen/tokens';
import type { TuningLook } from '../gen/tuning';
import { cityTokenPrefix, rgba, type Rgba } from './palette';

/**
 * Tree shapes per city (specs/citylook.md v4 "Zeleň"), pure: which shape a tree has and its crown as a
 * fan (from above) or a body of rings (3D). Only drawing; crown_r and the trunk of the game stay.
 */
export const TREE_KINDS = ['round', 'palm', 'umbrella', 'column', 'conifer', 'wide', 'blossom'] as const;
export type TreeKind = (typeof TREE_KINDS)[number];

/** Shares of the displayed tree height (bot, mid, top) and of crown_r (r); star = tips from above. */
export interface TreeShape { bot: number; mid: number; top: number; r: number; star: number }

const ROUND: TreeShape = { bot: 0.35, mid: 0.6425, top: 1, r: 1, star: 0 };
export const TREE_SHAPES: Record<TreeKind, TreeShape> = {
  round: ROUND,
  blossom: ROUND,
  palm: { bot: 0.96, mid: 0.8, top: 1, r: 0.85, star: 7 },
  umbrella: { bot: 0.78, mid: 0.86, top: 1, r: 1.1, star: 0 },
  column: { bot: 0.08, mid: 0.35, top: 1.15, r: 0.38, star: 0 },
  conifer: { bot: 0.12, mid: 0.2, top: 1.15, r: 0.72, star: 8 },
  wide: { bot: 0.35, mid: 0.6, top: 0.85, r: 1.2, star: 0 },
};
/** Notch between palm leaves and between the tips of a conifer, share of the shape's radius. */
const NOTCH: Partial<Record<TreeKind, number>> = { palm: 0.34, conifer: 0.62 };

/** Trees of a city: shares of the kinds, colours; null = round crowns everywhere as before. */
export interface TreeLook { shares: number[]; pale: number; crown: Rgba | null; blossom: Rgba | null }

export function treeLook(cityId: string, look: TuningLook): TreeLook | null {
  const t = look.trees, shares = (t.shapes.toJson() as Record<string, number[]>)[cityId];
  if (!look.enabled || !t.enabled || !shares) return null;
  const tk = tokens as unknown as Record<string, unknown>, pre = cityTokenPrefix(cityId);
  const col = (k: string): Rgba | null => (typeof tk[pre + k] === 'string' ? rgba(tk[pre + k] as string) : null);
  return { shares, pale: (t.paleTrunk.toJson() as Record<string, number>)[cityId] ?? 0, crown: col('Crown'), blossom: col('Blossom') };
}

/** The kind of a tree from its colour jitter (0..63) and size: always the same for one tree. */
export function treeKind(l: TreeLook | null, jitter: number, size: number): TreeKind {
  if (!l) return 'round';
  let p = (((jitter * 37 + size * 11) % 64) * 100) / 64;
  for (let i = 0; i < TREE_KINDS.length; i++) {
    const s = l.shares[i] ?? 0;
    if (p < s) return TREE_KINDS[i]!;
    p -= s;
  }
  return 'round';
}

export function paleTrunk(l: TreeLook | null, jitter: number): boolean {
  return l !== null && (((jitter * 29 + 7) % 64) * 100) / 64 < l.pale;
}

/** Rim of a crown: angle, radius (m) and height (share of the tree); `segs` sides for a plain crown. */
export function crownRim(kind: TreeKind, crownR: number, segs: number): Array<{ a: number; r: number; z: number }> {
  const s = TREE_SHAPES[kind], r = s.r * crownR;
  if (s.star === 0) return Array.from({ length: segs }, (_, k) => ({ a: (k * 2 * Math.PI) / segs, r, z: s.mid }));
  const n = 2 * s.star, notch = NOTCH[kind]!;
  return Array.from({ length: n }, (_, k) => ({
    a: (k * 2 * Math.PI) / n,
    r: k % 2 === 0 ? r : r * notch,
    // Between palm leaves the rim is up at the trunk, so the leaves hang.
    z: kind === 'palm' && k % 2 === 1 ? 0.97 : s.mid,
  }));
}
