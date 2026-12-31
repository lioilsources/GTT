import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { buildRoadChunk, buildRoads, type RoadChunk } from '../src/render/geometry';
import { dayPalette } from '../src/render/palette';
import type { PackSource } from '../src/world/citypack';
import { City } from '../src/world/model';

// Prompts/12 ch. 7: the roads of a chunk are drawn without walking the whole network, and come out
// the same as when the whole city is built at once.
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));

const same = (a: RoadChunk | undefined, b: RoadChunk): string => {
  for (const w of ['ground', 'bridge', 'tunnel'] as const) {
    const x = a?.[w], y = b[w];
    if ((x?.pos.length ?? 0) !== y.pos.length || (x?.idx.length ?? 0) !== y.idx.length) return `${w}: ${x?.pos.length ?? 0} / ${y.pos.length} positions`;
    for (let i = 0; i < y.pos.length; i++) if (x!.pos[i] !== y.pos[i]) return `${w}: position ${i}`;
    for (let i = 0; i < y.col.length; i++) if (x!.col[i] !== y.col[i]) return `${w}: colour ${i}`;
  }
  return '';
};

for (const [dir, id] of [['packs', 'nyc'], ['packs', 'prague'], ['packs', 'tokyo'], ['packs-arteries', 'prague']] as const) {
  const pack = join(root, 'build', dir, id);
  it.skipIf(!existsSync(join(pack, 'graph.pb')))(`${dir}/${id}: every chunk as in the whole city`, async () => {
    const source: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(pack, p))) };
    const city = await City.load(source);
    const all = buildRoads(city, tuning, dayPalette);
    const bad: string[] = [];
    let ms = 0, worst = 0;
    for (const [k, want] of all) {
      const t = performance.now();
      const got = buildRoadChunk(city, tuning, dayPalette, Math.floor(k / 65536) - 32768, (k % 65536) - 32768);
      const d = performance.now() - t;
      ms += d;
      worst = Math.max(worst, d);
      const e = same(got, want);
      if (e) bad.push(`${k} ${e}`);
    }
    if (process.env.ROAD_REPORT) console.log(id, all.size, 'chunks', (ms / all.size).toFixed(2), 'ms each, worst', worst.toFixed(1));
    expect(bad.slice(0, 5), `${bad.length} of ${all.size} chunks differ`).toEqual([]);
  }, 120_000);
}

describe('edgesIn', () => {
  it('is empty far from every road', async () => {
    const pack = join(root, 'build', 'packs', 'nyc');
    if (!existsSync(join(pack, 'graph.pb'))) return;
    const city = await City.load({ read: async (p) => new Uint8Array(readFileSync(join(pack, p))) });
    expect(city.graph.edgesIn(500, 500, city.chunkM)).toEqual([]);
  });
});
