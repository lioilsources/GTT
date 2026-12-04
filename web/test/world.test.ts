import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { DriveWorld } from '../src/drive/driveWorld';
import type { CarSpec } from '../src/gen/schema';
import { tokens } from '../src/gen/tokens';
import { Tuning } from '../src/gen/tuning';
import { PedestrianWorld } from '../src/peds/pedestrians';
import { buildingTris, Tris } from '../src/render/geometry';
import { CONE_JUMP_GAP_M, coneShows, headlightCone, LAMP_GLOW_SCALE, lampGlows } from '../src/render/nightLights';
import { dayPalette, nightPalette, rgba } from '../src/render/palette';
import { cameraHeight, displayHeight, extrusionScale } from '../src/world/camera';
import type { BuildingData, ChunkData } from '../src/world/chunk';
import type { PackSource } from '../src/world/citypack';
import { City } from '../src/world/model';

/** specs/world.md v1 (F-003): top-down camera, building extrusion, day and night. */

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));

function box(seed: number, extra: Partial<BuildingData> = {}): BuildingData {
  // A 10 m square, CCW: edges face south (0→1), east, north, west.
  return {
    xy: Float32Array.from([0, 0, 10, 0, 10, 10, 0, 10]), ringEnds: Int32Array.from([4]),
    roof: Uint16Array.from([0, 1, 2, 0, 2, 3]), height: 30, minHeight: 0, landmark: 0, collide: true,
    seed, cx: 5, cy: 5, radius: 7.1, wallU: Float32Array.from([0, 10, 20, 30]), ...extra,
  };
}
const chunkOf = (b: BuildingData): ChunkData => ({ buildings: [b] }) as unknown as ChunkData;

describe('extrusion (specs/world.md "Vytažení budov")', () => {
  const e = tuning.extrusion;
  it('scale is linear up to knee_m, then h_eff = knee + (h − knee)^exp, capped at max_scale', () => {
    expect(extrusionScale(20, tuning)).toBeCloseTo(1 + e.k * 20, 12);
    expect(extrusionScale(e.kneeM, tuning)).toBeCloseTo(1 + e.k * e.kneeM, 12);
    const h = 150;
    expect(extrusionScale(h, tuning)).toBeCloseTo(1 + e.k * (e.kneeM + (h - e.kneeM) ** e.exp), 12);
    expect(extrusionScale(1e7, tuning)).toBe(e.maxScale);
  });
  it('display height is H·(1 − 1/s) with H = 1 / extrusion.k = camera.topdown.height_m', () => {
    const H = cameraHeight(tuning);
    expect(H).toBeCloseTo(1 / e.k, 9);
    expect(H).toBe(tuning.camera.topdown.heightM);
    const s = extrusionScale(30, tuning);
    expect(displayHeight(s, H)).toBeCloseTo(H * (1 - 1 / s), 9);
    // A camera at H over a point at that height scales its offset from VP by exactly s.
    expect(H / (H - displayHeight(s, H))).toBeCloseTo(s, 9);
  });
  it('walls are lit by side and jitter; roofs at the display height in fill × roofLight × jitter', () => {
    for (const seed of [7, 0x1234, 0xff00]) {
      const t = new Tris();
      const b = box(seed);
      buildingTris(chunkOf(b), dayPalette, tuning, t, false);
      const base = dayPalette.facades[seed % dayPalette.facades.length]!;
      const jitter = 0.94 + (((seed >> 8) & 0xff) / 255) * 0.12;
      // The four walls come first, 4 vertices each; normals S, E, N, W.
      const normals: [number, number][] = [[0, -1], [1, 0], [0, 1], [-1, 0]];
      normals.forEach(([nx, ny], w) => {
        const light = dayPalette.ambient + (1 - dayPalette.ambient) * Math.max(0, nx * dayPalette.sunX + ny * dayPalette.sunY);
        expect(t.col[16 * w]).toBeCloseTo(Math.min(1, base[0] * light * jitter), 6);
        expect(t.col[16 * w + 1]).toBeCloseTo(Math.min(1, base[1] * light * jitter), 6);
      });
      const top = displayHeight(extrusionScale(30, tuning), cameraHeight(tuning));
      const roofY = t.pos[3 * 16 + 1]!;
      expect(roofY).toBeCloseTo(top, 6);
      expect(t.col[4 * 16]).toBeCloseTo(Math.min(1, base[0] * dayPalette.roofLight * jitter), 6);
    }
  });
  it('a building part above the ground starts at the display height of minHeight', () => {
    const t = new Tris();
    buildingTris(chunkOf(box(7, { minHeight: 12 })), dayPalette, tuning, t, false);
    expect(t.pos[1]).toBeCloseTo(displayHeight(extrusionScale(12, tuning), cameraHeight(tuning)), 6);
  });
  it('landmarks take the landmark colour', () => {
    const t = new Tris();
    buildingTris(chunkOf(box(7, { landmark: 1 })), dayPalette, tuning, t, false);
    const jitter = 0.94 + (((7 >> 8) & 0xff) / 255) * 0.12;
    const light = dayPalette.ambient; // south wall: the sun (−0.6, 0.8) is behind it
    expect(t.col[0]).toBeCloseTo(Math.min(1, dayPalette.landmark[0] * light * jitter), 6);
  });
});

describe('day and night (specs/world.md "Den a noc")', () => {
  it('night palette is color.world.night with light.night', () => {
    expect(nightPalette.night).toBe(true);
    expect(nightPalette.land).toEqual(rgba(tokens.colorWorldNightLand));
    expect(nightPalette.asphalt).toEqual(rgba(tokens.colorWorldNightAsphalt));
    expect(nightPalette.facades).toEqual(tokens.colorWorldNightFacades.map((c) => rgba(c)));
    expect([nightPalette.roofLight, nightPalette.sunX, nightPalette.sunY, nightPalette.ambient])
      .toEqual([tokens.lightNightRoofLight, tokens.lightNightSunX, tokens.lightNightSunY, tokens.lightNightAmbient]);
    expect(dayPalette.night).toBe(false);
    // Night has no skin: no flat roofs, cast shadows or inks.
    expect(nightPalette.roof).toBeUndefined();
    expect(nightPalette.castShadow).toBeUndefined();
  });
  it('the sun is a unit vector by day and at night (the wall shading assumes it)', () => {
    expect(Math.hypot(tokens.lightDaySunX, tokens.lightDaySunY)).toBeCloseTo(1, 9);
    expect(Math.hypot(tokens.lightNightSunX, tokens.lightNightSunY)).toBeCloseTo(1, 9);
  });
  it('headlight cone: trapezoid from (hl, ±0.6 hw) to (hl + 14 hw, ±4 hw)', () => {
    expect(headlightCone(2, 1)).toEqual([[2, 0.6], [16, 4], [16, -4], [2, -0.6]]);
  });
  it('cone only at night, with lights, on the ground', () => {
    const on = { night: true, lights: true, hop: false, relief: true, gap: 0 };
    expect(coneShows(on)).toBe(true);
    expect(coneShows({ ...on, night: false })).toBe(false);
    expect(coneShows({ ...on, lights: false })).toBe(false); // scooter, bicycle
    expect(coneShows({ ...on, hop: true })).toBe(false);
    expect(coneShows({ ...on, gap: CONE_JUMP_GAP_M })).toBe(false);
    expect(coneShows({ ...on, gap: CONE_JUMP_GAP_M / 2 })).toBe(true);
    expect(coneShows({ ...on, relief: false, gap: 3 })).toBe(true);
  });
  it('lamps glow at night unless knocked down, 10× their radius', () => {
    expect(LAMP_GLOW_SCALE).toBe(10);
    expect(lampGlows(true, false)).toBe(true);
    expect(lampGlows(true, true)).toBe(false);
    expect(lampGlows(false, false)).toBe(false);
  });
  it('walls at night: night facades and night light', () => {
    const t = new Tris();
    buildingTris(chunkOf(box(7)), nightPalette, tuning, t, false);
    const base = nightPalette.facades[7 % nightPalette.facades.length]!;
    const jitter = 0.94 + (((7 >> 8) & 0xff) / 255) * 0.12;
    expect(t.col[0]).toBeCloseTo(Math.min(1, base[0] * nightPalette.ambient * jitter), 6);
  });
});

const pack = join(root, 'build', 'packs', 'nyc');
const source: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(pack, p))) };
const car = JSON.parse(readFileSync(join(root, 'content', 'cars', 'm0_coupe.json'), 'utf8')) as CarSpec;

describe.skipIf(!existsSync(pack))('night factors over the NYC pack (specs/world.md)', () => {
  it('traffic fills to max_cars · density · night_factor at night', async () => {
    const city = await City.load(source);
    const d = new DriveWorld(city, car, tuning);
    const tr = tuning.traffic;
    expect(d.traffic!.target()).toBe(Math.min(tr.maxCars, Math.round(tr.maxCars * tr.density)));
    d.traffic!.night = true;
    expect(d.traffic!.target()).toBe(Math.min(tr.maxCars, Math.round(tr.maxCars * tr.density * tr.nightFactor)));
  });
  it('pedestrians cap at round(max_count · night_factor) at night', async () => {
    const city = await City.load(source);
    const p = new PedestrianWorld(city, tuning);
    const t = tuning.pedestrians;
    expect(p.cap(false)).toBe(t.maxCount);
    expect(p.cap(true)).toBe(Math.round(t.maxCount * t.nightFactor));
  });
});
