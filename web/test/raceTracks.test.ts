import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { fromBinary } from '@bufbuild/protobuf';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Autopilot } from '../src/drive/autopilot';
import { DriveWorld } from '../src/drive/driveWorld';
import { RoutePath } from '../src/drive/route';
import { RacesSchema, type Race } from '../src/gen/pb/citypack_pb';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { chunkPath, gunzip, type PackSource } from '../src/world/citypack';
import { prepareChunk } from '../src/world/chunk';
import { City } from '../src/world/model';

// Prompts/10 4.4 "Průjezd" (specs/citypack.md v8 "Tratě"): the bench autopilot (specs/bench.md)
// drives one lap of every race track (every city with races.yaml and a built pack in build/packs),
// plus the run over the start line, on the real pack without rendering: 0 autopilot respawns,
// 0 rescues, 0 falls into water.
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const car = JSON.parse(readFileSync(join(root, 'content', 'cars', `${tuning.cars.startCar}.json`), 'utf8')) as CarSpec;
const report = process.env.RACES_REPORT;
/** Past the start line into the next lap, so the line itself is driven over. */
const OVER_LINE_M = 200;

interface Run {
  city: string;
  id: string;
  lengthM: number;
  timeS: number;
  respawns: number;
  rescues: number;
  waterFalls: number;
  /** Lap distance of each rescue, m. */
  rescueAtM: number[];
}
const runs: Run[] = [];

/** One lap plus OVER_LINE_M of the next as a route polyline in metres. */
function lapRoute(r: Race): RoutePath {
  const pts: number[] = [];
  for (let i = 0; i < r.points.length; i += 2) pts.push(r.points[i]! / 10, r.points[i + 1]! / 10);
  let s = 0;
  for (let i = 2; i < r.points.length && s < OVER_LINE_M; i += 2) {
    const x = r.points[i]! / 10, y = r.points[i + 1]! / 10;
    s += Math.hypot(x - pts[pts.length - 2]!, y - pts[pts.length - 1]!);
    pts.push(x, y);
  }
  return new RoutePath(Float64Array.from(pts), 1);
}

const cities = readdirSync(join(root, 'content', 'cities')).filter((c) => existsSync(join(root, 'content', 'cities', c, 'races.yaml')));

for (const cityId of cities) {
  const pack = join(root, 'build', 'packs', cityId);
  const hasRaces = existsSync(join(pack, 'races.pb')) && existsSync(join(root, 'content', 'cities', cityId, 'races.yaml'));
  describe.skipIf(!hasRaces)(`race tracks of ${cityId} (Prompts/10 4.4)`, () => {
    const source: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(pack, p))) };
    const ids = hasRaces
      ? (parse(readFileSync(join(root, 'content', 'cities', cityId, 'races.yaml'), 'utf8')) as { races: { id: string }[] }).races.map((r) => r.id)
      : [];

    it('races.pb has the tracks of races.yaml in file order', async () => {
      const races = fromBinary(RacesSchema, await gunzip(readFileSync(join(pack, 'races.pb'))));
      expect(races.items.map((r) => r.id)).toEqual(ids);
      for (const r of races.items) {
        expect(r.grid.length, r.id).toBe(8);
        expect(r.checkpoints[0]!.sDm, r.id).toBe(0);
        expect(r.points.length / 2, r.id).toBe(r.layers.length);
      }
    });

    it.each(ids)('%s: the autopilot drives a lap with no respawn, rescue or water fall', async (id) => {
      const races = fromBinary(RacesSchema, await gunzip(readFileSync(join(pack, 'races.pb'))));
      const race = races.items.find((r) => r.id === id)!;
      const city = await City.load(source);
      const route = lapRoute(race);
      const d = new DriveWorld(city, car, tuning);
      const cm = city.chunkM;
      const p = route.pts;
      let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
      for (let i = 0; i < p.length; i += 2) {
        x0 = Math.min(x0, p[i]!); x1 = Math.max(x1, p[i]!);
        y0 = Math.min(y0, p[i + 1]!); y1 = Math.max(y1, p[i + 1]!);
      }
      const nature = { chunkM: cm, version: city.manifest.natureVersion };
      for (const c of city.manifest.chunks) {
        if ((c.x + 1) * cm < x0 - cm || c.x * cm > x1 + cm || (c.y + 1) * cm < y0 - cm || c.y * cm > y1 + cm) continue;
        d.addChunk(await prepareChunk(await source.read(chunkPath(c.x, c.y)), nature));
      }
      let rescues = 0, waterFalls = 0;
      const rescueAtM: number[] = [];
      d.onRescue = () => {
        rescues++;
        rescueAtM.push(Math.round(pilot.s));
      };
      d.onWater = () => waterFalls++;
      const pilot = new Autopilot(route, tuning);
      pilot.start(d);
      d.beforeStep = (step) => pilot.step(d, d.input, step);
      const dt = 1 / 60;
      let t = 0;
      while (!pilot.finished && t < 3600) {
        d.update(dt);
        t += dt;
      }
      const run: Run = {
        city: cityId, id, lengthM: Math.round(route.length), timeS: Math.round(t * 10) / 10,
        respawns: pilot.respawns, rescues, waterFalls, rescueAtM,
      };
      runs.push(run);
      if (report) writeFileSync(report, JSON.stringify(runs, null, 1));
      expect(pilot.finished, JSON.stringify(run)).toBe(true);
      expect(run.respawns, JSON.stringify(run)).toBe(0);
      expect(run.rescues, JSON.stringify(run)).toBe(0);
      expect(run.waterFalls, JSON.stringify(run)).toBe(0);
    }, 900_000);
  });
}
