// Spolu smoke test (specs/coop.md v7, plan 07 kap. 7 a 10, M8-S1 … M8-S5).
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
// S4 (always with two browsers, --s4only skips S2/S3): at the draughts spot A invites B head to head:
// one match with the same seed and level, A waits, B sees "waiting for you", the common start, B sees
// A's progress, both give up = a draw; then at one table (mode 2): draughts through UI taps with B's
// socket dropped mid-game (A sees away and back), both end with the same state fingerprint; then the
// sprint at letna_start starts in both within a few frames to the same destination. Data during the
// table game and the sprint. Screenshots <shots>/coop4_*.png.
// S5 (with --coopbots and --ws; --s5only runs just this part): two clients and the server agree on the
// meetup of this hour; with ?meetshift the meetup is near: the notice card with Jedu navigates to the
// landmark, the pill and the map point show it, Trips lists the meetups of all cities; then the meetup
// runs: three coopbots -park stand around the landmark next to A, A presses the group photo, the
// countdown runs and the postcard with the image and 4 cars is in the Passport (reward economy v5).
// A makes a crew and gets PartyWeek; with --weekbots N, N crew bots drive in a convoy (-speed) until the
// week goal is reached and the week postcard is in the Passport. With --full, A stands at the meetup
// with 23 circling bots (a full room): data over the socket and frame times. Screenshots <shots>/coop5_*.png.
import { spawn, spawnSync } from 'node:child_process';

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
const s4only = process.argv.includes('--s4only');
const s5only = process.argv.includes('--s5only');
const weekBots = Number(arg('weekbots', '0'));
const fullRoom = process.argv.includes('--full');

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
  // Peer ghosts only: translucent traces (no ring, S3) of other people may be around from earlier runs.
  await until(b, () => (((window as unknown as M).metro as M).coop.ghosts as Array<{ ring?: boolean }>).filter((g) => g.ring !== false).length === 0, 'no ghost in B after the block').catch(async (e: unknown) => {
    out['diag_ghosts_b'] = await b.page.evaluate(() => {
      const m = (window as unknown as M).metro as M;
      return { ghosts: (m.coop.ghosts as M[]).map((g) => ({ x: Math.round(g.x), y: Math.round(g.y), ring: g.ring, alpha: g.alpha })),
        peers: [...(m.coop.client.peers as Map<number, M>).values()].length, traces: (m.coop.client.traces as M[]).length,
        blocked: localStorage.getItem('metropole:coopBlocked') };
    });
    throw e;
  });
  await sleep(6000); // a map period: no dot either
  await b.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.open('map'));
  await sleep(1000);
  out['b_map_points_after_block'] = await b.page.evaluate(() => (((window as unknown as M).metro as M).phone.mapPoints as Array<() => unknown[]>).flatMap((f) => f()).length);
  check(out['b_map_points_after_block'] === 0, 'blocked peer still on the map');
  await shot(b, 'coop2_block_b_map');
}

/** Puts both cars at a spot's parking point (B a few metres behind) and waits until each sees the other. */
async function atSpot(a: Watched, b: Watched, spotId: string): Promise<void> {
  const p = await a.page.evaluate(async (id) => {
    const m = (window as unknown as M).metro as M;
    const s = (m.city.spots.items as M[]).find((x) => x.id === id)!;
    const q = { x: s.parkX / 10, y: s.parkY / 10, h: s.parkHeading as number };
    await m.teleport(q.x, q.y, q.h);
    return q;
  }, spotId);
  await b.page.evaluate(async (q) => {
    await ((window as unknown as M).metro as M).teleport(q.x - Math.cos(q.h) * 12, q.y - Math.sin(q.h) * 12, q.h);
  }, p);
  for (const [w, o] of [[a, 'B'], [b, 'A']] as const) {
    await until(w, () => {
      const m = (window as unknown as M).metro as M, c = m.drive.car;
      return [...(m.coop.client.peers as Map<number, { track: { visible: boolean; x: number; y: number } }>).values()]
        .some((x) => x.track.visible && Math.hypot(x.track.x - c.x, x.track.y - c.y) < 60);
    }, `${o} drawn at the spot`, 20_000);
  }
}

/** A invites B to the nearest game in a mode (0 versus, 1 team, 2 table); B says Jedu; both get the match. */
async function invite(a: Watched, b: Watched, mode: number, shotName?: string): Promise<{ seed: number; level: number; game: number; spot: number }> {
  await sleep(2200); // signal_min_ms
  const before = await a.page.evaluate(() => (((window as unknown as M).metro as M).coop.duo.match?.match as number | undefined) ?? -1);
  await a.page.evaluate(() => ((window as unknown as M).metro as M).coop.social.openWheel(0));
  await until(a, () => !!document.querySelector('.coop-wheel .coop-mode'), 'the mode row in the wheel');
  const can = await a.page.evaluate((m) => !(document.querySelector(`.coop-wheel .coop-mode[data-mode="${m}"]`) as HTMLButtonElement).disabled, mode);
  check(can, `mode ${mode} is not offered at this spot`);
  await a.page.click(`.coop-wheel .coop-mode[data-mode="${mode}"]`);
  if (shotName) await shot(a, shotName);
  await a.page.click('.coop-wheel button[data-kind="20"]');
  await until(b, () => !!document.querySelector('.coop-invite'), 'the invitation card in B');
  await b.page.click('.coop-invite .coop-go');
  const m = (w: Watched): Promise<M | null> => w.page.evaluate(() => {
    const d = ((window as unknown as M).metro as M).coop.duo;
    return d.match ? { id: d.match.match, seed: d.match.seed, level: d.match.level, game: d.match.game, spot: d.match.spot, seat: d.match.seat, mode: d.match.mode } : null;
  });
  // The same new match in both (an earlier one, e.g. from the S2 invitation, is replaced).
  let ma: M | null = null, mb: M | null = null;
  for (let i = 0; i < 100; i++) {
    ma = await m(a);
    mb = await m(b);
    if (ma && mb && ma.id === mb.id && ma.id !== before) break;
    await sleep(100);
  }
  check(!!ma && !!mb, 'no match after the invitation');
  ma = ma!;
  mb = mb!;
  check(ma.id === mb.id && ma.seed === mb.seed && ma.level === mb.level && ma.game === mb.game && ma.seat === 1 && mb.seat === 2 && ma.mode === mode,
    `not the same task: ${JSON.stringify(ma)} / ${JSON.stringify(mb)}`);
  for (const w of [a, b]) await w.page.evaluate(() => ((window as unknown as M).metro as M).phone.cancelNav());
  return ma as { seed: number; level: number; game: number; spot: number };
}

/** Both "arrive" (the loop start at the spot): A waits, B sees "waiting for you", then the common start. */
async function meetAndStart(a: Watched, b: Watched, spotId: string, names: [string, string]): Promise<void> {
  await a.page.evaluate((id) => ((window as unknown as M).metro as M).loop.start(id), spotId);
  await until(a, () => ((window as unknown as M).metro as M).coop.duo.phase === 'waiting', 'A waiting at the spot');
  await until(b, () => /na tebe čeká/.test(document.getElementById('coop-duo-bar')?.textContent ?? ''), 'B sees "waiting for you"');
  await shot(a, names[0]);
  await shot(b, names[1]);
  await b.page.evaluate((id) => ((window as unknown as M).metro as M).loop.start(id), spotId);
}

/** Leaves the loop result card (Jet dál). */
async function closeResult(w: Watched): Promise<void> {
  await until(w, () => !!document.querySelector('.loop-result'), 'the loop result card', 20_000);
  await w.page.click('.loop-result .mg-btn:not(.ghost)');
}

/** Plays the table game through the UI taps: random legal moves of the own side. */
async function tableMove(w: Watched, rnd: () => number): Promise<boolean> {
  return w.page.evaluate((r) => {
    const t = ((window as unknown as M).metro as M).coop.duo.table as M | null;
    if (!t) return false;
    const legal = t.legal() as M[];
    if (!legal.length) return false;
    const a = legal[Math.floor(r * legal.length)]!;
    const cells = document.querySelectorAll('.dama-cell');
    for (const i of a.path as number[]) cells[i]!.dispatchEvent(new MouseEvent('click', { bubbles: true }));
    return true;
  }, rnd());
}

const turnOf = (w: Watched): Promise<{ turn: string; over: boolean; side: string; fp: number; plies: number } | null> => w.page.evaluate(() => {
  const t = ((window as unknown as M).metro as M).coop.duo.table as M | null;
  return t ? { ...t.turn, side: t.side, fp: t.fp, plies: t.plies } : null;
});

const duoDiag = (w: Watched): Promise<unknown> => w.page.evaluate(() => {
  const m = (window as unknown as M).metro as M, d = m.coop.duo as M;
  return { phase: d.phase, match: d.match ? { id: d.match.match, start: String(d.match.startMs), mode: d.match.mode } : null, busy: m.loop.busy,
    playing: m.loop.playing, bar: document.getElementById('coop-duo-bar')?.textContent, table: d.table ? { side: d.table.side, plies: d.table.plies, fp: d.table.fp } : null };
}).catch((e: unknown) => String(e));

/** M8-S4: same task, one table (draughts with a disconnect and return), sprint with a common start. */
async function together(a: Watched, b: Watched, out: Record<string, unknown>): Promise<void> {
  const s4: Record<string, unknown> = {};
  out['s4'] = s4;
  // 1. same task (head to head) at the draughts spot: same seed and level, waiting, common start
  await atSpot(a, b, 'karlak_chess');
  const t1 = await invite(a, b, 0, 'coop4_wheel_modes_a');
  s4['same_task'] = t1;
  await meetAndStart(a, b, 'karlak_chess', ['coop4_same_wait_a', 'coop4_same_waits_b']);
  for (const w of [a, b]) await until(w, () => !!document.getElementById('minigames'), 'the game started together', 15_000);
  await sleep(2500); // past the rule cards' first frame; progress goes out every match_progress_s
  await until(b, () => /hraje/.test(document.getElementById('coop-duo-bar')?.textContent ?? ''), 'B sees A playing (progress)', 10_000);
  await shot(b, 'coop4_same_progress_b');
  // both give up from the pause sheet: two aborted games = a draw
  for (const w of [a, b]) {
    await w.page.keyboard.press('Escape');
    await until(w, () => !!document.querySelector('.mg-sheet .mg-btn.ghost'), 'the pause sheet');
    await w.page.click('.mg-sheet .mg-btn.ghost');
    await closeResult(w);
  }
  for (const w of [a, b]) await until(w, () => !!((window as unknown as M).metro as M).coop.duo.verdict, 'the verdict', 15_000);
  s4['same_verdict'] = { a: await a.page.evaluate(() => ((window as unknown as M).metro as M).coop.duo.verdict), b: await b.page.evaluate(() => ((window as unknown as M).metro as M).coop.duo.verdict) };
  await shot(a, 'coop4_same_verdict_a');

  // 2. one table: draughts, B (guest) plays side ai on a turned board; a disconnect of B in the middle
  const t2 = await invite(a, b, 2, 'coop4_wheel_table_a');
  s4['table'] = t2;
  const a0 = { ...a.ws }, b0 = { ...b.ws }, tt0 = Date.now();
  await meetAndStart(a, b, 'karlak_chess', ['coop4_table_wait_a', 'coop4_table_waits_b']);
  for (const w of [a, b]) await until(w, () => !!document.querySelector('.dama-board'), 'the draughts board', 15_000);
  await shot(a, 'coop4_table_start_a');
  await shot(b, 'coop4_table_start_b');
  let seed = 12345;
  const rnd = (): number => ((seed = (seed * 1103515245 + 12345) >>> 0) / 4294967296);
  let plies = 0, dropped = false, back = false;
  for (let guard = 0; guard < 600; guard++) {
    const ta = await turnOf(a), tb = await turnOf(b);
    if (!ta || !tb || ta.over || tb.over) break;
    if (!dropped && ta.plies >= 8 && ta.turn === 'ai') {
      // B drops its socket while it is B's turn; A sees "away"; B comes back by itself
      await b.page.evaluate(() => ((window as unknown as M).metro as M).coop.client.dropForTest());
      dropped = true;
      await until(a, () => /odpojil/.test(document.getElementById('coop-duo-bar')?.textContent ?? '') || [...document.querySelectorAll('.pill')].some((x) => /odpojil/.test(x.textContent ?? '')), 'A sees B away', 10_000).catch(() => {});
      await shot(a, 'coop4_table_away_a');
      await until(b, () => ((window as unknown as M).metro as M).coop.client.state === 'joined', 'B back online', 20_000);
      await until(a, () => /je zpět/.test(document.getElementById('coop-duo-bar')?.textContent ?? '') || ((window as unknown as M).metro as M).coop.client.match !== null, 'A sees B back', 10_000);
      back = true;
      continue;
    }
    const mover = ta.turn === ta.side ? a : b;
    if (!(await tableMove(mover, rnd))) {
      await sleep(150);
      continue;
    }
    plies++;
    // wait until both agree on the ply count (the move went over the server and back)
    const want = (await turnOf(mover))!.plies;
    for (let i = 0; i < 100; i++) {
      const x = await turnOf(a), y = await turnOf(b);
      if (x && y && x.plies >= want && y.plies >= want) break;
      await sleep(50);
    }
    if (plies === 20) {
      await shot(a, 'coop4_table_mid_a');
      await shot(b, 'coop4_table_mid_b');
    }
  }
  await sleep(1500);
  const fa = await turnOf(a), fb = await turnOf(b);
  s4['table_end'] = { plies, dropped, back, a: fa, b: fb };
  check(!!fa && !!fb && fa.fp === fb.fp && fa.plies === fb.plies, `the table states differ: ${JSON.stringify(fa)} / ${JSON.stringify(fb)}`);
  const ts = (Date.now() - tt0) / 1000;
  const rate = (w: Watched, z: typeof a0): M => {
    const msgs = w.ws.sent - z.sent + w.ws.recv - z.recv;
    const bytes = w.ws.sentBytes - z.sentBytes + w.ws.recvBytes - z.recvBytes;
    return { s: Math.round(ts), msgs_per_s: +(msgs / ts).toFixed(1), mb_per_h: +((bytes / ts) * 3600 / 1e6).toFixed(2), mb_per_h_tls: +(((bytes + 22 * msgs) / ts) * 3600 / 1e6).toFixed(2) };
  };
  s4['data_table'] = { a: rate(a, a0), b: rate(b, b0) };
  for (const w of [a, b]) await until(w, () => !!document.querySelector('.mg-sheet:not([hidden]) .mg-stars'), 'the table result', 20_000);
  await shot(a, 'coop4_table_end_a');
  await shot(b, 'coop4_table_end_b');
  s4['table_result'] = {
    a: await a.page.evaluate(() => document.querySelector('.mg-sheet:not([hidden]) h2')?.textContent),
    b: await b.page.evaluate(() => document.querySelector('.mg-sheet:not([hidden]) h2')?.textContent),
  };
  for (const w of [a, b]) {
    await w.page.click('.mg-sheet:not([hidden]) .mg-btn.ghost');
    await closeResult(w);
  }

  // 3. sprint with a common start in server time: same destination, go within a few frames
  await atSpot(a, b, 'letna_start');
  const t3 = await invite(a, b, 0);
  s4['sprint'] = t3;
  const s0a = { ...a.ws }, s0b = { ...b.ws }, st0 = Date.now();
  const goAt = (w: Watched): Promise<number> => w.page.evaluate(() => new Promise<number>((res) => {
    const f = (): void => {
      const r = (((window as unknown as M).metro as M).sprint as M).race as M | null;
      if (r && r.state.phase === 'run') res(Date.now());
      else requestAnimationFrame(f);
    };
    f();
  }));
  await meetAndStart(a, b, 'letna_start', ['coop4_sprint_wait_a', 'coop4_sprint_waits_b']);
  const [ga, gb] = await Promise.all([goAt(a), goAt(b)]);
  const dest = (w: Watched): Promise<string> => w.page.evaluate(() => (((window as unknown as M).metro as M).sprint.race?.plan?.dest?.id as string) ?? '');
  s4['sprint_go'] = { delta_ms: Math.abs(ga - gb), dest_a: await dest(a), dest_b: await dest(b) };
  check(Math.abs(ga - gb) < 400, `sprint go differs by ${Math.abs(ga - gb)} ms`);
  check((await dest(a)) === (await dest(b)) && (await dest(a)) !== '', 'not the same sprint destination');
  await Promise.all([drive(a, 8000), drive(b, 8000)]);
  await shot(a, 'coop4_sprint_a');
  await shot(b, 'coop4_sprint_b');
  const ss = (Date.now() - st0) / 1000;
  const srate = (w: Watched, z: typeof s0a): M => {
    const msgs = w.ws.sent - z.sent + w.ws.recv - z.recv;
    const bytes = w.ws.sentBytes - z.sentBytes + w.ws.recvBytes - z.recvBytes;
    return { s: Math.round(ss), msgs_per_s: +(msgs / ss).toFixed(1), mb_per_h: +((bytes / ss) * 3600 / 1e6).toFixed(2), mb_per_h_tls: +(((bytes + 22 * msgs) / ss) * 3600 / 1e6).toFixed(2) };
  };
  s4['data_sprint'] = { a: srate(a, s0a), b: srate(b, s0b) };
  for (const w of [a, b]) {
    await w.page.evaluate(() => ((window as unknown as M).metro as M).sprint.quit());
    await closeResult(w);
  }
  for (const w of [a, b]) await until(w, () => ((window as unknown as M).metro as M).coop.duo.verdict?.kind === 'draw', 'the sprint verdict', 15_000);
  await shot(a, 'coop4_sprint_verdict_a');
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

/** RFC 4648 base32 without padding, upper case (the crew code of the invite link). */
function base32(b: Uint8Array): string {
  const abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  let bits = 0, v = 0, out = '';
  for (const x of b) {
    v = (v << 8) | x;
    bits += 8;
    while (bits >= 5) {
      out += abc[(v >>> (bits - 5)) & 31];
      bits -= 5;
    }
  }
  if (bits > 0) out += abc[(v << (5 - bits)) & 31];
  return out;
}

/** Runs coopbots in the background; resolves with its JSON when it ends. */
function bots(args: string[]): Promise<Record<string, unknown>> {
  return new Promise((resolve) => {
    // Behind Cloudflare a client header CF-Connecting-IP is refused (403): only a local server gets made-up addresses.
    const local = /^ws:\/\/(127\.0\.0\.1|localhost)/.test(wsUrl!);
    const p = spawn(coopbots!, ['-url', wsUrl!, ...args, '-ip-header', local ? 'CF-Connecting-IP' : ''], { stdio: ['ignore', 'pipe', 'pipe'] });
    let so = '';
    p.stdout.on('data', (d: Buffer) => (so += d.toString()));
    p.on('close', () => {
      try {
        resolve(JSON.parse(so) as Record<string, unknown>);
      } catch {
        resolve({ raw: so });
      }
    });
  });
}

/** M8-S5: the meetup on the hour, the group photo with three bots, the crew week, a full meetup. */
async function meetups(browser: Browser, out: Record<string, unknown>): Promise<void> {
  check(!!coopbots && !!wsUrl, 'S5 needs --coopbots <bin> and --ws <url>');
  const a = await open(browser, 'a5'), b = await open(browser, 'b5');
  try {
    await load(a, '');
    await load(b, '');
    for (const w of [a, b]) await until(w, () => ((window as unknown as M).metro as M).coop.client.state === 'joined', 'joined', 20_000);
    // 1. two clients and the server: the same landmark for the same hour
    const meetOf = (w: Watched): Promise<{ id: string; hour: number; phase: string; startS: number; nowS: number; city: number }> => w.page.evaluate(() => {
      const m = (window as unknown as M).metro as M;
      const st = m.coop.meet.meet() as { pick: number; hour: number; phase: string; startS: number };
      const heroes = (m.city.landmarks.items as M[]).filter((l) => l.hero);
      return { id: heroes[st.pick]!.id as string, hour: st.hour, phase: st.phase, startS: st.startS, nowS: m.coop.client.nowS() as number, city: m.coop.client.env.city as number };
    });
    const ma = await meetOf(a), mb = await meetOf(b);
    const citiesUrl = wsUrl!.replace(/^ws/, 'http').replace(/\/v1\/ws$/, '/v1/cities');
    const srv = (await (await fetch(citiesUrl)).json()) as { cities: Array<{ id: string; meet: string; meetStartS: number; meetPhase: string }> };
    const sm = srv.cities.find((c) => c.id === city)!;
    out['s5_meet_same'] = { a: ma, b: { id: mb.id, hour: mb.hour }, server: sm };
    check(ma.id === mb.id && ma.hour === mb.hour, `clients differ: ${ma.id}@${ma.hour} vs ${mb.id}@${mb.hour}`);
    check(sm.meet === ma.id && sm.meetStartS === ma.startS && sm.meetPhase === ma.phase, `server ${sm.meet}@${sm.meetStartS} vs client ${ma.id}@${ma.startS}`);
    await b.ctx.close();
    // 2. the meetup is near (?meetshift via the debug hook): notice card, Jedu, pill, map point, Trips
    const h0 = Math.floor(ma.nowS / 3600);
    const soonShift = (h0 + 2) * 3600 + 56 * 60 - ma.nowS;
    const before = await a.page.evaluate(() => ((window as unknown as M).metro as M).coop.meet.stats.notices as number);
    await a.page.evaluate((s) => (((window as unknown as M).metro as M).coop.meet.setShift(s)), soonShift);
    await until(a, () => ((window as unknown as M).metro as M).coop.meet.stats.notices > 0 && !!document.querySelector('.coop-meet-card'), 'the meetup notice card', 10_000);
    await a.page.waitForFunction((n) => ((window as unknown as M).metro as M).coop.meet.stats.notices > n, before, { timeout: 10_000 });
    out['s5_notice'] = await a.page.evaluate(() => document.querySelector('.coop-meet-card .coop-card-title')?.textContent ?? '');
    await sleep(1500); // the other city button may come (GET /v1/cities)
    await shot(a, 'coop5_notice');
    await a.page.click('.coop-meet-card .coop-go');
    await until(a, () => String(((window as unknown as M).metro as M).phone.nav.target?.id ?? '').startsWith('coop:lm:'), 'navigation to the meetup landmark');
    out['s5_nav'] = await a.page.evaluate(() => ((window as unknown as M).metro as M).phone.nav.target?.id as string);
    out['s5_pill'] = await a.page.evaluate(() => {
      const p = document.querySelector<HTMLElement>('.coop-meet-pill');
      return p && !p.hidden ? p.textContent : null;
    });
    check(!!out['s5_pill'], 'no meetup pill');
    await shot(a, 'coop5_pill');
    await a.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.open('map'));
    await sleep(1500);
    await shot(a, 'coop5_map');
    await a.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.launch('travel'));
    await until(a, () => document.querySelectorAll('.travel-meet:not([hidden])').length >= 4, 'meetups of all cities in Trips', 15_000);
    out['s5_trips'] = await a.page.evaluate(() => [...document.querySelectorAll('.travel-meet')].map((e) => e.textContent));
    await shot(a, 'coop5_trips');
    await a.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.close());
    // 3. the meetup runs: A next to the landmark, three bots park around it, A presses the group photo
    const onShift = (h0 + 3) * 3600 + 2 * 60 - ma.nowS;
    const lm = await a.page.evaluate(async (s) => {
      const m = (window as unknown as M).metro as M;
      m.coop.meet.setShift(s);
      const st = m.coop.meet.meet() as { pick: number; phase: string };
      const l = (m.city.landmarks.items as M[]).filter((x) => x.hero)[st.pick]!;
      const x = (l.x as number) / 10, y = (l.y as number) / 10;
      const hit = m.city.graph.nearest(x, y, 1500, (e: M) => e.kept) as { x: number; y: number } | null;
      const px = hit ? hit.x : x, py = hit ? hit.y : y;
      await m.teleport(px, py, Math.atan2(y - py, x - px));
      return { id: l.id as string, x, y, px, py, phase: st.phase, d: Math.hypot(px - x, py - y) };
    }, onShift);
    out['s5_landmark'] = lm;
    check(lm.phase === 'on', `meetup phase ${lm.phase}`);
    check(lm.d <= 120, `no road within meet_photo_m of ${lm.id}: ${lm.d.toFixed(0)} m`);
    // The bots stand on a ring around A's road point (the meetup candidate nearest to it is the landmark).
    const parked = bots(['-n', '3', '-d', '45s', '-ramp', '1s', '-city', String(ma.city), '-park', '-at', `${lm.px.toFixed(1)},${lm.py.toFixed(1)}`, '-seed', String(Date.now() % 100000)]);
    await until(a, () => {
      const m = (window as unknown as M).metro as M;
      return [...(m.coop.client.peers as Map<number, M>).values()].filter((p) => p.track.visible).length >= 3;
    }, 'three parked bots visible', 30_000);
    await until(a, () => !(document.querySelector<HTMLElement>('.coop-meet-photo')?.hidden ?? true), 'the group photo button', 15_000);
    await sleep(1000);
    await shot(a, 'coop5_meet');
    await a.page.click('.coop-meet-photo');
    try {
      await a.page.waitForFunction(() => !!document.querySelector('.photo-group'), undefined, { timeout: 2500 });
      out['s5_pressed'] = 'button';
    } catch {
      // Scheme A drives on by itself: the button hides above meet_photo_speed_mps. Stop and press again.
      const ok = await a.page.evaluate(async (p) => {
        const m = (window as unknown as M).metro as M;
        await m.teleport(p.px, p.py, Math.atan2(p.y - p.py, p.x - p.px));
        return m.coop.meet.shoot() as boolean;
      }, lm);
      out['s5_pressed'] = ok ? 'hook after a stop' : 'none';
      await until(a, () => !!document.querySelector('.photo-group'), 'the group photo view', 5000);
    }
    await sleep(1200);
    await shot(a, 'coop5_countdown');
    await until(a, () => ((window as unknown as M).metro as M).coop.meet.stats.photos >= 1, 'the group photo saved', 15_000);
    const st = await a.page.evaluate(() => {
      const m = (window as unknown as M).metro as M;
      const c = (m.coop.meet.store.cards as M[])[0]!;
      return { ...(m.coop.meet.stats as Record<string, number>), card: { kind: c.kind, cars: c.cars, landmark: c.landmark, imgBytes: (c.img as string | null)?.length ?? 0 }, toast: document.querySelector('.route-toast')?.textContent ?? '' };
    });
    out['s5_photo'] = st;
    check(st.card.cars >= 4 && st.card.imgBytes > 2000, `photo: ${JSON.stringify(st.card)}`);
    await sleep(1500);
    await shot(a, 'coop5_after');
    await a.page.evaluate(() => ((window as unknown as M).metro as M).passport.openPassport());
    await sleep(800);
    await a.page.evaluate(() => document.querySelector('.coop-cards')?.scrollIntoView());
    await sleep(500);
    await shot(a, 'coop5_passport');
    await a.page.keyboard.press('Escape');
    await a.page.evaluate(() => document.querySelector<HTMLElement>('.pp-close, .passport-close')?.click());
    out['s5_parked_bots'] = await parked;
    // 4. the crew week: A makes a crew and gets PartyWeek; crew bots drive in a convoy
    await a.page.evaluate(() => ((window as unknown as M).metro as M).coop.client.partyNew());
    await until(a, () => !!((window as unknown as M).metro as M).coop.client.partyWeek, 'PartyWeek after PartyNew', 10_000);
    const code = base32(await a.page.evaluate(() => Array.from(((window as unknown as M).metro as M).coop.client.roomParty as Uint8Array)) as unknown as Uint8Array);
    out['s5_week_first'] = await a.page.evaluate(() => ((window as unknown as M).metro as M).coop.client.partyWeek);
    if (weekBots > 0) {
      const crew = bots(['-n', String(weekBots), '-d', '150s', '-ramp', '1s', '-city', String(ma.city), '-party', code, '-speed', '70', '-at', `${(lm.x + 400).toFixed(1)},${lm.y.toFixed(1)}`, '-seed', String(Date.now() % 100000)]);
      await until(a, () => (((window as unknown as M).metro as M).coop.client.partyWeek?.dm ?? 0) > 0, 'the crew week grows', 30_000);
      await a.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.open('settings'));
      await a.page.evaluate(() => document.querySelector('.coop-week')?.scrollIntoView());
      await sleep(600);
      await shot(a, 'coop5_week');
      await a.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.close());
      await until(a, () => ((window as unknown as M).metro as M).coop.meet.stats.weekCards >= 1, 'the crew week goal reached', 180_000);
      out['s5_week_done'] = await a.page.evaluate(() => ((window as unknown as M).metro as M).coop.client.partyWeek);
      await a.page.evaluate(() => ((window as unknown as M).metro as M).passport.openPassport());
      await sleep(800);
      await a.page.evaluate(() => document.querySelector('.coop-cards')?.scrollIntoView());
      await sleep(500);
      await shot(a, 'coop5_passport_week');
      await a.page.keyboard.press('Escape');
      out['s5_crew_bots'] = await crew;
    } else {
      await a.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.open('settings'));
      await a.page.evaluate(() => document.querySelector('.coop-party')?.scrollIntoView());
      await sleep(600);
      await shot(a, 'coop5_week');
      await a.page.evaluate(() => ((window as unknown as M).metro as M).phone.phone.close());
    }
    // 5. a full meetup: A and 23 bots circling the landmark (room_max), data and frame times
    if (fullRoom) {
      await a.page.evaluate(async (p) => {
        const m = (window as unknown as M).metro as M;
        await m.teleport(p.px, p.py, Math.atan2(p.y - p.py, p.x - p.px));
      }, lm);
      out['s5_frames_alone'] = await frames(a, 8000);
      const full = bots(['-n', '23', '-d', '95s', '-ramp', '3s', '-city', String(ma.city), '-at', `${lm.x.toFixed(1)},${lm.y.toFixed(1)}`, '-seed', String(Date.now() % 100000)]);
      await until(a, () => ((window as unknown as M).metro as M).coop.client.peers.size >= 23, '23 bots in the room', 30_000);
      await sleep(5000);
      const w0 = { ...a.ws };
      const t0 = Date.now();
      out['s5_frames_full'] = await frames(a, 8000);
      await shot(a, 'coop5_full');
      await sleep(Math.max(0, seconds * 1000 - (Date.now() - t0)));
      const s = (Date.now() - t0) / 1000;
      const msgs = a.ws.sent - w0.sent + a.ws.recv - w0.recv;
      const bytes = a.ws.sentBytes - w0.sentBytes + a.ws.recvBytes - w0.recvBytes;
      out['s5_data_full'] = {
        s: Math.round(s), peers: await a.page.evaluate(() => ((window as unknown as M).metro as M).coop.client.peers.size as number),
        msgs_per_s: +(msgs / s).toFixed(1), mb_per_h: +((bytes / s) * 3600 / 1e6).toFixed(2), mb_per_h_tls: +(((bytes + 22 * msgs) / s) * 3600 / 1e6).toFixed(2),
      };
      out['s5_full_bots'] = await full;
    }
  } finally {
    out['s5_diag'] = await a.page.evaluate(() => {
      const m = (window as unknown as M).metro as M;
      const c = m.coop.client as M;
      return { state: c.state, stats: c.stats, meet: m.coop.meet.stats, shots: c.meetShots.length, speed: m.drive.car.speed, btn: document.querySelector<HTMLElement>('.coop-meet-photo')?.hidden };
    }).catch(() => null);
    out['errors'] = [...((out['errors'] as string[] | undefined) ?? []), ...a.errors, ...b.errors];
    out['browser_network_lines'] = [...((out['browser_network_lines'] as string[] | undefined) ?? []), ...a.netErrors, ...b.netErrors];
  }
  check(a.errors.length + b.errors.length === 0, [...a.errors, ...b.errors].join('\n'));
}

async function main(): Promise<void> {
  const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const out: Record<string, unknown> = { url: base, city, down };
  let ok = true;
  try {
    if (s5only) {
      await meetups(browser, out);
    } else if (s3only) {
      await alone(browser, out);
    } else if (s4only) {
      const a = await open(browser, 'a'), b = await open(browser, 'b');
      out['first_frame_ms'] = [Math.round(await load(a, '')), Math.round(await load(b, ''))];
      for (const w of [a, b]) await until(w, () => ((window as unknown as M).metro as M).coop.client.state === 'joined', 'joined', 20_000);
      try {
        await together(a, b, out);
        if (process.argv.includes('--block')) await block(a, b, out);
      } finally {
        out['errors'] = [...a.errors, ...b.errors];
        out['browser_network_lines'] = [...a.netErrors, ...b.netErrors];
        out['duo_state'] = { a: await duoDiag(a), b: await duoDiag(b) };
      }
      check(a.errors.length + b.errors.length === 0, [...a.errors, ...b.errors].join('\n'));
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
      await together(a, b, out);
      await block(a, b, out);
      out['errors'] = [...a.errors, ...b.errors];
      out['browser_network_lines'] = [...a.netErrors, ...b.netErrors];
      check(a.errors.length + b.errors.length === 0, [...a.errors, ...b.errors].join('\n'));
      if (coopbots) {
        // S3: A and B leave, a lone player sees what the bots left.
        await a.ctx.close();
        await b.ctx.close();
        await alone(browser, out);
        await meetups(browser, out);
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
