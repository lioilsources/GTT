import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { World } from 'planck';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Car } from '../src/drive/car';
import { ControlInput } from '../src/drive/controls';
import { DriveWorld } from '../src/drive/driveWorld';
import { RoutePath } from '../src/drive/route';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { prepareChunk, type ChunkData } from '../src/world/chunk';
import { chunkPath, type PackSource } from '../src/world/citypack';
import { City, type RoadGraph } from '../src/world/model';

// M30 V0 (Prompts/12): fast roads. The top speeds of specs/artery.md, and an autopilot that laps
// the rings of content/cities/<city>/arteries.yaml in both directions on the prototype pack
// (`citypack -arteries build <city>`, build/packs-arteries), at the 100 km/h cruise and with boost.
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const carDir = join(root, 'content', 'cars');
const cars = readdirSync(carDir).filter((f) => f.endsWith('.json')).map((f) => JSON.parse(readFileSync(join(carDir, f), 'utf8')) as CarSpec);
const car = (id: string): CarSpec => cars.find((c) => c.id === id)!;
const KMH = 3.6, HZ = tuning.drive.stepHz;

/** Speed after 60 s straight ahead, m/s. */
function settle(spec: CarSpec, mix: number, boost: boolean): number {
  const world = new World({ gravity: { x: 0, y: 0 } });
  const c = new Car(world, spec, tuning.drive, 0, 0, 0, tuning.carScale);
  c.arteryMix = mix;
  const input = new ControlInput();
  input.boost = boost;
  const cruise = mix > 0 ? tuning.drive.artery.cruiseMps : tuning.speedMps.cruise;
  for (let i = 0; i < 60 * HZ; i++) {
    c.drive(input, 1 / HZ, cruise, tuning.speedMps.topDefault);
    world.step(1 / HZ);
  }
  return c.speed;
}

describe('artery speeds (specs/artery.md)', () => {
  it('cruises at 100 km/h without boost', () => {
    const v = settle(car('sedan_regent'), 1, false) * KMH;
    expect(v).toBeGreaterThan(96);
    expect(v).toBeLessThan(104);
  });

  it('the fastest car reaches 220 km/h with boost and no car goes faster', () => {
    const v = cars.map((c) => ({ id: c.id, city: settle(c, 0, true) * KMH, artery: settle(c, 1, true) * KMH }));
    v.sort((a, b) => b.artery - a.artery);
    if (process.env.ARTERY_REPORT) console.table(v);
    expect(v[0]!.artery).toBeGreaterThan(215);
    expect(v[0]!.artery).toBeLessThan(222);
    for (const c of v) expect(c.artery, c.id).toBeGreaterThan(c.city);
  });
});

interface Ring { id: string; name: string; via: [number, number][] }

/** Directed edge 2i = from → to, 2i + 1 = against it. */
const endOf = (g: RoadGraph, d: number): number => (d & 1 ? g.edges[d >> 1]!.from : g.edges[d >> 1]!.to);

/** Closed lap through the via points on kept roads in the allowed direction, arteries preferred. */
function lap(g: RoadGraph, via: { x: number; y: number }[]): number[] {
  const cost = (i: number): number => g.edges[i]!.length * (g.edges[i]!.artery ? 1 : NON);
  const cands = via.map((p) => {
    const out: number[] = [];
    for (const h of g.near(p.x, p.y, 120).sort((a, b) => a.dist - b.dist)) {
      if (out.length >= 12) break; // a stacked junction has dozens
      if (!h.edge.artery) continue;
      if (h.edge.oneway >= 0) out.push(2 * h.edge.index);
      if (h.edge.oneway <= 0) out.push(2 * h.edge.index + 1);
    }
    return out;
  });
  const run = (src: number[], prevCost: number[], targets: Set<number>): Map<number, { c: number; path: number[] }> => {
    const dist = new Map<number, number>(), prev = new Map<number, number>();
    const heap: [number, number][] = [];
    const push = (c: number, d: number): void => {
      heap.push([c, d]);
      for (let i = heap.length - 1; i > 0; ) {
        const p = (i - 1) >> 1;
        if (heap[p]![0] <= heap[i]![0]) break;
        [heap[p], heap[i]] = [heap[i]!, heap[p]!];
        i = p;
      }
    };
    const pop = (): [number, number] => {
      const top = heap[0]!, last = heap.pop()!;
      if (heap.length > 0) {
        heap[0] = last;
        for (let i = 0; ; ) {
          let m = i;
          for (const c of [2 * i + 1, 2 * i + 2]) if (c < heap.length && heap[c]![0] < heap[m]![0]) m = c;
          if (m === i) break;
          [heap[m], heap[i]] = [heap[i]!, heap[m]!];
          i = m;
        }
      }
      return top;
    };
    src.forEach((d, i) => {
      dist.set(d, prevCost[i]!);
      push(prevCost[i]!, d);
    });
    const found = new Map<number, { c: number; path: number[] }>();
    const starts = new Set(src);
    while (heap.length > 0 && found.size < targets.size) {
      const [c, d] = pop();
      if (c > dist.get(d)!) continue;
      if (targets.has(d) && !found.has(d)) {
        const path = [d];
        for (let k = d; prev.has(k); ) {
          k = prev.get(k)!;
          path.push(k);
          if (starts.has(k) && !prev.has(k)) break;
        }
        found.set(d, { c, path: path.reverse() });
      }
      const n = endOf(g, d);
      for (const ei of g.nodeEdges[n]!) {
        if (ei === d >> 1) continue;
        const e = g.edges[ei]!;
        if (!e.kept || e.stairs) continue;
        const nd = e.from === n ? 2 * ei : 2 * ei + 1;
        if ((e.oneway === 1 && nd & 1) || (e.oneway === -1 && !(nd & 1))) continue;
        const nc = c + cost(ei);
        if (nc < (dist.get(nd) ?? Infinity)) {
          dist.set(nd, nc);
          prev.set(nd, d);
          push(nc, nd);
        }
      }
    }
    return found;
  };
  let best: { c: number; path: number[] } | null = null;
  for (const start of cands[0]!) {
    let layer = new Map<number, { c: number; path: number[] }>([[start, { c: 0, path: [start] }]]);
    const legs = [...cands.slice(1), [start]];
    for (const targets of legs) {
      const next = new Map<number, { c: number; path: number[] }>();
      const src = [...layer.keys()];
      for (const [t, r] of run(src, src.map((d) => layer.get(d)!.c), new Set(targets))) {
        next.set(t, { c: r.c, path: [...layer.get(r.path[0]!)!.path, ...r.path.slice(1)] });
      }
      layer = next;
      if (layer.size === 0) break;
    }
    const r = layer.get(start);
    if (r && (best === null || r.c < best.c)) best = r;
  }
  if (best === null) throw new Error('no closed lap');
  return best.path;
}

/**
 * A tour for a city without named rings: the farthest artery in each of 8 directions from the start,
 * among the roads a car reaches and comes back from.
 */
function tour(g: RoadGraph, x0: number, y0: number): { x: number; y: number }[] {
  const first = g.nearest(x0, y0, 300, (e) => e.kept && e.isGround)!.edge;
  const walk = (back: boolean): Uint8Array => {
    const seen = new Uint8Array(g.nodeEdges.length), q = [first.from];
    seen[first.from] = 1;
    while (q.length > 0) {
      const n = q.pop()!;
      for (const i of g.nodeEdges[n]!) {
        const e = g.edges[i]!, out = e.from === n ? 1 : -1;
        if (!e.kept || e.stairs || e.oneway === (back ? out : -out)) continue;
        const m = out === 1 ? e.to : e.from;
        if (!seen[m]) {
          seen[m] = 1;
          q.push(m);
        }
      }
    }
    return seen;
  };
  const there = walk(false), home = walk(true);
  const far: ({ x: number; y: number; d: number } | undefined)[] = Array.from({ length: 8 });
  for (const e of g.edges) {
    if (!e.artery || e.length < 60 || ![e.from, e.to].every((n) => there[n] && home[n])) continue;
    const k = 2 * (e.pointCount >> 1), x = e.pts[k]!, y = e.pts[k + 1]!, d = Math.hypot(x - x0, y - y0);
    const a = Math.floor(((Math.atan2(y - y0, x - x0) + Math.PI) / (2 * Math.PI)) * 8) % 8;
    if (d > 1000 && d > (far[a]?.d ?? 0)) far[a] = { x, y, d };
  }
  return far.filter((p) => p !== undefined);
}

function polyline(g: RoadGraph, path: number[]): RoutePath {
  const pts: number[] = [];
  for (const d of path) {
    const e = g.edges[d >> 1]!, n = e.pointCount;
    for (let j = pts.length > 0 ? 1 : 0; j < n; j++) {
      const i = d & 1 ? n - 1 - j : j;
      pts.push(e.pts[2 * i]!, e.pts[2 * i + 1]!);
    }
  }
  return new RoutePath(Float64Array.from(pts), 1);
}

/** Speed the route allows at s from its curvature (lateral LAT m/s²), looking ahead over the braking distance. */
function allowed(r: RoutePath, s: number, v: number, ramp: (s: number) => boolean): number {
  let want = Infinity;
  const window = 30, brake = 7;
  for (let d = 0; d < 40 + (v * v) / (2 * brake); d += 10) {
    const a = r.at(s + d).dir, b = r.at(s + d + window).dir;
    const turn = Math.abs(Math.atan2(Math.sin(b - a), Math.cos(b - a)));
    let corner = Math.max(8, Math.sqrt((LAT * window) / Math.max(turn, 1e-4)));
    if (ramp(s + d)) corner = Math.min(corner, tuning.drive.artery.cruiseMps); // exits and junction ramps at 100 km/h
    want = Math.min(want, Math.sqrt(corner * corner + 2 * brake * Math.max(0, d - 10)));
  }
  return want;
}

const report = process.env.ARTERY_REPORT;
/** Pure pursuit reach per m/s, lateral acceleration of the speed plan, cost of a road off the arteries. */
const LOOK = 0.6, LAT = 7, NON = 8;
const rows: Record<string, unknown>[] = [];
const packs = process.env.ARTERY_PACKS ?? join(root, 'build', 'packs-arteries');
const cities = (process.env.ARTERY_CITY ?? 'prague,tokyo').split(',');

for (const id of cities) {
  const pack = join(packs, id);
  describe.skipIf(!existsSync(join(pack, 'graph.pb')))(`rings of ${id} on the arteries pack`, () => {
    const file = join(root, 'content', 'cities', id, 'arteries.yaml');
    const rings = (existsSync(file) ? (parse(readFileSync(file, 'utf8')) as { rings?: Ring[] }) : {}).rings ?? [{ id: 'tour', name: 'Tour', via: [] }];
    const source: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(pack, p))) };
    const cases = rings.flatMap((r) => [false, true].flatMap((back) => [false, true].map((boost) => ({ ring: r, back, boost, n: `${r.id} ${back ? 'anticlockwise' : 'clockwise'} ${boost ? 'boost' : 'cruise'}` }))));

    it.each(cases)('$n: no respawn, no rescue', async ({ ring, back, boost, n }) => {
      const city = await City.load(source);
      const o = city.manifest, R = 6371008.8, k = Math.PI / 180;
      const via = ring.via.map(([lon, lat]) => ({ x: (lon - o.originLon) * k * R * Math.cos(o.originLat * k), y: (lat - o.originLat) * k * R }));
      if (via.length === 0) via.push(...tour(city.graph, o.start!.x / 10, o.start!.y / 10));
      const path = lap(city.graph, back ? [...via].reverse() : via);
      const route = polyline(city.graph, path);
      const arteryM = path.reduce((s, d) => s + (city.graph.edges[d >> 1]!.artery ? city.graph.edges[d >> 1]!.length : 0), 0);
      const d = new DriveWorld(city, car(boost ? 'super_arrow' : 'sedan_regent'), tuning);
      const cm = city.chunkM, want = new Set<string>();
      for (let s = 0; s < route.length; s += 60) {
        const p = route.at(s);
        for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) want.add(`${Math.floor(p.x / cm) + i},${Math.floor(p.y / cm) + j}`);
      }
      const ready = new Map<string, ChunkData>(), live = new Map<string, ChunkData>();
      for (const c of city.manifest.chunks) {
        const key = `${c.x},${c.y}`;
        if (want.has(key)) ready.set(key, await prepareChunk(await source.read(chunkPath(c.x, c.y)), { chunkM: cm, version: city.manifest.natureVersion }));
      }
      // As in the game only the chunks around the car are in the physics world.
      const stream = (): void => {
        const cx = Math.floor(d.car.x / cm), cy = Math.floor(d.car.y / cm);
        for (const [key, c] of live) {
          if (Math.abs(c.x - cx) <= 2 && Math.abs(c.y - cy) <= 2) continue;
          d.removeChunk(c);
          live.delete(key);
        }
        for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) {
          const key = `${cx + i},${cy + j}`, c = ready.get(key);
          if (c && !live.has(key)) {
            live.set(key, c);
            d.addChunk(c);
          }
        }
      };
      // Edge of the route at distance s, so the car is put on the deck and not on the street below.
      const ends: number[] = [];
      for (const e of path) ends.push((ends[ends.length - 1] ?? 0) + city.graph.edges[e >> 1]!.length);
      const edgeAt = (at: number): number => path[Math.max(0, ends.findIndex((e) => e >= at))]! >> 1;
      const b = tuning.bench;
      let s = 0, rescues = 0, respawns = 0, water = 0, slow = 0, top = 0, t = 0, off = 0;
      const at: string[] = [];
      const note = (what: string): void => {
        const p = route.at(s), g = city.graph.edges[edgeAt(s)];
        at.push(`${what} ${Math.round(s)} m ${g?.name ?? ''} L${d.car.layer} (${Math.round(p.x)}, ${Math.round(p.y)})`);
      };
      d.onRescue = () => { rescues++; note('rescue'); };
      d.onWater = () => { water++; note('water'); };
      const p0 = route.at(0);
      // The pilot does not avoid cars (as Autopilot.start).
      if (d.traffic) d.traffic.solid = false;
      if (d.trams) d.trams.solid = false;
      d.spawn(p0.x, p0.y, p0.dir, edgeAt(1));
      stream();
      d.beforeStep = (dt) => {
        const c = d.car, v = c.speed, input = d.input;
        s = route.project(c.x, c.y, s - b.searchBackM, s + b.searchAheadM + v);
        const target = route.at(s + b.lookaheadM + LOOK * v);
        const e = Math.atan2(Math.sin(Math.atan2(target.y - c.y, target.x - c.x) - c.heading), Math.cos(Math.atan2(target.y - c.y, target.x - c.x) - c.heading));
        input.reset();
        input.steer = Math.min(1, Math.max(-1, -b.steerGain * e));
        const lim = allowed(route, s, v, (at) => at < route.length && !city.graph.edges[edgeAt(at)]!.artery);
        input.boost = boost && v < lim - 1;
        input.brake = Math.min(1, Math.max(0, v - lim));
        const q = route.at(s);
        off = Math.max(off, Math.hypot(q.x - c.x, q.y - c.y));
        top = Math.max(top, v);
        slow = v < b.stuckMps ? slow + dt : 0;
        if (slow >= b.stuckS) {
          note('respawn');
          s += b.respawnAheadM;
          const p = route.at(s);
          d.spawn(p.x, p.y, p.dir, edgeAt(s));
          slow = 0;
          respawns++;
        }
      };
      if (report) console.log(n, Math.round(route.length), 'm', want.size, 'chunks');
      const t0 = performance.now();
      while (s < route.length - b.arriveM && t < route.length / 8) {
        d.update(1 / 60);
        stream();
        t += 1 / 60;
        if (report && Math.floor(t) % 60 === 0 && t % 1 < 1 / 60) console.log(`${n}: ${Math.round(t)} s, ${Math.round(s)} m, ${Math.round(d.car.speed * KMH)} km/h, (${Math.round(d.car.x)}, ${Math.round(d.car.y)}), wall ${Math.round((performance.now() - t0) / 1000)} s, ${at.length}`);
      }
      const row = {
        city: id, n, km: +(route.length / 1000).toFixed(1), artery: +(arteryM / route.length).toFixed(2), min: +(t / 60).toFixed(1),
        avgKmh: Math.round((route.length / t) * KMH), topKmh: Math.round(top * KMH), respawns, rescues, water, offM: +off.toFixed(1),
        offArtery: [...new Set(path.filter((e) => !city.graph.edges[e >> 1]!.artery).map((e) => city.graph.edges[e >> 1]!).map((e) => `${e.name}/${e.roadClass}${e.tunnel ? 'T' : ''}${e.bridge ? 'B' : ''}`))].map((k) => `${k} ${Math.round(path.map((e) => city.graph.edges[e >> 1]!).filter((e) => !e.artery && `${e.name}/${e.roadClass}${e.tunnel ? 'T' : ''}${e.bridge ? 'B' : ''}` === k).reduce((q, e) => q + e.length, 0))}`),
        stepMs: +((performance.now() - t0) / (t * 60)).toFixed(3), at,
      };
      rows.push(row);
      if (report) writeFileSync(report, JSON.stringify(rows, null, 1));
      expect(s, JSON.stringify(row)).toBeGreaterThanOrEqual(route.length - b.arriveM);
      expect(respawns + rescues + water, JSON.stringify(row)).toBe(0);
    }, 900_000);
  });
}
