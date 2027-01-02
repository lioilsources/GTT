import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { beforeAll, describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { RoadClass } from '../src/gen/pb/citypack_pb';
import { cityIdValues } from '../src/gen/ids';
import { tokens } from '../src/gen/tokens';
import { Tuning } from '../src/gen/tuning';
import { AirLife, lifeStrength } from '../src/render/airLife';
import { Tris } from '../src/render/geometry';
import { cityTokenPrefix } from '../src/render/palette';
import { alongEdge, detailRules, manhole, streetDetails, streetSeed, streetWall, unitRng, type DetailEnv } from '../src/render/streetDetails';
import { treeLook } from '../src/render/treeShapes';
import type { BuildingData } from '../src/world/chunk';
import { City, type RoadEdge } from '../src/world/model';
import { NatureMap } from '../src/world/nature';

// Street details and life in the air (specs/citylook.md v6, v7). The examples marked "both clients" are
// the same in packages/world_engine/test/city_life_test.dart.

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));

const street = (pts: number[], roadClass = RoadClass.RESIDENTIAL, more: Partial<RoadEdge> = {}): RoadEdge => ({
  index: 0, from: 0, to: 1, pts: new Float32Array(pts), roadClass, width: 26, length: Math.hypot(pts[pts.length - 2]! - pts[0]!, pts[pts.length - 1]! - pts[1]!),
  kept: true, layerFrom: 0, layerTo: 0, tunnel: false, bridge: false, stairs: false, artery: false, name: '', lanes: 2, oneway: 0, ...more,
}) as unknown as RoadEdge;
const env = (cityId: string, more: Partial<DetailEnv> = {}): DetailEnv => ({ cityId, tuning, night: false, chunkM: 256, ground: () => 0, shore: () => false, ...more });
const all = { wires: 1, bundle: 1, flags: 1, signs: 0, signOut: 0, signH: 0, awnings: 0, umbrellas: 0, kerb: 0, canal: 0, promenade: 0, steam: 0 };
const house = (x0: number, y0: number, x1: number, y1: number, height: number, seed = 1): BuildingData => ({
  xy: new Float32Array([x0, y0, x1, y0, x1, y1, x0, y1]), ringEnds: new Int32Array([4]), roof: new Uint16Array(), height, minHeight: 0, landmark: 0, collide: true, seed,
  cx: (x0 + x1) / 2, cy: (y0 + y1) / 2, radius: Math.hypot(x1 - x0, y1 - y0) / 2, wallU: new Float32Array(5), baseZ: 0,
});

describe('street details', () => {
  const e = street([10, 128, 210, 128]);

  it('seed and generator (both clients)', () => {
    expect(streetSeed(e)).toBe(2088005460);
    expect(streetSeed(street([-35.5, -12.3, 10, 10]))).toBe(2534985874);
    const u = unitRng(streetSeed(e));
    expect([u(), u(), u()].map((v) => v.toFixed(6))).toEqual(['0.819947', '0.181882', '0.972153']);
  });

  it('counts on one street (both clients)', () => {
    const n = streetDetails(0, 0, [e], [], all, env('mexicocity'), new Tris());
    expect(n).toEqual({ poles: 7, flags: 9, parasols: 0, signs: 0, awnings: 0, manholes: 0 });
    const busy = street([10, 128, 210, 128], RoadClass.SECONDARY);
    expect(streetDetails(0, 0, [busy], [], { ...all, umbrellas: 0.5 }, env('bangkok'), new Tris())).toMatchObject({ poles: 0, flags: 0, parasols: 6 });
  });

  it('every thing belongs to one chunk', () => {
    const long = street([100, 128, 400, 128]), sum = [0, 1].map((cx) => streetDetails(cx, 0, [long], [], all, env('mexicocity'), new Tris()));
    const whole = streetDetails(0, 0, [long], [], all, env('mexicocity', { chunkM: 1024 }), new Tris());
    expect(sum[0]!.poles + sum[1]!.poles).toBe(whole.poles);
    expect(sum[0]!.flags + sum[1]!.flags).toBe(whole.flags);
  });

  it('nothing on tunnels, bridges, stairs and fast roads, nor on the lanes of another street', () => {
    for (const m of [{ tunnel: true }, { bridge: true }, { stairs: true }, { artery: true }, { layerTo: 1 }, { kept: false }]) {
      const t = new Tris();
      streetDetails(0, 0, [street([10, 128, 210, 128], RoadClass.RESIDENTIAL, m)], [], { ...all, kerb: 1, steam: 1 }, env('tokyo'), t);
      expect(t.empty).toBe(true);
    }
    const other = street([10, 140, 210, 140], RoadClass.PRIMARY, { index: 1 }), below = street([10, 116, 210, 116], RoadClass.PRIMARY, { index: 2 });
    expect(streetDetails(0, 0, [e, other, below], [], { ...all, flags: 0 }, env('tokyo'), new Tris()).poles).toBe(0);
  });

  it('a board and an awning only on the wall to the street', () => {
    const b = house(40, 142, 60, 160, 20), w = streetWall(b, [e], tuning.look.details.wallReachM)!;
    expect([w.nx, w.ny].map((v) => Math.round(v))).toEqual([0, -1]);
    expect(streetWall(house(40, 200, 60, 220, 20), [e], tuning.look.details.wallReachM)).toBeNull();
    const rules = { ...all, wires: 0, flags: 0, signs: 1, signOut: 5, signH: 1.8, awnings: 1 };
    expect(streetDetails(0, 0, [e], [b], rules, env('hongkong'), new Tris())).toMatchObject({ signs: 1, awnings: 1 });
    expect(streetDetails(0, 0, [e], [{ ...b, landmark: 3 }, { ...b, minHeight: 9 }, { ...b, height: 5 }], rules, env('hongkong'), new Tris())).toMatchObject({ signs: 0, awnings: 0 });
  });

  it('the promenade only beside the sea, and the numbers are finite', () => {
    const rules = { ...all, wires: 0, flags: 0, promenade: 1 }, dry = new Tris(), t = new Tris();
    streetDetails(0, 0, [e], [], rules, env('rio'), dry);
    expect(dry.empty).toBe(true);
    streetDetails(0, 0, [e], [], rules, env('rio', { shore: (_x, y) => y > 128 }), t);
    expect(t.empty).toBe(false);
    for (let i = 2; i < t.pos.length; i += 3) expect(t.pos[i]!).toBeGreaterThan(128);
    expect(t.pos.every(Number.isFinite)).toBe(true);
  });

  it('a city without details has no rules, the switch turns all of them off', () => {
    expect(detailRules(tuning, 'berlin')).toBeNull();
    expect(detailRules(tuning, 'tokyo')!.wires).toBeGreaterThan(0);
  });

  it('a polyline point and the manhole', () => {
    expect(alongEdge(street([0, 0, 10, 0, 10, 10]), 15)).toMatchObject({ x: 10, y: 5, dx: 0, dy: 1 });
    expect(manhole(e, 1, 5)).toMatchObject({ x: 110, y: 130 });
    expect(manhole(e, 0, 5)).toBeNull();
  });

  it('every city has its own clothes', () => {
    const seen = new Set<string>();
    for (const id of cityIdValues) {
      const c = (tokens as unknown as Record<string, string[]>)[cityTokenPrefix(id) + 'Clothes']!;
      expect(c.length).toBeGreaterThanOrEqual(5);
      seen.add(c.join());
    }
    expect(seen.size).toBe(cityIdValues.length);
  });
});

describe('life in the air', () => {
  it('fades with the rain and the fog', () => {
    expect([lifeStrength(0, 0, 0.5), lifeStrength(0.25, 0, 0.5), lifeStrength(0.3, 0.3, 0.5)]).toEqual([1, 0.5, 0]);
  });

  const packs = ['nyc', 'havana', 'sydney', 'cairo', 'tokyo'].filter((c) => existsSync(join(root, 'build', 'packs', c, 'manifest.pb')));
  const cities = new Map<string, City>();
  beforeAll(async () => {
    for (const c of packs) cities.set(c, await City.load({ read: async (p) => new Uint8Array(readFileSync(join(root, 'build', 'packs', c, p))) }));
  });
  const view = { rx: 1, ry: 0, ux: 0, uy: 0, uz: 1 };

  it.each(packs)('%s: never over the cap, still in a pause, nothing in the rain', (c) => {
    const city = cities.get(c)!, life = new AirLife(city, new NatureMap(city.chunkM), tuning, treeLook(c, tuning.look), () => 0);
    const s = city.graph.edges.find((e) => manhole(e, 1, tuning.sidewalkWidthM))!, [x, y] = [s.pts[0]!, s.pts[1]!];
    let most = 0;
    for (let i = 0; i < 20; i++) {
      const t = new Tris();
      life.build(t, x + i * 60, y, 1, i * 3.3, 1, false, view);
      expect(life.count).toBeLessThanOrEqual(tuning.look.life.max);
      expect(t.vertexCount).toBeLessThanOrEqual(14 * life.count);
      expect(t.pos.every(Number.isFinite)).toBe(true);
      most = Math.max(most, life.count);
    }
    if (c !== 'tokyo') expect(most).toBeGreaterThan(0);
    const a = new Tris(), b = new Tris(), none = new Tris();
    life.build(a, x, y, 1, 7, 1, false, view);
    life.build(b, x, y, 1, 7, 1, false, view);
    expect(b.pos).toEqual(a.pos);
    life.build(none, x, y, 1, 7, 0, false, view);
    expect(none.empty).toBe(true);
  });
});
