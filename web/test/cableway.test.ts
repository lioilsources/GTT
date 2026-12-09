import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { gunzipSync } from 'node:zlib';
import { create, fromBinary } from '@bufbuild/protobuf';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { CablewaySchema, ManifestSchema, ModelPartSchema, ModelsSchema, SilhouetteSchema } from '../src/gen/pb/citypack_pb';
import { Tuning } from '../src/gen/tuning';
import { fogFactor } from '../src/render/chase';
import { faceLight, silhouetteTris } from '../src/render/farScenery';
import { Tris } from '../src/render/geometry';
import { dayPalette, nightPalette } from '../src/render/palette';
import {
  cablePoint, cableZ, cablewaySpans, cabinPoses, cabinU, distanceScale, hazeAt, pullIn, pullScale, silhouetteReach, type CablePoint,
} from '../src/world/cableway';
import type { PackSource } from '../src/world/citypack';
import { City } from '../src/world/model';
import { loadModelsPack, prepareCableways, prepareSilhouettes } from '../src/world/models';

// Far scenery (specs/models.md v10 "Vzdálená silueta", "Lanovka", F-126, F-127): the cabin
// table of "Scénář", the cable sag, the pull-in invariant and, when build/packs/rio holds a
// models_version 3 pack, the Rio silhouette and cable car.

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));

describe('cabinU (spec table: run 100 s, dwell 20 s, T 240 s)', () => {
  it('span 0 (phase 0)', () => {
    expect(cabinU(0, 0, 100, 20)).toBe(0);
    expect(cabinU(0, 70, 100, 20)).toBeCloseTo(0.5, 9);
    expect(cabinU(0, 125, 100, 20)).toBe(1);
    expect(cabinU(0, 180, 100, 20)).toBeCloseTo(0.6, 9);
    expect(cabinU(0, 240, 100, 20)).toBe(0);
  });

  it('span 1 (phase frac(0.618034) · 240 = 148.32816 s): on the way back', () => {
    expect(cabinU(1, 0, 100, 20)).toBeCloseTo(0.9167184, 6);
  });

  it('stays in [0, 1] and is periodic', () => {
    for (let i = 0; i < 4; i++) {
      for (let t = -300; t < 600; t += 7.3) {
        const u = cabinU(i, t, 100, 20);
        expect(u).toBeGreaterThanOrEqual(0);
        expect(u).toBeLessThanOrEqual(1);
        expect(cabinU(i, t + 240, 100, 20)).toBeCloseTo(u, 9);
      }
    }
  });
});

describe('cable', () => {
  const c = tuning.models.cableway;
  const pb = create(CablewaySchema, { id: 'test', stations: [0, 0, 100, 6000, 8000, 500, 6000, 18000, 500] });
  const ways = prepareCableways(create(ModelsSchema, { cableways: [pb] }));
  const spans = cablewaySpans(ways);

  it('spans in metres, numbered over the cableway', () => {
    expect(spans).toHaveLength(2);
    expect(spans[0]!.length).toBeCloseTo(1000, 6);
    expect(spans[0]!.az).toBeCloseTo(10, 6);
    expect(spans[0]!.bz).toBeCloseTo(50, 6);
    expect(spans.map((s) => s.index)).toEqual([0, 1]);
  });

  it('sags by sag_frac · L at mid-span, none at the stations', () => {
    const s = spans[0]!;
    expect(cableZ(s, 0, c.sagFrac)).toBeCloseTo(10, 9);
    expect(cableZ(s, 1, c.sagFrac)).toBeCloseTo(50, 9);
    expect(cableZ(s, 0.5, c.sagFrac)).toBeCloseTo(30 - c.sagFrac * 1000, 9);
  });

  it('two cables gauge_m apart, cabin A left at u, cabin B right at 1 − u', () => {
    const s = spans[0]!;
    const l: CablePoint = { x: 0, y: 0, z: 0 }, r: CablePoint = { x: 0, y: 0, z: 0 };
    cablePoint(s, 0.3, 1, c, l);
    cablePoint(s, 0.3, -1, c, r);
    expect(Math.hypot(l.x - r.x, l.y - r.y)).toBeCloseTo(c.gaugeM, 9);
    // Left of a → b: positive cross product.
    expect(s.dx * (l.y - r.y) - s.dy * (l.x - r.x)).toBeGreaterThan(0);
    const a: CablePoint = { x: 0, y: 0, z: 0 }, b: CablePoint = { x: 0, y: 0, z: 0 };
    const t = 33;
    const u = cabinPoses(s, t, c, a, b);
    expect(u).toBeCloseTo(cabinU(0, t, s.length / c.speedMps, c.dwellS), 12);
    cablePoint(s, u, 1, c, l);
    cablePoint(s, 1 - u, -1, c, r);
    expect([a.x, a.y, a.z]).toEqual([l.x, l.y, l.z]);
    expect([b.x, b.y, b.z]).toEqual([r.x, r.y, r.z]);
  });

  it('a cableway with fewer than two stations is dropped', () => {
    const one = create(CablewaySchema, { id: 'one', stations: [0, 0, 0] });
    expect(prepareCableways(create(ModelsSchema, { cableways: [one] }))).toEqual([]);
  });
});

describe('pull-in (spec "Vtažení")', () => {
  const drawM = tuning.models.silhouette.drawM;
  const E = { x: 120, y: -40, z: 35 };
  const A = { x: -2200, y: -1300, z: 1400 };

  it('k = min(1, draw_m / d) without a reach: the anchor lands at draw_m from the eye', () => {
    const k = pullScale(A.x, A.y, A.z, E.x, E.y, E.z, drawM);
    const d = Math.hypot(A.x - E.x, A.y - E.y, A.z - E.z);
    expect(k).toBeCloseTo(drawM / d, 12);
    const p = pullIn(A.x, A.y, A.z, E.x, E.y, E.z, k, { x: 0, y: 0, z: 0 });
    expect(Math.hypot(p.x - E.x, p.y - E.y, p.z - E.z)).toBeCloseTo(drawM, 6);
    expect(pullScale(E.x + 10, E.y, E.z, E.x, E.y, E.z, drawM)).toBe(1);
  });

  it('with a reach r: k = draw_m / (d + r), the far edge lands at draw_m', () => {
    const r = 1200;
    const k = pullScale(A.x, A.y, A.z, E.x, E.y, E.z, drawM, r);
    const d = Math.hypot(A.x - E.x, A.y - E.y, A.z - E.z);
    expect(k).toBeCloseTo(drawM / (d + r), 12);
    expect((d + r) * k).toBeCloseTo(drawM, 6);
    expect(pullScale(E.x + 10, E.y, E.z, E.x, E.y, E.z, drawM, 100)).toBe(1);
  });

  it('every vertex keeps its direction from the eye (the picture does not change)', () => {
    const k = pullScale(A.x, A.y, A.z, E.x, E.y, E.z, drawM);
    for (const [dx, dy, dz] of [[0, 0, 0], [14, 0, 38], [-30, 25, 2], [900, -700, -600]] as const) {
      const P = { x: A.x + dx, y: A.y + dy, z: A.z + dz };
      const q = pullIn(P.x, P.y, P.z, E.x, E.y, E.z, k, { x: 0, y: 0, z: 0 });
      const d0 = Math.hypot(P.x - E.x, P.y - E.y, P.z - E.z), d1 = Math.hypot(q.x - E.x, q.y - E.y, q.z - E.z);
      expect((q.x - E.x) / d1).toBeCloseTo((P.x - E.x) / d0, 12);
      expect((q.y - E.y) / d1).toBeCloseTo((P.y - E.y) / d0, 12);
      expect((q.z - E.z) / d1).toBeCloseTo((P.z - E.z) / d0, 12);
      expect(d1).toBeCloseTo(d0 * k, 6);
    }
  });

  it('haze = min(haze_max, fog(d))', () => {
    const s = tuning.models.silhouette;
    expect(hazeAt(400, s.hazeMax)).toBe(0);
    expect(hazeAt(800, s.hazeMax)).toBeCloseTo(Math.min(s.hazeMax, fogFactor(800)), 12);
    expect(hazeAt(4000, s.hazeMax)).toBe(s.hazeMax);
    expect(hazeAt(4000, s.massifHazeMax)).toBe(s.massifHazeMax);
  });
});

describe('far scale-up (spec "Zvětšení v dálce")', () => {
  it('statue: real size near, d / ref in between, capped far', () => {
    const s = tuning.models.silhouette;
    expect(distanceScale(0, s.statueScaleRefM, s.statueScaleMax)).toBe(1);
    expect(distanceScale(s.statueScaleRefM, s.statueScaleRefM, s.statueScaleMax)).toBe(1);
    expect(distanceScale(2 * s.statueScaleRefM, s.statueScaleRefM, s.statueScaleMax)).toBeCloseTo(Math.min(2, s.statueScaleMax), 12);
    expect(distanceScale(100 * s.statueScaleRefM, s.statueScaleRefM, s.statueScaleMax)).toBe(s.statueScaleMax);
  });

  it('cableway: the same rule with its own ref and cap', () => {
    const c = tuning.models.cableway;
    expect(distanceScale(c.scaleRefM / 2, c.scaleRefM, c.scaleMax)).toBe(1);
    expect(distanceScale(1.5 * c.scaleRefM, c.scaleRefM, c.scaleMax)).toBeCloseTo(Math.min(1.5, c.scaleMax), 12);
    expect(distanceScale(1e6, c.scaleRefM, c.scaleMax)).toBe(c.scaleMax);
  });
});

describe('silhouette geometry', () => {
  // A 2 m cube on a 3 × 3 massif (step 80 m).
  const cube = [
    -10, -10, 0, 10, -10, 0, 10, 10, 0, -10, 10, 0,
    -10, -10, 20, 10, -10, 20, 10, 10, 20, -10, 10, 20,
  ];
  const tris = [4, 5, 6, 4, 6, 7, 0, 1, 5, 0, 5, 4, 1, 2, 6, 1, 6, 5, 2, 3, 7, 2, 7, 6, 3, 0, 4, 3, 4, 7];
  const part = create(ModelPartSchema, { anchorX: 1000, anchorY: -500, baseZDm: 3000, positions: cube, triangles: tris });
  const sil = create(SilhouetteSchema, {
    landmarkId: 'test', part, massifN: 3, massifStepDm: 800, massif: [100, 100, 100, 100, 3000, 100, 100, 100, 100],
  });
  const [s] = prepareSilhouettes(create(ModelsSchema, { silhouettes: [sil] }));

  it('world metres: statue at base_z + real metres, massif centred on the anchor', () => {
    expect(s!.ax).toBe(100);
    expect(s!.ay).toBe(-50);
    expect(s!.pos[2]).toBeCloseTo(300, 6);
    expect(s!.pos[3 * 4 + 2]).toBeCloseTo(302, 6);
    expect(s!.massifN).toBe(3);
    expect(s!.massifStep).toBe(80);
    expect(s!.massif[4]).toBe(300);
  });

  it('statue first, then 2 (n − 1)² massif triangles', () => {
    const t = new Tris();
    const sv = silhouetteTris(s!, dayPalette, t);
    expect(sv).toBe(10 * 3);
    expect(t.vertexCount - sv).toBe(2 * 2 * 2 * 3);
    // Babylon order (x, height, y): the massif's centre sample at the anchor.
    let top = -Infinity;
    for (let i = sv; i < t.vertexCount; i++) top = Math.max(top, t.pos[3 * i + 1]!);
    expect(top).toBe(300);
  });

  it('pull-in reach: the massif corner while drawn, else 0', () => {
    expect(silhouetteReach(s!, true)).toBeCloseTo(Math.SQRT2 * 80, 9);
    expect(silhouetteReach(s!, false)).toBe(0);
  });

  it('per-face light like models, night colours with the night palette', () => {
    expect(faceLight(dayPalette, 0, 0, 1)).toBeCloseTo(dayPalette.roofLight, 12);
    const day = new Tris(), night = new Tris();
    silhouetteTris(s!, dayPalette, day);
    silhouetteTris(s!, nightPalette, night);
    expect(day.col.slice(0, 3)).not.toEqual(night.col.slice(0, 3));
  });

  it('a pack without v10 data has none', async () => {
    const src: PackSource = { read: async () => { throw new Error('missing'); } };
    expect(await loadModelsPack(src, 3, 256)).toEqual({ models: [], silhouettes: [], cableways: [] });
    expect(await loadModelsPack(src, 0, 256)).toEqual({ models: [], silhouettes: [], cableways: [] });
  });
});

const rio = join(root, 'build', 'packs', 'rio');
function rioModelsVersion(): number {
  try {
    if (!existsSync(join(rio, 'models.pb'))) return 0;
    return fromBinary(ManifestSchema, gunzipSync(readFileSync(join(rio, 'manifest.pb')))).modelsVersion;
  } catch {
    return 0;
  }
}

describe.skipIf(rioModelsVersion() < 3)('Rio pack (models_version 3)', () => {
  const src: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(rio, p))) };

  it('has the Corcovado silhouette and the Sugarloaf cable car', async () => {
    const city = await City.load(src);
    expect(city.silhouettes.map((s) => s.landmarkId)).toEqual(['corcovado_summit', 'sugarloaf']);
    const s = city.silhouettes[0]!;
    expect(s.tris.length / 3).toBeLessThanOrEqual(tuning.models.silhouette.maxTris);
    expect(s.massifN % 2).toBe(1);
    expect(s.massif.length).toBe(s.massifN * s.massifN);
    const sl = city.cableways.find((c) => c.id === 'sugarloaf');
    expect(sl).toBeDefined();
    expect(sl!.stations.length / 3).toBe(3);
    expect(cablewaySpans(city.cableways)).toHaveLength(2);
    // The statue stands high over the sea (game height, terrain exaggeration).
    expect(s.baseZ).toBeGreaterThan(500);
  });
});
