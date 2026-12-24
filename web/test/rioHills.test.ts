import { existsSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { beforeAll, describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Autopilot } from '../src/drive/autopilot';
import { DriveWorld } from '../src/drive/driveWorld';
import { RoutePath, resolveRoute, routeFile } from '../src/drive/route';
import type { BenchRoute, CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { chunkPath, type PackSource } from '../src/world/citypack';
import { prepareChunk } from '../src/world/chunk';
import { City, type RoadGraph } from '../src/world/model';

// M10-S10 / M10-A4: the Rio hill routes (plans/M10_RIO.md point 11, docs/rio-hills.md). The
// autopilot drives each on the real pack and must arrive without any rescue, autopilot respawn or
// water fall; on the steepest stretch of each route the car starts from rest at full throttle and
// climbs, and parked there without throttle it does not roll back.
const root = join(__dirname, '..', '..');
const pack = join(root, 'build', 'packs', 'rio');
const source: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(pack, p))) };
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
// Pure pursuit 12 m + 0.5 s ahead cuts across a hairpin of 8–10 m radius (the Corcovado and
// Paineiras serpentines) onto the branch below: the test autopilot looks closer and corners slower,
// like a player on these roads.
const pilotTuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
pilotTuning.bench.lookaheadM = 5;
pilotTuning.bench.lookaheadPerMps = 0.25;
pilotTuning.bench.cornerLookaheadM = 25;
pilotTuning.bench.cornerSpeedMps = 6;
const car = JSON.parse(readFileSync(join(root, 'content', 'cars', `${tuning.cars.startCar}.json`), 'utf8')) as CarSpec;
const benchDir = join(root, 'content', 'bench');
const routes = readdirSync(benchDir)
  .filter((f) => f.startsWith('rio-') && f.endsWith('.json'))
  .map((f) => JSON.parse(readFileSync(join(benchDir, f), 'utf8')) as BenchRoute);
const report = process.env.HILLS_REPORT;

/**
 * A route file ends at a crossing; the summit road and the lookout road end in a dead end, so the
 * test drives on along the named road to its end (the one nearest the landmark).
 */
// x, y: local metres of the landmark (corcovado_summit, dona_marta_lookout in landmarks.yaml).
const TAIL: Record<string, { name: string; x: number; y: number }> = {
  corcovado: { name: 'Estrada do Corcovado', x: -2187, y: -1336 },
  'dona-marta': { name: 'Estrada Mirante Dona Marta', x: -741, y: -633 },
};

/** Extends a route from its last node along edges named `name` to the dead end nearest (x, y). */
function extendToDeadEnd(g: RoadGraph, r: RoutePath, name: string, x: number, y: number): RoutePath {
  const last = g.edges[r.edges[r.edges.length - 1]!]!;
  const px = r.pts[r.pts.length - 2]!, py = r.pts[r.pts.length - 1]!;
  let node = Math.hypot(g.nodeXY[2 * last.to]! - px, g.nodeXY[2 * last.to + 1]! - py) < 0.5 ? last.to : last.from;
  const prev = new Map<number, number>([[node, -1]]);
  const queue = [node];
  let best = -1, bestD = Infinity;
  while (queue.length > 0) {
    const u = queue.shift()!;
    const own = g.nodeEdges[u]!.filter((ei) => g.edges[ei]!.name === name);
    if (u !== node && g.nodeEdges[u]!.length === 1) {
      const d = Math.hypot(g.nodeXY[2 * u]! - x, g.nodeXY[2 * u + 1]! - y);
      if (d < bestD) [best, bestD] = [u, d];
    }
    for (const ei of own) {
      const e = g.edges[ei]!;
      const v = e.from === u ? e.to : e.from;
      if (!prev.has(v)) {
        prev.set(v, ei);
        queue.push(v);
      }
    }
  }
  if (best < 0) throw new Error(`no dead end of ${name}`);
  const tail: number[] = [];
  for (let v = best; prev.get(v)! >= 0; ) {
    const ei = prev.get(v)!;
    tail.push(ei);
    const e = g.edges[ei]!;
    v = e.from === v ? e.to : e.from;
  }
  tail.reverse();
  const pts = Array.from(r.pts);
  for (const ei of tail) {
    const e = g.edges[ei]!;
    const forward = e.from === node;
    for (let j = 1; j < e.pointCount; j++) {
      const i = forward ? j : e.pointCount - 1 - j;
      pts.push(e.pts[2 * i]!, e.pts[2 * i + 1]!);
    }
    node = forward ? e.to : e.from;
  }
  return new RoutePath(Float64Array.from(pts), r.legs + 1, [...r.edges, ...tail]);
}

interface Run {
  id: string;
  lengthM: number;
  timeS: number;
  minMps: number;
  maxMps: number;
  maxGradePct: number;
  maxRealGradePct: number;
  climbM: number;
  airborne: number;
  rescues: number;
  respawns: number;
  waterFalls: number;
  steepestStartM: number;
  steepestPct: number;
  climbFromRestS: number;
  holdDriftM: number;
}

describe.skipIf(!existsSync(join(pack, 'manifest.pb')))('Rio hill routes (specs/bench.md v2, plans/M10_RIO.md point 11)', () => {
  let city: City;
  const full = new Map<string, RoutePath>();
  beforeAll(async () => {
    city = await City.load(source);
    for (const r of routes) {
      let path = resolveRoute(city.graph, r);
      const t = TAIL[r.id];
      if (t) path = extendToDeadEnd(city.graph, path, t.name, t.x, t.y);
      full.set(r.id, path);
    }
  });

  it('has the three routes, each named after its file', () => {
    expect(routes.map((r) => r.id).sort()).toEqual(['corcovado', 'dona-marta', 'santa-teresa']);
    for (const r of routes) {
      expect(r.city).toBe('rio');
      expect(existsSync(join(benchDir, routeFile(r.city, r.id)))).toBe(true);
    }
  });

  it.each(routes.map((r) => [r.id, r] as const))('%s resolves over kept ground roads', (id) => {
    const route = full.get(id)!;
    for (const ei of route.edges) {
      const e = city.graph.edges[ei]!;
      expect(e.kept, `${e.name} #${ei} kept`).toBe(true);
      // Estrada do Corcovado has a real 26 m tunnel; a long one would not be a hill road.
      expect(e.stairs || (e.tunnel && e.length > 40), `${e.name} #${ei} drivable`).toBe(false);
    }
    expect(route.length).toBeGreaterThan(800);
  });

  const runs: Run[] = [];
  it.each(routes.map((r) => [r.id, r] as const))('%s: the autopilot arrives; from rest on the steepest stretch the car climbs and holds', async (id) => {
    const route = full.get(id)!;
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
    d.onRescue = () => rescues++;
    d.onWater = () => waterFalls++;
    const pilot = new Autopilot(route, pilotTuning);
    pilot.start(d);
    d.beforeStep = (step) => pilot.step(d, d.input, step);
    const ex = city.manifest.exaggeration || 1;
    const dt = 1 / 60;
    let t = 0, minV = Infinity, maxV = 0, maxGrade = 0, airborne = 0, wasAir = false, rolling = false;
    const z0 = d.groundZ();
    let zMax = z0;
    while (!pilot.finished && t < 900) {
      d.update(dt);
      t += dt;
      const v = d.car.speed;
      if (pilot.s > 100) rolling = true;
      if (rolling && pilot.s < route.length - 2 * tuning.bench.arriveM) minV = Math.min(minV, v);
      maxV = Math.max(maxV, v);
      const g = d.grad.x * Math.cos(d.car.heading) + d.grad.y * Math.sin(d.car.heading);
      maxGrade = Math.max(maxGrade, Math.abs(g));
      const air = d.car.airborne || d.jumping;
      if (air && !wasAir) airborne++;
      wasAir = air;
      zMax = Math.max(zMax, d.groundZ());
    }

    const mainRescues = rescues;
    // The steepest 60 m of the route by the road profile (uphill in the driving direction).
    const zAt = (s: number): number => {
      const q = route.at(s);
      return d.terrain.groundZ(q.x, q.y, null);
    };
    let s0 = 0, steep = -Infinity;
    for (let s = 0; s + 60 <= route.length; s += 5) {
      const gr = (zAt(s + 60) - zAt(s)) / 60;
      if (gr > steep) [s0, steep] = [s, gr];
    }
    // From rest at the foot of that stretch, full throttle along the route (autopilot steering).
    const sub = (a: number, b: number): RoutePath => {
      const pts: number[] = [];
      for (let s = a; s <= b; s += 2) {
        const q = route.at(s);
        pts.push(q.x, q.y);
      }
      return new RoutePath(Float64Array.from(pts), 1);
    };
    const climb = sub(Math.max(0, s0 - 5), Math.min(route.length, s0 + 120));
    const up = new Autopilot(climb, pilotTuning);
    up.start(d);
    d.car.body.setLinearVelocity({ x: 0, y: 0 });
    d.beforeStep = (step) => {
      up.step(d, d.input, step);
      if (!up.finished) {
        d.input.throttle = 1;
        d.input.brake = 0;
      }
    };
    let tc = 0;
    while (!up.finished && tc < 60) {
      d.update(dt);
      tc += dt;
    }
    // Parked on the steepest point without throttle (coast): it must not roll back. Standing
    // without brake counts as stuck after flow.rescue.stuck_time_s (auto-throttle would drive on),
    // so the check ends just before the automatic rescue.
    const mid = route.at(s0 + 30);
    d.beforeStep = (_step) => {
      d.input.reset();
      d.input.coast = true;
    };
    d.spawn(mid.x, mid.y, mid.dir);
    const holdSteps = Math.floor((tuning.flow.rescue.stuckTimeS - 0.1) * 60);
    for (let i = 0; i < holdSteps; i++) d.update(dt);
    const drift = Math.hypot(d.car.x - mid.x, d.car.y - mid.y);

    const run: Run = {
      id,
      lengthM: Math.round(route.length),
      timeS: Math.round(t * 10) / 10,
      minMps: Math.round(minV * 10) / 10,
      maxMps: Math.round(maxV * 10) / 10,
      maxGradePct: Math.round(maxGrade * 1000) / 10,
      maxRealGradePct: Math.round((maxGrade / ex) * 1000) / 10,
      climbM: Math.round(((zMax - z0) / ex) * 10) / 10,
      airborne,
      rescues: mainRescues,
      respawns: pilot.respawns,
      waterFalls,
      steepestStartM: Math.round(s0),
      steepestPct: Math.round(steep * 1000) / 10,
      climbFromRestS: Math.round(tc * 10) / 10,
      holdDriftM: Math.round(drift * 1000) / 1000,
    };
    runs.push(run);
    if (report) writeFileSync(report, JSON.stringify(runs, null, 1));
    const msg = JSON.stringify(run);
    expect(pilot.finished, msg).toBe(true);
    expect(run.rescues, msg).toBe(0);
    expect(run.respawns, msg).toBe(0);
    expect(run.waterFalls, msg).toBe(0);
    expect(run.climbM, msg).toBeGreaterThan(40);
    expect(up.finished, msg).toBe(true);
    expect(up.respawns, msg).toBe(0);
    expect(run.holdDriftM, msg).toBeLessThanOrEqual(0.05);
  }, 300_000);
});
