import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { parse } from 'yaml';
import { beforeAll, describe, expect, it } from 'vitest';

import { DriveWorld } from '../src/drive/driveWorld';
import {
  createQuality, parseQualityLevel, Quality, QUALITY_KEY, qualityLevels, readQuality, velocityIterations, writeQuality,
} from '../src/diag/quality';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { PedestrianWorld } from '../src/peds/pedestrians';
import { chunkPath, type PackSource } from '../src/world/citypack';
import { prepareChunk, type ChunkData } from '../src/world/chunk';
import { City } from '../src/world/model';

// specs/quality.md v2 (F-114), client W.
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const q = tuning.quality;

class MemStore {
  readonly m = new Map<string, string>();
  getItem(k: string): string | null {
    return this.m.get(k) ?? null;
  }
  setItem(k: string, v: string): void {
    this.m.set(k, v);
  }
}

/** Runs [s] seconds of frames at [fps] through the quality. */
function run(x: Quality, fps: number, s: number): void {
  for (let i = 0; i < Math.round(s * fps); i++) x.frame(1 / fps, true);
}

describe('quality levels (specs/quality.md "Úrovně")', () => {
  it('guard, low, medium, full from tuning; full changes nothing', () => {
    const l = qualityLevels(q);
    expect(l).toHaveLength(4);
    expect(l[3]).toMatchObject({ risograph: true, castShadow: true, surface: true, peds: 1, traffic: 1, trees: 1, maxSteps: 6, pedsEvery: 1 });
    expect(l[3]!.substeps).toBe(tuning.drive.substeps);
    expect(l[0]!.maxSteps).toBe(q.guard.maxSteps);
    expect(l[1]!.peds).toBe(q.low.peds);
  });

  it('planck iterations follow the sub-step share (specs/quality.md "Klient W")', () => {
    const base = tuning.drive.velocityIterations, sub = tuning.drive.substeps;
    expect(velocityIterations(base, q.full.substeps, sub)).toBe(base);
    expect(velocityIterations(base, q.low.substeps, sub)).toBe(Math.round((base * q.low.substeps) / sub));
    expect(velocityIterations(base, 0, sub)).toBe(1);
  });
});

describe('quality decisions (specs/quality.md "Měření a rozhodnutí")', () => {
  it('starts at start_level; the calm period is not measured', () => {
    const x = new Quality(q);
    expect(x.effective).toBe(q.startLevel);
    expect(x.label).toBe(`Q${q.startLevel}`);
    // Slow frames inside settle_s only: no window closes.
    run(x, 10, q.settleS * 0.9);
    expect(x.level).toBe(2);
  });

  it('a slow window drops one level and starts a new calm period', () => {
    const x = new Quality(q);
    run(x, 20 + (q.downFps - 20) / 2, q.settleS + q.windowS + 0.05);
    expect(x.level).toBe(1);
    // Right after the change the next frames are calm again.
    run(x, 10, q.settleS * 0.5);
    expect(x.level).toBe(1);
  });

  it('paused or hidden frames are not measured', () => {
    const x = new Quality(q);
    for (let i = 0; i < 600; i++) x.frame(1 / 10, false);
    expect(x.level).toBe(2);
  });

  it('level 0 enters the CPU guard only under guard_fps; Q0! is stored as 0', () => {
    const store = new MemStore();
    const x = createQuality(q, store);
    x.restore(0);
    run(x, (q.guardFps + q.downFps) / 2, q.settleS + 3 * q.windowS);
    expect(x.level).toBe(0);
    run(x, q.guardFps / 2, q.settleS + q.windowS + 0.2);
    expect(x.level).toBe(-1);
    expect(x.guard).toBe(true);
    expect(x.label).toBe('Q0!');
    expect(x.current.maxSteps).toBe(q.guard.maxSteps);
    expect(parseQualityLevel(store.getItem(QUALITY_KEY))).toBe(0);
  });

  it('raises after up_after_s of good windows; a relapse stops raising for the run', () => {
    const x = new Quality(q, 1);
    run(x, 60, q.settleS + q.upAfterS + q.windowS);
    expect(x.level).toBe(2);
    // Dropped again within relapse_s: no more raising.
    run(x, 20 + (q.downFps - 20) / 2, q.settleS + q.windowS + 0.05);
    expect(x.level).toBe(1);
    run(x, 60, q.settleS + 2 * q.upAfterS);
    expect(x.level).toBe(1);
  });

  it('a forced level wins, shows *, does not decide or store; Auto returns', () => {
    const store = new MemStore();
    const x = createQuality(q, store);
    const heard: number[] = [];
    x.listeners.push(() => heard.push(x.effective));
    x.forced = 0;
    expect(x.label).toBe('Q0*');
    expect(x.current.risograph).toBe(q.low.risograph);
    run(x, 10, q.settleS + 4 * q.windowS);
    expect(x.level).toBe(2);
    expect(store.getItem(QUALITY_KEY)).toBeNull();
    x.forced = null;
    expect(x.label).toBe('Q2');
    expect(heard).toEqual([0, 2]);
  });

  it('auto false keeps start_level', () => {
    const off = Tuning.fromJson({ ...tuning.toJson(), quality: { ...q.toJson(), auto: false } });
    const x = new Quality(off.quality);
    run(x, 10, 20);
    expect(x.level).toBe(off.quality.startLevel);
  });
});

describe('quality memory (specs/quality.md "Paměť", W localStorage)', () => {
  it('reads and writes {"level": n} under metropole:quality', () => {
    expect(QUALITY_KEY).toBe('metropole:quality');
    const s = new MemStore();
    expect(readQuality(s)).toBeNull();
    writeQuality(s, 1);
    expect(s.getItem(QUALITY_KEY)).toBe('{"level":1}');
    expect(createQuality(q, s).level).toBe(1);
    expect(readQuality(null)).toBeNull();
    for (const bad of ['', 'x', '{"level":3}', '{"level":-1}', '{"level":1.5}', '[1]']) expect(parseQualityLevel(bad), bad).toBeNull();
  });

  it('restore is ignored once auto has decided', () => {
    const x = new Quality(q);
    run(x, 20 + (q.downFps - 20) / 2, q.settleS + q.windowS + 0.05);
    x.restore(2);
    expect(x.level).toBe(1);
  });
});

const pack = join(root, 'build', 'packs', 'nyc');
const source: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(pack, p))) };

describe.skipIf(!existsSync(pack))('quality and perf switches in the world (NYC)', () => {
  let city: City;
  const chunks: ChunkData[] = [];
  const car = JSON.parse(readFileSync(join(root, 'content', 'cars', 'm0_coupe.json'), 'utf8')) as CarSpec;
  beforeAll(async () => {
    city = await City.load(source);
    const cx = Math.floor(city.startX / city.chunkM), cy = Math.floor(city.startY / city.chunkM);
    for (const c of city.manifest.chunks) {
      if (Math.abs(c.x - cx) <= 1 && Math.abs(c.y - cy) <= 1) chunks.push(await prepareChunk(await source.read(chunkPath(c.x, c.y))));
    }
  });

  it('max_steps caps the fixed steps of a slow frame', () => {
    const d = new DriveWorld(city, car, tuning);
    for (const c of chunks) d.addChunk(c);
    d.update(0.2);
    expect(d.stats.steps).toBe(6);
    d.maxSteps = q.guard.maxSteps;
    d.update(0.2);
    expect(d.stats.steps).toBe(q.guard.maxSteps);
    expect(d.stats.totalMs).toBeGreaterThanOrEqual(d.stats.box2dMs);
  });

  it('traffic share lowers the target; the traffic switch empties it', () => {
    const d = new DriveWorld(city, car, tuning);
    for (const c of chunks) d.addChunk(c);
    const tr = d.traffic!;
    const full = tr.target();
    tr.densityScale = q.low.traffic;
    expect(tr.target()).toBe(Math.min(tuning.traffic.maxCars, Math.round(tuning.traffic.maxCars * tuning.traffic.density * q.low.traffic)));
    expect(tr.target()).toBeLessThan(full);
    for (let i = 0; i < 30; i++) d.update(1 / 60);
    expect(tr.cars.length).toBeGreaterThan(0);
    d.trafficOn = false;
    for (let i = 0; i < 30; i++) d.update(1 / 60);
    expect(tr.cars.length).toBe(0);
  });

  it('peds share lowers the cap (rounded down)', () => {
    const w = new PedestrianWorld(city, tuning);
    const n = tuning.pedestrians.maxCount;
    expect(w.cap(false)).toBe(n);
    w.countScale = q.low.peds;
    expect(w.cap(false)).toBe(Math.floor(n * q.low.peds));
    w.countScale = 0;
    expect(w.cap(false)).toBe(0);
  });
});
