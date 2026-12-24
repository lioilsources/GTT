import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { hasRidge, insideBy, pickRoof, roofBox, roofItems, roofMesh, type RoofKind } from '../src/render/roofs';

/** specs/citylook.md v5 "Střechy" (F-243); the same examples as packages/world_engine/test/roofs_test.dart. */
const t = Tuning.fromJson(parse(readFileSync(join(__dirname, '..', '..', 'content', 'tuning.yaml'), 'utf8'))).look.roof;
const kind = (o: Partial<RoofKind> = {}): RoofKind => ({ id: 'tile', classes: ['low'], weight: 1, districts: [], ridge: true, tileM: 10, stripM: 5, strip: [100, 200], items: { ac: 1 }, ...o });
const box = (w: number, h: number, seed = 1): never => ({
  xy: new Float32Array([0, 0, w, 0, w, h, 0, h]), ringEnds: new Int32Array([4]), roof: new Uint16Array([0, 1, 2, 0, 2, 3]), seed, height: 8, minHeight: 0,
}) as never;
const area = (m: { v: number[]; idx: number[] }): number => {
  let a = 0;
  for (let i = 0; i < m.idx.length; i += 3) {
    const [p, q, r] = [m.idx[i]! * 5, m.idx[i + 1]! * 5, m.idx[i + 2]! * 5];
    a += ((m.v[q]! - m.v[p]!) * (m.v[r + 1]! - m.v[p + 1]!) - (m.v[r]! - m.v[p]!) * (m.v[q + 1]! - m.v[p + 1]!)) / 2;
  }
  return a;
};

describe('painted roofs', () => {
  it('the box lies along the longer side', () => {
    const b = roofBox(box(10, 30));
    expect([b.cx, b.cy, b.hl, b.hw, b.area]).toEqual([5, 15, 15, 5, 300]);
    expect(Math.abs(b.dy)).toBe(1);
  });
  it('a ridge: narrow, full footprints without courtyards', () => {
    expect(hasRidge(kind(), t, roofBox(box(10, 30)), 1)).toBe(true);
    expect(hasRidge(kind(), t, roofBox(box(20, 30)), 1)).toBe(false);
    expect(hasRidge(kind(), t, roofBox(box(10, 30)), 2)).toBe(false);
    expect(hasRidge(kind({ ridge: false }), t, roofBox(box(10, 30)), 1)).toBe(false);
  });
  it('pieces cover the roof exactly, stay in the strip and keep the winding', () => {
    for (const [w, h] of [[10, 30], [33, 47], [80, 90]] as const) {
      const m = roofMesh(box(w, h), kind(), t, -0.6, 0.8);
      expect(area(m)).toBeCloseTo(w * h, 3);
      for (let i = 3; i < m.v.length; i += 5) {
        expect(m.v[i]).toBeGreaterThanOrEqual(100);
        expect(m.v[i]).toBeLessThanOrEqual(200);
      }
    }
  });
  it('the side of the ridge to the sun is lighter', () => {
    const m = roofMesh(box(10, 30), kind(), t, -1, 0);
    for (let i = 0; i < m.v.length; i += 5) {
      if (m.v[i]! < 4.9) expect(m.v[i + 4]).toBe(t.ridgeLight);
      if (m.v[i]! > 5.1) expect(m.v[i + 4]).toBe(t.ridgeDark);
    }
  });
  it('draw by bits 16–23', () => {
    const all = [kind({ id: 'a', weight: 3 }), kind({ id: 'b' })];
    expect([0, 191, 192].map((b) => pickRoof(all, 'low', null, b << 16).id)).toEqual(['a', 'a', 'b']);
  });
  it('items stay on the roof, apart and the same every time', () => {
    const all = { ac: { u0: 0, u1: 0.25, strip: [0, 10] as const, w: 2.4, h: 2.4 } };
    const b = box(20, 20, 12345), x = roofBox(b), a = roofItems(b, kind(), all, t, x);
    expect(a.length).toBeGreaterThan(1);
    expect(roofItems(b, kind(), all, t, x)).toEqual(a);
    const rad = Math.hypot(2.4, 2.4) / 2;
    for (const o of a) expect(insideBy(b, o.x, o.y)).toBeGreaterThanOrEqual(rad + t.insetM);
    expect(a.map((o) => [Math.round(o.x * 100), Math.round(o.y * 100)])).toMatchInlineSnapshot(`
      [
        [
          1327,
          846,
        ],
        [
          847,
          1351,
        ],
        [
          1705,
          623,
        ],
        [
          700,
          716,
        ],
      ]
    `);
    expect(insideBy(b, -3, 10)).toBeCloseTo(-3, 9);
  });
});
