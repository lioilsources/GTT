import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { create } from '@bufbuild/protobuf';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { FerryRouteSchema, FerryRoutesSchema } from '../src/gen/pb/citypack_pb';
import { Tuning } from '../src/gen/tuning';
import { Tris } from '../src/render/geometry';
import { insetConvex, shipTris } from '../src/render/shipView';
import { decodeFerries } from '../src/world/citypack';
import { ferryRoutesFromPb, nearestShips, newShipPose, SHIP_PHASE, shipPose, type ShipPose } from '../src/world/ferries';

// Ships as scenery on the ferry routes (specs/nature.md v2 "Lodě"): motion and selection.

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const motion = { speedMps: 5, dwellS: 10, maxVisible: 2, viewM: 1000 };

const route = (pts: number[], zDm = 0, name = '') => create(FerryRouteSchema, { name, points: pts.map((v) => v * 10), zDm });
const routes = (...r: ReturnType<typeof route>[]) => ferryRoutesFromPb(create(FerryRoutesSchema, { routes: r }));

const frac = (v: number): number => v - Math.floor(v);

describe('ferry routes', () => {
  it('decimetres to metres, cumulative length, water level', () => {
    const [r] = routes(route([0, 0, 30, 40, 30, 100], 25, 'Eminönü–Kadıköy'));
    expect(r!.name).toBe('Eminönü–Kadıköy');
    expect(r!.z).toBeCloseTo(2.5);
    expect(Array.from(r!.cum)).toEqual([0, 50, 110]);
    expect(r!.length).toBe(110);
  });

  it('a route without two points or length carries no ship', () => {
    expect(routes(route([5, 5]), route([5, 5, 5, 5]), route([0, 0, 10, 0]))).toHaveLength(1);
  });
});

describe('ship motion', () => {
  // Route 0 has phase 0: L = 100 m, v = 5 m/s, w = 10 s, so T = 2·(20 + 10) = 60 s.
  const [r] = routes(route([0, 0, 100, 0]));
  const at = (t: number, i = 0): ShipPose => shipPose(r!, i, t, motion, newShipPose());

  it('moored at the start, bow against the route', () => {
    const p = at(5);
    expect(p.x).toBe(0);
    expect(Math.abs(p.heading)).toBeCloseTo(Math.PI);
  });

  it('out along the route', () => {
    const p = at(14);
    expect(p.x).toBeCloseTo(20);
    expect(p.y).toBe(0);
    expect(p.heading).toBeCloseTo(0);
  });

  it('moored at the end, bow along the route', () => {
    const p = at(35);
    expect(p.x).toBeCloseTo(100);
    expect(p.heading).toBeCloseTo(0);
  });

  it('back against the route', () => {
    const p = at(45);
    expect(p.x).toBeCloseTo(75);
    expect(Math.abs(p.heading)).toBeCloseTo(Math.PI);
  });

  it('periodic in T, also for negative time', () => {
    expect(at(14 + 60).x).toBeCloseTo(20);
    expect(at(14 - 120).x).toBeCloseTo(20);
  });

  it('route i is shifted by frac(i·0.618034)·T', () => {
    const phi = frac(3 * SHIP_PHASE) * 60;
    for (const t of [0, 7, 22, 41, 59]) {
      const a = at(t, 3), b = at(t + phi, 0);
      expect(a.x).toBeCloseTo(b.x, 6);
      expect(a.heading).toBeCloseTo(b.heading, 6);
    }
  });

  it('follows the bends of a polyline, heading per segment', () => {
    const [bent] = routes(route([0, 0, 50, 0, 50, 50]));
    const p = shipPose(bent!, 0, 10 + 70 / 5, motion, newShipPose());
    expect(p.x).toBeCloseTo(50);
    expect(p.y).toBeCloseTo(20);
    expect(p.heading).toBeCloseTo(Math.PI / 2);
    // Back down the vertical leg: bow south.
    const q = shipPose(bent!, 0, 2 * 10 + 20 + 4, motion, newShipPose());
    expect(q.y).toBeCloseTo(30);
    expect(q.heading).toBeCloseTo(-Math.PI / 2);
  });
});

describe('ship selection', () => {
  const out = [newShipPose(), newShipPose(), newShipPose()];
  const tmp = newShipPose();
  // Long dwell: at t = 0 every ship (i < 4) is moored at one end; the routes run across the
  // radius, so both ends are equally far from the car.
  const still = { ...motion, speedMps: 1, dwellS: 1e6 };

  it('the nearest max_visible within view_m, nearest first', () => {
    const rs = routes(route([300, -5, 300, 5]), route([100, -5, 100, 5]), route([5000, -5, 5000, 5]), route([200, -5, 200, 5]));
    const n = nearestShips(rs, 0, 0, 0, still, out, tmp);
    expect(n).toBe(2);
    expect(out.slice(0, n).map((p) => p.i)).toEqual([1, 3]);
  });

  it('nothing beyond view_m', () => {
    const rs = routes(route([5000, -5, 5000, 5]));
    expect(nearestShips(rs, 0, 0, 0, still, out, tmp)).toBe(0);
  });

  it('on a tie the lower route index wins', () => {
    const rs = routes(route([-5, 300, 5, 300]), route([300, -5, 300, 5]), route([-300, -5, -300, 5]), route([-5, -300, 5, -300]));
    const n = nearestShips(rs, 0, 0, 0, still, out, tmp);
    expect(out.slice(0, n).map((p) => p.i)).toEqual([0, 1]);
  });

  it('no ferries, no ships', () => {
    expect(nearestShips([], 0, 0, 0, still, out, tmp)).toBe(0);
  });

  it('tuning: six ships within the view radius', () => {
    expect(tuning.nature.ships.maxVisible).toBe(6);
    expect(tuning.nature.ships.viewM).toBeGreaterThan(0);
  });
});

describe('ship model', () => {
  const s = tuning.nature.ships;

  it('deck = hull inset by 1 m (every edge moved inwards by 1 m)', () => {
    const hl = 17, hw = 4.5;
    const hull = [hl, 0, hl / 2, hw, -hl / 2, hw, -hl, 0, -hl / 2, -hw, hl / 2, -hw];
    const deck = insetConvex(hull, 1);
    for (let i = 0; i < 6; i++) {
      const j = (i + 1) % 6;
      const ax = hull[2 * i]!, ay = hull[2 * i + 1]!, bx = hull[2 * j]!, by = hull[2 * j + 1]!;
      const l = Math.hypot(bx - ax, by - ay);
      // Distance of both deck corners of this edge from the hull edge line.
      for (const k of [i, j]) {
        const d = ((bx - ax) * (deck[2 * k + 1]! - ay) - (by - ay) * (deck[2 * k]! - ax)) / l;
        expect(d).toBeCloseTo(1, 6);
      }
    }
  });

  it('hull length × beam, cabin on top, total height hull + cabin', () => {
    const t = new Tris();
    shipTris(s, t);
    const xs: number[] = [], ys: number[] = [], zs: number[] = [];
    for (let i = 0; i < t.pos.length; i += 3) {
      xs.push(t.pos[i]!);
      ys.push(t.pos[i + 1]!);
      zs.push(t.pos[i + 2]!);
    }
    expect(Math.max(...xs) - Math.min(...xs)).toBeCloseTo(s.lengthM);
    expect(Math.max(...zs) - Math.min(...zs)).toBeCloseTo(s.beamM);
    expect(Math.min(...ys)).toBe(0);
    expect(Math.max(...ys)).toBeCloseTo(s.hullHeightM + s.cabinHeightM);
    expect(t.vertexCount).toBeLessThan(65536);
  });
});

const ferries = join(root, 'build', 'packs', 'istanbul', 'ferries.pb');

describe.skipIf(!existsSync(ferries))('Istanbul ferries.pb', () => {
  it('routes on the water around the Golden Horn carry ships', async () => {
    const rs = ferryRoutesFromPb(await decodeFerries(readFileSync(ferries)));
    expect(rs.length).toBeGreaterThan(0);
    const out = Array.from({ length: tuning.nature.ships.maxVisible }, newShipPose);
    const n = nearestShips(rs, 0, 0, 0, tuning.nature.ships, out, newShipPose());
    expect(n).toBe(Math.min(rs.length, tuning.nature.ships.maxVisible));
    for (let k = 1; k < n; k++) expect(out[k]!.d2).toBeGreaterThanOrEqual(out[k - 1]!.d2);
  });
});

const hkFerries = join(root, 'build', 'packs', 'hongkong', 'ferries.pb');

describe.skipIf(!existsSync(hkFerries))('Hong Kong ferries.pb (M11 point 11)', () => {
  it('harbour routes off the Central piers (the origin) carry ships', async () => {
    const rs = ferryRoutesFromPb(await decodeFerries(readFileSync(hkFerries)));
    expect(rs.length).toBeGreaterThanOrEqual(10);
    const out = Array.from({ length: tuning.nature.ships.maxVisible }, newShipPose);
    const n = nearestShips(rs, 0, 0, 0, tuning.nature.ships, out, newShipPose());
    expect(n).toBe(Math.min(rs.length, tuning.nature.ships.maxVisible));
  });
});
