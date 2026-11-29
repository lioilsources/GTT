// Spolu smoke test (specs/coop.md v2, plan 07 kap. 7 a 10, M8-S1).
// Usage: VITE_COOP_SERVER=http://127.0.0.1:18090 npm run build && npm run smoke:coop -- --url http://localhost:4173/ \
//          [--shots <dir>] [--seconds 60] [--down]
// The page must be a build with VITE_COOP_SERVER pointing at a local server/coop (run/bin/coop with
// COOP_ORIGINS=localhost:*). Two browser contexts open the same city and must see each other
// (ring, tag, peer in the room); then the data over the real WebSocket is counted for --seconds while
// one car drives. With --down the server is expected to be unreachable: the run passes when the game
// loads and drives with no page error and no console error from the game (the browser's own network
// line about the failed socket is reported apart). Numbers go to stdout as JSON; exit 1 on failure.
import { chromium, type Browser, type BrowserContext, type CDPSession, type Page } from 'playwright';

const arg = (k: string, d?: string): string | undefined => {
  const i = process.argv.indexOf(`--${k}`);
  return i > 0 ? process.argv[i + 1] : d;
};
const base = arg('url', 'http://localhost:4173/')!;
const shots = arg('shots');
const seconds = Number(arg('seconds', '60'));
const down = process.argv.includes('--down');
const city = arg('city', 'prague')!;

class StepError extends Error {}
const check = (ok: boolean, msg: string): void => {
  if (!ok) throw new StepError(msg);
};

interface Watched {
  page: Page;
  ctx: BrowserContext;
  cdp: CDPSession;
  errors: string[];
  netErrors: string[];
  ws: { sent: number; recv: number; sentBytes: number; recvBytes: number };
  /** Wall clock (ms) when the page created its first WebSocket, 0 = none yet. */
  wsCreatedAt: number;
}

/** WebSocket frame header bytes: server → client unmasked, client → server masked (+4). */
const header = (len: number, masked: boolean): number => (len < 126 ? 2 : len < 65536 ? 4 : 10) + (masked ? 4 : 0);

async function open(browser: Browser, name: string): Promise<Watched> {
  const ctx = await browser.newContext({ viewport: { width: 412, height: 915 }, deviceScaleFactor: 1, isMobile: true, hasTouch: true, locale: 'cs-CZ' });
  const page = await ctx.newPage();
  const errors: string[] = [], netErrors: string[] = [];
  page.on('console', (m) => {
    if (m.type() !== 'error') return;
    const text = m.text();
    // The browser itself logs a refused socket or fetch; that is not the game's output.
    if (/WebSocket connection to|net::ERR_|Failed to load resource/.test(text)) netErrors.push(`${name}: ${text}`);
    else errors.push(`${name} console: ${text}`);
  });
  page.on('pageerror', (e) => errors.push(`${name} pageerror: ${e.message}`));
  const cdp = await ctx.newCDPSession(page);
  await cdp.send('Network.enable');
  const ws = { sent: 0, recv: 0, sentBytes: 0, recvBytes: 0 };
  const w: Watched = { page, ctx, cdp, errors, netErrors, ws, wsCreatedAt: 0 };
  cdp.on('Network.webSocketCreated', () => {
    if (w.wsCreatedAt === 0) w.wsCreatedAt = Date.now();
  });
  cdp.on('Network.webSocketFrameSent', (e: { response: { payloadData: string; opcode: number } }) => {
    if (e.response.opcode !== 2) return;
    const n = Buffer.from(e.response.payloadData, 'base64').length;
    ws.sent++;
    ws.sentBytes += n + header(n, true);
  });
  cdp.on('Network.webSocketFrameReceived', (e: { response: { payloadData: string; opcode: number } }) => {
    if (e.response.opcode !== 2) return;
    const n = Buffer.from(e.response.payloadData, 'base64').length;
    ws.recv++;
    ws.recvBytes += n + header(n, false);
  });
  return w;
}

async function load(w: Watched, q: string): Promise<number> {
  await w.page.goto(`${base}?city=${city}&debug&nointro${q}`, { waitUntil: 'load' });
  await w.page.waitForFunction(() => {
    const m = (window as unknown as { metro?: { timing(): { firstFrameMs: number } } }).metro;
    return document.getElementById('loading')?.hidden === true && !!m && m.timing().firstFrameMs > 0;
  }, undefined, { timeout: 90_000 });
  const t = await w.page.evaluate(() => ({
    first: (window as unknown as { metro: { timing(): { firstFrameMs: number } } }).metro.timing().firstFrameMs,
    origin: performance.timeOrigin,
  }));
  // The socket opens only after the first frame (specs/coop.md "Spojení"); 50 ms of clock slack.
  await new Promise((r) => setTimeout(r, 3000));
  check(w.wsCreatedAt === 0 || w.wsCreatedAt >= t.origin + t.first - 50, `socket before the first frame: ${w.wsCreatedAt - t.origin} ms < ${t.first} ms`);
  check(w.wsCreatedAt > 0, 'no socket within 3 s after the first frame');
  return t.first;
}

type Probe = { state: string; peers: number; visible: number; ghosts: number; stats: Record<string, number> };
const probe = (w: Watched): Promise<Probe> =>
  w.page.evaluate(() => {
    const c = (window as unknown as { metro: { coop: { client: { state: string; peers: Map<number, { track: { visible: boolean } }>; stats: Record<string, number> } | null; ghosts: unknown[] } } }).metro.coop;
    const cl = c.client;
    return {
      state: cl?.state ?? 'none', peers: cl?.peers.size ?? 0, visible: cl ? [...cl.peers.values()].filter((p) => p.track.visible).length : 0,
      ghosts: c.ghosts.length, stats: cl ? { ...cl.stats } : {},
    };
  });

/** Holds the throttle (W) and steers a little, so the car moves and poses go out at send_hz. */
async function drive(w: Watched, ms: number): Promise<void> {
  await w.page.keyboard.down('KeyW');
  const t0 = Date.now();
  while (Date.now() - t0 < ms) {
    await w.page.keyboard.down('KeyA');
    await new Promise((r) => setTimeout(r, 400));
    await w.page.keyboard.up('KeyA');
    await new Promise((r) => setTimeout(r, 1600));
  }
  await w.page.keyboard.up('KeyW');
}

async function main(): Promise<void> {
  const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const out: Record<string, unknown> = { url: base, city, down };
  let ok = true;
  try {
    if (down) {
      const a = await open(browser, 'a');
      out['first_frame_ms'] = Math.round(await load(a, ''));
      await drive(a, 15_000);
      const p = await probe(a);
      out['state'] = p.state;
      out['connects'] = p.stats['connects'];
      out['browser_network_lines'] = a.netErrors;
      check(p.state === 'waiting' || p.state === 'connecting', `client state ${p.state}`);
      check(a.errors.length === 0, a.errors.join('\n'));
      if (shots) await a.page.screenshot({ path: `${shots}/coop1_down.png` });
      out['errors'] = a.errors;
    } else {
      const a = await open(browser, 'a'), b = await open(browser, 'b');
      out['first_frame_ms'] = [Math.round(await load(a, '')), Math.round(await load(b, ''))];
      // B drives right next to A's start: teleport B a few metres ahead of A.
      await a.page.waitForFunction(() => (window as unknown as { metro: { coop: { client: { state: string } } } }).metro.coop.client.state === 'joined', undefined, { timeout: 20_000 });
      await b.page.waitForFunction(() => (window as unknown as { metro: { coop: { client: { state: string } } } }).metro.coop.client.state === 'joined', undefined, { timeout: 20_000 });
      const pa = await a.page.evaluate(() => {
        const c = (window as unknown as { metro: { drive: { car: { x: number; y: number; heading: number } } } }).metro.drive.car;
        return { x: c.x, y: c.y, h: c.heading };
      });
      await b.page.evaluate(async (p) => {
        const m = (window as unknown as { metro: { teleport(x: number, y: number, h: number): Promise<void> } }).metro;
        await m.teleport(p.x + Math.cos(p.h) * 14, p.y + Math.sin(p.h) * 14, p.h);
      }, pa);
      const see = async (w: Watched): Promise<boolean> => {
        for (let i = 0; i < 40; i++) {
          const p = await probe(w);
          if (p.visible >= 1 && p.ghosts >= 1) return true;
          await new Promise((r) => setTimeout(r, 250));
        }
        return false;
      };
      const aSees = await see(a), bSees = await see(b);
      out['a_sees_b'] = aSees;
      out['b_sees_a'] = bSees;
      check(aSees && bSees, `peers not visible: a ${aSees}, b ${bSees}`);
      if (shots) {
        await a.page.screenshot({ path: `${shots}/coop1_a.png` });
        await b.page.screenshot({ path: `${shots}/coop1_b.png` });
      }
      // Data over the real socket while B drives and A stands (both directions of A and B).
      const a0 = { ...a.ws }, b0 = { ...b.ws };
      const t0 = Date.now();
      await drive(b, seconds * 1000);
      const s = (Date.now() - t0) / 1000;
      const rate = (w: Watched, z: typeof a0) => {
        const msgs = w.ws.sent - z.sent + w.ws.recv - z.recv;
        const bytes = w.ws.sentBytes - z.sentBytes + w.ws.recvBytes - z.recvBytes;
        // TLS 1.3 record per frame ≈ 5 header + 1 type + 16 tag = 22 bytes (estimate, no TCP/IP).
        return { s: Math.round(s), msgs_per_s: +(msgs / s).toFixed(1), mb_per_h: +((bytes / s) * 3600 / 1e6).toFixed(2), mb_per_h_tls: +(((bytes + 22 * msgs) / s) * 3600 / 1e6).toFixed(2) };
      };
      out['data_a_standing'] = rate(a, a0);
      out['data_b_driving'] = rate(b, b0);
      if (shots) {
        await a.page.screenshot({ path: `${shots}/coop1_a_after.png` });
        await b.page.screenshot({ path: `${shots}/coop1_b_after.png` });
        // The phone map with the peer dot.
        await a.page.evaluate(() => (window as unknown as { metro: { phone: { phone: { open(id: string): void } } } }).metro.phone.phone.open('map'));
        await new Promise((r) => setTimeout(r, 1500));
        await a.page.screenshot({ path: `${shots}/coop1_a_map.png` });
      }
      out['errors'] = [...a.errors, ...b.errors];
      out['browser_network_lines'] = [...a.netErrors, ...b.netErrors];
      check(a.errors.length + b.errors.length === 0, [...a.errors, ...b.errors].join('\n'));
    }
  } catch (e) {
    ok = false;
    out['failed'] = String(e instanceof StepError ? e.message : e);
  } finally {
    await browser.close();
  }
  console.log(JSON.stringify(out, null, 2));
  process.exit(ok ? 0 : 1);
}

void main();
