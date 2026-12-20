import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { fromBinary } from '@bufbuild/protobuf';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { GraphSchema, ManifestSchema, RacesSchema } from '../src/gen/pb/citypack_pb';
import { Tuning } from '../src/gen/tuning';
import { trackDef, type TrackDef } from '../src/race/track';
import { nextTurn, raceTurns, trackLeft, turnDir, type RaceTurn } from '../src/race/turns';
import { gunzip } from '../src/world/citypack';
import { RoadGraph } from '../src/world/model';
import { Terrain } from '../src/world/terrain';

/** specs/raceworld.md v5 "Odbočky" (F-236) and specs/traffic.md v10 heights by pose (F-237). */
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const rt = tuning.race;
const packs = join(root, 'build', 'packs');
const has = (c: string): boolean => existsSync(join(packs, c, 'races.pb'));
const raw = async (c: string, f: string): Promise<Uint8Array> => gunzip(readFileSync(join(packs, c, f)));

async function load(c: string): Promise<{ graph: RoadGraph; tracks: TrackDef[] }> {
  const graph = RoadGraph.fromPb(fromBinary(GraphSchema, await raw(c, 'graph.pb')));
  const races = fromBinary(RacesSchema, await raw(c, 'races.pb'));
  return { graph, tracks: races.items.map((r, i) => trackDef(r, i, rt, null)) };
}

const turn = (s: number, dir: RaceTurn['dir'], end = s): RaceTurn => ({ s, end, angle: 0, dir, exits: [] });

describe('turn arrow', () => {
  it('takes the nearest junction that is not straight, within reach, over the start line', () => {
    const ts = [turn(50, 'left'), turn(300, 'straight'), turn(400, 'right')];
    expect(nextTurn(ts, 1000, 260, 200, 1e6)).toEqual({ dir: 'right', dist: 140 });
    expect(nextTurn(ts, 1000, 100, 200, 1e6)).toEqual({ dir: 'straight', dist: null });
    expect(nextTurn(ts, 1000, 950, 200, 1e6)).toEqual({ dir: 'left', dist: 100 });
  });
  it('holds through a junction of several nodes and hides turns after the finish', () => {
    expect(nextTurn([turn(100, 'left', 130)], 1000, 120, 200, 1e6)).toEqual({ dir: 'left', dist: 0 });
    expect(nextTurn([turn(50, 'left')], 1000, 950, 200, 50)).toEqual({ dir: 'straight', dist: null });
  });
  it('counts the way to the finish on both sides of the start line', () => {
    expect(trackLeft(2, 0, 1, 990, 1000)).toBe(2010); // on the grid behind the line
    expect(trackLeft(2, 0, 1, 10, 1000)).toBe(1990);
    expect(trackLeft(2, 1, 0, 900, 1000)).toBe(100);
    expect(trackLeft(2, 1, 0, 5, 1000)).toBe(0); // over the line, not counted yet
  });
  it('names directions by the angle', () => {
    expect([0.1, 0.6, 1.5, 3, -0.6, -1.5].map((a) => turnDir(a, rt))).toEqual(['straight', 'slightLeft', 'left', 'uturn', 'slightRight', 'right']);
  });
});

describe.skipIf(!has('nyc'))('junctions of the built tracks', () => {
  it('nyc_midtown: the four corners of the block are right turns', async () => {
    const { graph, tracks } = await load('nyc');
    const ts = raceTurns(tracks[0]!.geom, graph, rt).filter((u) => u.dir !== 'straight');
    expect(ts.map((u) => [u.dir, Math.round(u.s)])).toEqual([['right', 0], ['right', 644], ['right', 1421], ['right', 2064]]);
  });
  it('no barrier stands on the track near its junction', async () => {
    const dump: Record<string, unknown> = {};
    for (const c of readdirSync(packs).filter(has)) {
      const { graph, tracks } = await load(c);
      for (const d of tracks) {
        const ts = raceTurns(d.geom, graph, rt);
        expect(ts.length, d.id).toBeGreaterThan(0);
        for (const u of ts) for (const x of u.exits) for (const o of [-x.halfWidth, 0, x.halfWidth]) {
          expect(d.geom.project(x.x - x.dirY * o, x.y + x.dirX * o, x.layer, u.s, 60).dist, `${d.id} ${u.s}`).toBeGreaterThan(rt.barrierGapM);
        }
        dump[d.id] = ts.map((u) => [u.dir, Math.round(u.s * 10), u.exits.map((x) => [Math.round(x.x * 10), Math.round(x.y * 10)])]);
      }
    }
    if (process.env['TURNS_DUMP']) writeFileSync(process.env['TURNS_DUMP'], JSON.stringify(dump));
  }, 60_000);
});

describe.skipIf(!has('mumbai'))('height by pose', () => {
  it('a vehicle on a layer-0 structure stands on its edge, not on the terrain', async () => {
    const graph = RoadGraph.fromPb(fromBinary(GraphSchema, await raw('mumbai', 'graph.pb')));
    const ter = new Terrain(fromBinary(ManifestSchema, await raw('mumbai', 'manifest.pb')), graph);
    let n = 0, off = 0;
    for (const e of graph.edges) {
      if (!e.bridge || e.z === null || e.length < 10) continue;
      for (let d = 5; d < e.length; d += 10) {
        if (e.layerAt(d / e.length) !== 0) continue;
        let i = 0;
        while (i < e.pointCount - 2 && e.cum[i + 1]! < d) i++;
        const f = (d - e.cum[i]!) / (e.cum[i + 1]! - e.cum[i]!), dx = e.pts[2 * i + 2]! - e.pts[2 * i]!, dy = e.pts[2 * i + 3]! - e.pts[2 * i + 1]!;
        n++;
        if (Math.abs(ter.vehicleZ(e.pts[2 * i]! + dx * f, e.pts[2 * i + 1]! + dy * f, Math.atan2(dy, dx), 0) - e.zAt(d)) > 0.3) off++;
      }
    }
    expect(n).toBeGreaterThan(100);
    expect(off / n).toBeLessThan(0.02);
  }, 30_000);
});
