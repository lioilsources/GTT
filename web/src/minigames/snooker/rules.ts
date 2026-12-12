import type { Prng } from '../../rules/prng';
import type { TuningMinigamesSnooker } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';
import { clamp, isqrt, normalizedAim, off, rect, shotVelocity, simulate, trunc, type Body, type World } from '../physics';

/** specs/minigames/snooker.md, version 1 (physics: specs/minigames/fyzika.md v1). */
export interface SnookerConfig {
  tableW: number;
  tableH: number;
  ballR: number;
  pockets: number[];
  reds: number;
  rackY: number;
  rackDx: number;
  rackDy: number;
  baulkY: number;
  dR: number;
  spots: number[];
  maxSpeed: number;
  dec: number;
  eBall: number;
  eCushion: number;
  maxSteps: number;
  maxShots: number;
  foulMin: number;
  aiCandidates: number[];
  aiContacts: number[];
  aiScatter: number[];
  aiPowerBase: number;
  aiPowerPerM: number;
  aiSafePower: number;
  aiCaution: number[];
  starMargins: number[];
}

export type Side = 'player' | 'ai';

export interface Ball {
  x: number;
  y: number;
  on: boolean;
}

export interface LastShot {
  by: '' | Side;
  firstHit: number;
  pots: number[];
  /** Points scored by the striker. */
  pts: number;
  /** Points given to the opponent (0 = no foul). */
  foul: number;
}

export interface SnookerState {
  /** 0 cue, 1…reds reds, then yellow, green, brown, blue, pink, black. */
  balls: Ball[];
  turn: Side;
  /** Ball on: 1 a red, 0 any colour, 2–7 that colour. */
  on: number;
  scores: { player: number; ai: number };
  /** Points of the running visit to the table. */
  run: number;
  best: { player: number; ai: number };
  /** The cue ball may be placed in the D before the shot. */
  inHand: boolean;
  shots: number;
  last: LastShot;
  winner: '' | Side | 'draw';
  over: boolean;
}

export type SnookerShot = { by: Side; op: 'shot'; x: number; y: number; power: number };
export type SnookerPlace = { by: Side; op: 'place'; x: number; y: number };
export type SnookerAction = SnookerShot | SnookerPlace | { by: 'timeout' };

export interface SnookerResult extends RulesResult {
  playerPts: number;
  aiPts: number;
  bestRun: number;
}

export function snookerConfig(t: TuningMinigamesSnooker): SnookerConfig {
  return {
    tableW: t.tableW,
    tableH: t.tableH,
    ballR: t.ballR,
    pockets: [...t.pockets],
    reds: t.reds,
    rackY: t.rackY,
    rackDx: t.rackDx,
    rackDy: t.rackDy,
    baulkY: t.baulkY,
    dR: t.dR,
    spots: [...t.spots],
    maxSpeed: t.maxSpeed,
    dec: t.dec,
    eBall: t.eBall,
    eCushion: t.eCushion,
    maxSteps: t.maxSteps,
    maxShots: t.maxShots,
    foulMin: t.foulMin,
    aiCandidates: [...t.aiCandidates],
    aiContacts: [...t.aiContacts],
    aiScatter: [...t.aiScatter],
    aiPowerBase: t.aiPowerBase,
    aiPowerPerM: t.aiPowerPerM,
    aiSafePower: t.aiSafePower,
    aiCaution: [...t.aiCaution],
    starMargins: [...t.starMargins],
  };
}

const opp = (s: Side): Side => (s === 'player' ? 'ai' : 'player');
const dist2 = (a: { x: number; y: number }, b: { x: number; y: number }): number => (a.x - b.x) ** 2 + (a.y - b.y) ** 2;

/** Value of ball i: 1 for a red, 2–7 for a colour (0 for the cue ball). */
export const valueOf = (c: SnookerConfig, i: number): number => (i === 0 ? 0 : i <= c.reds ? 1 : i - c.reds + 1);
/** Index of the colour worth v (2–7). */
export const colourIndex = (c: SnookerConfig, v: number): number => c.reds + v - 1;

/** Whether ball i may be struck first (and potted) when `on` is the ball on. */
export function isOn(c: SnookerConfig, on: number, i: number): boolean {
  const v = valueOf(c, i);
  return on === 0 ? v >= 2 : v === on;
}

export function pocket(c: SnookerConfig, p: number): { x: number; y: number; r: number } {
  return { x: c.pockets[3 * p]!, y: c.pockets[3 * p + 1]!, r: c.pockets[3 * p + 2]! };
}

/** Spot of the colour worth v (2–7). */
export function spot(c: SnookerConfig, v: number): { x: number; y: number } {
  return { x: c.spots[2 * (v - 2)]!, y: c.spots[2 * (v - 2) + 1]! };
}

/** True when a ball centred on (x, y) touches nobody (ball `skip` is ignored). */
function free(c: SnookerConfig, balls: Ball[], x: number, y: number, skip: number): boolean {
  const r2 = 4 * c.ballR * c.ballR;
  return balls.every((b, i) => i === skip || !b.on || dist2(b, { x, y }) >= r2);
}

/** Whether the cue ball may be placed at (x, y): inside the D and touching nobody. */
export function canPlace(c: SnookerConfig, balls: Ball[], x: number, y: number): boolean {
  const mid = trunc(c.tableW, 2);
  return y <= c.baulkY && dist2({ x, y }, { x: mid, y: c.baulkY }) <= c.dR * c.dR && free(c, balls, x, y, 0);
}

/** The default place of the cue ball in the D: the first free one of a fixed list. */
export function defaultPlace(c: SnookerConfig, balls: Ball[]): { x: number; y: number } {
  const mid = trunc(c.tableW, 2), q = trunc(c.dR, 4);
  for (const j of [0, 1, 2, 3]) {
    for (const i of [2, -2, 1, -1, 3, -3, 0]) {
      const x = mid + i * q, y = c.baulkY - j * q;
      if (canPlace(c, balls, x, y)) return { x, y };
    }
  }
  return { x: mid + 2 * q, y: c.baulkY };
}

export function rackBalls(c: SnookerConfig): Ball[] {
  const mid = trunc(c.tableW, 2);
  const balls: Ball[] = [{ x: 0, y: 0, on: false }];
  for (let k = 0; balls.length <= c.reds; k++) {
    for (let j = 0; j <= k && balls.length <= c.reds; j++) {
      balls.push({ x: mid + trunc((2 * j - k) * c.rackDx, 2), y: c.rackY + k * c.rackDy, on: true });
    }
  }
  for (let v = 2; v <= 7; v++) balls.push({ ...spot(c, v), on: true });
  balls[0] = { ...defaultPlace(c, balls), on: true };
  return balls;
}

/** What one shot did, before the rules are applied. */
export interface ShotOutcome {
  balls: Ball[];
  firstHit: number;
  pots: number[];
}

/** Thickness of the cushion rectangles. */
const T = 200000;

/** Builds the world of a shot and simulates it; `onStep` (UI) sees the bodies after every step. */
export function simulateShot(
  c: SnookerConfig,
  balls: Ball[],
  ax: number,
  ay: number,
  power: number,
  onStep?: (bodies: Body[]) => void,
): ShotOutcome {
  const W = c.tableW, H = c.tableH, e = c.eCushion;
  const bodies: Body[] = balls.map((b) => ({ x: b.x, y: b.y, vx: 0, vy: 0, r: c.ballR, m: 1, on: b.on }));
  const v = shotVelocity(bodies[0]!.x, bodies[0]!.y, ax, ay, trunc(power * c.maxSpeed, 100))!;
  bodies[0]!.vx = v.vx;
  bodies[0]!.vy = v.vy;
  const pots: number[] = [];
  let firstHit = -1;
  const world: World = {
    bodies,
    statics: [
      rect(-T, -T, 0, H + T, e),
      rect(W, -T, W + T, H + T, e),
      rect(0, -T, W, 0, e),
      rect(0, H, W, H + T, e),
    ],
    eBody: c.eBall,
    capture(w) {
      w.bodies.forEach((b, i) => {
        if (!b.on) return;
        for (let p = 0; p < 6; p++) {
          const pk = pocket(c, p);
          if (dist2(b, pk) <= pk.r * pk.r) {
            off(b);
            pots.push(i);
            return;
          }
        }
      });
      return false;
    },
    onHit(i, j) {
      if (firstHit < 0 && i === 0) firstHit = j;
    },
    dec: () => c.dec,
  };
  simulate(world, c.maxSteps, onStep && ((w) => onStep(w.bodies)));
  return { balls: bodies.map((b) => ({ x: b.x, y: b.y, on: b.on })), firstHit, pots };
}

/** Puts the colour worth v back (spec "Vracení barev"). */
function respot(c: SnookerConfig, balls: Ball[], v: number): void {
  const id = colourIndex(c, v);
  const put = (x: number, y: number): boolean => {
    if (!free(c, balls, x, y, id)) return false;
    balls[id] = { x, y, on: true };
    return true;
  };
  const own = spot(c, v);
  if (put(own.x, own.y)) return;
  for (let u = 7; u >= 2; u--) {
    const p = spot(c, u);
    if (put(p.x, p.y)) return;
  }
  const step = trunc(c.ballR, 10);
  for (let y = own.y + step; y <= c.tableH - c.ballR; y += step) if (put(own.x, y)) return;
  for (let y = own.y - step; y >= c.ballR; y -= step) if (put(own.x, y)) return;
  balls[id] = { x: own.x, y: own.y, on: true };
}

/** Lowest colour on the table (2–7), 8 when the table is clear. */
function lowest(c: SnookerConfig, balls: Ball[]): number {
  for (let v = 2; v <= 7; v++) if (balls[colourIndex(c, v)]!.on) return v;
  return 8;
}

/** Points still on the table in the clearance of the colours. */
export function coloursLeft(c: SnookerConfig, balls: Ball[]): number {
  let n = 0;
  for (let v = 2; v <= 7; v++) if (balls[colourIndex(c, v)]!.on) n += v;
  return n;
}

export const redsLeft = (c: SnookerConfig, balls: Ball[]): number => balls.filter((b, i) => i >= 1 && i <= c.reds && b.on).length;

/** Applies a whole shot (simulation and rules) by `by`, ignoring whose turn it is. */
export function playShot(c: SnookerConfig, s: SnookerState, by: Side, ax: number, ay: number, power: number): SnookerState {
  const out = simulateShot(c, s.balls, ax, ay, power);
  const { firstHit, pots } = out;
  const on = s.on;
  const other = opp(by);
  // Value of the ball on: the colour hit first when any colour is on.
  const onV = on === 0 ? (firstHit > c.reds ? valueOf(c, firstHit) : 0) : on;
  let foul = false;
  let fv = Math.max(c.foulMin, onV);
  if (firstHit < 0) foul = true;
  else if (!isOn(c, on, firstHit)) {
    foul = true;
    fv = Math.max(fv, valueOf(c, firstHit));
  }
  let pts = 0;
  for (const i of pots) {
    const v = valueOf(c, i);
    if (v === onV && v > 0) pts += v;
    else {
      foul = true;
      fv = Math.max(fv, v);
    }
  }
  if (foul) pts = 0;

  const balls = out.balls;
  for (let v = 7; v >= 2; v--) {
    if (pots.includes(colourIndex(c, v)) && (foul || on === 0)) respot(c, balls, v);
  }
  let inHand = false;
  if (pots.includes(0)) {
    inHand = true;
    balls[0] = { ...defaultPlace(c, balls), on: true };
  }
  const scores = { ...s.scores };
  if (foul) scores[other] += fv;
  else scores[by] += pts;
  const run = s.run + pts;
  const best = { ...s.best };
  best[by] = Math.max(best[by], run);

  const keeps = pts > 0;
  let next = keeps && on === 1 ? 0 : redsLeft(c, balls) > 0 ? 1 : lowest(c, balls);
  let turn = keeps ? by : other;
  const shots = s.shots + 1;
  const lead = Math.abs(scores.player - scores.ai);
  const blackDone = on === 7 && (foul || pts > 0);
  let over = false;
  if (blackDone && lead === 0) {
    // Respotted black: the colours are gone, the opponent plays it from the D.
    balls.forEach((b) => (b.on = false));
    respot(c, balls, 7);
    balls[0] = { ...defaultPlace(c, balls), on: true };
    inHand = true;
    next = 7;
    turn = other;
  } else {
    over = blackDone || (next >= 2 && lead > coloursLeft(c, balls));
  }
  if (shots >= c.maxShots) over = true;
  return {
    balls,
    turn,
    on: next,
    scores,
    run: keeps ? run : 0,
    best,
    inHand,
    shots,
    last: { by, firstHit, pots, pts, foul: foul ? fv : 0 },
    winner: over ? leader(scores) : '',
    over,
  };
}

const leader = (p: { player: number; ai: number }): Side | 'draw' => (p.player > p.ai ? 'player' : p.ai > p.player ? 'ai' : 'draw');

interface Candidate {
  x: number;
  y: number;
  power: number;
  /** Effective length of the shot (u); 0 for contacts and escapes. */
  ease: number;
}

export class SnookerRules implements Rules<SnookerState, SnookerAction, SnookerResult, SnookerConfig> {
  readonly id = 'snooker';
  readonly specVersion = 1;
  private cfg: SnookerConfig | null = null;

  init(config: SnookerConfig, _seed?: number): SnookerState {
    this.cfg = config;
    return {
      balls: rackBalls(config),
      turn: 'player',
      on: 1,
      scores: { player: 0, ai: 0 },
      run: 0,
      best: { player: 0, ai: 0 },
      inHand: true,
      shots: 0,
      last: { by: '', firstHit: -1, pots: [], pts: 0, foul: 0 },
      winner: '',
      over: false,
    };
  }

  get config(): SnookerConfig {
    if (!this.cfg) throw new Error('snooker: init first');
    return this.cfg;
  }

  legalActions(): SnookerAction[] {
    return [];
  }

  apply(s: SnookerState, a: SnookerAction): SnookerState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true, winner: leader(s.scores) };
    if (a.by !== s.turn || !Number.isInteger(a.x) || !Number.isInteger(a.y)) throw new IllegalAction(this.id, a);
    if (a.op === 'place') {
      if (!s.inHand || !canPlace(this.config, s.balls, a.x, a.y)) throw new IllegalAction(this.id, a);
      return { ...s, balls: s.balls.map((b, i) => (i === 0 ? { x: a.x, y: a.y, on: true } : b)) };
    }
    const cue = s.balls[0]!;
    if (a.op !== 'shot' || !Number.isInteger(a.power) || a.power < 1 || a.power > 100 || (a.x === cue.x && a.y === cue.y)) {
      throw new IllegalAction(this.id, a);
    }
    return playShot(this.config, s, a.by, a.x, a.y, a.power);
  }

  /** Balls on, nearest to the cue ball first. */
  private targets(s: SnookerState): number[] {
    const c = this.config, cue = s.balls[0]!;
    const ids = s.balls.map((_, i) => i).filter((i) => i > 0 && s.balls[i]!.on && isOn(c, s.on, i));
    return ids.sort((a, b) => dist2(s.balls[a]!, cue) - dist2(s.balls[b]!, cue) || a - b);
  }

  /** Pots of a ball on into a pocket (spec "AI" 2), easiest first. */
  potCandidates(s: SnookerState): Candidate[] {
    const c = this.config, C = s.balls[0]!, d = 2 * c.ballR;
    const list: Candidate[] = [];
    s.balls.forEach((T0, i) => {
      if (i === 0 || !T0.on || !isOn(c, s.on, i)) return;
      for (let p = 0; p < 6; p++) {
        const P = pocket(c, p);
        const L = isqrt(dist2(P, T0));
        if (L === 0) continue;
        const gx = T0.x - trunc((P.x - T0.x) * d, L), gy = T0.y - trunc((P.y - T0.y) * d, L);
        const Lc = isqrt(dist2({ x: gx, y: gy }, C));
        if (Lc === 0) continue;
        const cos = trunc((trunc((gx - C.x) * (P.x - T0.x) + (gy - C.y) * (P.y - T0.y), L)) * 1000, Lc);
        if (cos < 200) continue;
        const ease = trunc((Lc + L) * 1000, cos);
        list.push({ x: gx, y: gy, power: clamp(c.aiPowerBase + trunc(ease * c.aiPowerPerM, 1000000), 15, 100), ease });
      }
    });
    return list.map((k, i) => ({ k, i })).sort((a, b) => a.k.ease - b.k.ease || a.i - b.i).map((e) => e.k);
  }

  /** Value of a simulated AI shot (spec "AI" 5). */
  private value(after: SnookerState, ease: number, caution: number): number {
    if (after.over) return after.winner === 'ai' ? 1000000 : after.winner === 'player' ? -1000000 : 0;
    if (after.last.foul > 0) return -1000 * after.last.foul;
    const t = this.targets(after)[0];
    const near = t === undefined ? 0 : Math.min(99, trunc(isqrt(dist2(after.balls[t]!, after.balls[0]!)), 20000));
    if (after.turn === 'ai') return 1000 * after.last.pts + 200 - near - trunc(ease * caution, 1000000);
    return near;
  }

  aiAction(s: SnookerState, level: number, ai: Prng): SnookerAction {
    const c = this.config, C = s.balls[0]!;
    const caution = c.aiCaution[level - 1]!;
    let best: Candidate | null = null;
    let bestV = -Infinity;
    const consider = (k: Candidate): void => {
      if (k.x === C.x && k.y === C.y) return;
      const v = this.value(playShot(c, s, 'ai', k.x, k.y, k.power), k.ease, caution);
      if (v > bestV) {
        bestV = v;
        best = k;
      }
    };
    this.potCandidates(s).slice(0, c.aiCandidates[level - 1]!).forEach(consider);
    const near = this.targets(s);
    // Plain contacts: full and thin on either side (safety play).
    for (const i of near.slice(0, c.aiContacts[level - 1]!)) {
      const T0 = s.balls[i]!;
      const L = isqrt(dist2(T0, C));
      if (L === 0) continue;
      const ox = trunc((C.y - T0.y) * c.ballR * 3, 2 * L), oy = trunc((T0.x - C.x) * c.ballR * 3, 2 * L);
      const power = clamp(c.aiSafePower + trunc(L * c.aiPowerPerM, 2000000), 15, 100);
      for (const m of [0, 1, -1]) consider({ x: T0.x + m * ox, y: T0.y + m * oy, power, ease: 0 });
    }
    // Snookered: one-cushion escapes to the nearest ball on.
    if (bestV < 0 && near.length > 0) {
      const T0 = s.balls[near[0]!]!, r = c.ballR;
      const mirrors = [
        { x: 2 * r - T0.x, y: T0.y },
        { x: 2 * (c.tableW - r) - T0.x, y: T0.y },
        { x: T0.x, y: 2 * r - T0.y },
        { x: T0.x, y: 2 * (c.tableH - r) - T0.y },
      ];
      for (const m of mirrors) {
        const L = isqrt(dist2(m, C));
        consider({ x: m.x, y: m.y, power: clamp(c.aiSafePower + trunc(L * c.aiPowerPerM, 1000000), 15, 100), ease: 0 });
      }
    }
    const k: Candidate = best ?? { x: C.x, y: C.y + 1, power: c.aiSafePower, ease: 0 };
    const sc = c.aiScatter[level - 1]!;
    const n = normalizedAim(C.x, C.y, k.x, k.y)!;
    const ex = ai.nextInt(2 * sc + 1) - sc;
    const ey = ai.nextInt(2 * sc + 1) - sc;
    return { by: 'ai', op: 'shot', x: n.x + ex, y: n.y + ey, power: k.power };
  }

  result(s: SnookerState): SnookerResult | null {
    if (!s.over) return null;
    const { player, ai } = s.scores;
    const winner = leader(s.scores);
    const m = this.config.starMargins;
    const stars = winner !== 'player' ? 0 : player - ai >= m[0]! ? 3 : player - ai >= m[1]! ? 2 : 1;
    return { winner, stars, score: player, playerPts: player, aiPts: ai, bestRun: s.best.player };
  }
}
