// Drives every street of a city in both directions without a screen and lists the places where a car
// gets stuck (docs/citypack.md "Projetí všech ulic"). Physics, rescue and water are the game's own (DriveWorld).
// Usage: npx tsx scripts/driveAll.ts --packs <dir> --out <dir> [--cities a,b] [--max-km n]
// 1. Routes: walks over the road graph until every kept edge is covered in each allowed direction.
// 2. Drive: an autopilot follows them, a sedan at cruise and a fast car with boost; a rescue, a sink in water or a lost route is an event.
// 3. Check: every place is driven again with other cars and lines; only what fails again is a trap.
// Writes <out>/<city>.json (all events) and <out>/<city>.md (traps, worst first).
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { parse } from 'yaml';

import { CAT_BUILDINGS, CAT_PARKED, CAT_ZONE } from '../src/drive/car';
import { DriveWorld } from '../src/drive/driveWorld';
import { RoutePath } from '../src/drive/route';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { prepareChunk, type ChunkData } from '../src/world/chunk';
import { chunkPath, type PackSource } from '../src/world/citypack';
import { City, type RoadEdge, type RoadGraph } from '../src/world/model';

const arg = (k: string, d = ''): string => {
  const i = process.argv.indexOf(`--${k}`);
  return i > 0 ? (process.argv[i + 1] ?? d) : d;
};
const root = arg('root', join(dirname(fileURLToPath(import.meta.url)), '..', '..'));
const packs = arg('packs', join(root, 'build', 'packs')), out = arg('out', join(root, 'run', 'drive-all'));
const maxKm = Number(arg('max-km', '0'));
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const carSpec = (id: string): CarSpec => JSON.parse(readFileSync(join(root, 'content', 'cars', `${id}.json`), 'utf8')) as CarSpec;

/** A route ends after this (m); a hop over driven streets to the next new one is at most HOP_M. */
const ROUTE_M = 6000, HOP_M = 900;
/** Sharpest turn the pilot is asked for: a U-turn in a street is not a fault of the map. */
const MAX_TURN = (125 * Math.PI) / 180;
/** The same over several short edges in a row: at most BACK_TURN within BACK_M. */
const BACK_TURN = (140 * Math.PI) / 180, BACK_M = 30;
/** Lateral acceleration of the speed plan (m/s²), slowest corner (m/s), braking (m/s²). */
const LAT = 4.5, CORNER = 5.5, BRAKE = 7;
/** Places closer than this are one; the check starts this far before it. */
const NEAR_M = 25, RUNUP_M = 130;
/** Turns from this angle (degrees) are listed apart. */
const SHARP = 50;

/** Directed edge 2i = from → to, 2i + 1 = against it. */
const endOf = (g: RoadGraph, d: number): number => (d & 1 ? g.edges[d >> 1]!.from : g.edges[d >> 1]!.to);
const drivable = (e: RoadEdge): boolean => e.kept && !e.stairs && e.length > 0.5;
const allowedDir = (e: RoadEdge, d: number): boolean => e.oneway === 0 || e.oneway > 0 === ((d & 1) === 0);

/** Direction of a directed edge over its first (or last) 12 m. */
function dirOf(g: RoadGraph, d: number, atEnd: boolean): number {
  const e = g.edges[d >> 1]!, n = e.pointCount;
  const at = (j: number): [number, number] => { const i = d & 1 ? n - 1 - j : j; return [e.pts[2 * i]!, e.pts[2 * i + 1]!]; };
  const a = at(atEnd ? n - 1 : 0);
  let k = 1, b = at(atEnd ? n - 2 : 1);
  while (k < n - 1 && Math.hypot(b[0] - a[0], b[1] - a[1]) < 12) { k++; b = at(atEnd ? n - 1 - k : k); }
  return atEnd ? Math.atan2(a[1] - b[1], a[0] - b[0]) : Math.atan2(b[1] - a[1], b[0] - a[0]);
}

function planRoutes(g: RoadGraph): number[][] {
  const todo = new Set<number>();
  for (const e of g.edges) {
    if (!drivable(e)) continue;
    for (const d of [2 * e.index, 2 * e.index + 1]) if (allowedDir(e, d)) todo.add(d);
  }
  const next = (d: number): { d: number; turn: number }[] => {
    const n = endOf(g, d), h = dirOf(g, d, true), r: { d: number; turn: number }[] = [];
    for (const ei of g.nodeEdges[n]!) {
      if (ei === d >> 1) continue;
      const e = g.edges[ei]!, nd = e.from === n ? 2 * ei : 2 * ei + 1;
      if (!drivable(e) || !allowedDir(e, nd)) continue;
      const q = dirOf(g, nd, false) - h, turn = Math.abs(Math.atan2(Math.sin(q), Math.cos(q)));
      if (turn < MAX_TURN) r.push({ d: nd, turn });
    }
    return r.sort((a, b) => a.turn - b.turn);
  };
  /** Whether nd after d turns the car round: `before` gives the directed edge driven before one. */
  const turnsBack = (nd: number, d: number, before: (d: number, k: number) => number | undefined): boolean => {
    const h = dirOf(g, nd, false);
    let back = 0, k = 0;
    for (let p: number | undefined = d; p !== undefined && back < BACK_M; p = before(p, k++)) {
      const q = h - dirOf(g, p, true);
      if (Math.abs(Math.atan2(Math.sin(q), Math.cos(q))) > BACK_TURN) return true;
      back += g.edges[p >> 1]!.length;
    }
    return false;
  };
  /** Cheapest way from the end of the path to an undriven directed edge. */
  const hop = (path: readonly number[]): number[] | null => {
    const from = path[path.length - 1]!;
    const cost = new Map<number, number>([[from, 0]]), prev = new Map<number, number>(), open = [from];
    while (open.length > 0) {
      let m = 0;
      for (let i = 1; i < open.length; i++) if (cost.get(open[i]!)! < cost.get(open[m]!)!) m = i;
      const d = open.splice(m, 1)[0]!, c = cost.get(d)!;
      if (d !== from && todo.has(d)) {
        const p = [d];
        for (let k = prev.get(d)!; k !== from; k = prev.get(k)!) p.push(k);
        return p.reverse();
      }
      for (const q of next(d)) {
        let onPath = d === from ? path.length - 1 : -1;
        const before = (p: number): number | undefined => {
          if (onPath < 0 && p !== from) return prev.get(p);
          if (onPath < 0) onPath = path.length - 1;
          return path[--onPath];
        };
        if (turnsBack(q.d, d, before)) continue;
        const nc = c + g.edges[q.d >> 1]!.length;
        if (nc > HOP_M || nc >= (cost.get(q.d) ?? Infinity)) continue;
        if (!cost.has(q.d)) open.push(q.d);
        cost.set(q.d, nc);
        prev.set(q.d, d);
      }
    }
    return null;
  };
  const routes: number[][] = [];
  for (const start of [...todo]) {
    if (!todo.has(start)) continue;
    const path: number[] = [];
    let len = 0;
    const take = (d: number): void => { path.push(d); todo.delete(d); len += g.edges[d >> 1]!.length; };
    take(start);
    while (len < ROUTE_M) {
      const d = path[path.length - 1]!, q = next(d).find((x) => todo.has(x.d) && !turnsBack(x.d, d, (_, k) => path[path.length - 2 - k]));
      if (q) { take(q.d); continue; }
      const h = hop(path);
      if (!h) break;
      h.forEach(take);
    }
    routes.push(path);
  }
  return routes;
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

interface Event { kind: string; x: number; y: number; s: number; edge: number; name: string; cls: number; bridge: boolean; tunnel: boolean; layer: number; route: number; car: string; hit: string; turn: number }
interface Run { s0: number; s1: number; car: string; boost: boolean; side: number; route: number; stopAtFirst: boolean }

/** Speed the route allows at s from its curvature, looking ahead over the braking distance. */
function allowedSpeed(r: RoutePath, s: number, v: number): number {
  let want = Infinity;
  const window = 24;
  for (let d = 0; d < 30 + (v * v) / (2 * BRAKE); d += 8) {
    const a = r.at(s + d).dir, b = r.at(s + d + window).dir;
    const turn = Math.abs(Math.atan2(Math.sin(b - a), Math.cos(b - a)));
    const corner = Math.max(CORNER, Math.sqrt((LAT * window) / Math.max(turn, 1e-4)));
    want = Math.min(want, Math.sqrt(corner * corner + 2 * BRAKE * Math.max(0, d - 12)));
  }
  return want;
}

/** The sharpest turn (degrees) the route asks for around s: a place stuck on a straight road is the map's fault. */
function turnAt(r: RoutePath, s: number): number {
  let max = 0;
  for (let a = Math.max(0, s - 35); a < s + 10; a += 5) {
    const q = r.at(a + 20).dir - r.at(a).dir;
    max = Math.max(max, Math.abs(Math.atan2(Math.sin(q), Math.cos(q))));
  }
  return Math.round((max * 180) / Math.PI);
}

class Tester {
  private readonly ready = new Map<string, ChunkData>();
  private readonly index = new Map<string, { x: number; y: number }>();
  simS = 0;

  constructor(readonly city: City, readonly source: PackSource) {
    for (const c of city.manifest.chunks) this.index.set(`${c.x},${c.y}`, c);
  }

  private async load(route: RoutePath, s0: number, s1: number): Promise<void> {
    const cm = this.city.chunkM, want = new Set<string>();
    for (let s = s0; s < s1 + 60; s += 50) {
      const p = route.at(s), cx = Math.floor(p.x / cm), cy = Math.floor(p.y / cm);
      for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) want.add(`${cx + i},${cy + j}`);
    }
    if (this.ready.size > 400) for (const k of [...this.ready.keys()]) if (!want.has(k)) this.ready.delete(k);
    for (const k of want) {
      const c = this.index.get(k);
      if (c && !this.ready.has(k)) this.ready.set(k, await prepareChunk(await this.source.read(chunkPath(c.x, c.y)), { chunkM: cm, version: this.city.manifest.natureVersion }));
    }
  }

  async drive(path: number[], route: RoutePath, run: Run): Promise<Event[]> {
    await this.load(route, run.s0, run.s1);
    const g = this.city.graph, cm = this.city.chunkM, b = tuning.bench;
    const d = new DriveWorld(this.city, carSpec(run.car), tuning), live = new Map<string, ChunkData>(), events: Event[] = [];
    if (d.traffic) d.traffic.solid = false;
    if (d.trams) d.trams.solid = false;
    const ends: number[] = [];
    for (const e of path) ends.push((ends[ends.length - 1] ?? 0) + g.edges[e >> 1]!.length);
    const edgeAt = (s: number): number => {
      let lo = 0, hi = ends.length - 1;
      while (lo < hi) { const m = (lo + hi) >> 1; if (ends[m]! >= s) hi = m; else lo = m + 1; }
      return path[lo]! >> 1;
    };
    const stream = (): void => {
      const cx = Math.floor(d.car.x / cm), cy = Math.floor(d.car.y / cm);
      for (const [k, c] of live) if (Math.abs(c.x - cx) > 1 || Math.abs(c.y - cy) > 1) { d.removeChunk(c); live.delete(k); }
      for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) {
        const k = `${cx + i},${cy + j}`, c = this.ready.get(k);
        if (c && !live.has(k)) { live.set(k, c); d.addChunk(c); }
      }
    };
    let s = run.s0, stop = false, jump = -1, sTime = 0, sMark = s, x = 0, y = 0;
    // What the car touched last: a building, a bollard or rail of a zone, or nothing (a slope, a step).
    let hit = '', hitT = 0;
    const touch = (): void => {
      for (let ce = d.car.body.getContactList(); ce; ce = ce.next) {
        const c = ce.contact;
        if (!c.isTouching()) continue;
        const o = c.getFixtureA().getBody() === d.car.body ? c.getFixtureB() : c.getFixtureA(), cat = o.getFilterCategoryBits();
        hit = cat & CAT_BUILDINGS ? 'dům' : cat & CAT_ZONE ? 'sloupek nebo svodidlo' : cat & CAT_PARKED ? 'zaparkované auto' : 'jiné';
        hitT = this.simS;
      }
    };
    const note = (kind: string): void => {
      const e = g.edges[edgeAt(s)]!;
      events.push({ kind, x: Math.round(x), y: Math.round(y), s: Math.round(s), edge: e.index, name: e.name, cls: e.roadClass, bridge: e.bridge, tunnel: e.tunnel, layer: d.car.layer, route: run.route, car: run.car, hit: this.simS - hitT < 3 ? hit : '', turn: turnAt(route, s) });
      if (run.stopAtFirst) stop = true;
      // The game tries twice by itself; the third time at one place the test goes on behind it.
      const here = events.filter((q) => Math.hypot(q.x - x, q.y - y) < NEAR_M).length;
      if (here >= 3 || kind !== 'auto1') jump = s + 40;
    };
    d.onRescue = (kind) => note(kind);
    d.onWater = () => note('water');
    const put = (at: number): void => {
      s = Math.min(at, route.length - 1);
      const p = route.at(s + 0.5);
      d.spawn(p.x - Math.sin(p.dir) * run.side, p.y + Math.cos(p.dir) * run.side, p.dir, edgeAt(s + 0.5));
      sTime = 0;
      sMark = s;
      jump = -1;
    };
    put(run.s0);
    stream();
    d.beforeStep = (dt) => {
      const c = d.car, v = c.speed, input = d.input;
      x = c.x;
      y = c.y;
      s = Math.max(s - 3, route.project(x, y, s - b.searchBackM, s + b.searchAheadM));
      const t = route.at(s + 7 + 0.5 * v), tx = t.x - Math.sin(t.dir) * run.side, ty = t.y + Math.cos(t.dir) * run.side;
      const q = Math.atan2(ty - y, tx - x) - c.heading, e = Math.atan2(Math.sin(q), Math.cos(q));
      input.reset();
      input.steer = Math.min(1, Math.max(-1, -b.steerGain * e));
      const lim = allowedSpeed(route, s, v);
      input.boost = run.boost && v < lim - 1;
      // Never a full stop by the brake: standing still must come from the map.
      input.brake = v > 3 ? Math.min(1, Math.max(0, (v - lim) * 0.5)) : 0;
      // No progress along the route for 12 s, or far from it: lost (a loop, a missed exit).
      sTime += dt;
      if (s > sMark + 8) { sMark = s; sTime = 0; }
      const p = route.at(s);
      if (sTime > 12 || Math.hypot(p.x - x, p.y - y) > 45) { note('lost'); jump = s + 40; }
    };
    const limitT = this.simS + (run.s1 - run.s0) / 2 + 60;
    while (s < Math.min(run.s1, route.length - b.arriveM) && !stop && this.simS < limitT) {
      d.update(1 / 60);
      touch();
      this.simS += 1 / 60;
      if (jump >= 0) put(jump);
      stream();
    }
    return events;
  }
}

const TRIES: Omit<Run, 's0' | 's1' | 'route' | 'stopAtFirst'>[] = [
  { car: 'sedan_regent', boost: false, side: 0 }, { car: 'sedan_regent', boost: false, side: -2.5 }, { car: 'sedan_regent', boost: true, side: 0 },
  { car: 'super_arrow', boost: true, side: -1.5 }, { car: 'mini_dot', boost: false, side: 0 }, { car: 'off_ridge', boost: false, side: -1.5 },
];

async function testCity(id: string): Promise<void> {
  const dir = join(packs, id), source: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(dir, p))) };
  const city = await City.load(source), g = city.graph, t0 = Date.now();
  let routes = planRoutes(g);
  const km = routes.reduce((a, r) => a + r.reduce((q, d) => q + g.edges[d >> 1]!.length, 0), 0) / 1000;
  console.log(`${id}: ${routes.length} routes, ${Math.round(km)} km`);
  if (maxKm > 0) {
    let left = maxKm * 1000;
    routes = routes.filter((r) => (left -= r.reduce((q, d) => q + g.edges[d >> 1]!.length, 0)) > 0);
  }
  const tester = new Tester(city, source), events: Event[] = [];
  const lines = routes.map((r) => polyline(g, r));
  let done = 0, last = Date.now();
  for (let j = 0; j < 2 * routes.length; j++) {
    const i = j >> 1, line = lines[i]!, fast = (j & 1) === 1; // every route at cruise and with boost
    if (line.length < 15) continue;
    events.push(...(await tester.drive(routes[i]!, line, { s0: 0, s1: line.length, car: fast ? 'super_arrow' : 'sedan_regent', boost: fast, side: 0, route: i, stopAtFirst: false })));
    if (!fast) done += line.length / 1000;
    if (Date.now() - last > 60_000) {
      last = Date.now();
      console.log(`${id}: ${i + 1}/${routes.length} routes, ${Math.round(done)}/${Math.round(km)} km, ${events.length} events, ${(tester.simS / ((Date.now() - t0) / 1000)).toFixed(0)}x`);
    }
  }
  const places: { first: Event; n: number; kinds: Set<string>; fails: number; tries: number; how: string[] }[] = [];
  for (const e of events) {
    const p = places.find((q) => Math.hypot(q.first.x - e.x, q.first.y - e.y) < NEAR_M);
    if (p) { p.n++; p.kinds.add(e.kind); } else places.push({ first: e, n: 1, kinds: new Set([e.kind]), fails: 0, tries: 0, how: [] });
  }
  for (const p of places) {
    const e = p.first, line = lines[e.route]!;
    for (const t of TRIES) {
      const ev = await tester.drive(routes[e.route]!, line, { ...t, s0: Math.max(0, e.s - RUNUP_M), s1: Math.min(line.length, e.s + 60), route: e.route, stopAtFirst: true });
      p.tries++;
      if (ev.length > 0) { p.fails++; p.how.push(`${t.car}${t.boost ? '+boost' : ''}/${t.side}:${ev[0]!.kind}`); }
    }
  }
  places.sort((a, b) => b.fails - a.fails || b.n - a.n);
  const k = Math.PI / 180, o = city.manifest;
  const ll = (e: Event): string => `${(o.originLat + e.y / 6371008.8 / k).toFixed(5)}, ${(o.originLon + e.x / (6371008.8 * Math.cos(o.originLat * k)) / k).toFixed(5)}`;
  // A trap fails at least 4 of 6 tries; in a sharp turn it may still be the pilot's line, so it is listed apart.
  const traps = places.filter((p) => p.fails >= 4 && p.first.turn < SHARP), corners = places.filter((p) => p.fails >= 4 && p.first.turn >= SHARP);
  const maybe = places.filter((p) => p.fails > 0 && p.fails < 4);
  const sum = { city: id, routes: routes.length, km: Math.round(done), simH: +(tester.simS / 3600).toFixed(1), wallMin: Math.round((Date.now() - t0) / 60_000), events: events.length, places: places.length, traps: traps.length, corners: corners.length, maybe: maybe.length };
  writeFileSync(join(out, `${id}.json`), JSON.stringify({ sum, places: places.map((p) => ({ ...p, kinds: [...p.kinds], ll: ll(p.first) })) }, null, 1));
  const row = (p: (typeof places)[number]): string => `| ${p.first.name || '–'} | ${p.first.x}, ${p.first.y} | ${ll(p.first)} | ${[p.first.bridge && 'most', p.first.tunnel && 'tunel', `L${p.first.layer}`].filter(Boolean).join(' ')} | ${[...p.kinds].join(' ')} | ${p.first.hit || '–'} | ${p.first.turn}° | ${p.fails}/${p.tries} |`;
  writeFileSync(join(out, `${id}.md`), [`# ${id}`, '', JSON.stringify(sum), '', '| Ulice | x, y (m) | GPS | Kde | Co | Překážka | Zatáčka | Selhalo |', '|---|---|---|---|---|---|---|---|', ...[...traps, ...corners, ...maybe].map(row), ''].join('\n'));
  console.log('DONE', JSON.stringify(sum));
}

async function main(): Promise<void> {
  mkdirSync(out, { recursive: true });
  const all = readdirSync(packs).filter((c) => existsSync(join(packs, c, 'graph.pb')));
  for (const id of arg('cities') ? arg('cities').split(',') : all) await testCity(id);
}

void main();
