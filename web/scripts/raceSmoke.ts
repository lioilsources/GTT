// Spolu race smoke test (specs/raceworld.md v2 "Závod Spolu", specs/coop.md v8, M28-R4).
// Usage: VITE_COOP_SERVER=http://127.0.0.1:18091 npm run build && npm run preview &
//        npm run smoke:race -- --url http://localhost:4173/ [--city nyc] [--track 0] [--derby] [--shots <dir>]
// The page must be a build with VITE_COOP_SERVER pointing at a local server/coop (protocol 6, with
// COOP_ORIGINS=localhost:*). Two browser contexts open the same city: A announces a race (debug: on the
// grid), B gets the offer card, joins with Jedu and is put next to the grid; both stand, the lights go
// out, the bench autopilot (?racepilot) drives both cars over all laps and both browsers must end
// with the same order of the same entries (RaceEnd). Numbers go to stdout as JSON; exit 1 on failure.
import { chromium, type Browser, type BrowserContext, type Page } from 'playwright';

const arg = (k: string, d?: string): string | undefined => {
  const i = process.argv.indexOf(`--${k}`);
  return i > 0 ? process.argv[i + 1] : d;
};
const base = arg('url', 'http://localhost:4173/')!;
const city = arg('city', 'nyc')!;
const track = Number(arg('track', '0'));
const derby = process.argv.includes('--derby');
const shots = arg('shots');

type M = Record<string, any>; // eslint-disable-line @typescript-eslint/no-explicit-any
class StepError extends Error {}
const check = (ok: boolean, msg: string): void => {
  if (!ok) throw new StepError(msg);
};
const sleep = (ms: number): Promise<void> => new Promise((r) => setTimeout(r, ms));

interface W {
  name: string;
  page: Page;
  ctx: BrowserContext;
  errors: string[];
}

async function open(browser: Browser, name: string): Promise<W> {
  const ctx = await browser.newContext({ viewport: { width: 412, height: 915 }, deviceScaleFactor: 1, isMobile: true, hasTouch: true, locale: 'cs-CZ' });
  await ctx.addInitScript('window.__name = (f) => f;');
  const page = await ctx.newPage();
  const errors: string[] = [];
  page.on('console', (m) => {
    if (m.type() === 'error' && !/WebSocket connection to|net::ERR_|Failed to load resource/.test(m.text())) errors.push(`${name} console: ${m.text()}`);
  });
  page.on('pageerror', (e) => errors.push(`${name} pageerror: ${e.message}`));
  await page.goto(`${base}?city=${city}&debug&nointro&racepilot`, { waitUntil: 'load' });
  await page.waitForFunction(() => {
    const m = (window as unknown as M).metro as M | undefined;
    return document.getElementById('loading')?.hidden === true && !!m && m.timing().firstFrameMs > 0;
  }, undefined, { timeout: 90_000 });
  await page.waitForFunction(() => ((window as unknown as M).metro as M).coop.client?.state === 'joined', undefined, { timeout: 30_000 });
  return { name, page, ctx, errors };
}

const until = async (w: W, fn: () => boolean, what: string, ms = 15_000): Promise<void> => {
  try {
    await w.page.waitForFunction(fn, undefined, { timeout: ms });
  } catch {
    throw new StepError(`${w.name}: timeout: ${what}`);
  }
};
const shot = async (w: W, n: string): Promise<void> => {
  if (shots) await w.page.screenshot({ path: `${shots}/race_${w.name}_${n}.png` });
};
const raceState = (w: W): Promise<M> => w.page.evaluate(() => {
  const r = ((window as unknown as M).metro as M).race as M;
  const s = r.session as M | null;
  return {
    phase: s ? s.state.phase : 'none', entries: s ? (s.state.entries as M[]).map((e) => `${e.id}:${e.grid}`) : [],
    me: s ? s.host.me : '', over: s ? s.over : null, result: r.lastResult,
  };
});

async function main(): Promise<void> {
  const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const out: Record<string, unknown> = { city, track, derby };
  let ok = true;
  const t0 = Date.now();
  try {
    const a = await open(browser, 'a'), b = await open(browser, 'b');
    out['protocol'] = await a.page.evaluate(() => ((window as unknown as M).metro as M).coop.client.serverProtocol);
    check(out['protocol'] as number >= 6, `server protocol ${String(out['protocol'])} < 6`);
    // 1. A announces through the server (debug: straight onto the grid)
    const announced = await a.page.evaluate(([k, d]) => ((window as unknown as M).metro as M).race.announce(k, d, { debug: true }) as boolean, [track, derby] as const);
    check(announced, 'A cannot announce');
    await until(a, () => (((window as unknown as M).metro as M).race.session?.host.id ?? 0) > 0, 'RaceOpen for the own race');
    // 2. B: the offer card, Jedu, the field names B
    await until(b, () => !!document.querySelector('.race-offer .race-go'), 'offer card');
    await shot(b, 'offer');
    out['offer_after_s'] = Math.round((Date.now() - t0) / 1000);
    await b.page.click('.race-offer .race-go');
    await until(b, () => !!((window as unknown as M).metro as M).race.session, 'B joined (field with B)');
    // Put B next to the grid (debug teleport), then it settles and asks for a slot.
    await sleep(tuningCut(await b.page.evaluate(() => ((window as unknown as M).metro as M).tuning.travel.cutS as number)));
    await b.page.evaluate(async () => {
      const m = (window as unknown as M).metro as M;
      const g = (m.race.session.track.grid as M[])[1]!;
      await m.teleport(g.x, g.y, g.heading);
    });
    for (const w of [a, b]) await until(w, () => ((window as unknown as M).metro as M).race.session?.me?.grid >= 0, 'grid slot', 60_000);
    out['grid'] = { a: await raceState(a), b: await raceState(b) };
    await shot(a, 'grid');
    // 3. the lights, the run with the autopilot (T0 = announce + offer_s + gather_s)
    for (const w of [a, b]) await until(w, () => ((window as unknown as M).metro as M).race.session?.state.phase === 'run', 'run', 150_000);
    out['run_after_s'] = Math.round((Date.now() - t0) / 1000);
    await sleep(8000);
    await shot(a, 'run');
    await shot(b, 'run');
    // 4. the end (RaceEnd) in both, the same order
    for (const w of [a, b]) await until(w, () => ((window as unknown as M).metro as M).race.lastResult !== null, 'results', 900_000);
    const ra = (await raceState(a))['result'] as string[], rb = (await raceState(b))['result'] as string[];
    out['order_a'] = ra;
    out['order_b'] = rb;
    out['end_after_s'] = Math.round((Date.now() - t0) / 1000);
    await shot(a, 'results');
    await shot(b, 'results');
    check(ra.length >= 2 && JSON.stringify(ra) === JSON.stringify(rb), 'different order in A and B');
    out['errors'] = [...a.errors, ...b.errors];
    check(a.errors.length + b.errors.length === 0, [...a.errors, ...b.errors].join('\n'));
  } catch (e) {
    ok = false;
    out['failed'] = String(e instanceof StepError ? e.message : e);
  } finally {
    await browser.close();
  }
  console.log(JSON.stringify(out, null, 2));
  process.exit(ok ? 0 : 1);
}

/** The staging cut may run when B joins far from the start: wait it out (+ a little). */
function tuningCut(cutS: number): number {
  return cutS * 1000 + 500;
}

void main();
