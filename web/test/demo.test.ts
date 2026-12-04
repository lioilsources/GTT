import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { beforeAll, describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { DemoPilot, edgeAt, placeTram } from '../src/demo/demoPilot';
import { demoParams, isDemo } from '../src/demo/demo';
import { DriveWorld } from '../src/drive/driveWorld';
import { resolveRoute, type RoutePath } from '../src/drive/route';
import type { BenchRoute, CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { chunkPath, type PackSource } from '../src/world/citypack';
import { prepareChunk } from '../src/world/chunk';
import { City } from '../src/world/model';

// L-S9 (specs/bench.md v3 "Demo záběr"): ?demo=roadster on the real Prague pack.
const root = join(__dirname, '..', '..');
const pack = join(root, 'build', 'packs', 'prague');
const source: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(pack, p))) };
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const demo = tuning.demo;
const car = JSON.parse(readFileSync(join(root, 'content', 'cars', `${demo.car}.json`), 'utf8')) as CarSpec;
const bench = JSON.parse(readFileSync(join(root, 'content', 'bench', `${demo.route}.json`), 'utf8')) as BenchRoute;

interface Run {
  /** Car position at every whole demo second. */
  track: { x: number; y: number }[];
  pilot: DemoPilot;
  maxMps: number;
  rescues: number;
  waterFalls: number;
  queue: number;
}

async function run(city: City, route: RoutePath, seconds: number): Promise<Run> {
  const d = new DriveWorld(city, car, tuning);
  const cm = city.chunkM, p = route.at(0);
  const nature = { chunkM: cm, version: city.manifest.natureVersion };
  for (const c of city.manifest.chunks) {
    if (Math.abs((c.x + 0.5) * cm - p.x) > 1500 || Math.abs((c.y + 0.5) * cm - p.y) > 1000) continue;
    d.addChunk(await prepareChunk(await source.read(chunkPath(c.x, c.y)), nature));
  }
  const pilot = new DemoPilot(route, tuning);
  pilot.start(d, city.graph, city.trams);
  const queue = d.traffic?.cars.length ?? 0;
  d.beforeStep = (step) => pilot.step(d, d.input, step);
  let rescues = 0, waterFalls = 0, maxMps = 0;
  d.onRescue = () => rescues++;
  d.onWater = () => waterFalls++;
  const dt = 1 / tuning.drive.stepHz;
  const track: { x: number; y: number }[] = [];
  const frames = Math.round(seconds * tuning.drive.stepHz);
  for (let i = 1; i <= frames; i++) {
    d.update(dt);
    maxMps = Math.max(maxMps, d.car.speed);
    if (i % tuning.drive.stepHz === 0) track.push({ x: d.car.x, y: d.car.y });
  }
  return { track, pilot, maxMps, rescues, waterFalls, queue };
}

describe('?demo= parameters (specs/bench.md v3)', () => {
  it('only roadster is a demo and it pins city, car, route and the HUD', () => {
    expect(isDemo(new URLSearchParams('demo=roadster'))).toBe(true);
    expect(isDemo(new URLSearchParams('demo=other'))).toBe(false);
    expect(isDemo(new URLSearchParams(''))).toBe(false);
    const p = demoParams(new URLSearchParams('demo=roadster&city=nyc&debug'), demo);
    expect(p.get('city')).toBe('prague');
    expect(p.has('debug')).toBe(false);
    expect(p.has('nointro')).toBe(true);
    expect(p.has('solo')).toBe(true);
    expect(p.get('weather')).toBe('clear');
    expect(p.get('camera')).toBe(demo.camera);
  });
});

describe.skipIf(!existsSync(pack))('demo shot ?demo=roadster (specs/bench.md v3)', () => {
  let city: City;
  let route: RoutePath;
  beforeAll(async () => {
    city = await City.load(source);
    route = resolveRoute(city.graph, bench);
  });

  it('the route climbs Vinohradská and has the tram and the queue ahead', () => {
    expect(bench.city).toBe(demo.city);
    expect(route.length).toBeGreaterThan(demo.tramAtM + 300);
    expect(placeTram(city.trams, route, demo.tramAtM)).not.toBeNull();
    expect(edgeAt(city.graph, route, demo.tramAtM - 60)).not.toBeNull();
    const ex = city.manifest.exaggeration || 1;
    const z = (s: number): number => { const q = route.at(s); return city.terrain.heightAt(q.x, q.y, 0) / ex; };
    expect(z(demo.tramAtM) - z(0)).toBeGreaterThan(10);
  });

  it('pulls out, hops over the queue with its flip, passes the tram and stops', async () => {
    const r = await run(city, route, demo.durationS);
    const p = r.pilot;
    const info = JSON.stringify({ phase: p.phase, hopAt: p.hopAt, landAt: p.landAt, doneAt: p.doneAt, s: p.s, maxMps: r.maxMps, queue: r.queue });
    expect(r.queue, info).toBe(demo.queueCars);
    expect(p.hopAt, info).toBeGreaterThan(3);
    expect(p.landAt - p.hopAt, info).toBeCloseTo(tuning.hop.airS, 1);
    expect(p.phase, info).toBe('done');
    expect(r.rescues + r.waterFalls, info).toBe(0);
    expect(p.doneAt, info).toBeGreaterThan(p.landAt);
    expect(p.doneAt, info).toBeLessThan(demo.durationS - 1);
  }, 120_000);

  it('two runs put the car at the same place at second 10', async () => {
    const a = await run(city, route, 10), b = await run(city, route, 10);
    expect(a.track[9]).toEqual(b.track[9]);
    expect(a.pilot.track[9]).toEqual(b.pilot.track[9]);
  }, 120_000);
});
