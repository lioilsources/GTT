import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { facadeClass, facadeWalls, footprint, parseLayout, pickArchetype, wallBands, wallU, type FacadeArchetype, type FacadeLayout } from '../src/render/facades';
import { Tris } from '../src/render/geometry';

/** specs/citylook.md v3 "Fasády" (F-241); the same examples as packages/world_engine/test/facades_test.dart. */
const t = Tuning.fromJson(parse(readFileSync(join(__dirname, '..', '..', 'content', 'tuning.yaml'), 'utf8'))).look.facade;
const v = (y: number): FacadeArchetype['variants'][number] => ({ body: [y, y + 100], ground: [y + 110, y + 160], crown: [y + 170, y + 190] });
const arch = (id: string, o: Partial<FacadeArchetype> = {}): FacadeArchetype => ({
  id, classes: ['low', 'mid'], weight: 1, districts: [], tileM: 12, bays: 4, bodyM: 8, groundM: 5, crownM: 2, variants: [v(20), v(220)], ...o,
});
const all = [arch('a', { weight: 3 }), arch('b'), arch('fort', { districts: ['Fort'], weight: 4 }), arch('tower', { classes: ['high'] })];

describe('painted facades', () => {
  it('class by height and footprint', () => {
    expect([facadeClass(t, 100, 8), facadeClass(t, 100, 20), facadeClass(t, 100, 45), facadeClass(t, 2000, 10), facadeClass(t, 2000, 20)]).toEqual(['low', 'mid', 'high', 'hall', 'mid']);
    const f = footprint({ xy: new Float32Array([0, 0, 10, 0, 10, 20, 0, 20]), ringEnds: new Int32Array([4]) } as never);
    expect(f).toEqual({ area: 200, cx: 5, cy: 10 });
  });
  it('weighted draw by the top byte of the seed, district archetypes only at home', () => {
    const at = (b: number, d: string | null, c: 'low' | 'high' | 'hall' = 'low'): string => pickArchetype(all, c, d, (b << 24) >>> 0).id;
    expect([at(0, null), at(191, null), at(192, null), at(255, null)]).toEqual(['a', 'a', 'b', 'b']);
    expect([at(0, 'Fort'), at(127, 'Fort'), at(128, 'Fort'), at(255, 'Colaba')]).toEqual(['a', 'b', 'fort', 'b']);
    expect(at(10, null, 'high')).toBe('tower');
    expect(at(0, 'Fort', 'hall')).toBe('a'); // no hall archetype: any without a district
  });
  it('bands: ground, whole bodies, crown; a low wall is body only; a part in the air has no ground', () => {
    const a = all[0]!, x = a.variants[0]!;
    const b = wallBands(a, x, 23, true);
    expect(b.map((q) => [q.bot, q.top])).toEqual([[180, 130], [120, 20], [120, 20], [210, 190]]);
    expect(b[0]!.f1).toBeCloseTo(5 / 23, 9);
    expect(b[2]!.f1).toBeCloseTo(21 / 23, 9);
    expect(b[3]!.f1).toBe(1);
    expect(wallBands(a, x, 9, true)).toHaveLength(1);
    expect(wallBands(a, x, 18, false)).toHaveLength(3);
  });
  it('a wall holds a whole number of bays', () => {
    const a = all[0]!;
    expect(wallU(a, t, 9.4, 100, 0)).toEqual([0, 0.75]);
    expect(wallU(a, t, 2, 100, 2 << 16)).toEqual([0.5, 0.75]);
    const s = wallU(a, t, 1, 6, 0);
    expect(s[0]).toBeCloseTo(0.5, 9);
    expect(s[1]).toBeCloseTo(7 / 12, 9);
  });
  it('walls: one quad per band and wall, inside the strips', () => {
    const layout: FacadeLayout = { version: 1, width: 512, height: 500, plain: [8, 16], archetypes: all };
    const out = new Tris();
    const b = { xy: new Float32Array([0, 0, 12, 0, 12, 12, 0, 12]), ringEnds: new Int32Array([4]), roof: new Uint16Array(), height: 23, minHeight: 0, seed: 1, wallU: new Float32Array([0, 12, 24, 36]) };
    facadeWalls(b as never, { layout, t, districtAt: () => null, roof: null }, 0, 20, () => [1, 1, 1, 1], out);
    expect(out.vertexCount).toBe(4 * 4 * 4);
    for (let i = 1; i < out.uv.length; i += 2) expect(out.uv[i]! * 500).toBeGreaterThanOrEqual(220);
    expect(parseLayout({ ...layout, version: 2 })).toBeNull();
    expect(parseLayout(null)).toBeNull();
    expect(parseLayout(layout)).toBe(layout);
  });
});
