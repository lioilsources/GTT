import type { TuningLookRoof } from '../gen/tuning';
import type { BuildingData } from '../world/chunk';
import type { FacadeClass, FacadeLayout, Strip } from './facades';

/**
 * Painted roofs (specs/citylook.md v5 "Střechy"), pure: the material of a building, its roof triangles
 * cut into strips of the atlas (and along the ridge) and the items standing on it.
 */
export interface RoofKind {
  id: string; classes: FacadeClass[]; weight: number; districts: string[];
  ridge: boolean; tileM: number; stripM: number; strip: Strip; items: Record<string, number>;
}
export interface RoofItem { u0: number; u1: number; strip: Strip; w: number; h: number }

/** x, y, u, v (atlas px rows), shade per vertex; triangles. */
export interface RoofMesh { v: number[]; idx: number[]; ridge: boolean; box: RoofBox }

/** The box of a footprint along its longest edge: origin (middle), axis, half length and half width. */
export interface RoofBox { cx: number; cy: number; dx: number; dy: number; hl: number; hw: number; area: number }

export function roofBox(b: Pick<BuildingData, 'xy' | 'ringEnds'>): RoofBox {
  const n = b.ringEnds[0] ?? 0, xy = b.xy;
  let best = -1, dx = 1, dy = 0, area = 0;
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n, ex = xy[2 * j]! - xy[2 * i]!, ey = xy[2 * j + 1]! - xy[2 * i + 1]!, l = Math.hypot(ex, ey);
    area += xy[2 * i]! * xy[2 * j + 1]! - xy[2 * j]! * xy[2 * i + 1]!;
    if (l > best + 1e-6) [best, dx, dy] = [l, ex / l, ey / l];
  }
  let p0 = Infinity, p1 = -Infinity, q0 = Infinity, q1 = -Infinity;
  for (let i = 0; i < n; i++) {
    const p = xy[2 * i]! * dx + xy[2 * i + 1]! * dy, q = -xy[2 * i]! * dy + xy[2 * i + 1]! * dx;
    p0 = Math.min(p0, p); p1 = Math.max(p1, p); q0 = Math.min(q0, q); q1 = Math.max(q1, q);
  }
  const pm = (p0 + p1) / 2, qm = (q0 + q1) / 2, cx = pm * dx - qm * dy, cy = pm * dy + qm * dx;
  const hl = (p1 - p0) / 2, hw = (q1 - q0) / 2, a = Math.abs(area) / 2;
  return hl >= hw ? { cx, cy, dx, dy, hl, hw, area: a } : { cx, cy, dx: -dy, dy: dx, hl: hw, hw: hl, area: a };
}

/** Weighted draw as for facades, by bits 16–23 of the seed. */
export function pickRoof(all: readonly RoofKind[], cls: FacadeClass, district: string | null, seed: number): RoofKind {
  let c = all.filter((a) => a.classes.includes(cls) && (a.districts.length === 0 || (district !== null && a.districts.includes(district))));
  if (c.length === 0) c = all.filter((a) => a.districts.length === 0);
  if (c.length === 0) return all[0]!;
  let r = (((seed >>> 16) & 255) * c.reduce((s, a) => s + a.weight, 0)) / 256;
  for (const a of c) {
    if (r < a.weight) return a;
    r -= a.weight;
  }
  return c[c.length - 1]!;
}

export function hasRidge(k: RoofKind, t: TuningLookRoof, x: RoofBox, rings: number): boolean {
  return k.ridge && rings === 1 && 2 * x.hw <= t.ridgeMaxM && x.area >= t.ridgeFill * 4 * x.hl * x.hw;
}

/** Part of a convex polygon (p, q pairs) with q on one side of a line. */
function clip(poly: number[], at: number, above: boolean): number[] {
  const out: number[] = [], n = poly.length / 2;
  for (let i = 0; i < n; i++) {
    const p0 = poly[2 * i]!, q0 = poly[2 * i + 1]!, j = (i + 1) % n, p1 = poly[2 * j]!, q1 = poly[2 * j + 1]!;
    const in0 = above ? q0 >= at : q0 <= at, in1 = above ? q1 >= at : q1 <= at;
    if (in0) out.push(p0, q0);
    if (in0 !== in1) {
      const f = (at - q0) / (q1 - q0);
      out.push(p0 + (p1 - p0) * f, at);
    }
  }
  return out;
}

/** The roof of [b] cut to the strips of its material; `sunX, sunY` choose the light side of a ridge. */
export function roofMesh(b: BuildingData, k: RoofKind, t: TuningLookRoof, sunX: number, sunY: number): RoofMesh {
  const x = roofBox(b), ridge = hasRidge(k, t, x, b.ringEnds.length);
  const scale = 2 * x.hw > t.wideM ? 2 : 1, S = k.stripM * scale, T = k.tileM * scale;
  const [v0, v1] = k.strip, v: number[] = [], idx: number[] = [], xy = b.xy;
  // Across: from the ridge to both sides, else from one edge.
  const base = ridge ? 0 : -x.hw, sunSide = -sunX * x.dy + sunY * x.dx;
  const loc = (i: number): [number, number] => {
    const ox = xy[2 * i]! - x.cx, oy = xy[2 * i + 1]! - x.cy;
    return [ox * x.dx + oy * x.dy, -ox * x.dy + oy * x.dx];
  };
  for (let i = 0; i + 2 < b.roof.length; i += 3) {
    const tri = [...loc(b.roof[i]!), ...loc(b.roof[i + 1]!), ...loc(b.roof[i + 2]!)];
    const lo = Math.min(tri[1]!, tri[3]!, tri[5]!), hi = Math.max(tri[1]!, tri[3]!, tri[5]!);
    for (let n = Math.floor((lo - base) / S + 1e-6); base + n * S < hi - 1e-6; n++) {
      const a = base + n * S;
      const poly = clip(clip(tri, a, true), a + S, false);
      if (poly.length < 6) continue;
      // Left of the axis (q < 0) the strip runs from the ridge outwards, so tiles hang to both eaves.
      const down = ridge && n < 0;
      const shade = ridge ? ((n >= 0) === sunSide >= 0 ? t.ridgeLight : t.ridgeDark) : 1;
      const first = v.length / 5;
      for (let m = 0; m < poly.length; m += 2) {
        const p = poly[m]!, q = poly[m + 1]!, f = Math.min(1, Math.max(0, (q - a) / S));
        v.push(x.cx + p * x.dx - q * x.dy, x.cy + p * x.dy + q * x.dx, (p + x.hl) / T, v0 + (v1 - v0) * (down ? 1 - f : f), shade);
      }
      for (let m = 1; m + 1 < poly.length / 2; m++) idx.push(first, first + m, first + m + 1);
    }
  }
  return { v, idx, ridge, box: x };
}

/** Distance from a point to the nearest edge of the footprint, negative outside of it. */
export function insideBy(b: Pick<BuildingData, 'xy' | 'ringEnds'>, px: number, py: number): number {
  let inside = false, d = Infinity, start = 0;
  const xy = b.xy;
  for (const end of b.ringEnds) {
    for (let i = start; i < end; i++) {
      const j = i + 1 < end ? i + 1 : start;
      const ax = xy[2 * i]!, ay = xy[2 * i + 1]!, bx = xy[2 * j]!, by = xy[2 * j + 1]!, ex = bx - ax, ey = by - ay;
      if (ay > py !== by > py && px < ((bx - ax) * (py - ay)) / (by - ay) + ax) inside = !inside;
      const f = Math.min(1, Math.max(0, ((px - ax) * ex + (py - ay) * ey) / (ex * ex + ey * ey || 1)));
      d = Math.min(d, Math.hypot(px - ax - ex * f, py - ay - ey * f));
    }
    start = end;
  }
  return inside ? d : -d;
}

export interface PlacedItem { item: RoofItem; id: string; x: number; y: number; dx: number; dy: number }

/** Items on a flat roof, always the same for one building. */
export function roofItems(b: BuildingData, k: RoofKind, all: Record<string, RoofItem>, t: TuningLookRoof, x: RoofBox): PlacedItem[] {
  const kinds = Object.entries(k.items).filter(([id]) => all[id]), out: PlacedItem[] = [];
  const total = kinds.reduce((s, [, w]) => s + w, 0), n = Math.min(t.itemsBuilding, Math.floor(x.area / t.itemAreaM2));
  if (total <= 0) return out;
  let s = b.seed >>> 0;
  const unit = (): number => (s = (Math.imul(s, 1664525) + 1013904223) >>> 0) / 4294967296;
  // A place that does not fit is skipped; three tries per item.
  for (let i = 0; i < 3 * n && out.length < n; i++) {
    let r = unit() * total;
    const p = (unit() * 2 - 1) * x.hl, q = (unit() * 2 - 1) * x.hw, turn = Math.floor(unit() * 4);
    const id = kinds.find(([, w]) => (r -= w) < 0)?.[0] ?? kinds[kinds.length - 1]![0], item = all[id]!;
    const px = x.cx + p * x.dx - q * x.dy, py = x.cy + p * x.dy + q * x.dx, rad = Math.hypot(item.w, item.h) / 2;
    if (insideBy(b, px, py) < rad + t.insetM) continue;
    if (out.some((o) => Math.hypot(o.x - px, o.y - py) < rad + Math.hypot(o.item.w, o.item.h) / 2)) continue;
    const [dx, dy] = turn === 0 ? [x.dx, x.dy] : turn === 1 ? [-x.dy, x.dx] : turn === 2 ? [-x.dx, -x.dy] : [x.dy, -x.dx];
    out.push({ item, id, x: px, y: py, dx, dy });
  }
  return out;
}

/** The roofs of a layout, null without any (the plain roof colour stays). */
export function roofsOf(l: FacadeLayout): { roofs: RoofKind[]; items: Record<string, RoofItem> } | null {
  const x = l as FacadeLayout & { roofs?: RoofKind[]; items?: Record<string, RoofItem> };
  return x.roofs && x.roofs.length > 0 ? { roofs: x.roofs, items: x.items ?? {} } : null;
}
