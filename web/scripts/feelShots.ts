// Pictures of the city feeling for the olin.now gallery (specs/citylook.md).
// Usage: npx tsx scripts/feelShots.ts --out <dir> --url <preview or live> [--cities a,b] [--n 4] [--plan plan.json]
// Without --plan: candidates, n streets of the typical district by day, both directions, <city>_<k>.png.
// With --plan ({city: {x, y, h, camera?}} from candidates.json): <city>_<day|night|rain|fog>.png of the picked place.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { chromium } from 'playwright';

import { cityIdValues } from '../src/gen/ids';

const arg = (k: string, d = ''): string => {
  const i = process.argv.indexOf(`--${k}`);
  return i > 0 ? (process.argv[i + 1] ?? d) : d;
};
const out = arg('out'), url = arg('url'), n = Number(arg('n', '4'));
if (!out || !url) throw new Error('--out and --url are required');
const cities = arg('cities') ? arg('cities').split(',') : [...cityIdValues];
const looks = arg('looks', 'day,night').split(',');

type M = Record<string, any>; // eslint-disable-line @typescript-eslint/no-explicit-any
interface Place { x: number; y: number; h: number; camera?: string }
const plan: Record<string, Place> | null = arg('plan') ? JSON.parse(readFileSync(arg('plan'), 'utf8')) : null;

const DISTRICT: Record<string, string> = {
  nyc: 'West Village', prague: 'Staré Město', tokyo: 'Asakusa', moscow: 'Tverskoy', istanbul: 'Beyoğlu', rio: 'Copacabana', hongkong: 'Mong Kok',
  havana: 'Centro Habana', paris: 'Opéra', london: 'Soho', berlin: 'Prenzlauer Berg', rome: 'Trastevere', tehran: 'Bazaar', jakarta: 'Kota Tua',
  buenosaires: 'La Boca', mexicocity: 'Centro Histórico', bangkok: 'Yaowarat', mumbai: 'Girgaon', sydney: 'Surry Hills', miami: 'Flamingo / Lummus',
  cairo: 'Al-Gamaliya', seoul: 'Bukchon',
};

/** Candidates also look at these landmarks from a road 90-280 m away. */
const LANDMARKS: Record<string, string[]> = {
  nyc: ['flatiron', 'grand_central'], prague: ['national_theatre', 'bridge_tower'], tokyo: ['kaminarimon', 'tokyo_station', 'tokyo_tower'], moscow: ['st_basils', 'bolshoi'],
  istanbul: ['hagia_sophia', 'galata_tower'], rio: ['lapa_arches', 'municipal_theatre'], hongkong: ['clock_tower', 'old_supreme_court'], havana: ['capitolio', 'gran_teatro'],
  paris: ['arc_de_triomphe', 'opera_garnier'], london: ['big_ben', 'tower_bridge'], berlin: ['brandenburger_tor', 'berliner_dom'], rome: ['colosseo', 'vittoriano'],
  tehran: ['azadi_tower', 'shams_ol_emareh'], jakarta: ['monas', 'jakarta_history_museum'], buenosaires: ['obelisco_ba', 'teatro_colon'], mexicocity: ['angel_independencia', 'bellas_artes_mx'],
  bangkok: ['loha_prasat', 'giant_swing'], mumbai: ['csmt_mumbai', 'gateway_of_india'], sydney: ['sydney_harbour_bridge', 'queen_victoria_building'], miami: ['freedom_tower', 'tower_theater_miami'],
  cairo: ['khufu', 'khafre'], seoul: ['gwanghwamun_gate', 'sungnyemun'],
};

async function main(): Promise<void> {
  mkdirSync(out, { recursive: true });
  const listFile = join(out, 'candidates.json');
  const list: Record<string, Place[]> = existsSync(listFile) ? JSON.parse(readFileSync(listFile, 'utf8')) : {};
  const browser = await chromium.launch({ channel: 'chromium', args: ['--use-angle=metal'] });
  try {
    for (const city of cities) {
      const ctx = await browser.newContext({ viewport: { width: 540, height: 675 }, deviceScaleFactor: 2, locale: 'cs-CZ' });
      await ctx.addInitScript('window.__name = (f) => f;');
      const page = await ctx.newPage();
      page.on('pageerror', (e) => console.log(city, 'pageerror', e.message));
      const open = async (weather: string): Promise<void> => {
        await page.goto(`${url}?city=${city}&debug&nointro&solo&weather=${weather}`, { waitUntil: 'load' });
        await page.waitForFunction(() => {
          const m = (window as unknown as M).metro as M | undefined;
          return document.getElementById('loading')?.hidden === true && !!m && m.timing().firstFrameMs > 0;
        }, undefined, { timeout: 120_000 });
        await page.addStyleTag({ content: 'body > *:not(canvas):not(:has(canvas)), #hud, #overlay { visibility: hidden !important; }' });
      };
      const go = async (p: Place, ms: number): Promise<void> => {
        await page.evaluate(async (q) => {
          const m = (window as unknown as M).metro as M;
          await m.teleport(q.x, q.y, q.h);
          m.setCamera(q.camera ?? 'chase');
        }, p);
        await page.waitForTimeout(ms);
      };
      try {
        if (plan) {
          const p = plan[city];
          if (!p) continue;
          for (const look of looks) {
            await open(look === 'rain' || look === 'fog' ? look : 'clear');
            if (look === 'night') await page.evaluate(() => document.getElementById('btn-night')?.click());
            await go(p, 6000);
            await page.screenshot({ path: join(out, `${city}_${look}.png`) });
          }
        } else {
          await open('clear');
          const places = await page.evaluate(({ name, count, marks }) => {
            const m = (window as unknown as M).metro as M, d = m.city.districts.find((x: M) => x.name === name);
            const sights = marks.flatMap((id) => {
              const l = m.city.landmarks.items.find((i: M) => i.id === id);
              if (!l) return [];
              const lx = l.x / 10, ly = l.y / 10; // the pack has decimetres
              const found: { x: number; y: number; h: number; q: number }[] = [];
              for (const e of m.city.graph.edges) {
                if (!e.kept || e.tunnel || e.stairs || e.length < 30) continue;
                const p = e.pts, x = (p[0] + p[2]) / 2, y = (p[1] + p[3]) / 2, dist = Math.hypot(lx - x, ly - y);
                if (dist < 90 || dist > 280) continue;
                const to = Math.atan2(ly - y, lx - x), a = Math.atan2(p[3] - p[1], p[2] - p[0]);
                for (const h of [a, a + Math.PI]) {
                  const off = Math.abs(Math.atan2(Math.sin(h - to), Math.cos(h - to)));
                  if (off < 0.5) found.push({ x, y, h, q: off * 300 + Math.abs(dist - 150) - e.width * 2 });
                }
              }
              found.sort((u, v) => u.q - v.q);
              const pick: typeof found = [];
              for (const f of found) if (pick.length < 2 && pick.every((g) => Math.hypot(f.x - g.x, f.y - g.y) > 70)) pick.push(f);
              return pick.flatMap(({ x, y, h }) => [{ x, y, h, camera: 'chase' }, { x, y, h, camera: 'cockpit' }]);
            });
            if (!d) return sights;
            let cx = 0, cy = 0;
            const k = d.ring.length / 2;
            for (let i = 0; i < k; i++) { cx += d.ring[2 * i] / k; cy += d.ring[2 * i + 1] / k; }
            const c: { x: number; y: number; h: number; q: number }[] = [];
            for (const e of m.city.graph.edges) {
              if (!e.kept || e.bridge || e.tunnel || e.stairs || e.length < 60 || e.width > 27) continue;
              const p = e.pts, x = (p[0] + p[2]) / 2, y = (p[1] + p[3]) / 2;
              if (m.city.districtAt(x, y) === name) c.push({ x, y, h: Math.atan2(p[3] - p[1], p[2] - p[0]), q: Math.hypot(x - cx, y - cy) });
            }
            c.sort((a, b) => a.q - b.q);
            const r: typeof c = [];
            for (const a of c) if (r.length < count && r.every((b) => Math.hypot(a.x - b.x, a.y - b.y) > 90)) r.push(a);
            return [...sights, ...r.flatMap((a) => [{ x: a.x, y: a.y, h: a.h }, { x: a.x, y: a.y, h: a.h + Math.PI }])];
          }, { name: DISTRICT[city] ?? '', count: n, marks: LANDMARKS[city] ?? [] });
          list[city] = places;
          for (let k = 0; k < places.length; k++) {
            await go(places[k]!, k === 0 ? 6000 : 3000);
            await page.screenshot({ path: join(out, `${city}_${k}.png`) });
          }
          writeFileSync(listFile, JSON.stringify(list, null, 1));
        }
        console.log(city, 'ok');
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
