// Size, load time and memory of a city pack in Node (M30 budget, Prompts/12 ch. 7).
// Usage: npx tsx --expose-gc scripts/packLoad.ts <pack dir> [<pack dir> …]
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';

import { City } from '../src/world/model';

const size = (dir: string): number =>
  readdirSync(dir, { withFileTypes: true }).reduce((s, e) => s + (e.isDirectory() ? size(join(dir, e.name)) : statSync(join(dir, e.name)).size), 0);
const mb = (b: number): number => Math.round(b / 1e4) / 100;
const gc = (globalThis as { gc?: () => void }).gc;

for (const dir of process.argv.slice(2)) {
  const source = { read: async (p: string) => new Uint8Array(readFileSync(join(dir, p))) };
  await City.load(source); // warm up
  await new Promise((r) => setTimeout(r, 50));
  gc?.();
  const m0 = process.memoryUsage();
  const city = await City.load(source);
  await new Promise((r) => setTimeout(r, 50));
  gc?.();
  const m1 = process.memoryUsage();
  const ms: number[] = [];
  for (let i = 0; i < 7; i++) {
    const t = performance.now();
    await City.load(source);
    ms.push(performance.now() - t);
  }
  ms.sort((a, b) => a - b);
  const chunks = city.manifest.chunks.map((c) => c.bytes);
  console.log(JSON.stringify({
    pack: dir.split('/').slice(-2).join('/'), mb: mb(size(dir)), chunksMb: mb(size(join(dir, 'chunks'))), lodMb: mb(size(join(dir, 'lod'))),
    graphMb: mb(statSync(join(dir, 'graph.pb')).size), chunks: chunks.length, maxChunkKb: Math.round(Math.max(...chunks) / 1024),
    nodes: city.graph.nodeEdges.length, edges: city.graph.edges.length, arteryKm: Math.round(city.graph.edges.reduce((s, e) => s + (e.artery ? e.length : 0), 0) / 1000),
    loadMs: Math.round(ms[3]!), memMb: mb(m1.heapUsed + m1.arrayBuffers - m0.heapUsed - m0.arrayBuffers),
  }));
}
