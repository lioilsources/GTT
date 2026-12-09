// Showcase video recorder (docs: web/scripts/showcase/README.md).
// Usage: npm run build && npx tsx scripts/showcase.ts --shots shots.json --out <dir> [--url <preview>] [--only a,b]
// Records each shot of a shot list frame by frame in headless Chromium (?debug build, debug HUD hidden):
// the page clock is a Playwright fake clock, so every video frame advances the game by exactly 1/fps s
// however slow the machine is. A small pilot drives the car along the road graph to a target (landmark,
// spot or point) and can drift at corners or spin donuts. Each shot gives <out>/<id>.mp4 (H.264, no audio)
// and <out>/<id>.json (per-frame log: car speed, skid marks added, radio and postcard events) for the
// sound mix. Frames are piped to ffmpeg, nothing per frame is written to disk.
import { spawn, type ChildProcess } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { chromium, type Browser, type Page } from 'playwright';

const webDir = join(dirname(fileURLToPath(import.meta.url)), '..');

/** Where the shot starts: a landmark, a spot or a point (m), optionally moved along the route. */
interface Place {
  /** A named road (e.g. a bridge): its point furthest to `pick` (default east). */
  road?: string;
  pick?: 'east' | 'west' | 'north' | 'south';
  landmark?: string;
  spot?: string;
  x?: number;
  y?: number;
}

/** A timed action inside a shot (t in shot seconds). */
type Action =
  | { t: number; camera: 'topdown' | 'high' | 'chase' | 'cockpit' }
  | { t: number; drive: Place; speed?: number }
  | { t: number; donut: number; dir?: 1 | -1 }
  | { t: number; drift: boolean }
  | { t: number; boost: boolean }
  | { t: number; brake: number }
  | { t: number; radio: true }
  | { t: number; passport: boolean }
  | { t: number; postcard: string }
  | { t: number; hop: true }
  | { t: number; night: boolean }
  | { t: number; phone: string | false };

/** A minigame shot: `?mg=<id>` in the Gallery, played by a random "monkey" (clicks on live controls, flicks on canvases). */
export interface MgShot {
  id: string;
  mg: string;
  orient: 'portrait' | 'landscape';
  seconds: number;
  fps?: number;
  seed?: number;
  level?: number;
  /** Seconds of play before the first recorded frame. */
  preroll?: number;
  /** Seconds between monkey moves (default 0.6). */
  every?: number;
  /** tap: board, card and tile games (taps on the board); flick: throws and swipes (default). */
  mode?: 'tap' | 'flick';
}

export interface Shot {
  id: string;
  city: string;
  orient: 'portrait' | 'landscape';
  seconds: number;
  fps?: number;
  camera?: 'topdown' | 'high' | 'chase' | 'cockpit';
  /** Start point; the car is put on the nearest road, facing `toward` (or along the road). */
  from: Place;
  /** First drive target (same as an action at t = 0). */
  to?: Place;
  speed?: number;
  /** Drift through corners sharper than 50° on the way (handbrake + counter-steer). */
  drift?: boolean;
  /** Skip this many metres of the route before recording (start in motion). */
  skipM?: number;
  /** Start this many metres before the end of the route instead (approach to a landmark). */
  startBeforeM?: number;
  /** Seconds a postcard stays before the shot taps it away (default 2; the game would keep it 6 s). */
  postcardS?: number;
  /** Seconds the car drives before the first recorded frame (it is moving when the clip starts). */
  preroll?: number;
  weather?: string;
  /** Car id from content/cars (default: the save's car). */
  car?: string;
  /** Presentation-only tuning overrides for this shot, e.g. {"camera.cockpit.horizonFrac": 0.65}. Rules untouched. */
  tune?: Record<string, number>;
  actions?: Action[];
}

const arg = (name: string): string | undefined => {
  const i = process.argv.indexOf(name);
  return i > 0 ? process.argv[i + 1] : undefined;
};

async function startPreview(): Promise<{ url: string; proc: ChildProcess }> {
  const port = 4173 + Math.floor(Math.random() * 500);
  const proc = spawn('npx', ['vite', 'preview', '--port', String(port), '--strictPort'], { cwd: webDir, stdio: 'pipe' });
  const url = `http://localhost:${port}/`;
  for (let i = 0; i < 120; i++) {
    try {
      if ((await fetch(url)).ok) return { url, proc };
    } catch {
      // not up yet
    }
    await new Promise((r) => setTimeout(r, 500));
  }
  proc.kill();
  throw new Error('vite preview did not start');
}

/** Debug-only HUD parts hidden in the video; hints marked as already shown. */
const CLEAN = `
  try {
    localStorage.setItem('metropole:boostHint', '99');
    localStorage.setItem('metropole:uturnHint', '99');
  } catch {}
  addEventListener('DOMContentLoaded', () => {
    const s = document.createElement('style');
    s.textContent = '#perf,#debug-cash,#flow-stuck-copy,#test-drive-hud,#btn-scheme,#btn-respawn,#btn-night,.sc-hide{display:none !important}';
    document.head.append(s);
  });
`;

/**
 * The in-page pilot (plain JS, runs in the page): wraps drive.update so the shot input goes into
 * every fixed step. Route = Dijkstra over the road graph (one-way edges respected when possible).
 */
const PILOT = String.raw`
(() => {
  const m = window.metro, g = m.city.graph, tn = m.tuning, b = tn.bench;
  const P = window.__pilot = {
    pts: null, cum: null, s: 0, speed: 14, drift: false, driftLeft: 0, donut: 0, donutDir: 1,
    boost: false, brake: 0, hop: false, frames: [], skidsSeen: m.drive.skidsVersion, done: false,
  };
  const nodeCount = g.nodeXY.length >> 1;
  P.nearestNode = (x, y) => {
    let best = -1, bd = Infinity;
    for (let i = 0; i < nodeCount; i++) {
      if (!g.nodeEdges[i].some((ei) => g.edges[ei].kept && !g.edges[ei].stairs)) continue;
      const d = (g.nodeXY[2 * i] - x) ** 2 + (g.nodeXY[2 * i + 1] - y) ** 2;
      if (d < bd) { bd = d; best = i; }
    }
    return best;
  };
  const route = (from, to, oneway) => {
    const dist = new Float64Array(nodeCount).fill(Infinity), prev = new Int32Array(nodeCount).fill(-1);
    const heap = [[0, from]];
    dist[from] = 0;
    while (heap.length) {
      // binary heap pop
      const top = heap[0], last = heap.pop();
      if (heap.length) {
        heap[0] = last;
        let i = 0;
        for (;;) {
          const l = 2 * i + 1, r = l + 1;
          let k = i;
          if (l < heap.length && heap[l][0] < heap[k][0]) k = l;
          if (r < heap.length && heap[r][0] < heap[k][0]) k = r;
          if (k === i) break;
          [heap[i], heap[k]] = [heap[k], heap[i]];
          i = k;
        }
      }
      const [d, u] = top;
      if (d > dist[u]) continue;
      if (u === to) break;
      for (const ei of g.nodeEdges[u]) {
        const e = g.edges[ei];
        if (!e.kept || e.stairs) continue;
        const fwd = e.from === u;
        if (oneway && e.oneway !== 0 && (e.oneway > 0) !== fwd) continue;
        const v = fwd ? e.to : e.from;
        // Prefer bigger roads a little (smoother, wider shots).
        const w = e.length * (e.lanes >= 2 ? 1 : 1.3);
        if (d + w < dist[v]) {
          dist[v] = d + w;
          prev[v] = ei;
          heap.push([d + w, v]);
          let i = heap.length - 1;
          while (i > 0) {
            const p = (i - 1) >> 1;
            if (heap[p][0] <= heap[i][0]) break;
            [heap[p], heap[i]] = [heap[i], heap[p]];
            i = p;
          }
        }
      }
    }
    if (dist[to] === Infinity) return null;
    const edges = [];
    for (let v = to; v !== from;) {
      const ei = prev[v];
      edges.push(ei);
      const e = g.edges[ei];
      v = e.from === v ? e.to : e.from;
    }
    edges.reverse();
    const pts = [g.nodeXY[2 * from], g.nodeXY[2 * from + 1]];
    let node = from;
    for (const ei of edges) {
      const e = g.edges[ei], fwd = e.from === node, k = e.pts.length >> 1;
      for (let j = 1; j < k; j++) {
        const i = fwd ? j : k - 1 - j;
        pts.push(e.pts[2 * i], e.pts[2 * i + 1]);
      }
      node = fwd ? e.to : e.from;
    }
    return pts;
  };
  P.plan = (x0, y0, x1, y1) => {
    const a = P.nearestNode(x0, y0), z = P.nearestNode(x1, y1);
    const pts = route(a, z, true) ?? route(a, z, false);
    if (!pts || pts.length < 4) return 0;
    P.pts = pts;
    P.cum = [0];
    for (let i = 2; i < pts.length; i += 2) P.cum.push(P.cum[P.cum.length - 1] + Math.hypot(pts[i] - pts[i - 2], pts[i + 1] - pts[i - 1]));
    P.s = 0;
    P.done = false;
    return P.cum[P.cum.length - 1];
  };
  P.length = () => (P.cum ? P.cum[P.cum.length - 1] : 0);
  P.at = (s) => {
    const c = P.cum, n = c.length;
    s = Math.max(0, Math.min(s, c[n - 1]));
    let lo = 0, hi = n - 1;
    while (hi - lo > 1) { const mid = (lo + hi) >> 1; if (c[mid] <= s) lo = mid; else hi = mid; }
    const seg = c[hi] - c[lo] || 1, t = (s - c[lo]) / seg;
    const ax = P.pts[2 * lo], ay = P.pts[2 * lo + 1], bx = P.pts[2 * hi], by = P.pts[2 * hi + 1];
    return { x: ax + (bx - ax) * t, y: ay + (by - ay) * t, dir: Math.atan2(by - ay, bx - ax) };
  };
  P.project = (x, y, s0, s1) => {
    const c = P.cum;
    let best = P.s, bd = Infinity;
    for (let i = 0; i < c.length - 1; i++) {
      if (c[i + 1] < s0 || c[i] > s1) continue;
      const ax = P.pts[2 * i], ay = P.pts[2 * i + 1], bx = P.pts[2 * i + 2], by = P.pts[2 * i + 3];
      const dx = bx - ax, dy = by - ay, L2 = dx * dx + dy * dy || 1;
      const t = Math.max(0, Math.min(1, ((x - ax) * dx + (y - ay) * dy) / L2));
      const d = (ax + dx * t - x) ** 2 + (ay + dy * t - y) ** 2;
      if (d < bd) { bd = d; best = c[i] + t * Math.sqrt(L2); }
    }
    return best;
  };
  /** Largest heading change on the route between s0 and s1 (rad). */
  P.turn = (s0, s1) => {
    const a = P.at(s0).dir;
    let mx = 0;
    for (let s = s0 + 4; s <= s1; s += 4) {
      let d = P.at(s).dir - a;
      while (d > Math.PI) d -= 2 * Math.PI;
      while (d < -Math.PI) d += 2 * Math.PI;
      mx = Math.max(mx, Math.abs(d));
    }
    return mx;
  };
  P.spawnOnRoute = (skip) => {
    const p = P.at(skip);
    P.s = skip;
    return p;
  };
  const wrap = (x) => { while (x > Math.PI) x -= 2 * Math.PI; while (x < -Math.PI) x += 2 * Math.PI; return x; };
  P.input = (input, dt) => {
    const car = m.drive.car;
    input.reset();
    if (P.hop) { P.hop = false; m.drive.tryHop(); }
    if (P.donut > 0) {
      P.donut -= dt;
      input.steer = P.donutDir;
      input.handbrake = car.speed > 6;
      input.throttle = 1;
      input.boost = true;
      return;
    }
    if (!P.pts || P.done) { input.brake = car.speed > 0.5 ? 1 : 0; input.handbrake = car.speed <= 0.5; return; }
    P.s = P.project(car.x, car.y, P.s - 10, P.s + 40);
    if (P.s >= P.length() - 6) { P.done = true; return; }
    const v = car.speed;
    const target = P.at(P.s + b.lookaheadM + b.lookaheadPerMps * v);
    const e = wrap(Math.atan2(target.y - car.y, target.x - car.x) - car.heading);
    input.steer = Math.min(1, Math.max(-1, -b.steerGain * e));
    const turn = P.turn(P.s, P.s + b.cornerLookaheadM);
    let want = P.speed;
    if (turn > b.cornerTurnRad && !P.drift) want = Math.min(want, b.cornerSpeedMps);
    if (P.drift && P.driftLeft <= 0 && turn > 0.9 && v > 11 && P.turn(P.s, P.s + 14) > 0.7) P.driftLeft = 0.55;
    if (P.driftLeft > 0) {
      P.driftLeft -= dt;
      input.handbrake = true;
      input.steer = e > 0 ? -1 : 1;
      return;
    }
    if (P.drift && turn > 0.9) want = Math.max(want, 17);
    input.boost = P.boost || v < want - 0.5;
    if (P.brake > 0) { input.brake = P.brake; return; }
    input.brake = Math.min(1, Math.max(0, (v - want) * b.brakePerMps));
  };
  const orig = m.drive.update.bind(m.drive);
  // The loop sets the player input before drive.update; the pilot replaces it on every frame.
  m.drive.update = (dt) => { if (dt > 0) P.input(m.drive.input, dt); orig(dt); };
  if (m.drive.traffic) m.drive.traffic.solid = false;
  if (m.drive.trams) m.drive.trams.solid = false;
})();
`;

/** Taps a shown postcard away once it has been up for `hold` frames; returns whether one is up. */
async function postcardTick(page: Page, state: { up: number }, hold: number): Promise<boolean> {
  const up = await page.evaluate(() => !!document.querySelector('.pp-postcard'));
  state.up = up ? state.up + 1 : 0;
  if (up && state.up > hold) {
    await page.evaluate(() => (document.querySelector('.pp-postcard') as HTMLElement | null)?.click());
    state.up = 0;
  }
  return up;
}

interface FrameLog {
  t: number;
  x: number;
  y: number;
  v: number;
  skid: boolean;
  cam: string;
}

async function place(page: Page, p: Place): Promise<{ x: number; y: number }> {
  return page.evaluate((p) => {
    const c = (window as any).metro.city;
    if (p.road) {
      // Direction to maximise (no named helpers here: tsx would wrap them in __name, unknown in the page).
      const k = p.pick ?? 'east';
      const ux = k === 'east' ? 1 : k === 'west' ? -1 : 0, uy = k === 'north' ? 1 : k === 'south' ? -1 : 0;
      let best: { x: number; y: number } | null = null;
      for (const e of c.graph.edges) {
        if (e.name !== p.road) continue;
        for (let i = 0; i < e.pts.length; i += 2) {
          if (!best || e.pts[i] * ux + e.pts[i + 1] * uy > best.x * ux + best.y * uy) best = { x: e.pts[i], y: e.pts[i + 1] };
        }
      }
      if (!best) throw new Error(`no road ${p.road}`);
      return best;
    }
    if (p.landmark) {
      const l = c.landmarks.items.find((l: any) => l.id === p.landmark);
      if (!l) throw new Error(`no landmark ${p.landmark}`);
      return { x: l.x / 10, y: l.y / 10 };
    }
    if (p.spot) {
      const s = c.spots.items.find((s: any) => s.id === p.spot);
      if (!s) throw new Error(`no spot ${p.spot}`);
      return { x: s.parkX / 10, y: s.parkY / 10 };
    }
    return { x: p.x ?? 0, y: p.y ?? 0 };
  }, p);
}

function ffmpeg(out: string, fps: number): { proc: ChildProcess; closed: Promise<number | null> } {
  const proc = spawn('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', String(fps), '-c:v', 'mjpeg', '-i', '-',
    '-c:v', 'libx264', '-preset', 'medium', '-crf', '16', '-pix_fmt', 'yuv420p', '-an', out], { stdio: ['pipe', 'inherit', 'inherit'] });
  return { proc, closed: new Promise((r) => proc.on('close', r)) };
}

async function shoot(browser: Browser, base: string, shot: Shot, outDir: string): Promise<void> {
  const fps = shot.fps ?? 30;
  const portrait = shot.orient === 'portrait';
  // Portrait: a phone at DPR 3, 360 × 640 (1080 × 1920). Landscape: a keyboard device at DPR 3,
  // 640 × 360 (1920 × 1080), so the touch pads stay hidden (specs/controls.md v4).
  const ctx = await browser.newContext({
    viewport: portrait ? { width: 360, height: 640 } : { width: 640, height: 360 },
    deviceScaleFactor: 3,
    isMobile: portrait,
    hasTouch: portrait,
    locale: 'cs-CZ',
  });
  await ctx.addInitScript(CLEAN);
  const page = await ctx.newPage();
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(e.message));
  const q = new URLSearchParams({ city: shot.city, weather: shot.weather ?? 'clear', camera: shot.camera ?? 'chase' });
  await page.goto(`${base}?debug&nointro&solo&${q}`, { waitUntil: 'load' });
  await page.waitForFunction(() => (window as any).metro?.timing().firstFrameMs > 0, undefined, { timeout: 180000 });
  await page.evaluate(() => {
    for (const b of Array.from(document.querySelectorAll('#buttons button'))) {
      const t = (b as HTMLElement).innerText.trim();
      if (t === '⌫' || t === 'Tuning' || t === 'Ladění' || t.startsWith('+')) b.classList.add('sc-hide');
    }
  });
  await page.evaluate(PILOT);
  if (shot.tune) {
    await page.evaluate((tune) => {
      for (const [path, v] of Object.entries(tune)) {
        const keys = path.split('.');
        let o = (window as any).metro.tuning;
        for (const k of keys.slice(0, -1)) o = o[k];
        o[keys[keys.length - 1]!] = v;
      }
    }, shot.tune);
  }
  if (shot.car) {
    await page.evaluate((id) => {
      const m = (window as any).metro;
      m.carsHud.testDrive(id);
    }, shot.car);
  }
  // Route to the first target, car on the route start (or skipM along it).
  const from = await place(page, shot.from);
  const to = shot.to ? await place(page, shot.to) : null;
  await page.evaluate(async ({ from, to, skip, before, speed, drift }) => {
    const m = (window as any).metro, P = (window as any).__pilot;
    let x = from.x, y = from.y, h = 0;
    if (to && P.plan(from.x, from.y, to.x, to.y) > 0) {
      const p = P.spawnOnRoute(before > 0 ? Math.max(0, P.length() - before) : Math.min(skip, P.length() * 0.5));
      x = p.x; y = p.y; h = p.dir;
    } else {
      const n = P.nearestNode(from.x, from.y), g = m.city.graph;
      x = g.nodeXY[2 * n]; y = g.nodeXY[2 * n + 1];
      const e = g.edges[g.nodeEdges[n][0]];
      const k = e.from === n ? 1 : (e.pts.length >> 1) - 2;
      h = Math.atan2(e.pts[2 * k + 1] - y, e.pts[2 * k] - x);
    }
    P.speed = speed;
    P.drift = drift;
    await m.teleport(x, y, h);
  }, { from, to, skip: shot.skipM ?? 0, before: shot.startBeforeM ?? 0, speed: shot.speed ?? 16, drift: !!shot.drift });
  await page.clock.install();
  // Let the world settle (chunks, labels) and the car get going before the first frame.
  const pre = Math.round((shot.preroll ?? 1.5) * fps);
  const pc = { up: 0 };
  for (let i = 0; i < pre; i++) {
    await page.clock.runFor(1000 / fps);
    await postcardTick(page, pc, 0);
  }
  await page.waitForTimeout(300);

  const actions = [...(shot.actions ?? [])].sort((a, b) => a.t - b.t);
  const out = join(outDir, `${shot.id}.mp4`);
  const ff = ffmpeg(out, fps);
  const frames = Math.round(shot.seconds * fps);
  const log: FrameLog[] = [];
  const events: { t: number; kind: string; value?: unknown }[] = [];
  let ai = 0;
  for (let i = 0; i < frames; i++) {
    const t = i / fps;
    while (ai < actions.length && actions[ai]!.t <= t + 1e-6) {
      const a = actions[ai++]!;
      events.push({ t, kind: Object.keys(a).find((k) => k !== 't')!, value: Object.values(a)[1] });
      if ('camera' in a) await page.evaluate((c) => (window as any).metro.setCamera(c), a.camera);
      else if ('drive' in a) {
        const p = await place(page, a.drive);
        await page.evaluate(({ p, speed }) => {
          const m = (window as any).metro, P = (window as any).__pilot;
          P.plan(m.drive.car.x, m.drive.car.y, p.x, p.y);
          if (speed) P.speed = speed;
        }, { p, speed: a.speed });
      } else if ('donut' in a) await page.evaluate(({ s, d }) => Object.assign((window as any).__pilot, { donut: s, donutDir: d }), { s: a.donut, d: a.dir ?? 1 });
      else if ('drift' in a) await page.evaluate((d) => ((window as any).__pilot.drift = d), a.drift);
      else if ('boost' in a) await page.evaluate((d) => ((window as any).__pilot.boost = d), a.boost);
      else if ('brake' in a) await page.evaluate((d) => ((window as any).__pilot.brake = d), a.brake);
      else if ('hop' in a) await page.evaluate(() => ((window as any).__pilot.hop = true));
      else if ('radio' in a) await page.click('#btn-radio', { force: true, noWaitAfter: true });
      else if ('phone' in a) await page.evaluate((app) => { const p = (window as any).metro.phone.phone; if (app) p.open(app); else p.close(); }, a.phone);
      else if ('night' in a) await page.click('#btn-night', { force: true, noWaitAfter: true });
      else if ('passport' in a) {
        await page.evaluate((open) => {
          const m = (window as any).metro;
          if (open) m.passport.openPassport();
          else document.querySelectorAll<HTMLElement>('.passport-close, [data-close]').forEach((b) => b.click());
        }, a.passport);
      } else if ('postcard' in a) await page.evaluate((id) => (window as any).metro.passport.showPostcard?.(id), a.postcard);
    }
    await page.clock.runFor(1000 / fps);
    const card = await postcardTick(page, pc, Math.round((shot.postcardS ?? 2) * fps));
    if (card && pc.up === 1) events.push({ t, kind: 'postcard' });
    const st = await page.evaluate(() => {
      const m = (window as any).metro, P = (window as any).__pilot, c = m.drive.car;
      const skid = m.drive.skidsVersion !== P.skidsSeen;
      P.skidsSeen = m.drive.skidsVersion;
      return { x: c.x, y: c.y, v: c.speed, skid, cam: m.view.cameraMode ?? '' };
    });
    log.push({ t, ...st });
    const jpg = await page.screenshot({ type: 'jpeg', quality: 93 });
    if (!ff.proc.stdin!.write(jpg)) await new Promise((r) => ff.proc.stdin!.once('drain', r));
    if (i % (fps * 5) === 0) process.stdout.write(`  ${shot.id} frame ${i}/${frames} v=${st.v.toFixed(1)}\n`);
  }
  ff.proc.stdin!.end();
  const code = await ff.closed;
  await ctx.close();
  writeFileSync(join(outDir, `${shot.id}.json`), JSON.stringify({ shot, fps, events, errors, frames: log }));
  if (code !== 0) throw new Error(`ffmpeg exit ${code}`);
  console.log(`shot ${shot.id}: ${out} (${frames} frames)${errors.length ? ` page errors: ${errors.join('; ')}` : ''}`);
}


/** One random move: a click on a live control of the game, else a flick across its canvas or board. */
const MONKEY = String.raw`
((seed, mode) => {
  let r = seed >>> 0;
  const rnd = () => ((r = (r * 1664525 + 1013904223) >>> 0) / 4294967296);
  const vis = (el) => {
    const b = el.getBoundingClientRect();
    if (b.width < 6 || b.height < 6 || b.bottom < 0 || b.top > innerHeight) return null;
    const st = getComputedStyle(el);
    if (st.visibility === 'hidden' || st.pointerEvents === 'none' || el.disabled) return null;
    return b;
  };
  const host = document.body;
  // Intro and result sheets: "next" / "play" / "play again".
  const sheetBtn = [...host.querySelectorAll('button.mg-btn:not(.ghost)')].find((b) => vis(b));
  if (sheetBtn) return { click: sheetBtn.getBoundingClientRect() };
  const live = [...host.querySelectorAll('*')].filter((el) => {
    if (el.closest('.ghost') || el.title === document.title) return false;
    if (el.matches('button.round')) return false; // pause
    const clickable = el.onclick || el.onpointerdown || el.onpointerup || el.matches('button,[role=button]')
      || getComputedStyle(el).cursor === 'pointer';
    return clickable && vis(el);
  });
  const surfaces = [...host.querySelectorAll('canvas, svg')].map((el) => ({ el, b: vis(el) })).filter((x) => x.b && x.b.width * x.b.height > 20000);
  const big = surfaces.sort((a, b) => b.b.width * b.b.height - a.b.width * a.b.height)[0];
  if (mode === 'tap' && big && rnd() < 0.6) {
    const b = big.b;
    return { tap: [b.left + b.width * (0.05 + 0.9 * rnd()), b.top + b.height * (0.05 + 0.9 * rnd())] };
  }
  if (live.length && (rnd() < 0.75 || !surfaces.length)) {
    const el = live[Math.floor(rnd() * live.length)];
    return { click: el.getBoundingClientRect() };
  }
  if (surfaces.length) {
    surfaces.sort((a, b) => b.b.width * b.b.height - a.b.width * a.b.height);
    const b = surfaces[0].b;
    const x0 = b.left + b.width * (0.3 + 0.4 * rnd()), y0 = b.top + b.height * (0.65 + 0.25 * rnd());
    const ang = -Math.PI / 2 + (rnd() - 0.5) * 0.8, len = b.height * (0.25 + 0.35 * rnd());
    return { drag: [x0, y0, x0 + Math.cos(ang) * len, y0 + Math.sin(ang) * len], tap: rnd() < 0.3 ? [b.left + b.width * rnd(), b.top + b.height * rnd()] : null };
  }
  return null;
})
`;

async function monkeyMove(page: Page, seed: number, fps: number, mode = 'flick'): Promise<string> {
  const mv = await page.evaluate(`${MONKEY}(${seed}, '${mode}')`) as { click?: DOMRect; drag?: number[]; tap?: number[] | null } | null;
  if (!mv) return 'none';
  if (mv.click) {
    const b = mv.click;
    await page.mouse.click(b.x + b.width / 2, b.y + b.height / 2);
    return 'click';
  }
  if (mv.tap) {
    await page.mouse.click(mv.tap[0]!, mv.tap[1]!);
    // Board games that ask to confirm a move ("tap again to place") get the second tap.
    if (mode === 'tap') {
      await page.clock.runFor(100);
      await page.mouse.click(mv.tap[0]!, mv.tap[1]!);
    }
    return 'tap';
  }
  const [x0, y0, x1, y1] = mv.drag!;
  await page.mouse.move(x0!, y0!);
  await page.mouse.down();
  // A flick over ~0.2 s of game time, so the game sees its velocity.
  const n = 6;
  for (let i = 1; i <= n; i++) {
    await page.mouse.move(x0! + ((x1! - x0!) * i) / n, y0! + ((y1! - y0!) * i) / n);
    await page.clock.runFor(200 / n);
  }
  await page.mouse.up();
  void fps;
  return 'flick';
}

async function shootMinigame(browser: Browser, base: string, shot: MgShot, outDir: string): Promise<void> {
  const fps = shot.fps ?? 30;
  const portrait = shot.orient === 'portrait';
  const ctx = await browser.newContext({
    viewport: portrait ? { width: 360, height: 640 } : { width: 640, height: 360 },
    deviceScaleFactor: 3, isMobile: true, hasTouch: true, locale: 'cs-CZ',
  });
  await ctx.addInitScript(CLEAN);
  const page = await ctx.newPage();
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(e.message));
  await page.goto(`${base}?mg=${shot.mg}&seed=${shot.seed ?? 7}&level=${shot.level ?? 2}&nointro&solo`, { waitUntil: 'load' });
  await page.waitForTimeout(1500);
  await page.clock.install();
  const every = Math.max(1, Math.round((shot.every ?? 0.6) * fps));
  let k = 0;
  const pre = Math.round((shot.preroll ?? 2) * fps);
  for (let i = 0; i < pre; i++) {
    if (i % every === 0) await monkeyMove(page, (shot.seed ?? 7) * 1000 + k++, fps, shot.mode);
    await page.clock.runFor(1000 / fps);
  }
  const out = join(outDir, `${shot.id}.mp4`);
  const ff = ffmpeg(out, fps);
  const frames = Math.round(shot.seconds * fps);
  const moves: { t: number; kind: string }[] = [];
  // Frames that show a sheet (result "Prohra"/"Výhra", pause): the editor never cuts into them.
  const sheets: number[] = [];
  for (let i = 0; i < frames; i++) {
    if (i % every === 0) moves.push({ t: i / fps, kind: await monkeyMove(page, (shot.seed ?? 7) * 1000 + k++, fps, shot.mode) });
    await page.clock.runFor(1000 / fps);
    if (await page.evaluate(`!!document.querySelector('.mg-sheet:not([hidden])')`)) sheets.push(i);
    const jpg = await page.screenshot({ type: 'jpeg', quality: 93 });
    if (!ff.proc.stdin!.write(jpg)) await new Promise((r) => ff.proc.stdin!.once('drain', r));
  }
  ff.proc.stdin!.end();
  const code = await ff.closed;
  await ctx.close();
  writeFileSync(join(outDir, `${shot.id}.json`), JSON.stringify({ shot, fps, moves, sheets, errors }));
  if (code !== 0) throw new Error(`ffmpeg exit ${code}`);
  console.log(`minigame ${shot.id}: ${out}${errors.length ? ` page errors: ${errors.join('; ')}` : ''}`);
}

async function main(): Promise<void> {
  const shotsFile = arg('--shots');
  const outDir = arg('--out');
  if (!shotsFile || !outDir) throw new Error('usage: showcase --shots <shots.json> --out <dir> [--url <url>] [--only a,b] [--skip-existing]');
  mkdirSync(outDir, { recursive: true });
  const only = arg('--only')?.split(',');
  const shots = (JSON.parse(readFileSync(shotsFile, 'utf8')) as (Shot | MgShot)[]).filter((s) => !only || only.includes(s.id))
    .filter((s) => !process.argv.includes('--skip-existing') || !existsSync(join(outDir, `${s.id}.json`)));
  const preview = arg('--url') ? null : await startPreview();
  const base = arg('--url') ?? preview!.url;
  const gl = process.platform === 'darwin' ? ['--use-angle=metal', '--ignore-gpu-blocklist'] : ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'];
  const browser = await chromium.launch({ args: gl });
  let failed = 0;
  try {
    for (const s of shots) {
      try {
        if ('mg' in s) await shootMinigame(browser, base, s, outDir);
        else await shoot(browser, base, s, outDir);
      } catch (e) {
        failed++;
        console.error(`shot ${s.id} failed:`, e);
      }
    }
  } finally {
    await browser.close();
    preview?.proc.kill();
  }
  if (failed) throw new Error(`${failed} shot(s) failed`);
}

main().then(
  () => process.exit(0),
  (e: unknown) => {
    console.error(e);
    process.exit(1);
  },
);
