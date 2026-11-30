// Spolu smoke test (specs/coop.md v4, plan 07 kap. 7 a 10, M8-S1 and M8-S2).
// Usage: VITE_COOP_SERVER=http://127.0.0.1:18090 npm run build && npm run smoke:coop -- --url http://localhost:4173/ \
//          [--shots <dir>] [--seconds 60] [--down]
// The page must be a build with VITE_COOP_SERVER pointing at a local server/coop (run/bin/coop with
// COOP_ORIGINS=localhost:*). Two browser contexts open the same city and must see each other
// (ring, tag, peer in the room); then the data over the real WebSocket is counted for --seconds while
// one car drives. With --down the server is expected to be unreachable: the run passes when the game
// loads and drives with no page error and no console error from the game (the browser's own network
// line about the failed socket is reported apart). Numbers go to stdout as JSON; exit 1 on failure.
// S2 (without --down): a long horn press opens the signal wheel and Ahoj reaches the other browser;
// a minigame invitation accepted with Jedu navigates both to the same spot; contacts with mutual
// consent; a crew link with QR puts the other browser in the crew (gold ring); a block hides the
// other car and its map dot. Screenshots go to <shots>/coop2_*.png.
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

type M = Record<string, any>; // eslint-disable-line @typescript-eslint/no-explicit-any
const until = async (w: Watched, fn: () => boolean, what: string, ms = 10_000): Promise<void> => {
  try {
    await w.page.waitForFunction(fn, undefined, { timeout: ms });
  } catch {
    throw new StepError(`timeout: ${what}`);
  }
};
const sleep = (ms: number): Promise<void> => new Promise((r) => setTimeout(r, ms));
const shot = async (w: Watched, name: string): Promise<void> => {
  if (shots) await w.page.screenshot({ path: `${shots}/${name}.png` });
};
/** Puts B a few metres ahead of A; A is stopped in place first (a respawn clears its speed). */
async function nextTo(a: Watched, b: Watched): Promise<void> {
  const pa = await a.page.evaluate(async () => {
    const m = (window as unknown as M).metro as M;
    const c = m.drive.car;
    const p = { x: c.x as number, y: c.y as number, h: c.heading as number };
    await m.teleport(p.x, p.y, p.h);
    return p;
  });
  await b.page.evaluate(async (p) => {
    await ((window as unknown as M).metro as M).teleport(p.x + Math.cos(p.h) * 14, p.y + Math.sin(p.h) * 14, p.h);
  }, pa);
}
/** Taps the name tag of the only peer (CSS px of the overlay). */
async function tapTag(w: Watched): Promise<void> {
  await until(w, () => (((window as unknown as M).metro as M).coop.social.tagRects as Map<number, unknown>).size > 0, 'a name tag on screen');
  // Both cars may roll on: read the rectangle and tap at once, a few times.
  for (let i = 0; i < 8; i++) {
    const r = await w.page.evaluate(() => {
      const m = ((window as unknown as M).metro as M).coop.social.tagRects as Map<number, { x: number; y: number; w: number; h: number }>;
      const v = [...m.values()][0];
      return v ? { x: v.x + v.w / 2, y: v.y + v.h / 2 } : null;
    });
    if (r) await w.page.mouse.click(r.x, r.y);
    if (await w.page.evaluate(() => !!document.querySelector('.coop-peer'))) return;
    await sleep(300);
  }
  throw new StepError('the peer card does not open from the name tag');
}

/** M8-S2: signal wheel, invitation to the same spot, contacts, crew link with QR. */
async function social(a: Watched, b: Watched, out: Record<string, unknown>): Promise<void> {
  const wheelMs = await a.page.evaluate(() => (((window as unknown as M).metro as M).tuning.coop.wheelHoldMs as number));
  // 1. a long horn press opens the wheel; Ahoj goes to B
  const horn = await a.page.locator('#btn-horn').boundingBox();
  check(!!horn, 'no horn button');
  await a.page.mouse.move(horn!.x + horn!.width / 2, horn!.y + horn!.height / 2);
  await a.page.mouse.down();
  await sleep(wheelMs + 250);
  await a.page.mouse.up();
  await until(a, () => !!document.querySelector('.coop-wheel'), 'the signal wheel after a long horn press');
  await shot(a, 'coop2_wheel_a');
  await a.page.click('.coop-wheel button[data-kind="1"]');
  await until(b, () => {
    const c = ((window as unknown as M).metro as M).coop;
    const slot = [...(c.client.peers as Map<number, unknown>).keys()][0];
    return slot !== undefined && c.social.bubble(slot, performance.now()) !== null;
  }, 'Ahoj bubble in B');
  out['signal_text_b'] = await b.page.evaluate(() => {
    const c = ((window as unknown as M).metro as M).coop;
    return c.social.bubble([...(c.client.peers as Map<number, unknown>).keys()][0], performance.now()) as string;
  });
  await shot(b, 'coop2_signal_b');
  // 2. invitation to a minigame: B says Jedu, both navigate to the same spot
  await sleep(2200); // signal_min_ms
  await a.page.evaluate(() => ((window as unknown as M).metro as M).coop.social.openWheel(0));
  const inviteOk = await a.page.evaluate(() => !(document.querySelector('.coop-wheel button[data-kind="20"]') as HTMLButtonElement | null)?.disabled);
  check(inviteOk, 'no minigame spot to invite to near the start');
  await a.page.click('.coop-wheel button[data-kind="20"]');
  await until(b, () => !!document.querySelector('.coop-invite'), 'the invitation card in B');
  await shot(b, 'coop2_invite_b');
  await b.page.click('.coop-invite .coop-go');
  const target = (w: Watched): Promise<string | null> => w.page.evaluate(() => (((window as unknown as M).metro as M).phone.nav.target?.id as string | undefined) ?? null);
  await until(b, () => !!((window as unknown as M).metro as M).phone.nav.target, 'navigation in B');
  await until(a, () => !!((window as unknown as M).metro as M).phone.nav.target, 'navigation in A after Jedu');
  const ta = await target(a), tb = await target(b);
  out['invite_spot'] = { a: ta, b: tb };
  check(ta !== null && ta === tb, `the invitation leads to different places: a ${ta}, b ${tb}`);
  await shot(a, 'coop2_nav_a');
  await shot(b, 'coop2_nav_b');
  // The rest stays on the road: no arrival (the minigame would start).
  for (const w of [a, b]) await w.page.evaluate(() => ((window as unknown as M).metro as M).phone.cancelNav());
  // 3. contacts with mutual consent (after a signal and an accepted invitation)
  await tapTag(a);
  await shot(a, 'coop2_peer_a');
  await a.page.click('.coop-peer .coop-peer-add');
  await until(b, () => !!document.querySelector('.coop-offer'), 'the contact offer in B');
  await b.page.click('.coop-offer .coop-accept');
  const mutual = (w: Watched): Promise<void> => until(w, () => {
    const l = (((window as unknown as M).metro as M).coop.client.contacts ?? []) as Array<{ pending: boolean }>;
    return l.length === 1 && !l[0]!.pending;
  }, 'a mutual contact');
  await mutual(a);
  await mutual(b);
  await b.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.open('contacts'));
  await until(b, () => !!document.querySelector('.coop-contact'), 'the contact in the Contacts app');
  await sleep(500);
  await shot(b, 'coop2_contacts_b');
  out['contact_status_b'] = await b.page.evaluate(() => document.querySelector('.coop-contact .coop-muted')?.textContent ?? '');
  await b.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.close());
  // 4. crew: one tap, link with QR; B opens the link and is in the crew (gold ring in A)
  await a.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.open('settings'));
  await a.page.click('.coop-party-new');
  await until(a, () => !!document.querySelector('.coop-link'), 'the crew link');
  const link = await a.page.evaluate(() => document.querySelector('.coop-link')!.textContent!);
  out['party_link'] = link;
  check(/\?party=[A-Z2-7]{10}$/.test(link) && link.startsWith(new URL(base).origin), `crew link ${link}`);
  await a.page.evaluate(() => document.querySelector('.coop-party')?.scrollIntoView());
  await sleep(300);
  await shot(a, 'coop2_party_a');
  out['qr_decoded'] = await a.page.evaluate(async () => {
    const BD = (window as unknown as M)['BarcodeDetector'];
    const c = document.querySelector('canvas.coop-qr');
    if (!BD || !c) return 'n/a (no BarcodeDetector)';
    try {
      const r = (await new BD({ formats: ['qr_code'] }).detect(c)) as Array<{ rawValue: string }>;
      return r[0]?.rawValue ?? 'not found';
    } catch (e) {
      return `n/a (${String(e)})`;
    }
  });
  if (typeof out['qr_decoded'] === 'string' && !(out['qr_decoded'] as string).startsWith('n/a')) check(out['qr_decoded'] === link, `QR decodes to ${String(out['qr_decoded'])}`);
  await a.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.close());
  await b.page.goto(`${link}&city=${city}&debug&nointro`, { waitUntil: 'load' });
  await until(b, () => ((window as unknown as M).metro as M | undefined)?.coop?.client?.state === 'joined', 'B joined from the crew link', 90_000);
  out['b_url_after_link'] = b.page.url();
  check(!b.page.url().includes('party='), 'the crew code stays in the address');
  await until(b, () => (((window as unknown as M).metro as M).coop.client.roomParty as Uint8Array).length === 6, 'B in the crew (Room.party)');
  await nextTo(a, b);
  // The server takes a teleported pose after its 2 s jump tolerance; wait until B is drawn next to A.
  await until(a, () => {
    const m = (window as unknown as M).metro as M, c = m.drive.car;
    return [...(m.coop.client.peers as Map<number, { party: boolean; track: { visible: boolean; x: number; y: number } }>).values()]
      .some((p) => p.party && p.track.visible && Math.hypot(p.track.x - c.x, p.track.y - c.y) < 30);
  }, 'gold ring (party member drawn next to A) in A', 20_000);
  await shot(a, 'coop2_party_gold_a');
}

/** M8-S2: B blocks A from the peer card: the car and the map dot disappear in B. */
const diag = (w: Watched): Promise<unknown> => w.page.evaluate(() => {
  const m = (window as unknown as M).metro as M, c = m.drive.car;
  return {
    state: m.coop.client.state, car: [Math.round(c.x), Math.round(c.y)], busy: m.loop.busy,
    peers: [...(m.coop.client.peers as Map<number, M>).values()].map((p) => ({ v: p.track.visible, x: Math.round(p.track.x), y: Math.round(p.track.y), dot: p.dot, st: p.status })),
  };
});

async function block(a: Watched, b: Watched, out: Record<string, unknown>): Promise<void> {
  await nextTo(a, b);
  out['diag_before_block'] = { a: await diag(a), b: await diag(b) };
  await until(b, () => {
    const m = (window as unknown as M).metro as M, c = m.drive.car;
    return [...(m.coop.client.peers as Map<number, { track: { visible: boolean; x: number; y: number } }>).values()]
      .some((p) => p.track.visible && Math.hypot(p.track.x - c.x, p.track.y - c.y) < 150);
  }, 'A drawn near B (both cars roll on under scheme A)', 20_000).catch(async (e: unknown) => {
    out['diag_after'] = { a: await diag(a), b: await diag(b) };
    throw e;
  });
  await tapTag(b);
  await b.page.click('.coop-peer .coop-peer-block');
  await until(b, () => ((window as unknown as M).metro as M).coop.ghosts.length === 0, 'no ghost in B after the block');
  await sleep(6000); // a map period: no dot either
  await b.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.open('map'));
  await sleep(1000);
  out['b_map_points_after_block'] = await b.page.evaluate(() => (((window as unknown as M).metro as M).phone.mapPoints as Array<() => unknown[]>).flatMap((f) => f()).length);
  check(out['b_map_points_after_block'] === 0, 'blocked peer still on the map');
  await shot(b, 'coop2_block_b_map');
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
      await social(a, b, out);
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
      await block(a, b, out);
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
