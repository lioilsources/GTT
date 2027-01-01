import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { create } from '@bufbuild/protobuf';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { DriveWorld } from '../src/drive/driveWorld';
import { routeGraphFromPb } from '../src/drive/gps';
import { EdgeSchema, GraphSchema, NodeSchema, RoadClass } from '../src/gen/pb/citypack_pb';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { Navigator } from '../src/phone/nav';
import { buildSignals, trafficLanes } from '../src/traffic/roadRules';
import type { PackSource } from '../src/world/citypack';
import { City, RoadGraph } from '../src/world/model';

// Fast roads: traffic and the two routes (specs/artery.md v2).
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));

/** Node 0 and 1 are 2 km apart: straight by a street (0-1), or round by a fast road (0-2-3-1, 3 km). */
function pbGraph(artery: boolean) {
  const n = [[0, 0], [20000, 0], [0, 5000], [20000, 5000]];
  const e = (from: number, to: number, art: boolean, oneway = 0): ReturnType<typeof create<typeof EdgeSchema>> => create(EdgeSchema, {
    from, to, points: [...n[from]!, ...n[to]!], class: art ? RoadClass.TRUNK : RoadClass.PRIMARY, name: 0, lanes: 4, oneway, kept: true, widthM: 30, artery: art && artery,
  });
  return create(GraphSchema, {
    nodes: n.map(([x, y]) => create(NodeSchema, { x: x!, y: y! })), edges: [e(0, 1, false), e(0, 2, true), e(2, 3, true, 1), e(3, 1, true)], names: [''],
  });
}

describe('two routes', () => {
  const nav = (artery: boolean): { nav: Navigator; g: RoadGraph } => {
    const pb = pbGraph(artery), g = RoadGraph.fromPb(pb), f = tuning.route.fast, cc = tuning.route.classCost;
    const short = artery ? routeGraphFromPb(pb, cc.map(() => f.shortCost)) : null;
    return { g, nav: new Navigator(g, routeGraphFromPb(pb, cc, f.arteryCost), tuning.route, tuning.nav, short) };
  };
  const target = { id: 't', name: 't', edge: 3, parkX: 20000, parkY: 100 };

  it('the faster one takes the fast road, the shorter one the street, both with minutes', () => {
    const { nav: v, g } = nav(true);
    // From the end of the street: the way starts at node 0.
    const hit = g.project(g.edges[1]!, 0, 0, 60);
    v.start(target, 0, 60, -Math.PI / 2, hit);
    const fast = v.remaining, c = v.choices(0, 60, -Math.PI / 2, hit);
    expect(c).not.toBeNull();
    expect(c!.fast).toBeLessThan(c!.short);
    v.setMode('short', 0, 60, -Math.PI / 2, hit);
    expect(v.remaining).toBeLessThan(fast);
    expect(v.mode).toBe('short');
  });

  it('without fast roads there is nothing to choose', () => {
    const { nav: v, g } = nav(false);
    const hit = g.project(g.edges[1]!, 0, 0, 60);
    v.start(target, 0, 60, -Math.PI / 2, hit);
    expect(v.choices(0, 60, -Math.PI / 2, hit)).toBeNull();
  });
});

describe('lanes', () => {
  it('the passing lane of a one-way fast road stays free, a street keeps all lanes', () => {
    const g = RoadGraph.fromPb(pbGraph(true)), h = RoadGraph.fromPb(pbGraph(false));
    expect(trafficLanes(g.edges[2]!, tuning)).toBe(trafficLanes(h.edges[2]!, tuning) - 1);
    expect(trafficLanes(g.edges[1]!, tuning)).toBe(trafficLanes(h.edges[1]!, tuning));
  });
});

for (const id of ['prague', 'tokyo']) {
  const pack = join(root, 'build', 'packs-arteries', id);
  describe.skipIf(!existsSync(join(pack, 'graph.pb')))(`traffic on the arteries of ${id}`, () => {
    const source: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(pack, p))) };
    const car = JSON.parse(readFileSync(join(root, 'content', 'cars', 'super_arrow.json'), 'utf8')) as CarSpec;

    it('no lights on a fast road; at 220 km/h new cars come from ahead, 6 s away', async () => {
      const city = await City.load(source), g = city.graph;
      for (const n of buildSignals(g, tuning, false).nodes) expect(g.nodeEdges[n]!.some((i) => g.edges[i]!.artery && g.edges[i]!.kept)).toBe(false);
      const e = g.edges.filter((x) => x.artery && x.oneway === 1 && !x.tunnel).sort((a, b) => b.length - a.length)[0]!;
      const d = new DriveWorld(city, car, tuning);
      const h = Math.atan2(e.pts[3]! - e.pts[1]!, e.pts[2]! - e.pts[0]!);
      d.spawn(e.pts[0]!, e.pts[1]!, h, e.index);
      const known = new Set<number>(), dist: number[] = [], speeds: number[] = [];
      let ahead = 0;
      for (let i = 0; i < 60 * 12; i++) {
        // Held at speed along the road: this is about the traffic, not the driving.
        const s = Math.min(e.length, (i / 60) * 61), k = [...e.cum].findIndex((c) => c >= s), j = Math.max(1, k);
        const f = (s - e.cum[j - 1]!) / Math.max(1e-6, e.cum[j]! - e.cum[j - 1]!);
        const x = e.pts[2 * j - 2]! + (e.pts[2 * j]! - e.pts[2 * j - 2]!) * f, y = e.pts[2 * j - 1]! + (e.pts[2 * j + 1]! - e.pts[2 * j - 1]!) * f;
        const a = Math.atan2(e.pts[2 * j + 1]! - e.pts[2 * j - 1]!, e.pts[2 * j]! - e.pts[2 * j - 2]!);
        d.car.body.setTransform({ x, y }, a);
        d.car.body.setLinearVelocity({ x: Math.cos(a) * 61, y: Math.sin(a) * 61 });
        d.update(1 / 60);
        if (s >= e.length) break;
        for (const c of d.traffic!.cars) {
          if (i > 180 && !known.has(c.id)) {
            dist.push(Math.hypot(c.x - x, c.y - y));
            if ((c.x - x) * Math.cos(a) + (c.y - y) * Math.sin(a) > -40) ahead++;
          }
          known.add(c.id);
          if (c.edge.artery && !c.loose) speeds.push(c.speed);
        }
      }
      expect(dist.length).toBeGreaterThan(0);
      expect(Math.min(...dist)).toBeGreaterThan(400);
      expect(ahead).toBe(dist.length);
      expect(Math.max(...speeds)).toBeLessThanOrEqual(tuning.traffic.artery.speedMps + 0.01);
    }, 60_000);
  });
}
