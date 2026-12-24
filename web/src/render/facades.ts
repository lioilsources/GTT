import type { TuningLookFacade, TuningLookRoof } from '../gen/tuning';
import type { BuildingData } from '../world/chunk';
import type { Rgba } from './palette';
import type { Tris } from './geometry';
import type { RoofItem, RoofKind } from './roofs';

/**
 * Painted facades of a city (specs/citylook.md v3 "Fasády"), pure part: the atlas layout, which
 * archetype a building gets and the wall quads. The atlas repeats along the wall (u); its strips
 * (body, ground, crown of every wall colour) lie above each other (v), so one texture and one draw do.
 */
export type FacadeClass = 'low' | 'mid' | 'high' | 'hall';
export type Strip = readonly [number, number];

export interface FacadeVariant { body: Strip; ground: Strip; crown: Strip }

export interface FacadeArchetype {
  id: string;
  classes: FacadeClass[];
  weight: number;
  districts: string[];
  tileM: number;
  bays: number;
  bodyM: number;
  groundM: number;
  crownM: number;
  variants: FacadeVariant[];
}

export interface FacadeLayout {
  version: number;
  width: number;
  height: number;
  plain: Strip;
  archetypes: FacadeArchetype[];
}

/** The atlas as the wall builder needs it. */
export interface FacadeSet {
  layout: FacadeLayout;
  t: TuningLookFacade;
  districtAt(x: number, y: number): string | null;
  /** Painted roofs (specs/citylook.md v5), null = the plain roof colour; `items` false on weak devices. */
  roof: { t: TuningLookRoof; roofs: RoofKind[]; all: Record<string, RoofItem>; items: boolean } | null;
}

/** Layout of another version or without archetypes = none (the window texture stays). */
export function parseLayout(j: unknown): FacadeLayout | null {
  const l = j as FacadeLayout | null;
  return l && l.version === 1 && l.width > 0 && l.height > 0 && Array.isArray(l.archetypes) && l.archetypes.length > 0
    && l.archetypes.every((a) => a.variants.length > 0) ? l : null;
}

/** Area (m²) and centre of the outer ring's box. */
export function footprint(b: Pick<BuildingData, 'xy' | 'ringEnds'>): { area: number; cx: number; cy: number } {
  const n = b.ringEnds[0] ?? 0, xy = b.xy;
  let a = 0, x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n, x = xy[2 * i]!, y = xy[2 * i + 1]!;
    a += x * xy[2 * j + 1]! - xy[2 * j]! * y;
    x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y);
  }
  return { area: Math.abs(a) / 2, cx: (x0 + x1) / 2, cy: (y0 + y1) / 2 };
}

export function facadeClass(t: TuningLookFacade, area: number, h: number): FacadeClass {
  if (area >= t.hallAreaM2 && h <= t.hallMaxHM) return 'hall';
  return h < t.lowM ? 'low' : h >= t.highM ? 'high' : 'mid';
}

/** Weighted draw among the archetypes of the class and district by bits 24–31 of the seed. */
export function pickArchetype(all: readonly FacadeArchetype[], cls: FacadeClass, district: string | null, seed: number): FacadeArchetype {
  const here = (a: FacadeArchetype): boolean => a.districts.length === 0 || (district !== null && a.districts.includes(district));
  let c = all.filter((a) => a.classes.includes(cls) && here(a));
  if (c.length === 0) c = all.filter((a) => a.districts.length === 0);
  if (c.length === 0) return all[0]!;
  const total = c.reduce((s, a) => s + a.weight, 0);
  let r = (((seed >>> 24) & 255) * total) / 256;
  for (const a of c) {
    if (r < a.weight) return a;
    r -= a.weight;
  }
  return c[c.length - 1]!;
}

/** Strips of one wall from the foot up: fractions of its height and the atlas rows (bottom, top). */
export function wallBands(a: FacadeArchetype, v: FacadeVariant, h: number, onGround: boolean): Array<{ f0: number; f1: number; bot: number; top: number }> {
  const tall = h >= a.groundM + a.crownM + a.bodyM / 2;
  const g = tall && onGround ? a.groundM : 0, c = tall ? a.crownM : 0, body = h - g - c;
  const n = Math.max(1, Math.round(body / a.bodyM));
  const out: Array<{ f0: number; f1: number; bot: number; top: number }> = [];
  if (g > 0) out.push({ f0: 0, f1: g / h, bot: v.ground[1], top: v.ground[0] });
  for (let i = 0; i < n; i++) out.push({ f0: (g + (body * i) / n) / h, f1: (g + (body * (i + 1)) / n) / h, bot: v.body[1], top: v.body[0] });
  if (c > 0) out.push({ f0: (h - c) / h, f1: 1, bot: v.crown[1], top: v.crown[0] });
  return out;
}

/** Texture u of a wall's ends: a whole number of bays, short pieces run on by the wall length. */
export function wallU(a: FacadeArchetype, t: TuningLookFacade, len: number, along: number, seed: number): [number, number] {
  const bay = a.tileM / a.bays;
  if (len < t.snapMin * bay) return [along / a.tileM, (along + len) / a.tileM];
  const from = (seed >>> 16) & 3, n = Math.max(1, Math.round(len / bay));
  return [from / a.bays, (from + n) / a.bays];
}

/** The painted walls of one building, z0 to z1 (display heights); `light` = colour of a wall's light. */
export function facadeWalls(b: BuildingData, set: FacadeSet, z0: number, z1: number, light: (nx: number, ny: number) => Rgba, out: Tris): void {
  const { layout, t } = set, f = footprint(b), seed = b.seed >>> 0;
  const a = pickArchetype(layout.archetypes, facadeClass(t, f.area, b.height), set.districtAt(f.cx, f.cy), seed);
  const onGround = b.minHeight <= 0.5;
  const bands = wallBands(a, a.variants[seed % a.variants.length]!, Math.max(b.height - (onGround ? 0 : b.minHeight), 0.1), onGround);
  const xy = b.xy, H = layout.height;
  let start = 0;
  for (const end of b.ringEnds) {
    for (let i = start; i < end; i++) {
      const j = i + 1 < end ? i + 1 : start;
      const ax = xy[2 * i]!, ay = xy[2 * i + 1]!, bx = xy[2 * j]!, by = xy[2 * j + 1]!, len = Math.hypot(bx - ax, by - ay);
      if (len < 0.05) continue;
      const col = light((by - ay) / len, -(bx - ax) / len);
      const [u0, u1] = wallU(a, t, len, b.wallU[i]!, seed);
      for (const s of bands) {
        const lo = z0 + (z1 - z0) * s.f0, hi = z0 + (z1 - z0) * s.f1;
        const v0 = out.vertex(ax, ay, lo, col, u0, s.bot / H), v1 = out.vertex(bx, by, lo, col, u1, s.bot / H);
        const v2 = out.vertex(bx, by, hi, col, u1, s.top / H), v3 = out.vertex(ax, ay, hi, col, u0, s.top / H);
        out.idx.push(v0, v2, v1, v0, v3, v2);
      }
    }
    start = end;
  }
}

/** A white texel (u, v) of the atlas, and at night the dark wall for roofs. */
export function plainUv(l: FacadeLayout, white: boolean): [number, number] {
  return [white ? 0.25 : 0.75, (l.plain[0] + l.plain[1]) / 2 / l.height];
}
