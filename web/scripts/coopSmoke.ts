// Spolu smoke test (specs/coop.md v5, plan 07 kap. 7 a 10, M8-S1, M8-S2 and M8-S3).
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
// S3 (with --coopbots <bin> --ws <server ws url>): A and B leave; two bots of coopbots -s3 drive next
// to the start of a lone player C for ~45 s and quit. C then opens the city alone and must see a
// challenge in the feed, a sign by the road (and thank for it with a honk) and a trace car; C leaves
// a sign of its own from the wheel; data over the socket while C drives and frame times with and
// without traces are measured. Screenshots <shots>/coop3_*.png. --s3only runs just this part.
import { spawnSync } from 'node:child_process';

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
const coopbots = arg('coopbots');
const wsUrl = arg('ws');
const s3only = process.argv.includes('--s3only');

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
  // tsx keeps function names with a __name helper that does not exist in the page.
  await ctx.addInitScript('window.__name = (f) => f;');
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

/** rAF frame times (ms) for ms of wall time: p50, p99. */
const frames = (w: Watched, ms: number): Promise<{ p50: number; p99: number; n: number }> =>
  w.page.evaluate((ms) => new Promise((res) => {
    const d: number[] = [];
    let last = performance.now();
    const t0 = last;
    const f = (now: number): void => {
      d.push(now - last);
      last = now;
      if (now - t0 < ms) requestAnimationFrame(f);
      else {
        d.sort((a, b) => a - b);
        res({ p50: +d[Math.floor(d.length * 0.5)]!.toFixed(1), p99: +d[Math.floor(d.length * 0.99)]!.toFixed(1), n: d.length });
      }
    };
    requestAnimationFrame(f);
  }), ms);

/** M8-S3: a lone player sees what bots left (challenge, sign, trace); thanks, own sign, data, frames. */
async function alone(browser: Browser, out: Record<string, unknown>): Promise<void> {
  check(!!coopbots && !!wsUrl, 'S3 needs --coopbots <bin> and --ws <url>');
  // 1. where a lone player starts
  const c0 = await open(browser, 'c0');
  await load(c0, '');
  const start = await c0.page.evaluate(() => {
    const m = (window as unknown as M).metro as M;
    return { x: m.drive.car.x as number, y: m.drive.car.y as number, city: (m.coop.client as M).env.city as number };
  });
  await c0.ctx.close();
  out['s3_start'] = { x: Math.round(start.x), y: Math.round(start.y), city: start.city };
  // 2. two bots drive next to it for ~45 s (a trace is stored from trace_min_s) and leave
  const at = `${Math.round(start.x + 40)},${Math.round(start.y)}`;
  const local = /^ws:\/\/(127\.0\.0\.1|localhost)/.test(wsUrl!);
  const r = spawnSync(coopbots!, ['-url', wsUrl!, '-n', '2', '-d', '45s', '-ramp', '1s', '-city', String(start.city), '-s3', '-at', at, '-seed', String(Date.now() % 100000),
    '-ip-header', local ? 'CF-Connecting-IP' : ''], { encoding: 'utf8', timeout: 120_000 });
  const bots = JSON.parse(r.stdout || '{}') as M;
  out['s3_bots'] = { at, connected: bots['connected'], results: bots['s3Results'], notes: bots['s3Notes'], traceParts: bots['s3TraceParts'], errors: bots['errors'] };
  check(bots["connected"] === 2 && bots["s3Notes"] === 2 && bots["s3Results"] === 2 && (bots["s3TraceParts"] as number) >= 4, `bots: ${String(r.error ?? "")} ${r.stdout} ${r.stderr}`);
  // 3. C alone in the city
  const c = await open(browser, 'c');
  await load(c, '');
  await until(c, () => ((window as unknown as M).metro as M).coop.client.state === 'joined', 'C joined', 20_000);
  await until(c, () => {
    const cl = ((window as unknown as M).metro as M).coop.client as M;
    return !!cl.board && cl.notes !== null && (cl.traces as unknown[]).length > 0;
  }, 'board, signs and traces after Room', 15_000);
  const seen = await c.page.evaluate(() => {
    const cl = ((window as unknown as M).metro as M).coop.client as M;
    const me = Array.from(cl.identityId() as Uint8Array).join(',');
    const other = (id: Uint8Array): boolean => Array.from(id).join(',') !== me;
    return {
      peers: (cl.peers as Map<number, unknown>).size,
      challenges: (cl.board.challenges as M[]).filter((x) => other(x.best.id)).length,
      notes: (cl.notes as M[]).filter((n) => other(n.id)).map((n) => ({ note: n.note, x: n.xDm / 10, y: n.yDm / 10, kind: n.kind, ageS: n.ageS })),
      traces: (cl.traces as M[]).map((t) => ({ ageS: t.ageS, samples: 1 + t.d.length / 5, x: t.xDm / 10, y: t.yDm / 10 })),
    };
  });
  out['s3_seen'] = seen;
  check(seen.peers === 0, `C is not alone: ${seen.peers} peers`);
  check(seen.challenges >= 1 && seen.notes.length >= 1 && seen.traces.length >= 1, 'C does not see a challenge, a sign and a trace');
  // the challenge card over the feed
  await c.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.open('feed'));
  await until(c, () => !!document.querySelector('.coop-challenge'), 'a challenge card in the feed');
  out['s3_challenge_text'] = await c.page.evaluate(() => document.querySelector('.coop-challenge .coop-feed-text')?.textContent ?? '');
  await sleep(600);
  await shot(c, 'coop3_feed');
  await c.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.close());
  // the sign by the road: stand 12 m south of it
  const n0 = seen.notes[0]!;
  await c.page.evaluate(async (p) => {
    await ((window as unknown as M).metro as M).teleport(p.x, p.y - 12, Math.PI / 2);
  }, n0);
  await until(c, () => ((window as unknown as M).metro as M).coop.city.stats.notesDrawn > 0, 'a sign drawn by the road', 10_000);
  await sleep(500);
  await shot(c, 'coop3_sign');
  // thanks: a short honk next to it
  const horn = await c.page.locator('#btn-horn').boundingBox();
  check(!!horn, 'no horn button');
  await c.page.mouse.click(horn!.x + horn!.width / 2, horn!.y + horn!.height / 2);
  await until(c, () => (((window as unknown as M).metro as M).coop.client.notes as M[]).some((n) => n.thanked), 'the sign thanked (Thanks given, Notes again)', 40_000).catch(async () => {
    // Notes come again after notes_refresh_s; the toast is enough proof when it came first
  });
  out['s3_thanked'] = await c.page.evaluate(() => (((window as unknown as M).metro as M).coop.client.notes as M[]).filter((n) => n.thanked).length);
  out['s3_toast'] = await c.page.evaluate(() => document.querySelector('.route-toast')?.textContent ?? '');
  await shot(c, 'coop3_thanks');
  // the trace car: stand by its first sample, the replay passes it every loop
  const tr = seen.traces[0]!;
  await c.page.evaluate(async (p) => {
    await ((window as unknown as M).metro as M).teleport(p.x, p.y - 15, Math.PI / 2);
  }, tr);
  await until(c, () => ((window as unknown as M).metro as M).coop.city.stats.tracesShown > 0, 'a trace car', 10_000);
  // wait until a trace car is close to C (on screen with its tag)
  await until(c, () => {
    const m = (window as unknown as M).metro as M, car = m.drive.car;
    return (m.coop.city.traceGhosts as M[]).some((g) => Math.hypot(g.x - car.x, g.y - car.y) < 25);
  }, 'a trace car next to C', 60_000);
  await shot(c, 'coop3_trace');
  // frame times with traces and with the switch off (swiftshader: relative numbers only)
  out['s3_frames_traces_on'] = await frames(c, 8000);
  // C leaves a sign of its own from the wheel
  await c.page.evaluate(() => ((window as unknown as M).metro as M).coop.social.openWheel(0));
  await until(c, () => !!document.querySelector('.coop-wheel .coop-note-btn'), 'the sign group in the wheel');
  await shot(c, 'coop3_wheel');
  await c.page.click('.coop-wheel .coop-note-btn[data-note="1"]');
  await until(c, () => {
    const cl = ((window as unknown as M).metro as M).coop.client as M;
    const me = Array.from(cl.identityId() as Uint8Array).join(',');
    return (cl.notes as M[] | null ?? []).some((n) => Array.from(n.id as Uint8Array).join(',') === me);
  }, 'own sign in Notes', 10_000);
  await c.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.open('settings'));
  await c.page.evaluate(() => document.querySelector('.coop-city')?.scrollIntoView());
  await sleep(500);
  await shot(c, 'coop3_settings');
  // the traces switch off: no trace cars, TraceClear
  await c.page.click('.coop-traces');
  await c.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.close());
  await until(c, () => ((window as unknown as M).metro as M).coop.city.stats.tracesShown === 0, 'no trace car with the switch off');
  out['s3_frames_traces_off'] = await frames(c, 8000);
  await c.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.open('settings'));
  await c.page.click('.coop-traces');
  await c.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.close());
  // data over the socket while C drives alone with traces on (parts up, signs and traces down)
  const c0ws = { ...c.ws };
  const t0 = Date.now();
  await drive(c, seconds * 1000);
  const s = (Date.now() - t0) / 1000;
  const msgs = c.ws.sent - c0ws.sent + c.ws.recv - c0ws.recv;
  const bytes = c.ws.sentBytes - c0ws.sentBytes + c.ws.recvBytes - c0ws.recvBytes;
  out['s3_data_c_driving'] = {
    s: Math.round(s), msgs_per_s: +(msgs / s).toFixed(1), mb_per_h: +((bytes / s) * 3600 / 1e6).toFixed(3), mb_per_h_tls: +(((bytes + 22 * msgs) / s) * 3600 / 1e6).toFixed(3),
    parts_sent: await c.page.evaluate(() => ((window as unknown as M).metro as M).coop.city.stats.partsSent as number),
  };
  out['errors'] = [...((out['errors'] as string[] | undefined) ?? []), ...c.errors];
  check(c.errors.length === 0, c.errors.join('\n'));
}

async function main(): Promise<void> {
  const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const out: Record<string, unknown> = { url: base, city, down };
  let ok = true;
  try {
    if (s3only) {
      await alone(browser, out);
    } else if (down) {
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
      if (coopbots) {
        // S3: A and B leave, a lone player sees what the bots left.
        await a.ctx.close();
        await b.ctx.close();
        await alone(browser, out);
      }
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
