import { Prng } from '../rules/prng';

/**
 * Races, P0 (specs/race.md v1): one race per city as a pure state machine (phases, entries, grid,
 * checkpoints, laps, server bounds, standings), computer drivers on rails (`aiPos`) and the derby.
 * Integers only; `idiv` truncates toward zero like Go and Dart. Replays vectors/race.json, recorded
 * by the Go reference (server/coop/internal/race).
 */
export const RACE_SPEC_VERSION = 2;

export interface RaceTrack {
  /** Closed polyline of one lap in dm: x0, y0, x1, y1, … (a closing duplicate point is dropped). */
  pts: number[];
  /** Layer per point (−1 tunnel, 0 ground, +1 bridge). */
  layers: number[];
  /** Checkpoint distances from the start line in dm (Checkpoint.s_dm), cps[0] = 0. */
  cps: number[];
  laps: number;
}

export interface RaceAiConfig {
  sampleDm: number;
  laneDm: number;
  topDms: number[];
  latDms2: number[];
  accDms2: number[];
  brakeDms2: number[];
  paceSpreadPm: number;
  reactMs: number[];
  slips: number;
  slipMs: number[];
  slipDm: number;
}

export interface RaceDerbyConfig {
  hp: number;
  dvMin: number;
  dmgPerDms: number;
  sidePm: number;
  wallPm: number;
  dmgRateS: number;
  aiHitsMax: number;
  aiHitMsPerDms: number;
  aiHitMaxMs: number;
}

export interface RaceConfig {
  field: number;
  offerS: number;
  gatherS: number;
  lightsS: number;
  finishWindowS: number;
  /** v2: the window after the winner grows with the winner's time (missing = 0). */
  finishWindowPm?: number;
  timeCapS: number;
  clockTolMs: number;
  maxDms: number;
  graceS: number;
  points: number[];
  license: number[];
  gridRowDm: number;
  ai: RaceAiConfig;
  derby: RaceDerbyConfig;
  ncp?: number;
  lenDm?: number;
  track?: RaceTrack;
}

export interface RaceHit {
  k: number;
  ms: number;
  dv: number;
  by: string;
}

export type RaceOut = '' | 'gaveup' | 'away' | 'dnf' | 'wrecked';

export interface RaceEntry {
  id: string;
  ai: number;
  tier: number;
  grid: number;
  lap: number;
  cp: number;
  cpMs: number;
  lapMs: number;
  best: number;
  ms: number;
  out: RaceOut;
  hp: number;
  hpAt: number;
  td: number;
  wCps: number;
  wMs: number;
}

export type RacePhase = 'none' | 'open' | 'gather' | 'lights' | 'run' | 'done';

export interface RaceState {
  phase: RacePhase;
  t0: number;
  track: number;
  laps: number;
  collisions: boolean;
  fp: number;
  seed: number;
  level: number;
  slots: number;
  first: number;
  hits: RaceHit[];
  entries: RaceEntry[];
  last: string;
}

export interface RaceRow {
  id: string;
  ai: number;
  place: number;
  lap: number;
  cps: number;
  cpMs: number;
  ms: number;
  best: number;
  out: RaceOut;
  hp: number;
  td: number;
}

export interface AiPos {
  lap: number;
  s: number;
  x: number;
  y: number;
  dx: number;
  dy: number;
  layer: number;
  cps: number;
  cpMs: number;
  d: number;
  finish: number;
  wrecked: boolean;
  hp: number;
  best: number;
}

export interface RaceAward {
  points: number;
  stars: number;
  pts: number;
  tier: number;
  up: boolean;
  level: number;
}

export const idiv = (a: number, b: number): number => Math.trunc(a / b);
export const isqrt = (n: number): number => (n <= 0 ? 0 : Math.floor(Math.sqrt(n)));
export const mod = (a: number, n: number): number => ((a % n) + n) % n;

/** A track with its integer geometry (specs/race.md "Trať"). */
export class RaceLine {
  readonly x: number[] = [];
  readonly y: number[] = [];
  readonly l: number[] = [];
  readonly seg: number[] = [];
  readonly cum: number[] = [0];
  readonly len: number;
  readonly cps: number[] = [];
  readonly laps: number;

  constructor(t: RaceTrack, laps = t.laps) {
    if (t.pts.length % 2 !== 0 || t.pts.length < 6) throw new Error('race: track needs at least 3 points');
    let n = t.pts.length / 2;
    if (t.layers.length !== n) throw new Error('race: one layer per point');
    if (t.pts[0] === t.pts[2 * n - 2] && t.pts[1] === t.pts[2 * n - 1]) n--;
    for (let i = 0; i < n; i++) {
      this.x.push(t.pts[2 * i]!);
      this.y.push(t.pts[2 * i + 1]!);
      this.l.push(t.layers[i]!);
    }
    for (let i = 0; i < n; i++) {
      const j = (i + 1) % n;
      const dx = this.x[j]! - this.x[i]!, dy = this.y[j]! - this.y[i]!;
      const s = isqrt(dx * dx + dy * dy);
      if (s < 1) throw new Error('race: zero-length segment');
      this.seg.push(s);
      this.cum.push(this.cum[i]! + s);
    }
    this.len = this.cum[n]!;
    if (t.cps.length === 0 || t.cps[0] !== 0) throw new Error('race: cps[0] must be 0');
    t.cps.forEach((s, c) => this.cps.push(c > 0 && s >= this.len ? this.len - 1 : s));
    this.laps = laps;
    if (laps < 1) throw new Error('race: laps ≥ 1');
  }

  get n(): number {
    return this.x.length;
  }

  private segAt(s: number): number {
    let lo = 0, hi = this.n - 1;
    while (lo < hi) {
      const mid = (lo + hi + 1) >> 1;
      if (this.cum[mid]! <= s) lo = mid;
      else hi = mid - 1;
    }
    return lo;
  }

  /** pointAt(s) of the spec (s taken mod len): point, segment direction, its length and layer. */
  pointAt(s0: number): { x: number; y: number; dx: number; dy: number; layer: number; seg: number } {
    const s = mod(s0, this.len);
    const i = this.segAt(s), j = (i + 1) % this.n;
    const t = s - this.cum[i]!;
    const dx = this.x[j]! - this.x[i]!, dy = this.y[j]! - this.y[i]!;
    const seg = this.seg[i]!;
    return { x: this.x[i]! + idiv(dx * t, seg), y: this.y[i]! + idiv(dy * t, seg), dx, dy, layer: this.l[i]!, seg };
  }
}

/** A computer driver on rails (specs/race.md "aiPos"). Build once per race (and per new hit). */
export class RaceDriver {
  readonly back: number;
  readonly end: number;
  private readonly d: number[] = [];
  private readonly t: number[] = [];
  private readonly react: number;
  private readonly wins: Array<{ start: number; delta: number }> = [];
  readonly wrecked: boolean = false;
  readonly wreckAt: number = 0;
  readonly wreckBy: string = '';
  readonly hp: number = 0;
  private readonly maxT: number;

  constructor(
    private readonly line: RaceLine,
    ai: RaceAiConfig,
    dc: RaceDerbyConfig,
    gridRowDm: number,
    level: number,
    seed: number,
    private readonly k: number,
    grid: number,
    hits: readonly RaceHit[],
    private readonly laneDm = ai.laneDm,
  ) {
    const l = line;
    const lv = Math.max(0, Math.min(4, level - 1));
    const top = ai.topDms[lv]!, lat = ai.latDms2[lv]!, acc = ai.accDms2[lv]!, brake = ai.brakeDms2[lv]!;
    this.back = (idiv(grid, 2) + 1) * gridRowDm;
    this.end = this.back + l.laps * l.len;
    const sd = ai.sampleDm;
    const m = idiv(this.end + sd - 1, sd);
    for (let i = 0; i <= m; i++) this.d.push(Math.min(i * sd, this.end));
    const lim: number[] = [];
    for (let i = 0; i <= m; i++) {
      const s = mod(this.d[i]! - this.back, l.len);
      const a = l.pointAt(s - sd), b = l.pointAt(s), c = l.pointAt(s + sd);
      const ab = isqrt((b.x - a.x) ** 2 + (b.y - a.y) ** 2);
      const bc = isqrt((c.x - b.x) ** 2 + (c.y - b.y) ** 2);
      const ca = isqrt((a.x - c.x) ** 2 + (a.y - c.y) ** 2);
      const cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
      const v = cross === 0 ? top : Math.min(top, isqrt(idiv(lat * ab * bc * ca, 2 * Math.abs(cross))));
      lim.push(Math.max(v, 1));
    }
    const v = new Array<number>(m + 1).fill(0);
    for (let i = 0; i < m; i++) v[i + 1] = Math.min(lim[i + 1]!, isqrt(v[i]! * v[i]! + 2 * acc * (this.d[i + 1]! - this.d[i]!)));
    for (let i = m - 1; i >= 1; i--) v[i] = Math.min(v[i]!, isqrt(v[i + 1]! * v[i + 1]! + 2 * brake * (this.d[i + 1]! - this.d[i]!)));
    const r = new Prng((seed ^ k) >>> 0);
    const pace = 1000 - ai.paceSpreadPm + r.nextInt(2 * ai.paceSpreadPm + 1);
    this.react = ai.reactMs[0]! + r.nextInt(ai.reactMs[1]! - ai.reactMs[0]! + 1);
    const slip = new Array<number>(m).fill(0);
    const w = Math.max(1, idiv(ai.slipDm, sd));
    for (let lap = 0; lap < l.laps; lap++) {
      for (let j = 0; j < ai.slips; j++) {
        const p = r.nextInt(idiv(l.len, sd));
        const delta = ai.slipMs[0]! + r.nextInt(ai.slipMs[1]! - ai.slipMs[0]! + 1);
        const m0 = idiv(this.back + lap * l.len, sd) + p;
        for (let q = 0; q < w; q++) {
          if (m0 + q < m) slip[m0 + q] = slip[m0 + q]! + idiv(delta, w) + (q === 0 ? delta - w * idiv(delta, w) : 0);
        }
      }
    }
    this.t.push(0);
    for (let i = 0; i < m; i++) {
      const dt = idiv(2 * (this.d[i + 1]! - this.d[i]!) * 1000, Math.max(1, v[i]! + v[i + 1]!));
      this.t.push(this.t[i]! + idiv(dt * 1000, pace) + slip[i]!);
    }
    this.maxT = this.t[m]!;
    const mine = hits.filter((h) => h.k === k);
    // Stable sort by time keeps equal times in list order (as the spec and Go's insertion sort).
    const sorted = mine.map((h, i) => ({ h, i })).sort((a, b) => a.h.ms - b.h.ms || a.i - b.i).map((x) => x.h).slice(0, dc.aiHitsMax);
    let lastEnd = -Number.MAX_SAFE_INTEGER;
    let hp = 0;
    for (const h of sorted) {
      if (this.e(h.ms) >= this.maxT) continue;
      hp += Math.max(0, h.dv - dc.dvMin) * dc.dmgPerDms;
      if (hp >= dc.hp) {
        hp = dc.hp;
        this.wrecked = true;
        this.wreckAt = h.ms;
        this.wreckBy = h.by;
        break;
      }
      const delta = Math.min(dc.aiHitMaxMs, h.dv * dc.aiHitMsPerDms);
      const start = Math.max(h.ms, lastEnd);
      this.wins.push({ start, delta });
      lastEnd = start + 2 * delta;
    }
    this.hp = hp;
  }

  /** The driver's own clock at race time t. */
  private e(t: number): number {
    let x = t - this.react;
    for (const w of this.wins) x -= Math.min(w.delta, idiv(Math.max(0, t - w.start), 2));
    return x;
  }

  /** Smallest t ≥ 0 with e(t) ≥ tau. */
  private eInv(tau: number): number {
    let hi = Math.max(0, tau) + this.react;
    for (const w of this.wins) hi += 2 * w.delta;
    let lo = 0;
    while (lo < hi) {
      const mid = Math.floor((lo + hi) / 2);
      if (this.e(mid) >= tau) hi = mid;
      else lo = mid + 1;
    }
    return lo;
  }

  private tauAt(D: number): number {
    const m = this.d.length - 1;
    if (D >= this.end) return this.t[m]!;
    let lo = 0, hi = m - 1;
    while (lo < hi) {
      const mid = (lo + hi + 1) >> 1;
      if (this.d[mid]! <= D) lo = mid;
      else hi = mid - 1;
    }
    return this.t[lo]! + idiv((D - this.d[lo]!) * (this.t[lo + 1]! - this.t[lo]!), this.d[lo + 1]! - this.d[lo]!);
  }

  /** Race time of the last line crossing, −1 when wrecked. */
  finish(): number {
    return this.wrecked ? -1 : this.eInv(this.maxT);
  }

  /** aiPos at race time ms. */
  at(ms: number): AiPos {
    const l = this.line;
    const ncp = l.cps.length;
    const t = this.wrecked && this.wreckAt < ms ? this.wreckAt : ms;
    const tau = this.e(t);
    const m = this.d.length - 1;
    let D: number;
    let done = false;
    if (tau <= 0) D = 0;
    else if (tau >= this.maxT) {
      D = this.end;
      done = true;
    } else {
      let lo = 0, hi = m - 1;
      while (lo < hi) {
        const mid = (lo + hi + 1) >> 1;
        if (this.t[mid]! <= tau) lo = mid;
        else hi = mid - 1;
      }
      D = this.d[lo]! + idiv((tau - this.t[lo]!) * (this.d[lo + 1]! - this.d[lo]!), this.t[lo + 1]! - this.t[lo]!);
    }
    const x0 = D - this.back;
    const s = mod(x0, l.len);
    let lap = 0, cps = 0;
    if (x0 >= 0) {
      lap = Math.min(l.laps, idiv(x0, l.len));
      if (done) cps = l.laps * ncp;
      else {
        let n = 0;
        for (let c = 1; c < ncp; c++) if (l.cps[c]! <= s) n++;
        cps = lap * ncp + n;
      }
    }
    let cpMs = 0;
    if (cps > 0) {
      const cl = idiv(cps - 1, ncp), c = (cps - 1) % ncp;
      const dc = c === ncp - 1 ? this.back + (cl + 1) * l.len : this.back + cl * l.len + l.cps[c + 1]!;
      cpMs = this.eInv(this.tauAt(dc));
    }
    let best = -1;
    for (let q = 0; q < lap; q++) {
      const a = this.eInv(this.tauAt(this.back + q * l.len));
      const b = this.eInv(this.tauAt(this.back + (q + 1) * l.len));
      if (best < 0 || b - a < best) best = b - a;
    }
    const p = l.pointAt(s);
    const off = (mod(this.k, 3) - 1) * this.laneDm;
    return {
      lap, s, x: p.x + idiv(-p.dy * off, p.seg), y: p.y + idiv(p.dx * off, p.seg), dx: p.dx, dy: p.dy, layer: p.layer,
      cps, cpMs, d: D, finish: done ? this.eInv(this.maxT) : -1,
      wrecked: this.wrecked && this.wreckAt <= ms, hp: this.hp, best,
    };
  }
}

/**
 * Time after the first finish (ms) the others have to finish (specs/race.md "tick", v2); it
 * applies only with at least two people in the field.
 */
export function raceWindow(c: Pick<RaceConfig, 'finishWindowS' | 'finishWindowPm'>, first: number): number {
  return Math.max(c.finishWindowS * 1000, idiv(first * (c.finishWindowPm ?? 0), 1000));
}

/** Licence class of pts: 0 = D … 4 = S (specs/race.md "award"). */
export function raceTier(license: readonly number[], pts: number): number {
  let t = 0;
  license.forEach((v, i) => {
    if (v <= pts) t = i;
  });
  return t;
}

/** award{place, finished, pts}: licence points, loop stars, new total, class and next level. */
export function raceAward(c: Pick<RaceConfig, 'points' | 'license'>, place: number, finished: boolean, pts: number): RaceAward {
  const points = finished && place >= 1 && place <= c.points.length ? c.points[place - 1]! : 0;
  const stars = !finished ? 0 : place === 1 ? 3 : place <= 3 ? 2 : 1;
  const total = pts + points;
  const tier = raceTier(c.license, total);
  return { points, stars, pts: total, tier, up: tier > raceTier(c.license, pts), level: tier + 1 };
}

/** aiName: indices into the name lists (adjectives, nouns) of computer driver k. */
export function raceAiName(seed: number, k: number, adj: number, noun: number): { adj: number; noun: number } {
  const r = new Prng((seed + 7919 * (k + 1)) >>> 0);
  const a = r.nextInt(adj);
  return { adj: a, noun: r.nextInt(noun) };
}

const human = (id: string, tier: number): RaceEntry => ({
  id, ai: -1, tier, grid: -1, lap: 0, cp: 0, cpMs: 0, lapMs: 0, best: -1, ms: -1, out: '', hp: 0, hpAt: 0, td: 0, wCps: 0, wMs: 0,
});

export const raceInit = (): RaceState => ({
  phase: 'none', t0: 0, track: -1, laps: 0, collisions: false, fp: 0, seed: 0, level: 1, slots: 0, first: -1, hits: [], entries: [], last: 'ok',
});

type Obj = Record<string, unknown>;
const num = (a: Obj, k: string): number => (typeof a[k] === 'number' ? (a[k] as number) : 0);
const str = (a: Obj, k: string): string => (typeof a[k] === 'string' ? (a[k] as string) : '');

/** The race of one city: config, measured line (null without a track) and the state. */
export class Race {
  readonly line: RaceLine | null;
  readonly ncp: number;
  readonly lenDm: number;
  s: RaceState = raceInit();

  constructor(readonly c: RaceConfig) {
    this.line = c.track ? new RaceLine(c.track) : null;
    this.ncp = this.line ? this.line.cps.length : (c.ncp ?? 0);
    this.lenDm = this.line ? this.line.len : (c.lenDm ?? 0);
    if (this.ncp < 1 || this.lenDm < 1) throw new Error('race: ncp and lenDm needed');
  }

  private find(id: string): number {
    return this.s.entries.findIndex((e) => e.id === id && e.ai < 0);
  }

  private humans(): number {
    return this.s.entries.filter((e) => e.ai < 0).length;
  }

  private cps(e: RaceEntry): number {
    return e.lap * this.ncp + e.cp;
  }

  /** Computer driver k on rails, or null without a track. */
  driver(k: number): RaceDriver | null {
    if (!this.line) return null;
    const e = this.s.entries.find((x) => x.ai === k);
    if (!e) return null;
    // Cached per driver: the profile only changes with the grid slot, level, seed, laps and hits
    // (hits are only appended), so a frame of the client builds no driver twice.
    const key = `${e.grid}|${this.s.level}|${this.s.seed}|${this.s.laps}|${this.s.hits.length}`;
    const hit = this.drivers.get(k);
    if (hit && hit.key === key) return hit.d;
    if (!this.lapLine || this.lapLine.laps !== this.s.laps) this.lapLine = new RaceLine(this.c.track!, this.s.laps);
    const d = new RaceDriver(this.lapLine, this.c.ai, this.c.derby, this.c.gridRowDm, this.s.level, this.s.seed, k, e.grid, this.s.hits);
    this.drivers.set(k, { key, d });
    return d;
  }

  private readonly drivers = new Map<number, { key: string; d: RaceDriver }>();

  /** Drops the cached drivers (a Spolu mirror reordered its hits to the server's order). */
  forgetDrivers(): void {
    this.drivers.clear();
  }
  private lapLine: RaceLine | null = null;

  private reset(): void {
    this.s = raceInit();
  }

  private fill(): void {
    const tiers = this.s.entries.map((e) => e.tier).sort((a, b) => a - b);
    const h = tiers.length;
    this.s.level = tiers[idiv(h - 1, 2)]! + 1;
    for (let k = 0; k < this.c.field - h; k++) {
      this.s.entries.push({ ...human(`ai${k}`, this.s.level - 1), ai: k, grid: h + k });
    }
  }

  /** Time transitions (specs/race.md "tick"). */
  tick(now: number): void {
    for (;;) {
      const s = this.s;
      const before = s.phase;
      switch (s.phase) {
        case 'open':
          if (now >= s.t0 - this.c.gatherS * 1000) {
            s.phase = 'gather';
            this.fill();
          }
          break;
        case 'gather':
          if (now >= s.t0 - this.c.lightsS * 1000) {
            s.phase = 'lights';
            for (const e of s.entries) if (e.ai < 0 && e.grid < 0) e.grid = s.slots++;
          }
          break;
        case 'lights':
          if (now >= s.t0) {
            s.phase = 'run';
            for (const e of s.entries) {
              e.lapMs = 0;
              e.cpMs = 0;
            }
          }
          break;
        case 'run': {
          const ms = now - s.t0;
          let first = -1;
          let settled = true;
          let humans = 0;
          for (const e of s.entries) {
            let f = e.ms;
            if (e.ai < 0) humans++;
            if (e.ai >= 0) {
              const d = this.driver(e.ai);
              if (!d) continue;
              const p = d.at(ms);
              f = p.finish;
              if (f < 0 && !p.wrecked) settled = false;
            } else if (f < 0 && e.out === '') settled = false;
            if (f >= 0 && (first < 0 || f < first)) first = f;
          }
          s.first = first;
          if (now >= s.t0 + this.c.timeCapS * 1000 || (humans >= 2 && first >= 0 && now >= s.t0 + first + raceWindow(this.c, first)) || settled) {
            s.phase = 'done';
          }
          break;
        }
        case 'done':
          if (now >= s.t0 + (this.c.timeCapS + this.c.finishWindowS) * 1000) this.reset();
          break;
      }
      if (this.s.phase === before) return;
    }
  }

  /** One action of specs/race.md "Akce" (changes the state; `last` tells the outcome). */
  apply(a: Obj): RaceState {
    this.s.last = 'ok';
    const now = num(a, 'now');
    switch (str(a, 'op')) {
      case 'tick':
        this.tick(now);
        break;
      case 'announce':
        this.tick(now);
        if (this.s.phase !== 'none') {
          this.s.last = 'busy';
          break;
        }
        Object.assign(this.s, {
          track: num(a, 'track'), laps: num(a, 'laps'), fp: num(a, 'fp'), seed: num(a, 'seed'), collisions: a['collisions'] === true,
          entries: [human(str(a, 'id'), num(a, 'tier'))],
        });
        if (a['alone'] === true) {
          this.s.phase = 'gather';
          this.s.t0 = now + this.c.gatherS * 1000;
          this.fill();
        } else {
          this.s.phase = 'open';
          this.s.t0 = now + (this.c.offerS + this.c.gatherS) * 1000;
        }
        break;
      case 'join': {
        this.tick(now);
        const id = str(a, 'id');
        if (this.s.phase !== 'open') this.s.last = 'closed';
        else if (this.find(id) >= 0) break;
        else if (this.humans() >= this.c.field) this.s.last = 'full';
        else if (num(a, 'fp') !== this.s.fp) this.s.last = 'pack';
        else this.s.entries.push(human(id, num(a, 'tier')));
        break;
      }
      case 'ready': {
        this.tick(now);
        const i = this.find(str(a, 'id'));
        const ph = this.s.phase;
        if (i < 0) this.s.last = 'unknown';
        else if (ph !== 'open' && ph !== 'gather' && ph !== 'lights') this.s.last = 'phase';
        else if (this.s.entries[i]!.grid < 0) this.s.entries[i]!.grid = this.s.slots++;
        break;
      }
      case 'cp':
        this.cp(a);
        this.tick(now);
        break;
      case 'leave': {
        this.tick(now);
        const i = this.find(str(a, 'id'));
        if (i < 0) {
          this.s.last = 'unknown';
          break;
        }
        if (this.s.phase === 'open' || this.s.phase === 'gather') {
          this.s.entries.splice(i, 1);
          if (this.humans() === 0) this.reset();
        } else if (this.s.phase === 'lights' || this.s.phase === 'run') {
          const e = this.s.entries[i]!;
          if (e.ms < 0 && e.out === '') e.out = str(a, 'why') as RaceOut;
          this.tick(now);
        }
        break;
      }
      case 'close':
        this.reset();
        break;
      case 'damage':
      case 'hp':
        this.damage(a);
        this.tick(now);
        break;
      case 'hit':
        this.hit(a);
        this.tick(now);
        break;
      default:
        throw new Error(`race: unknown op ${str(a, 'op')}`);
    }
    return this.s;
  }

  private cp(a: Obj): void {
    const s = this.s;
    if (s.phase !== 'run') {
      s.last = 'phase';
      return;
    }
    const i = this.find(str(a, 'id'));
    if (i < 0) {
      s.last = 'unknown';
      return;
    }
    const e = s.entries[i]!;
    if (e.ms >= 0 || e.out !== '') {
      s.last = 'order';
      return;
    }
    const lap = num(a, 'lap'), cp = num(a, 'cp'), ms = num(a, 'ms'), now = num(a, 'now');
    if (lap < e.lap || (lap === e.lap && cp >= 1 && cp <= e.cp)) {
      s.last = 'order';
      return;
    }
    let next = e.cp + 1;
    if (next >= this.ncp) next = 0;
    const clock = ms - (now - s.t0);
    if (lap !== e.lap || cp !== next || ms <= e.cpMs || Math.abs(clock) > this.c.clockTolMs ||
      (cp === 0 && ms - e.lapMs < idiv(this.lenDm * 1000, this.c.maxDms))) {
      e.out = 'dnf';
      s.last = 'bounds';
      return;
    }
    e.cp = cp;
    e.cpMs = ms;
    if (cp === 0) {
      const t = ms - e.lapMs;
      if (e.best < 0 || t < e.best) e.best = t;
      e.lap++;
      e.lapMs = ms;
      if (e.lap === s.laps) e.ms = ms;
    }
  }

  private damage(a: Obj): void {
    const s = this.s;
    const now = num(a, 'now');
    if (!(s.collisions && s.phase === 'run' && now - s.t0 >= this.c.graceS * 1000)) {
      s.last = 'phase';
      return;
    }
    const i = this.find(str(a, 'id'));
    if (i < 0) {
      s.last = 'unknown';
      return;
    }
    const e = s.entries[i]!;
    if (e.ms >= 0 || e.out !== '') {
      s.last = 'order';
      return;
    }
    const d = this.c.derby;
    const op = str(a, 'op');
    if (op === 'hp') {
      const hp = num(a, 'hp');
      if (hp < e.hp || hp > d.hp || (hp > e.hp && now - e.hpAt < d.dmgRateS * 1000)) {
        s.last = 'bounds';
        return;
      }
      e.hp = hp;
      e.hpAt = now;
    } else {
      const kind = str(a, 'kind');
      const pm = kind === 'side' ? d.sidePm : kind === 'wall' ? d.wallPm : 1000;
      e.hp = Math.min(d.hp, e.hp + idiv(Math.max(0, num(a, 'dv') - d.dvMin) * d.dmgPerDms * pm, 1000));
      e.hpAt = now;
    }
    if (e.hp === d.hp) {
      e.out = 'wrecked';
      e.wCps = this.cps(e);
      e.wMs = now - s.t0;
      const by = str(a, 'by');
      if (op === 'damage' && by !== e.id) {
        const j = this.find(by);
        if (j >= 0) s.entries[j]!.td++;
      }
    }
  }

  private hit(a: Obj): void {
    const s = this.s;
    const ms = num(a, 'ms');
    if (!s.collisions || s.phase !== 'run' || ms < this.c.graceS * 1000) {
      s.last = 'phase';
      return;
    }
    const k = num(a, 'k');
    if (!s.entries.some((e) => e.ai >= 0 && e.ai === k)) {
      s.last = 'unknown';
      return;
    }
    if (s.hits.filter((h) => h.k === k).length >= this.c.derby.aiHitsMax) {
      s.last = 'bounds';
      return;
    }
    s.hits.push({ k, ms, dv: num(a, 'dv'), by: str(a, 'by') });
  }

  /** Live order (after `done` the final one); `sMap` = drawn lap distance per id, or undefined. */
  standings(now: number, sMap?: Record<string, number>): RaceRow[] {
    const st = this.s;
    const ms = now - st.t0;
    type W = RaceRow & { grid: number; s: number; wCps: number; wMs: number };
    const rows: W[] = [];
    const kills: Record<string, number> = {};
    for (const e of st.entries) {
      if (e.ai >= 0) {
        const d = this.driver(e.ai);
        if (!d) continue;
        const p = d.at(ms);
        const w: W = { id: e.id, ai: e.ai, place: 0, lap: p.lap, cps: p.cps, cpMs: p.cpMs, ms: p.finish, best: p.best, out: '', hp: p.hp, td: 0, grid: e.grid, s: p.s, wCps: 0, wMs: 0 };
        if (p.wrecked) {
          w.out = 'wrecked';
          w.wCps = p.cps;
          w.wMs = d.wreckAt;
          if (d.wreckBy !== '') kills[d.wreckBy] = (kills[d.wreckBy] ?? 0) + 1;
        }
        rows.push(w);
        continue;
      }
      rows.push({
        id: e.id, ai: -1, place: 0, lap: e.lap, cps: this.cps(e), cpMs: e.cpMs, ms: e.ms, best: e.best, out: e.out, hp: e.hp, td: e.td,
        grid: e.grid, s: sMap && e.id in sMap ? sMap[e.id]! : 0, wCps: e.wCps, wMs: e.wMs,
      });
    }
    for (const r of rows) {
      r.td += kills[r.id] ?? 0;
      if (r.grid < 0) r.grid = 99;
    }
    const group = (w: W): number => (w.ms >= 0 ? 0 : w.out === '' ? 1 : w.out === 'wrecked' ? 2 : 3);
    const useS = sMap !== undefined;
    const sorted = rows.map((r, i) => ({ r, i })).sort((x, y) => {
      const a = x.r, b = y.r;
      const ga = group(a), gb = group(b);
      if (ga !== gb) return ga - gb;
      if (ga === 0 && a.ms !== b.ms) return a.ms - b.ms;
      if (ga === 1) {
        if (a.cps !== b.cps) return b.cps - a.cps;
        if (useS && a.s !== b.s) return b.s - a.s;
        if (a.cpMs !== b.cpMs) return a.cpMs - b.cpMs;
      }
      if (ga === 2) {
        if (a.wCps !== b.wCps) return b.wCps - a.wCps;
        if (a.wMs !== b.wMs) return b.wMs - a.wMs;
      }
      if (a.grid !== b.grid) return a.grid - b.grid;
      return x.i - y.i;
    });
    return sorted.map(({ r }, i) => ({
      id: r.id, ai: r.ai, place: i + 1, lap: r.lap, cps: r.cps, cpMs: r.cpMs, ms: r.ms, best: r.best, out: r.out, hp: r.hp, td: r.td,
    }));
  }

  /** One vector step: queries answer without changing the state, actions answer with a state copy. */
  step(a: Obj): unknown {
    switch (str(a, 'op')) {
      case 'standings':
        return { rows: this.standings(num(a, 'now'), a['s'] as Record<string, number> | undefined) };
      case 'aiPos': {
        const d = this.driver(num(a, 'k'));
        if (!d) throw new Error('race: aiPos without a track or driver');
        return d.at(num(a, 'ms'));
      }
      case 'aiName':
        return raceAiName(this.s.seed, num(a, 'k'), num(a, 'adj'), num(a, 'noun'));
      case 'award':
        return raceAward(this.c, num(a, 'place'), a['finished'] === true, num(a, 'pts'));
      case 'track':
        if (!this.line) throw new Error('race: track query without a track');
        return { len: this.line.len, cps: [...this.line.cps], n: this.line.n };
    }
    return structuredClone(this.apply(a));
  }
}

/** vectors/race.json replay: one answer per step. */
export function raceReplay(c: { config: Record<string, unknown>; steps: Array<{ action: Record<string, unknown> }> }): Array<Record<string, unknown>> {
  const r = new Race(c.config as unknown as RaceConfig);
  return c.steps.map(({ action }) => r.step(action) as Record<string, unknown>);
}
