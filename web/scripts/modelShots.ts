// Pictures of the 3-D landmark models in the game for the olin.now gallery, and their numbers.
// Usage: npx tsx scripts/modelShots.ts --out <dir> --url <preview or live> [--cities a,b] [--only id,id] [--az -35,35] [--pitch 30] [--zoom 1] [--inside]
// --inside leaves the car at the model (large sites far from a street, else drawn as their simple far shape).
// Writes <city>_<landmark>_<k>.png (k = index of the azimuth, degrees from the lit side) and models_<city>.json.
import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { chromium } from 'playwright';

import { cityIdValues } from '../src/gen/ids';

const arg = (k: string, d = ''): string => {
  const i = process.argv.indexOf(`--${k}`);
  return i > 0 ? (process.argv[i + 1] ?? d) : d;
};
const out = arg('out'), url = arg('url');
if (!out || !url) throw new Error('--out and --url are required');
const cities = arg('cities') ? arg('cities').split(',') : [...cityIdValues];
const only = arg('only') ? arg('only').split(',') : null;
const azimuths = arg('az', '-35,35').split(',').map(Number), pitch = Number(arg('pitch', '30')), zoom = Number(arg('zoom', '1'));

type M = Record<string, any>; // eslint-disable-line @typescript-eslint/no-explicit-any

async function main(): Promise<void> {
  mkdirSync(out, { recursive: true });
  const browser = await chromium.launch({ channel: 'chromium', args: ['--use-angle=metal'] });
  try {
    for (const city of cities) {
      const ctx = await browser.newContext({ viewport: { width: 540, height: 540 }, deviceScaleFactor: 2, locale: 'cs-CZ' });
      await ctx.addInitScript('window.__name = (f) => f;');
      const page = await ctx.newPage();
      page.on('pageerror', (e) => console.log(city, 'pageerror', e.message));
      try {
        await page.goto(`${url}?city=${city}&debug&nointro&solo&weather=clear`, { waitUntil: 'load' });
        await page.waitForFunction(() => {
          const m = (window as unknown as M).metro as M | undefined;
          return document.getElementById('loading')?.hidden === true && !!m && m.timing().firstFrameMs > 0;
        }, undefined, { timeout: 120_000 });
        await page.addStyleTag({ content: 'body > *:not(canvas):not(:has(canvas)), #hud, #overlay { visibility: hidden !important; }' });
        const list = await page.evaluate(() => {
          const m = (window as unknown as M).metro as M, v = m.view;
          m.setCamera('chase');
          // The orbit camera replaces the chase pose of the frame; the car is hidden.
          const orig = v.updateChase.bind(v);
          v.updateChase = (): void => {
            orig();
            const o = (window as unknown as M).__orbit;
            if (!o) return;
            for (const c of v.riso ? [v.camera, v.topCamera] : [v.camera]) {
              c.fov = o.fov;
              c.position.set(o.eye[0], o.eye[2], o.eye[1]);
              const t = c.position.clone();
              t.set(o.at[0], o.at[2], o.at[1]);
              c.setTarget(t);
            }
            v.pose = { eye: { x: o.eye[0], y: o.eye[1], z: o.eye[2] }, target: { x: o.at[0], y: o.at[1], z: o.at[2] } };
            // No see-through hole for the car, and the air as from 150 m away at most.
            v.fade.on = false;
            v.haze.eye = [o.near[0], o.near[2], o.near[1]];
            v.carRoot.setEnabled(false);
          };
          return m.city.models.map((d: M) => {
            let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity, z1 = 0, base = Infinity;
            for (const p of d.parts) {
              base = Math.min(base, p.baseZ);
              for (let i = 0; i < p.pos.length; i += 3) {
                x0 = Math.min(x0, p.pos[i]); x1 = Math.max(x1, p.pos[i]);
                y0 = Math.min(y0, p.pos[i + 1]); y1 = Math.max(y1, p.pos[i + 1]);
                z1 = Math.max(z1, p.pos[i + 2]);
              }
            }
            const l = m.city.landmarks.items.find((i: M) => i.id === d.landmarkId);
            return { id: d.landmarkId, name: l?.name ?? d.landmarkId, parts: d.parts.length, tris: d.tris, heightM: z1, sizeX: x1 - x0, sizeY: y1 - y0, cx: (x0 + x1) / 2, cy: (y0 + y1) / 2, base };
          });
        }) as { id: string; cx: number; cy: number; heightM: number; sizeX: number; sizeY: number }[];
        writeFileSync(join(out, `models_${city}.json`), JSON.stringify(list, null, 1));
        for (const d of list) {
          if (only && !only.includes(d.id)) continue;
          for (let k = 0; k < azimuths.length; k++) {
            await page.evaluate(async ({ id, az, pitchDeg, zoom, inside, first }) => {
              const w = window as unknown as M, m = w.metro as M, v = m.view;
              const d = m.city.models.find((i: M) => i.landmarkId === id);
              if (first) {
                w.__orbit = null;
                // The car waits on the nearest street outside the model, so it never stands on its roof.
                let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
                for (const p of d.parts) for (let i = 0; i < p.pos.length; i += 3) {
                  x0 = Math.min(x0, p.pos[i]); x1 = Math.max(x1, p.pos[i]);
                  y0 = Math.min(y0, p.pos[i + 1]); y1 = Math.max(y1, p.pos[i + 1]);
                }
                let at = [d.parts[0].ax, d.parts[0].ay, 0], bd = inside ? 0 : 400;
                for (const e of m.city.graph.edges) {
                  if (!e.kept || e.tunnel || e.stairs) continue;
                  for (let i = 0; i + 3 < e.pts.length; i += 2) {
                    const x = (e.pts[i] + e.pts[i + 2]) / 2, y = (e.pts[i + 1] + e.pts[i + 3]) / 2;
                    const q = Math.hypot(Math.max(x0 - x, 0, x - x1), Math.max(y0 - y, 0, y - y1));
                    if (q > 8 && q < bd) { bd = q; at = [x, y, Math.atan2(e.pts[i + 3] - e.pts[i + 1], e.pts[i + 2] - e.pts[i])]; }
                  }
                }
                await m.teleport(at[0], at[1], at[2]);
                await new Promise((r) => setTimeout(r, 1800));
              }
              // Heights as drawn (world/camera.ts extrusionScale and displayHeight): towers are compressed.
              const ex = m.tuning.extrusion, H = 1 / ex.k;
              const scale = (z: number): number => H * (1 - 1 / Math.min(1 + ex.k * (z <= ex.kneeM ? z : ex.kneeM + (z - ex.kneeM) ** ex.exp), ex.maxScale));
              const pts: number[][] = [];
              for (const p of d.parts) for (let i = 0; i < p.pos.length; i += 3) if (Math.hypot(p.pos[i] - p.ax, p.pos[i + 1] - p.ay) < 600) pts.push([p.pos[i], p.pos[i + 1], p.baseZ + scale(Math.max(0, p.pos[i + 2]))]);
              const lo = [0, 1, 2].map((a) => Math.min(...pts.map((q) => q[a]!))), hi = [0, 1, 2].map((a) => Math.max(...pts.map((q) => q[a]!)));
              const at = [0, 1, 2].map((a) => (lo[a]! + hi[a]!) / 2);
              const pal = v.palette;
              const a = Math.atan2(pal.sunY, pal.sunX) + (az * Math.PI) / 180, e = (pitchDeg * Math.PI) / 180;
              const dir = [Math.cos(a) * Math.cos(e), Math.sin(a) * Math.cos(e), Math.sin(e)];
              // The smallest distance at which every vertex is inside 88 % of the picture.
              const fov = 0.6, tan = Math.tan(fov / 2) * 0.88;
              const right = [-Math.sin(a), Math.cos(a), 0], up = [-Math.cos(a) * Math.sin(e), -Math.sin(a) * Math.sin(e), Math.cos(e)];
              const dot = (p: number[], q: number[]): number => p[0]! * q[0]! + p[1]! * q[1]! + p[2]! * q[2]!;
              let dist = 0;
              for (const q of pts) {
                const r = [q[0]! - at[0]!, q[1]! - at[1]!, q[2]! - at[2]!];
                dist = Math.max(dist, dot(r, dir) + Math.max(Math.abs(dot(r, right)), Math.abs(dot(r, up))) / tan);
              }
              dist = Math.max(dist * zoom, 12);
              w.__orbit = { eye: at.map((c, i) => c + dir[i]! * dist), near: at.map((c, i) => c + dir[i]! * Math.min(dist, 150)), at, fov };
            }, { id: d.id, az: azimuths[k]!, pitchDeg: pitch, zoom, inside: process.argv.includes('--inside'), first: k === 0 });
            await page.waitForTimeout(700);
            await page.screenshot({ path: join(out, `${city}_${d.id}_${k}.png`) });
          }
        }
        console.log(city, 'ok', list.length);
      } catch (e) {
        console.log(city, 'FAILED', (e as Error).message.split('\n')[0]);
      }
      await ctx.close();
    }
  } finally {
    await browser.close();
  }
}

void main();
