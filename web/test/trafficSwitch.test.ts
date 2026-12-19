import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { beforeAll, describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { DriveWorld } from '../src/drive/driveWorld';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { Police } from '../src/police/police';
import { parseTrafficOn, trafficLive, TrafficSwitch } from '../src/traffic/trafficSwitch';
import { chunkPath, type PackSource } from '../src/world/citypack';
import { prepareChunk, type ChunkData } from '../src/world/chunk';
import { City } from '../src/world/model';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const car = JSON.parse(readFileSync(join(root, 'content', 'cars', 'm0_coupe.json'), 'utf8')) as CarSpec;

describe('traffic switch (specs/traffic.md v8)', () => {
  it('trafficLive: a race closes the track, benchmark ignores the setting', () => {
    expect(trafficLive(true, false, false)).toBe(true);
    expect(trafficLive(false, false, false)).toBe(false);
    expect(trafficLive(false, false, true)).toBe(true);
    expect(trafficLive(true, true, false)).toBe(false);
    expect(trafficLive(false, true, true)).toBe(false);
    expect(trafficLive(true, true, true)).toBe(false);
  });

  it('metropole:trafficOn: everything but 0 is on, a missing key is on', () => {
    expect(parseTrafficOn(null)).toBe(true);
    expect(parseTrafficOn('1')).toBe(true);
    expect(parseTrafficOn('true')).toBe(true);
    expect(parseTrafficOn('0')).toBe(false);
  });

  it('TrafficSwitch tells listeners only when live changes; the setting comes back after a race', () => {
    const sw = new TrafficSwitch(true, false);
    const heard: boolean[] = [];
    sw.onChange((l) => heard.push(l));
    sw.suppressed = true;
    sw.userOn = false;
    sw.suppressed = false;
    sw.userOn = true;
    sw.ignoreUser = true;
    sw.userOn = false;
    expect(heard).toEqual([false, true]);
    expect(sw.live).toBe(true);
  });
});

const prague = join(root, 'build', 'packs', 'prague');
const source: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(prague, p))) };

describe.skipIf(!existsSync(join(prague, 'trams.pb')))('traffic switch in the Prague pack', () => {
  let city: City;
  const chunks: ChunkData[] = [];
  beforeAll(async () => {
    city = await City.load(source);
    const cx = Math.floor(city.startX / city.chunkM), cy = Math.floor(city.startY / city.chunkM);
    for (const c of city.manifest.chunks) {
      if (Math.abs(c.x - cx) > 2 || Math.abs(c.y - cy) > 2) continue;
      chunks.push(await prepareChunk(await source.read(chunkPath(c.x, c.y))));
    }
  }, 120000);

  it('off: 0 cars, trams and patrols after off_clear_s, a chase ends as an escape; on: as before', () => {
    const d = new DriveWorld(city, car, tuning);
    const p = new Police(d, tuning, null);
    for (const c of chunks) {
      d.addChunk(c);
      p.addChunk(c);
    }
    const sw = new TrafficSwitch(true, false);
    sw.onChange((live) => {
      d.traffic!.live = live;
      d.trams!.live = live;
      p.live = live;
    });
    // Beside a tram stop near the start, so trams come by.
    const st = city.trams.stops.reduce((a, b) => (Math.hypot(b.x - city.startX, b.y - city.startY) < Math.hypot(a.x - city.startX, a.y - city.startY) ? b : a));
    d.spawn(st.x - st.dirY * 30, st.y + st.dirX * 30, 0);
    const run = (s: number): void => {
      for (let i = 0; i < s * 60; i++) {
        d.input.reset();
        d.input.handbrake = true;
        d.update(1 / 60);
        p.update(1 / 60);
      }
    };
    const tr = d.traffic!, trams = d.trams!;
    const patrols = (): number => tr.cars.filter((c) => c.police).length;
    run(30);
    expect(tr.cars.length).toBeGreaterThan(tr.target() / 2);
    expect(trams.trams.length).toBeGreaterThan(0);
    expect(patrols()).toBe(tuning.police.patrols[0]);

    // Wanted 2, then the player turns traffic off: an escape without a fine, at once.
    p.state = { ...p.state, level: 2 };
    const changes: Array<{ level: number; reason: string }> = [];
    const fines: number[] = [];
    p.onWantedChanged((e) => changes.push({ level: e.level, reason: e.reason }));
    p.onFined((e) => fines.push(e.amount));
    sw.userOn = false;
    expect(p.wantedLevel).toBe(0);
    expect(changes).toEqual([{ level: 0, reason: 'escape' }]);
    expect(tr.target()).toBe(0);
    run(tuning.traffic.offClearS + 0.5);
    expect(tr.cars.length).toBe(0);
    expect(trams.trams.length).toBe(0);
    expect(trams.items.length).toBe(0);
    expect(patrols()).toBe(0);
    expect(p.wantedLevel).toBe(0);
    expect(fines).toEqual([]);
    // Nothing comes back while off, offences do not count.
    p.offence('theft');
    run(5);
    expect(tr.cars.length + trams.trams.length).toBe(0);
    expect(p.wantedLevel).toBe(0);
    expect(p.state.offences).toBe(0);
    expect(tr.addCar(city.graph.edges.findIndex((e) => e.kept), 1, 0, 0)).toBeNull();

    // On again: refills from the spawn ring (out of shot), trams and patrols as before.
    sw.userOn = true;
    run(1);
    const far = tuning.traffic.spawnMinM - tuning.traffic.searchM;
    for (const c of tr.cars) expect(Math.hypot(c.x - d.car.x, c.y - d.car.y)).toBeGreaterThan(far);
    run(40);
    expect(tr.cars.length).toBeGreaterThan(tr.target() / 2);
    expect(tr.cars.length).toBeLessThanOrEqual(tr.target());
    expect(trams.trams.length).toBeGreaterThan(0);
    expect(patrols()).toBe(tuning.police.patrols[0]);
  }, 120000);
});
