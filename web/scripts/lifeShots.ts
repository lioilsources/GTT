// Pictures of the street details and the life in the air (specs/citylook.md v6, v7): every city that has
// some, on a street where they are, from above and from the chase view.
// Usage: npm run build && npx tsx scripts/lifeShots.ts --out <dir> [--cities a,b] [--night]
import { spawn } from 'node:child_process';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { chromium } from 'playwright';

const webDir = join(dirname(fileURLToPath(import.meta.url)), '..');
const arg = (k: string, d = ''): string => {
  const i = process.argv.indexOf(`--${k}`);
  return i > 0 ? (process.argv[i + 1] ?? d) : d;
};
const out = arg('out', join(webDir, '..', 'run', 'life')), night = process.argv.includes('--night');
/** What to look for: [class list of the street, which number of its generator, below this share, sea or sand beside]. */
const PLACES: Record<string, { classes: number[]; n: number; share: number; shore?: boolean; water?: boolean }> = {
  nyc: { classes: [3, 4, 5, 6], n: 3, share: 0.35 },
  tokyo: { classes: [6], n: 0, share: 0.8 }, jakarta: { classes: [5, 6], n: 0, share: 0.7 }, bangkok: { classes: [4, 5], n: 0, share: 1 },
  mumbai: { classes: [5, 6], n: 0, share: 0.3 }, mexicocity: { classes: [6], n: 1, share: 0.55 }, hongkong: { classes: [4, 5], n: 0, share: 1 },
  paris: { classes: [4, 5], n: 0, share: 1 }, london: { classes: [5, 6], n: 2, share: 0.8 }, tehran: { classes: [3, 4], n: 0, share: 1 },
  rio: { classes: [3, 4, 5, 6], n: 0, share: 1, shore: true }, havana: { classes: [3, 4, 5], n: 0, share: 1, water: true },
  sydney: { classes: [5, 6, 4], n: 0, share: 1, water: true }, istanbul: { classes: [4, 5, 6], n: 0, share: 1, water: true },
  cairo: { classes: [5, 6], n: 0, share: 1 }, buenosaires: { classes: [6], n: 0, share: 1 },
};
const cities = arg('cities') ? arg('cities').split(',') : Object.keys(PLACES);
const W = 560, H = 420, tag = night ? '_night' : '';
type M = Record<string, any>; // eslint-disable-line @typescript-eslint/no-explicit-any

async function main(): Promise<void> {
  mkdirSync(out, { recursive: true });
  const url = 'http://localhost:4197/';
  const srv = spawn('npx', ['vite', 'preview', '--port', '4197', '--strictPort'], { cwd: webDir, stdio: 'ignore' });
  for (let i = 0; i < 60; i++) {
    if (await fetch(url).then((r) => r.ok, () => false)) break;
    await new Promise((r) => setTimeout(r, 500));
  }
  const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  try {
    for (const city of cities) {
      const ctx = await browser.newContext({ viewport: { width: W, height: H }, locale: 'cs-CZ' });
      await ctx.addInitScript('window.__name = (f) => f;');
      const page = await ctx.newPage();
      page.on('pageerror', (e) => console.log(city, 'pageerror', e.message));
      await page.goto(`${url}?city=${city}&debug&nointro&solo&weather=clear`, { waitUntil: 'load' });
      await page.waitForFunction(() => {
        const m = (window as unknown as M).metro as M | undefined;
        return document.getElementById('loading')?.hidden === true && !!m && m.timing().firstFrameMs > 0;
      }, undefined, { timeout: 90_000 });
      await page.addStyleTag({ content: 'body > *:not(canvas):not(:has(canvas)), #hud { visibility: hidden !important; }' });
      await page.evaluate(() => { ((window as unknown as M).metro as M).quality.forced = 2; });
      if (night) await page.evaluate(() => document.getElementById('btn-night')?.click());
      const at = await page.evaluate(async (w) => {
        const m = (window as unknown as M).metro as M, car = m.drive.car, x0 = car.x, y0 = car.y;
        const list = m.city.graph.edges.filter((e: M) => e.kept && !e.bridge && !e.tunnel && !e.artery && e.layerFrom === 0 && e.layerTo === 0 && e.length > 110 && w.classes.includes(e.roadClass))
          .map((e: M) => ({ e, d: Math.hypot(e.pts[0] - x0, e.pts[1] - y0) })).sort((a: M, b: M) => a.d - b.d);
        const point = (e: M, s: number): { x: number; y: number; dx: number; dy: number } => {
          let left = s;
          for (let i = 0; i + 3 < e.pts.length; i += 2) {
            const ex = e.pts[i + 2] - e.pts[i], ey = e.pts[i + 3] - e.pts[i + 1], l = Math.hypot(ex, ey);
            if (left <= l || i + 5 > e.pts.length) return { x: e.pts[i] + (ex * left) / l, y: e.pts[i + 1] + (ey * left) / l, dx: ex / l, dy: ey / l };
            left -= l;
          }
          return { x: e.pts[0], y: e.pts[1], dx: 1, dy: 0 };
        };
        let tries = 0;
        for (const { e } of list as M[]) {
          let s = (Math.imul(Math.round(e.pts[0] * 10), 73856093) ^ Math.imul(Math.round(e.pts[1] * 10), 19349663)) >>> 0, u = 0;
          for (let i = 0; i <= w.n; i++) u = (s = (Math.imul(s, 1664525) + 1013904223) >>> 0) / 4294967296;
          if (u >= w.share) continue;
          const p = point(e, e.length / 2 - 24), q = point(e, e.length / 2);
          if (w.shore || w.water) {
            // Chunks by the water have to be loaded before the class of the water is known.
            if (tries++ > 400) break;
            if (Math.hypot(car.x - q.x, car.y - q.y) > 300) await m.teleport(q.x, q.y, Math.atan2(q.dy, q.dx));
            const hit = [1, -1].some((d) => {
              const x = q.x - q.dy * d * (e.width / 2 + 6), y = q.y + q.dx * d * (e.width / 2 + 6);
              return m.drive.nature.waterAt(x, y)?.cls === 1 || (w.shore && m.drive.nature.greenAt(x, y)?.cls === 6);
            });
            if (!hit) continue;
          }
          m.shotAt = [p.x, p.y, Math.atan2(p.dy, p.dx)];
          await m.teleport(...m.shotAt);
          return e.name || 'street';
        }
        return null;
      }, PLACES[city]!);
      for (const v of ['topdown', 'chase']) {
        await page.evaluate((c) => ((window as unknown as M).metro as M).setCamera(c), v);
        await page.waitForTimeout(4000);
        // The car drives by itself: back to the place just before the picture.
        await page.evaluate(() => { const m = (window as unknown as M).metro as M; return m.shotAt ? m.teleport(...m.shotAt) : null; });
        await page.waitForTimeout(v === 'chase' ? 900 : 500);
        await page.screenshot({ path: join(out, `${city}_${v}${tag}.png`) });
      }
      const st = await page.evaluate(() => ((window as unknown as M).metro as M).view.life.stats);
      console.log(city, at, JSON.stringify(st));
      await ctx.close();
    }
    const page = await browser.newPage({ viewport: { width: 4 * W + 40, height: 800 } });
    const cells = cities.flatMap((c) => ['topdown', 'chase'].map((v) => `<figure><img src="data:image/png;base64,${readFileSync(join(out, `${c}_${v}${tag}.png`)).toString('base64')}"><figcaption>${c}</figcaption></figure>`));
    await page.setContent(`<style>body{margin:8px;display:grid;align-content:start;grid-template-columns:repeat(4,${W}px);gap:8px;background:#222;font:600 18px sans-serif;color:#fff}figure{margin:0}img{width:${W}px;display:block}</style>${cells.join('')}`);
    writeFileSync(join(out, `board${tag}.png`), await page.screenshot({ fullPage: true }));
  } finally {
    await browser.close();
    srv.kill();
  }
}

void main();
