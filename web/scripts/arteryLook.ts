// Pictures and frame times of the fast roads (M30 V0) on the prototype packs of `citypack -arteries`.
// Usage: npx tsx scripts/arteryLook.ts --out <dir> [--cities prague,tokyo] [--url <vite dev>]
// The packs must be linked as public/shared/packs/<city>/ (docs/citypack.md "Tepny").
import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { chromium } from 'playwright';

const arg = (k: string, d = ''): string => {
  const i = process.argv.indexOf(`--${k}`);
  return i > 0 ? (process.argv[i + 1] ?? d) : d;
};
const out = arg('out', '../run/artery'), url = arg('url', 'http://localhost:5179/');
type M = Record<string, any>; // eslint-disable-line @typescript-eslint/no-explicit-any

/** lat, lon and wanted heading (degrees, 0 = north) of every shot. */
const SHOTS: Record<string, { id: string; at: [number, number]; deg: number }[]> = {
  prague: [
    { id: 'jizni_spojka', at: [50.0331, 14.4388], deg: 90 }, { id: 'barrandovsky_most', at: [50.0410, 14.4070], deg: 180 },
    { id: 'kbelska', at: [50.1150, 14.5250], deg: 135 }, { id: 'blanka', at: [50.1050, 14.4220], deg: 45 }, { id: 'liberecka', at: [50.1240, 14.4760], deg: 45 },
  ],
  tokyo: [
    { id: 'c1', at: [35.6532, 139.7560], deg: 90 }, { id: 'c2_arakawa', at: [35.7214, 139.8432], deg: 160 },
    { id: 'wangan', at: [35.6350, 139.8050], deg: 60 }, { id: 'ikebukuro', at: [35.7200, 139.7150], deg: 330 },
  ],
};

async function main(): Promise<void> {
  mkdirSync(out, { recursive: true });
  const browser = await chromium.launch({ args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist'] });
  const rows: unknown[] = [];
  try {
    for (const city of arg('cities', 'prague,tokyo').split(',')) {
      const page = await (await browser.newContext({ viewport: { width: 412, height: 915 }, locale: 'cs-CZ' })).newPage();
      await page.addInitScript('window.__name = (f) => f;');
      page.on('pageerror', (e) => console.log(city, 'pageerror', e.message));
      await page.goto(`${url}?city=${city}&debug&nointro&solo&weather=clear`, { waitUntil: 'load' });
      await page.waitForFunction(() => {
        const m = (window as unknown as M).metro as M | undefined;
        return document.getElementById('loading')?.hidden === true && !!m && m.timing().firstFrameMs > 0;
      }, undefined, { timeout: 90_000 });
      console.log(JSON.stringify({ city, timing: await page.evaluate(() => ((window as unknown as M).metro as M).timing()) }));
      for (const s of SHOTS[city] ?? []) {
        const ok = await page.evaluate(async (q) => {
          const m = (window as unknown as M).metro as M, o = m.city.manifest, k = Math.PI / 180, R = 6371008.8;
          const x = (q.at[1]! - o.originLon) * k * R * Math.cos(o.originLat * k), y = (q.at[0]! - o.originLat) * k * R;
          const want = Math.PI / 2 - q.deg * k;
          let best: M | null = null, bs = Infinity, bh = 0;
          for (const h of m.city.graph.near(x, y, 400)) {
            if (!h.edge.artery || h.edge.length < 40) continue;
            for (const sg of h.edge.oneway === 0 ? [1, -1] : [h.edge.oneway]) {
              const a = Math.atan2(h.dirY * sg, h.dirX * sg), d = Math.abs(Math.atan2(Math.sin(a - want), Math.cos(a - want)));
              if (d > 1) continue;
              const c = h.dist + d * 60;
              if (c < bs) { bs = c; best = h; bh = a; }
            }
          }
          if (!best) return null;
          m.setCamera('chase');
          m.drive.spawn(best.x, best.y, bh, best.edge.index);
          m.view.carChanged();
          m.view.rig.snap(best.x, best.y, bh, m.tuning);
          return `${best.edge.name} ${best.edge.tunnel ? 'tunnel' : best.edge.bridge ? 'bridge' : 'ground'}`;
        }, s);
        await page.waitForTimeout(4000);
        // Boost for 6 s, then the picture at speed.
        await page.keyboard.down('ArrowUp');
        const ft = await page.evaluate(() => new Promise<{ p50: number; p99: number; max: number; kmh: number }>((res) => {
          const m = (window as unknown as M).metro as M, dt: number[] = [];
          let last = performance.now(), top = 0;
          const t0 = last;
          const f = (): void => {
            const n = performance.now();
            dt.push(n - last);
            last = n;
            top = Math.max(top, m.drive.car.speed * 3.6);
            if (n - t0 < 6000) requestAnimationFrame(f);
            else {
              dt.sort((a, b) => a - b);
              res({ p50: dt[dt.length >> 1]!, p99: dt[Math.floor(dt.length * 0.99)]!, max: dt[dt.length - 1]!, kmh: Math.round(top) });
            }
          };
          requestAnimationFrame(f);
        }));
        await page.screenshot({ path: join(out, `${city}_${s.id}.png`) });
        await page.keyboard.up('ArrowUp');
        const row = { city, shot: s.id, road: ok, ...ft };
        rows.push(row);
        console.log(JSON.stringify(row));
      }
      await page.context().close();
    }
  } finally {
    await browser.close();
  }
  writeFileSync(join(out, 'frames.json'), JSON.stringify(rows, null, 1));
}

void main();
