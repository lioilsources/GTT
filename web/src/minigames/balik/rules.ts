import { Prng } from '../../rules/prng';
import type { TuningMinigamesBalik } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/balik.md, version 1. */
export interface BalikConfig {
  level: number;
  gameTicks: number;
  halfW: number;
  castMin: number;
  castMax: number;
  shoalR: number[];
  waitMin: number;
  waitSpan: number;
  farWait: number;
  shoalBonus: number;
  nibbleMax: number[];
  nibbleTicks: number;
  biteTicks: number[];
  fishPct: number[];
  fishPoints: number[];
  fishPull: number[];
  fishSwim: number[];
  fishDist: number[];
  pullPct: number[];
  maxDist: number;
  hookTension: number;
  snapAt: number;
  reelUp: number;
  slackDown: number;
  reelSpeed: number;
  surgeEvery: number;
  slackTicks: number[];
  starScores: number[];
}

export type BalikPhase = 'aim' | 'wait' | 'bite' | 'fight';

export interface BalikState {
  tick: number;
  phase: BalikPhase;
  x: number;
  d: number;
  shoalX: number;
  shoalD: number;
  timer: number;
  nibbles: number[];
  fish: number;
  tension: number;
  dist: number;
  slack: number;
  surge: number;
  surgeIn: number;
  hold: boolean;
  score: number;
  caught: number[];
  escaped: number;
  snaps: number;
  scared: number;
  over: boolean;
  rng: number;
}

export type BalikAction =
  | { by: 'player'; op: 'cast'; aim: number; power: number }
  | { by: 'player'; op: 'strike' }
  | { by: 'player'; op: 'hold'; on: boolean }
  | { by: 'player'; op: 'tick'; n: number }
  | { by: 'timeout' };

export interface BalikResult extends RulesResult {
  caught: number;
  escaped: number;
  snaps: number;
  scared: number;
}

export function balikConfig(t: TuningMinigamesBalik, level: number): BalikConfig {
  return {
    level,
    gameTicks: t.gameTicks,
    halfW: t.halfW,
    castMin: t.castMin,
    castMax: t.castMax,
    shoalR: [...t.shoalR],
    waitMin: t.waitMin,
    waitSpan: t.waitSpan,
    farWait: t.farWait,
    shoalBonus: t.shoalBonus,
    nibbleMax: [...t.nibbleMax],
    nibbleTicks: t.nibbleTicks,
    biteTicks: [...t.biteTicks],
    fishPct: [...t.fishPct],
    fishPoints: [...t.fishPoints],
    fishPull: [...t.fishPull],
    fishSwim: [...t.fishSwim],
    fishDist: [...t.fishDist],
    pullPct: [...t.pullPct],
    maxDist: t.maxDist,
    hookTension: t.hookTension,
    snapAt: t.snapAt,
    reelUp: t.reelUp,
    slackDown: t.slackDown,
    reelSpeed: t.reelSpeed,
    surgeEvery: t.surgeEvery,
    slackTicks: [...t.slackTicks],
    starScores: [...t.starScores],
  };
}

/** Where a cast lands: x = trunc(aim × halfW / 100), d = castMin + span × power div 100. */
export function castPoint(c: BalikConfig, aim: number, power: number): { x: number; d: number } {
  return { x: Math.trunc((aim * c.halfW) / 100), d: c.castMin + Math.trunc(((c.castMax - c.castMin) * power) / 100) };
}

/** True while a fake nibble shows on the float (phase wait). */
export function nibbling(c: BalikConfig, s: BalikState): boolean {
  return s.phase === 'wait' && s.nibbles.some((at) => s.timer <= at && s.timer > at - c.nibbleTicks);
}

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);

export class BalikRules implements Rules<BalikState, BalikAction, BalikResult, BalikConfig> {
  readonly id = 'balik';
  readonly specVersion = 1;
  private cfg: BalikConfig | null = null;

  init(config: BalikConfig, seed: number): BalikState {
    this.cfg = config;
    const s: BalikState = {
      tick: 0,
      phase: 'aim',
      x: 0,
      d: 0,
      shoalX: 0,
      shoalD: 0,
      timer: 0,
      nibbles: [],
      fish: -1,
      tension: 0,
      dist: 0,
      slack: 0,
      surge: 0,
      surgeIn: 0,
      hold: false,
      score: 0,
      caught: [0, 0, 0, 0],
      escaped: 0,
      snaps: 0,
      scared: 0,
      over: false,
      rng: new Prng(seed).state,
    };
    const r = new Prng(s.rng);
    this.newShoal(s, r);
    s.rng = r.state;
    return s;
  }

  get config(): BalikConfig {
    if (!this.cfg) throw new Error('balik: init first');
    return this.cfg;
  }

  legalActions(): BalikAction[] {
    return [];
  }

  apply(s0: BalikState, a: BalikAction): BalikState {
    if (s0.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s0, over: true };
    if (a.by !== 'player') throw new IllegalAction(this.id, a);
    const c = this.config;
    const s: BalikState = { ...s0, nibbles: [...s0.nibbles], caught: [...s0.caught] };
    switch (a.op) {
      case 'cast': {
        if (s.phase !== 'aim' || !isInt(a.aim) || !isInt(a.power) || a.aim < -100 || a.aim > 100 || a.power < 0 || a.power > 100) {
          throw new IllegalAction(this.id, a);
        }
        const p = castPoint(c, a.aim, a.power);
        s.x = p.x;
        s.d = p.d;
        const R = c.shoalR[c.level - 1]!;
        const inShoal = Math.abs(s.x - s.shoalX) <= R && Math.abs(s.d - s.shoalD) <= R;
        const r = new Prng(s.rng);
        s.timer = c.waitMin + r.nextInt(c.waitSpan) + (inShoal ? 0 : c.farWait);
        const n = r.nextInt(c.nibbleMax[c.level - 1]! + 1);
        s.nibbles = [];
        for (let k = 0; k < n; k++) s.nibbles.push(c.nibbleTicks + r.nextInt(s.timer - c.nibbleTicks));
        const roll = Math.min(99, r.nextInt(100) + (inShoal ? c.shoalBonus : 0));
        let sum = 0;
        s.fish = c.fishPct.length - 1;
        for (let f = 0; f < c.fishPct.length; f++) {
          sum += c.fishPct[f]!;
          if (sum > roll) {
            s.fish = f;
            break;
          }
        }
        s.rng = r.state;
        s.phase = 'wait';
        return s;
      }
      case 'strike':
        if (s.phase === 'wait') {
          s.scared += 1;
          this.toAim(s);
        } else if (s.phase === 'bite') {
          s.phase = 'fight';
          s.tension = c.hookTension;
          s.dist = c.fishDist[s.fish]!;
          s.slack = 0;
          s.surge = 0;
          s.surgeIn = 0;
          s.hold = true;
          s.timer = 0;
        } else throw new IllegalAction(this.id, a);
        return s;
      case 'hold':
        if (s.phase !== 'fight' || typeof a.on !== 'boolean') throw new IllegalAction(this.id, a);
        s.hold = a.on;
        return s;
      case 'tick':
        if (!isInt(a.n) || a.n < 1) throw new IllegalAction(this.id, a);
        for (let k = 0; k < a.n && !s.over; k++) this.tick(s);
        return s;
      default:
        throw new IllegalAction(this.id, a);
    }
  }

  private newShoal(s: BalikState, r: Prng): void {
    const c = this.config;
    const R = c.shoalR[c.level - 1]!;
    s.shoalX = r.nextInt(2 * (c.halfW - R) + 1) - (c.halfW - R);
    s.shoalD = c.castMin + R + r.nextInt(c.castMax - c.castMin - 2 * R + 1);
  }

  private toAim(s: BalikState): void {
    s.phase = 'aim';
    s.timer = 0;
    s.nibbles = [];
    s.fish = -1;
    s.tension = 0;
    s.dist = 0;
    s.slack = 0;
    s.surge = 0;
    s.surgeIn = 0;
    s.hold = false;
  }

  private tick(s: BalikState): void {
    const c = this.config;
    const L = c.level - 1;
    s.tick += 1;
    if (s.phase === 'wait') {
      s.timer -= 1;
      if (s.timer === 0) {
        s.phase = 'bite';
        s.timer = c.biteTicks[L]!;
      }
    } else if (s.phase === 'bite') {
      s.timer -= 1;
      if (s.timer === 0) {
        s.escaped += 1;
        this.toAim(s);
      }
    } else if (s.phase === 'fight') {
      const f = s.fish;
      if (s.surgeIn === 0) {
        const r = new Prng(s.rng);
        s.surge = r.nextInt(Math.trunc((c.fishPull[f]! * c.pullPct[L]!) / 100) + 1);
        s.rng = r.state;
        s.surgeIn = c.surgeEvery;
      }
      s.surgeIn -= 1;
      if (s.hold) {
        s.tension += c.reelUp + s.surge;
        s.dist = Math.max(0, s.dist - c.reelSpeed);
      } else {
        s.tension = Math.max(0, s.tension - c.slackDown);
        s.dist = Math.min(c.maxDist, s.dist + c.fishSwim[f]!);
      }
      if (s.tension >= c.snapAt) {
        s.snaps += 1;
        this.toAim(s);
      } else if (s.dist === 0) {
        s.caught[f] = s.caught[f]! + 1;
        s.score += c.fishPoints[f]!;
        const r = new Prng(s.rng);
        this.newShoal(s, r);
        s.rng = r.state;
        this.toAim(s);
      } else if (s.tension === 0) {
        s.slack += 1;
        if (s.slack >= c.slackTicks[L]!) {
          s.escaped += 1;
          this.toAim(s);
        }
      } else s.slack = 0;
    }
    if (s.tick >= c.gameTicks) s.over = true;
  }

  aiAction(): BalikAction {
    return { by: 'player', op: 'tick', n: 1 };
  }

  result(s: BalikState): BalikResult | null {
    if (!s.over) return null;
    const ss = this.config.starScores;
    const stars = s.score >= ss[0]! ? 3 : s.score >= ss[1]! ? 2 : s.score >= ss[2]! ? 1 : 0;
    return {
      winner: stars >= 1 ? 'player' : 'ai',
      stars,
      score: s.score,
      caught: s.caught.reduce((a, b) => a + b, 0),
      escaped: s.escaped,
      snaps: s.snaps,
      scared: s.scared,
    };
  }
}
