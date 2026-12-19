import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { fromBinary } from '@bufbuild/protobuf';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { DriveWorld } from '../src/drive/driveWorld';
import { RoutePath } from '../src/drive/route';
import { RacesSchema, type Race } from '../src/gen/pb/citypack_pb';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { RaceDriver, RaceLine, type RaceTrack } from '../src/race/rules';
import { raceConfig, trackDef } from '../src/race/track';
import { chunkPath, gunzip, type PackSource } from '../src/world/citypack';
import { prepareChunk } from '../src/world/chunk';
import { City } from '../src/world/model';

// M28-R6 (Prompts/10 chapter 12, plans/M28_ZAVODY.md "R6 – měření"): a stock car against the
// computer drivers on real tracks. A racing pilot (boost on straights, corner speed from the
// track radius, braking ahead) drives the whole race in the real drive physics; its time is
// compared with the seven computer drivers at levels 1–5 over many seeds. Only with RACE_TUNE=1
// (needs build/packs with races.pb); RACE_TUNE_CITIES=nyc,prague limits the cities,
// RACE_TUNE_REPORT=<file> writes the JSON report.
const on = !!process.env.RACE_TUNE;
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const car = JSON.parse(readFileSync(join(root, 'content', 'cars', `${tuning.cars.startCar}.json`), 'utf8')) as CarSpec;
const only = process.env.RACE_TUNE_CITIES?.split(',');
/** Pilot skill: lateral acceleration in corners (m/s²) and braking (m/s²); "careful" and "good" player. */
const PILOTS = [
  { name: 'casual', lat: 3, brake: 4 },
  { name: 'careful', lat: 4.5, brake: 5 },
  { name: 'good', lat: 7, brake: 7 },
];
const SEEDS = 24;
/** RACE_TUNE_PILOTS=<earlier report>: reuse its pilot times, only the computer drivers are recomputed. */
const reuse = process.env.RACE_TUNE_PILOTS
  ? new Map((JSON.parse(readFileSync(process.env.RACE_TUNE_PILOTS, 'utf8')) as Out[]).map((o) => [o.id, o.pilot]))
  : null;

interface Out {
  city: string; id: string; kind: string; lapM: number; laps: number;
  pilot: Record<string, { ms: number; rescues: number; offS: number }>;
  ai: Array<{ level: number; win: number[]; last: number[]; place: Record<string, number[]>; fins: number[][] }>;
}
const outs: Out[] = [];

/** The whole race as a route in metres: `laps` laps from the start line plus 30 m. */
function raceRoute(r: Race, laps: number): RoutePath {
  const ring: number[] = [];
  for (let i = 0; i < r.points.length; i += 2) ring.push(r.points[i]! / 10, r.points[i + 1]! / 10);
  const n = ring.length / 2;
  if (ring[0] === ring[2 * n - 2] && ring[1] === ring[2 * n - 1]) ring.splice(2 * n - 2, 2);
  const pts: number[] = [];
  for (let l = 0; l < laps; l++) pts.push(...ring);
  pts.push(ring[0]!, ring[1]!, ring[2]!, ring[3]!);
  return new RoutePath(Float64Array.from(pts), 1);
}

/** Wanted speed by route distance (5 m steps): radius limit, then braking backwards. */
function speedProfile(route: RoutePath, top: number, lat: number, brake: number): Float64Array {
  const step = 5, n = Math.ceil(route.length / step) + 1;
  const v = new Float64Array(n);
  for (let i = 0; i < n; i++) {
    const s = i * step;
    const a = route.at(s - 10), b = route.at(s), c = route.at(s + 10);
    const ab = Math.hypot(b.x - a.x, b.y - a.y), bc = Math.hypot(c.x - b.x, c.y - b.y), ca = Math.hypot(a.x - c.x, a.y - c.y);
    const cross = Math.abs((b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x));
    const r = cross < 1e-6 ? Infinity : (ab * bc * ca) / (2 * cross);
    v[i] = Math.min(top, Math.sqrt(lat * r));
  }
  for (let i = n - 2; i >= 0; i--) v[i] = Math.min(v[i]!, Math.sqrt(v[i + 1]! ** 2 + 2 * brake * step));
  return v;
}

const cities = readdirSync(join(root, 'content', 'cities')).filter(
  (c) => existsSync(join(root, 'content', 'cities', c, 'races.yaml')) && existsSync(join(root, 'build', 'packs', c, 'races.pb')) && (!only || only.includes(c)),
);

describe.skipIf(!on)('race tuning (M28-R6)', () => {
  for (const cityId of cities) {
    it(`${cityId}: stock car vs computer drivers`, async () => {
      const pack = join(root, 'build', 'packs', cityId);
      const source: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(pack, p))) };
      const races = fromBinary(RacesSchema, await gunzip(readFileSync(join(pack, 'races.pb'))));
      const city = reuse ? (null as unknown as City) : await City.load(source);
      const cfg = raceConfig(tuning, null);
      // RACE_TUNE_AI='{"topDms": [...]}': try other computer driver numbers (P0 config camelCase).
      if (process.env.RACE_TUNE_AI) Object.assign(cfg.ai, JSON.parse(process.env.RACE_TUNE_AI));
      for (const [ri, r] of races.items.entries()) {
        const laps = Math.max(1, r.laps);
        const route = raceRoute(r, laps);
        const out: Out = { city: cityId, id: r.id, kind: r.kind, lapM: Math.round(r.lengthDm / 10), laps, pilot: {}, ai: [] };
        const known = reuse?.get(r.id);
        if (reuse && !known) continue;
        if (known) out.pilot = known;
        for (const pl of known ? [] : PILOTS) {
          const d = new DriveWorld(city, car, tuning);
          if (d.traffic) d.traffic.solid = false;
          if (d.trams) d.trams.solid = false;
          const cm = city.chunkM, p = route.pts;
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
          const prof = speedProfile(route, car.top_speed, pl.lat, pl.brake);
          const goal = laps * (r.lengthDm / 10);
          let s = 0, rescues = 0, off = 0, t = 0;
          d.onRescue = () => rescues++;
          const a0 = route.at(0);
          d.spawn(a0.x, a0.y, a0.dir);
          const dt = 1 / 60;
          d.beforeStep = () => {
            const c = d.car, inp = d.input, v = c.speed;
            s = route.project(c.x, c.y, s - 10, s + 60);
            const tg = route.at(s + 8 + 0.35 * v);
            let e = Math.atan2(tg.y - c.y, tg.x - c.x) - c.heading;
            while (e > Math.PI) e -= 2 * Math.PI;
            while (e < -Math.PI) e += 2 * Math.PI;
            inp.reset();
            inp.steer = Math.min(1, Math.max(-1, -2.5 * e));
            const want = prof[Math.min(prof.length - 1, Math.round((s + v * 0.4) / 5))]!;
            if (v < want - 0.3) inp.boost = true;
            else if (v > want + 0.8) inp.brake = Math.min(1, (v - want) * 0.3);
          };
          while (s < goal && t < 900) {
            d.update(dt);
            t += dt;
            const q = route.at(s);
            if (Math.hypot(q.x - d.car.x, q.y - d.car.y) > tuning.race.offTrackM) off += dt;
          }
          out.pilot[pl.name] = { ms: Math.round(t * 1000), rescues, offS: Math.round(off * 10) / 10 };
        }
        const p0: RaceTrack = trackDef(r, ri, tuning.race, null).p0;
        const line = new RaceLine(p0, laps);
        for (let level = 1; level <= 5; level++) {
          const row: Out['ai'][number] = { level, win: [], last: [], place: {}, fins: [] };
          for (const pl of PILOTS) row.place[pl.name] = [];
          for (let seed = 1; seed <= SEEDS; seed++) {
            const fin: number[] = [];
            for (let k = 0; k < 7; k++) {
              const drv = new RaceDriver(line, cfg.ai, cfg.derby, cfg.gridRowDm, level, seed * 7919, k, 1 + k, []);
              fin.push(drv.finish());
            }
            fin.sort((a, b) => a - b);
            row.win.push(fin[0]!);
            row.last.push(fin[6]!);
            row.fins.push(fin);
            for (const pl of PILOTS) row.place[pl.name]!.push(1 + fin.filter((f) => f < out.pilot[pl.name]!.ms).length);
          }
          out.ai.push(row);
        }
        outs.push(out);
        if (process.env.RACE_TUNE_REPORT) writeFileSync(process.env.RACE_TUNE_REPORT, JSON.stringify(outs, null, 1));
      }
      expect(outs.length).toBeGreaterThan(0);
    }, 1_800_000);
  }
});
