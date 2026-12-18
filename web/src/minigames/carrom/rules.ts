import type { Prng } from '../../rules/prng';
import type { TuningMinigamesCarrom } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';
import { clamp, isqrt, normalizedAim, off, rect, shotVelocity, simulate, trunc, type Body, type World } from '../physics';

/** specs/minigames/carrom.md, version 1 (physics: specs/minigames/fyzika.md v1). */
export interface CarromConfig {
  board: number;
  coinR: number;
  strikerR: number;
  strikerM: number;
  pockets: number[];
  rack: number[];
  baseY: number;
  baseHalf: number;
  maxSpeed: number;
  dec: number;
  eCoin: number;
  eCushion: number;
  maxSteps: number;
  maxShots: number;
  queenPts: number;
  aiCandidates: number[];
  aiContacts: number[];
  aiScatter: number[];
  aiPowerBase: number;
  aiPowerPerM: number;
  aiSafePower: number;
  aiCaution: number[];
  starPoints: number[];
}

export type Side = 'player' | 'ai';

export interface Coin {
  x: number;
  y: number;
  on: boolean;
}

/** '' on the board, 'pending' pocketed by the side on turn and not covered yet, else covered by that side. */
export type QueenState = '' | 'pending' | Side;

export interface LastShot {
  by: '' | Side;
  /** Coins pocketed by the shot, in the order they dropped. */
  pots: number[];
  striker: boolean;
  foul: boolean;
}

export interface CarromState {
  /** 0 the queen, 1–9 white (player), 10–18 black (rival). */
  coins: Coin[];
  turn: Side;
  queen: QueenState;
  shots: number;
  last: LastShot;
  winner: '' | Side | 'draw';
  over: boolean;
}

export type CarromShot = { by: Side; op: 'shot'; sx: number; x: number; y: number; power: number };
export type CarromAction = CarromShot | { by: 'timeout' };

export interface CarromResult extends RulesResult {
  playerCoins: number;
  aiCoins: number;
  queen: '' | Side;
}

export function carromConfig(t: TuningMinigamesCarrom): CarromConfig {
  return {
    board: t.board,
    coinR: t.coinR,
    strikerR: t.strikerR,
    strikerM: t.strikerM,
    pockets: [...t.pockets],
    rack: [...t.rack],
    baseY: t.baseY,
    baseHalf: t.baseHalf,
    maxSpeed: t.maxSpeed,
    dec: t.dec,
    eCoin: t.eCoin,
    eCushion: t.eCushion,
    maxSteps: t.maxSteps,
    maxShots: t.maxShots,
    queenPts: t.queenPts,
    aiCandidates: [...t.aiCandidates],
    aiContacts: [...t.aiContacts],
    aiScatter: [...t.aiScatter],
    aiPowerBase: t.aiPowerBase,
    aiPowerPerM: t.aiPowerPerM,
    aiSafePower: t.aiSafePower,
    aiCaution: [...t.aiCaution],
    starPoints: [...t.starPoints],
  };
}

export const COINS = 9;
export const opp = (s: Side): Side => (s === 'player' ? 'ai' : 'player');
const dist2 = (a: { x: number; y: number }, b: { x: number; y: number }): number => (a.x - b.x) ** 2 + (a.y - b.y) ** 2;

/** Owner of coin i (the queen has none). */
export const ownerOf = (i: number): Side | '' => (i === 0 ? '' : i <= COINS ? 'player' : 'ai');
/** Coins of a side: 1–9 player, 10–18 rival. */
export const ownCoins = (side: Side): number[] => Array.from({ length: COINS }, (_, k) => (side === 'player' ? 1 : 1 + COINS) + k);
/** Coins of a side still on the board. */
export const left = (coins: Coin[], side: Side): number => ownCoins(side).filter((i) => coins[i]!.on).length;

/** The y of a side's baseline (striker centre). */
export const baseOf = (c: CarromConfig, side: Side): number => (side === 'player' ? c.baseY : c.board - c.baseY);

export function pocket(c: CarromConfig, p: number): { x: number; y: number; r: number } {
  return { x: c.pockets[3 * p]!, y: c.pockets[3 * p + 1]!, r: c.pockets[3 * p + 2]! };
}

/** Whether the striker of `side` may sit at x: on the baseline and touching no coin. */
export function canPlace(c: CarromConfig, coins: Coin[], side: Side, x: number): boolean {
  const mid = trunc(c.board, 2), y = baseOf(c, side), R = c.coinR + c.strikerR;
  return Math.abs(x - mid) <= c.baseHalf && coins.every((k) => !k.on || dist2(k, { x, y }) >= R * R);
}

/** Baseline positions in the fixed order the default place and the AI try them. */
export function places(c: CarromConfig): number[] {
  const mid = trunc(c.board, 2), q = trunc(c.baseHalf, 4);
  return [0, 2, -2, 4, -4, 1, -1, 3, -3].map((i) => mid + i * q);
}

/**
 * The first free baseline position of the list; else the first free one going out from the middle by
 * `coinR` (right before left); the middle when none is free.
 */
export function defaultPlace(c: CarromConfig, coins: Coin[], side: Side): number {
  const listed = places(c).find((x) => canPlace(c, coins, side, x));
  if (listed !== undefined) return listed;
  const mid = trunc(c.board, 2);
  for (let d = c.coinR; d <= c.baseHalf; d += c.coinR) {
    if (canPlace(c, coins, side, mid + d)) return mid + d;
    if (canPlace(c, coins, side, mid - d)) return mid - d;
  }
  return mid;
}

export function rackCoins(c: CarromConfig): Coin[] {
  const m = trunc(c.board, 2);
  const coins: Coin[] = [{ x: m, y: m, on: true }];
  for (let i = 0; i < 2 * COINS; i++) coins.push({ x: m + c.rack[2 * i]!, y: m + c.rack[2 * i + 1]!, on: true });
  return coins;
}

/** What one shot did, before the rules are applied. */
export interface ShotOutcome {
  coins: Coin[];
  pots: number[];
  striker: boolean;
}

/** Thickness of the frame rectangles. */
const T = 200000;

/** Builds the world of a shot (body 0 the striker, body 1 + i coin i) and simulates it. */
export function simulateShot(
  c: CarromConfig,
  coins: Coin[],
  by: Side,
  sx: number,
  ax: number,
  ay: number,
  power: number,
  onStep?: (bodies: Body[]) => void,
): ShotOutcome {
  const B = c.board, e = c.eCushion;
  const sy = baseOf(c, by);
  const bodies: Body[] = [
    { x: sx, y: sy, vx: 0, vy: 0, r: c.strikerR, m: c.strikerM, on: true },
    ...coins.map((k) => ({ x: k.x, y: k.y, vx: 0, vy: 0, r: c.coinR, m: 1, on: k.on })),
  ];
  const v = shotVelocity(sx, sy, ax, ay, trunc(power * c.maxSpeed, 100))!;
  bodies[0]!.vx = v.vx;
  bodies[0]!.vy = v.vy;
  const pots: number[] = [];
  let striker = false;
  const world: World = {
    bodies,
    statics: [rect(-T, -T, 0, B + T, e), rect(B, -T, B + T, B + T, e), rect(0, -T, B, 0, e), rect(0, B, B, B + T, e)],
    eBody: c.eCoin,
    capture(w) {
      w.bodies.forEach((b, i) => {
        if (!b.on) return;
        for (let p = 0; p < 4; p++) {
          const pk = pocket(c, p);
          if (dist2(b, pk) <= pk.r * pk.r) {
            off(b);
            if (i === 0) striker = true;
            else pots.push(i - 1);
            return;
          }
        }
      });
      return false;
    },
    dec: () => c.dec,
  };
  simulate(world, c.maxSteps, onStep && ((w) => onStep(w.bodies)));
  return { coins: bodies.slice(1).map((b) => ({ x: b.x, y: b.y, on: b.on })), pots, striker };
}

/** Puts coin i back on the board (spec "Návrat na střed"). */
export function respot(c: CarromConfig, coins: Coin[], i: number): void {
  const m = trunc(c.board, 2), r2 = 4 * c.coinR * c.coinR;
  const put = (x: number, y: number): boolean => {
    if (!coins.every((k, j) => j === i || !k.on || dist2(k, { x, y }) >= r2)) return false;
    coins[i] = { x, y, on: true };
    return true;
  };
  if (put(m, m)) return;
  const step = trunc(c.coinR, 10);
  for (let y = m + step; y <= c.board - c.coinR; y += step) if (put(m, y)) return;
  for (let y = m - step; y >= c.coinR; y -= step) if (put(m, y)) return;
  coins[i] = { x: m, y: m, on: true };
}

/** Board value of a side: its pocketed coins plus the queen when it covered her. */
export const tally = (c: CarromConfig, s: { coins: Coin[]; queen: QueenState }, side: Side): number =>
  COINS - left(s.coins, side) + (s.queen === side ? c.queenPts : 0);

function capWinner(c: CarromConfig, s: { coins: Coin[]; queen: QueenState }): Side | 'draw' {
  const p = tally(c, s, 'player'), a = tally(c, s, 'ai');
  return p > a ? 'player' : a > p ? 'ai' : 'draw';
}

/** Applies a whole shot (simulation and rules) by `by`, ignoring whose turn it is. */
export function playShot(c: CarromConfig, s: CarromState, by: Side, sx: number, ax: number, ay: number, power: number): CarromState {
  const out = simulateShot(c, s.coins, by, sx, ax, ay, power);
  const { pots } = out;
  const other = opp(by);
  const mine = pots.some((i) => ownerOf(i) === by);
  const queenIn = pots.includes(0);
  let queen: QueenState = s.queen;
  if (queenIn) queen = mine ? by : 'pending';
  else if (s.queen === 'pending') queen = mine ? by : '';
  const coins = out.coins;
  const byLeft = left(coins, by), otherLeft = left(coins, other);
  const covered = queen === 'player' || queen === 'ai';
  const foul = out.striker || (byLeft === 0 && !covered) || (otherLeft === 0 && byLeft > 0);
  let turn: Side = by;
  if (foul) {
    // Everything pocketed by the shot comes back, the queen first, then one coin of the striker's side.
    queen = s.queen === 'pending' ? '' : s.queen;
    if (s.queen === 'pending' || queenIn) respot(c, coins, 0);
    for (const i of [...pots].sort((a, b) => a - b)) if (i !== 0) respot(c, coins, i);
    const pen = ownCoins(by).find((i) => !coins[i]!.on);
    if (pen !== undefined) respot(c, coins, pen);
    turn = other;
  } else {
    if (queen === '' && s.queen === 'pending') respot(c, coins, 0);
    if (!mine && !queenIn) turn = other;
  }
  const shots = s.shots + 1;
  let winner: '' | Side | 'draw' = '';
  if (!foul && left(coins, by) === 0) winner = by;
  else if (shots >= c.maxShots) winner = capWinner(c, { coins, queen });
  // A pending queen is never left over a turn change: she went back above.
  return {
    coins,
    turn,
    queen,
    shots,
    last: { by, pots, striker: out.striker, foul },
    winner,
    over: winner !== '',
  };
}

/** Board points of the winner (spec "Výsledek a hvězdy"). */
export function boardPoints(c: CarromConfig, s: CarromState): number {
  if (s.winner === '' || s.winner === 'draw') return 0;
  const w = s.winner, l = opp(w);
  if (left(s.coins, w) === 0) return left(s.coins, l) + (s.queen === w ? c.queenPts : 0);
  return tally(c, s, w) - tally(c, s, l);
}

interface Candidate {
  sx: number;
  x: number;
  y: number;
  power: number;
  /** Effective length of the shot (u); 0 for plain hits. */
  ease: number;
}

export class CarromRules implements Rules<CarromState, CarromAction, CarromResult, CarromConfig> {
  readonly id = 'carrom';
  readonly specVersion = 1;
  private cfg: CarromConfig | null = null;

  init(config: CarromConfig, _seed?: number): CarromState {
    this.cfg = config;
    return {
      coins: rackCoins(config),
      turn: 'player',
      queen: '',
      shots: 0,
      last: { by: '', pots: [], striker: false, foul: false },
      winner: '',
      over: false,
    };
  }

  get config(): CarromConfig {
    if (!this.cfg) throw new Error('carrom: init first');
    return this.cfg;
  }

  legalActions(): CarromAction[] {
    return [];
  }

  apply(s: CarromState, a: CarromAction): CarromState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true, winner: capWinner(this.config, s) };
    const c = this.config;
    if (
      a.by !== s.turn || a.op !== 'shot' ||
      ![a.sx, a.x, a.y, a.power].every(Number.isInteger) ||
      a.power < 1 || a.power > 100 ||
      !canPlace(c, s.coins, a.by, a.sx) ||
      (a.x === a.sx && a.y === baseOf(c, a.by))
    ) {
      throw new IllegalAction(this.id, a);
    }
    return playShot(c, s, a.by, a.sx, a.x, a.y, a.power);
  }

  /** Coins the side on turn wants to pocket: its own, and the queen while she is on the board. */
  targets(s: CarromState): number[] {
    const ids = ownCoins(s.turn).filter((i) => s.coins[i]!.on);
    return s.queen === '' && s.coins[0]!.on ? [0, ...ids] : ids;
  }

  /** Cut shots of a target into a pocket from each free baseline place (spec "AI" 2), easiest first. */
  potCandidates(s: CarromState): Candidate[] {
    const c = this.config, d = c.coinR + c.strikerR, sy = baseOf(c, s.turn);
    const list: Candidate[] = [];
    for (const sx of places(c)) {
      if (!canPlace(c, s.coins, s.turn, sx)) continue;
      const S = { x: sx, y: sy };
      for (const i of this.targets(s)) {
        const T0 = s.coins[i]!;
        for (let p = 0; p < 4; p++) {
          const P = pocket(c, p);
          const L = isqrt(dist2(P, T0));
          if (L === 0) continue;
          const gx = T0.x - trunc((P.x - T0.x) * d, L), gy = T0.y - trunc((P.y - T0.y) * d, L);
          const Lc = isqrt(dist2({ x: gx, y: gy }, S));
          if (Lc === 0) continue;
          const cos = trunc(trunc((gx - S.x) * (P.x - T0.x) + (gy - S.y) * (P.y - T0.y), L) * 1000, Lc);
          if (cos < 200) continue;
          const ease = trunc((Lc + L) * 1000, cos);
          list.push({ sx, x: gx, y: gy, power: clamp(c.aiPowerBase + trunc(ease * c.aiPowerPerM, 1000000), 15, 100), ease });
        }
      }
    }
    return list.map((k, i) => ({ k, i })).sort((a, b) => a.k.ease - b.k.ease || a.i - b.i).map((e) => e.k);
  }

  /** Value of a simulated shot for the side on turn (spec "AI" 4). */
  private value(s: CarromState, after: CarromState, ease: number, caution: number): number {
    const me = s.turn;
    if (after.over) return after.winner === me ? 1000000 : after.winner === 'draw' ? 0 : -1000000;
    if (after.last.foul) return -5000;
    const mine = after.last.pots.filter((i) => ownerOf(i) === me).length;
    const theirs = after.last.pots.filter((i) => ownerOf(i) === opp(me)).length;
    let v = 1000 * (mine - theirs);
    if (after.queen === me && s.queen !== me) v += 2000;
    if (after.queen === 'pending') v += 1000;
    if (after.turn === me) v += 200;
    return v - trunc(ease * caution, 1000000);
  }

  aiAction(s: CarromState, level: number, ai: Prng): CarromAction {
    const c = this.config, sy = baseOf(c, s.turn);
    const caution = c.aiCaution[level - 1]!;
    let best: Candidate | null = null;
    let bestV = -Infinity;
    const consider = (k: Candidate): void => {
      if (k.x === k.sx && k.y === sy) return;
      const v = this.value(s, playShot(c, s, s.turn, k.sx, k.x, k.y, k.power), k.ease, caution);
      if (v > bestV) {
        bestV = v;
        best = k;
      }
    };
    this.potCandidates(s).slice(0, c.aiCandidates[level - 1]!).forEach(consider);
    if (bestV < 0) {
      // Plain hits: straight at the nearest targets from the first free places.
      const free = places(c).filter((x) => canPlace(c, s.coins, s.turn, x)).slice(0, c.aiContacts[level - 1]!);
      for (const sx of free) {
        const S = { x: sx, y: sy };
        const near = this.targets(s).sort((a, b) => dist2(s.coins[a]!, S) - dist2(s.coins[b]!, S) || a - b).slice(0, 3);
        for (const i of near) {
          const T0 = s.coins[i]!;
          const L = isqrt(dist2(T0, S));
          consider({ sx, x: T0.x, y: T0.y, power: clamp(c.aiSafePower + trunc(L * c.aiPowerPerM, 1000000), 15, 100), ease: 0 });
        }
      }
    }
    const sx0 = defaultPlace(c, s.coins, s.turn), m = trunc(c.board, 2);
    const k: Candidate = best ?? { sx: sx0, x: m, y: m, power: c.aiSafePower, ease: 0 };
    const sc = c.aiScatter[level - 1]!;
    const n = normalizedAim(k.sx, sy, k.x, k.y)!;
    const ex = ai.nextInt(2 * sc + 1) - sc;
    const ey = ai.nextInt(2 * sc + 1) - sc;
    return { by: s.turn, op: 'shot', sx: k.sx, x: n.x + ex, y: n.y + ey, power: k.power };
  }

  result(s: CarromState): CarromResult | null {
    if (!s.over) return null;
    const c = this.config;
    const pts = boardPoints(c, s);
    const winner = s.winner === '' ? 'draw' : s.winner;
    const m = c.starPoints;
    const stars = winner !== 'player' ? 0 : pts >= m[0]! ? 3 : pts >= m[1]! ? 2 : 1;
    const queen = s.queen === 'player' || s.queen === 'ai' ? s.queen : '';
    return {
      winner,
      stars,
      score: winner === 'player' ? pts : 0,
      playerCoins: COINS - left(s.coins, 'player'),
      aiCoins: COINS - left(s.coins, 'ai'),
      queen,
    };
  }
}
