// Comparison board of the city look (specs/citylook.md, plan 11 ch. 10).
// Usage: npm run build && npx tsx scripts/lookBoard.ts --out <dir> [--cities a,b] [--views topdown,chase]
//        [--url <preview>] [--off] [--night] [--weather rain|fog] [--district]
// Every city at its start in the same views (?debug, HUD hidden), one PNG each plus board_<view>.png
// with all of them. --off adds ?look=0: the picture without the city look, for before and after.
import { spawn, type ChildProcess } from 'node:child_process';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { chromium } from 'playwright';

import { cityIdValues } from '../src/gen/ids';

const webDir = join(dirname(fileURLToPath(import.meta.url)), '..');
const arg = (k: string, d = ''): string => {
  const i = process.argv.indexOf(`--${k}`);
  return i > 0 ? (process.argv[i + 1] ?? d) : d;
};
const out = arg('out', join(webDir, '..', 'run', 'look'));
const cities = arg('cities') ? arg('cities').split(',') : [...cityIdValues];
const views = arg('views', 'topdown,chase').split(',');
const flags = `${process.argv.includes('--off') ? '&look=0' : ''}${arg('weather') ? `&weather=${arg('weather')}` : '&weather=clear'}`;
const night = process.argv.includes('--night');
const tag = `${process.argv.includes('--off') ? '_off' : ''}${night ? '_night' : ''}${arg('weather') ? `_${arg('weather')}` : ''}`;
const W = 400, H = 300;

const DISTRICT: Record<string, string> = {
  nyc: 'West Village', prague: 'Staré Město', tokyo: 'Asakusa', moscow: 'Tverskoy', istanbul: 'Beyoğlu', rio: 'Copacabana', hongkong: 'Mong Kok',
  havana: 'Centro Habana', paris: 'Opéra', london: 'Soho', berlin: 'Prenzlauer Berg', rome: 'Trastevere', tehran: 'Bazaar', jakarta: 'Kota Tua',
  buenosaires: 'La Boca', mexicocity: 'Centro Histórico', bangkok: 'Yaowarat', mumbai: 'Girgaon', sydney: 'Surry Hills', miami: 'Flamingo / Lummus',
  cairo: 'Al-Gamaliya', seoul: 'Bukchon',
};

type M = Record<string, any>; // eslint-disable-line @typescript-eslint/no-explicit-any

async function main(): Promise<void> {
  mkdirSync(out, { recursive: true });
  let url = arg('url'), srv: ChildProcess | null = null;
  if (!url) {
    url = 'http://localhost:4198/';
    srv = spawn('npx', ['vite', 'preview', '--port', '4198', '--strictPort'], { cwd: webDir, stdio: 'ignore' });
    for (let i = 0; i < 60; i++) {
      if (await fetch(url).then((r) => r.ok, () => false)) break;
      await new Promise((r) => setTimeout(r, 500));
    }
  }
  const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  try {
    for (const city of cities) {
      const ctx = await browser.newContext({ viewport: { width: W, height: H }, locale: 'cs-CZ' });
      await ctx.addInitScript('window.__name = (f) => f;');
      const page = await ctx.newPage();
      page.on('pageerror', (e) => console.log(city, 'pageerror', e.message));
      page.on('console', (m) => { if (m.type() === 'error' && /shader|compile|effect/i.test(m.text())) console.log(city, m.text().slice(0, 400)); });
      await page.goto(`${url}?city=${city}&debug&nointro&solo${flags}`, { waitUntil: 'load' });
      await page.waitForFunction(() => {
        const m = (window as unknown as M).metro as M | undefined;
        return document.getElementById('loading')?.hidden === true && !!m && m.timing().firstFrameMs > 0;
      }, undefined, { timeout: 90_000 });
      await page.addStyleTag({ content: 'body > *:not(canvas):not(:has(canvas)), #hud { visibility: hidden !important; }' });
      // Full quality: the software renderer of the script would drop the level (specs/quality.md).
      await page.evaluate(() => { ((window as unknown as M).metro as M).quality.forced = 2; });
      if (night) await page.evaluate(() => document.getElementById('btn-night')?.click());
      // --district: a street in the middle of the city's typical district instead of the start.
      if (process.argv.includes('--district')) {
        const at = await page.evaluate((name) => {
          const m = (window as unknown as M).metro as M, d = m.city.districts.find((x: M) => x.name === name);
          if (!d) return null;
          let cx = 0, cy = 0;
          const n = d.ring.length / 2;
          for (let i = 0; i < n; i++) { cx += d.ring[2 * i] / n; cy += d.ring[2 * i + 1] / n; }
          let best: M | null = null, bd = Infinity;
          for (const e of m.city.graph.edges) {
            if (!e.kept || e.bridge || e.tunnel || e.length < 60 || e.width > 27) continue;
            const x = e.pts[0], y = e.pts[1], q = Math.hypot(x - cx, y - cy);
            if (q < bd && m.city.districtAt(x, y) === name) { bd = q; best = e; }
          }
          if (!best) return null;
          const p = best.pts;
          return m.teleport((p[0] + p[2]) / 2, (p[1] + p[3]) / 2, Math.atan2(p[3] - p[1], p[2] - p[0])).then(() => name);
        }, DISTRICT[city] ?? '');
        if (!at) console.log(city, 'no street in', DISTRICT[city]);
        await page.waitForTimeout(4000);
      }
      for (const v of views) {
        await page.evaluate((m) => ((window as unknown as M).metro as M).setCamera(m), v);
        await page.waitForTimeout(3500);
        await page.screenshot({ path: join(out, `${city}_${v}${tag}.png`) });
      }
      console.log(city, 'ok');
      await ctx.close();
    }
    const page = await browser.newPage({ viewport: { width: 4 * W + 40, height: 800 } });
    for (const v of views) {
      const cells = cities.map((c) => `<figure><img src="data:image/png;base64,${readFileSync(join(out, `${c}_${v}${tag}.png`)).toString('base64')}"><figcaption>${c}</figcaption></figure>`);
      await page.setContent(`<style>body{margin:8px;display:grid;align-content:start;grid-template-columns:repeat(4,${W}px);gap:8px;background:#222;font:600 18px sans-serif;color:#fff}figure{margin:0}img{width:${W}px;display:block}</style>${cells.join('')}`);
      writeFileSync(join(out, `board_${v}${tag}.png`), await page.screenshot({ fullPage: true }));
    }
  } finally {
    await browser.close();
    srv?.kill();
  }
}

void main();
