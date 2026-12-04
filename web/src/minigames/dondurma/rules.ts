import { Prng } from '../../rules/prng';
import type { TuningMinigamesDondurma } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/dondurma.md, version 1. */
export interface DondurmaConfig {
  level: number;
  rounds: number;
  catchAt: number;
  nearTop: number[];
  flipAt: number[];
  moveTicks: number[];
  windowTicks: number[];
  pauseTicks: number[];
  jitter: number;
  feintMin: number[];
  feintSpan: number[];
  lockTicks: number;
  catchPoints: number;
  perfectBonus: number;
  missPenalty: number;
  starScores: number[];
}

/** One stretch of the cone's path: from → to over `ticks`; `real` = the true offer at the hand. */
export interface DondurmaSeg {
  from: number;
  to: number;
  ticks: number;
  flip: boolean;
  real: boolean;
}

export interface DondurmaState {
  tick: number;
  round: number;
  segs: DondurmaSeg[];
  seg: number;
  t: number;
  p: number;
  flip: boolean;
  lock: number;
  roundMiss: number;
  score: number;
  caught: number;
  misses: number;
  lost: number;
  over: boolean;
  rng: number;
}

export type DondurmaAction =
  | { by: 'player'; op: 'tap' }
  | { by: 'player'; op: 'tick'; n: number }
  | { by: 'timeout' };

export interface DondurmaResult extends RulesResult {
  caught: number;
  misses: number;
  lost: number;
}

export function dondurmaConfig(t: TuningMinigamesDondurma, level: number): DondurmaConfig {
  return {
    level,
    rounds: t.rounds,
    catchAt: t.catchAt,
    nearTop: [...t.nearTop],
    flipAt: [...t.flipAt],
    moveTicks: [...t.moveTicks],
    windowTicks: [...t.windowTicks],
    pauseTicks: [...t.pauseTicks],
    jitter: t.jitter,
    feintMin: [...t.feintMin],
    feintSpan: [...t.feintSpan],
    lockTicks: t.lockTicks,
    catchPoints: t.catchPoints,
    perfectBonus: t.perfectBonus,
    missPenalty: t.missPenalty,
    starScores: [...t.starScores],
  };
}

/** The cone can be caught now: upright and at the hand. */
export function catchable(c: DondurmaConfig, s: DondurmaState): boolean {
  return !s.flip && s.p >= c.catchAt;
}

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);

export class DondurmaRules implements Rules<DondurmaState, DondurmaAction, DondurmaResult, DondurmaConfig> {
  readonly id = 'dondurma';
  readonly specVersion = 1;
  private cfg: DondurmaConfig | null = null;

  init(config: DondurmaConfig, seed: number): DondurmaState {
    this.cfg = config;
    const s: DondurmaState = {
      tick: 0,
      round: 1,
      segs: [],
      seg: 0,
      t: 0,
      p: 0,
      flip: false,
      lock: 0,
      roundMiss: 0,
      score: 0,
      caught: 0,
      misses: 0,
      lost: 0,
      over: false,
      rng: new Prng(seed).state,
    };
    this.script(s);
    return s;
  }

  get config(): DondurmaConfig {
    if (!this.cfg) throw new Error('dondurma: init first');
    return this.cfg;
  }

  legalActions(): DondurmaAction[] {
    return [];
  }

  apply(s0: DondurmaState, a: DondurmaAction): DondurmaState {
    if (s0.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s0, over: true };
    if (a.by !== 'player') throw new IllegalAction(this.id, a);
    const c = this.config;
    const s: DondurmaState = { ...s0 };
    if (a.op === 'tap') {
      if (s.lock > 0) return s;
      if (catchable(c, s)) {
        s.caught += 1;
        s.score += c.catchPoints + (s.roundMiss === 0 ? c.perfectBonus : 0);
        this.nextRound(s);
      } else {
        s.misses += 1;
        s.roundMiss += 1;
        s.score = Math.max(0, s.score - c.missPenalty);
        s.lock = c.lockTicks;
      }
      return s;
    }
    if (a.op !== 'tick' || !isInt(a.n) || a.n < 1) throw new IllegalAction(this.id, a);
    for (let k = 0; k < a.n && !s.over; k++) this.tick(s);
    return s;
  }

  /** A new round's script (rng calls in spec order) and the cone back at the vendor. */
  private script(s: DondurmaState): void {
    const c = this.config;
    const L = c.level - 1;
    const r = new Prng(s.rng);
    const segs: DondurmaSeg[] = [];
    const pause = (): DondurmaSeg => ({ from: 0, to: 0, ticks: c.pauseTicks[L]! + r.nextInt(c.jitter + 1), flip: false, real: false });
    const feints = c.feintMin[L]! + r.nextInt(c.feintSpan[L]! + 1);
    segs.push(pause());
    for (let k = 0; k < feints; k++) {
      const kind = r.nextInt(2);
      const m = c.moveTicks[L]! + r.nextInt(c.jitter + 1);
      const top = kind === 0 ? c.nearTop[L]! : 100;
      const flip = kind === 1;
      segs.push({ from: 0, to: top, ticks: m, flip, real: false });
      segs.push({ from: top, to: 0, ticks: c.moveTicks[L]!, flip, real: false });
      segs.push(pause());
    }
    const m = c.moveTicks[L]! + r.nextInt(c.jitter + 1);
    segs.push({ from: 0, to: 100, ticks: m, flip: false, real: false });
    segs.push({ from: 100, to: 100, ticks: c.windowTicks[L]!, flip: false, real: true });
    segs.push({ from: 100, to: 0, ticks: c.moveTicks[L]!, flip: false, real: false });
    s.rng = r.state;
    s.segs = segs;
    s.seg = 0;
    s.t = 0;
    s.p = 0;
    s.flip = false;
    s.roundMiss = 0;
  }

  private nextRound(s: DondurmaState): void {
    if (s.round >= this.config.rounds) {
      s.over = true;
      return;
    }
    s.round += 1;
    this.script(s);
  }

  private tick(s: DondurmaState): void {
    const c = this.config;
    s.tick += 1;
    if (s.lock > 0) s.lock -= 1;
    s.t += 1;
    const u = s.segs[s.seg]!;
    s.p = u.from + Math.trunc(((u.to - u.from) * s.t) / u.ticks);
    s.flip = u.flip && s.p >= c.flipAt[c.level - 1]!;
    if (s.t === u.ticks) {
      s.seg += 1;
      s.t = 0;
      if (s.seg === s.segs.length) {
        s.lost += 1;
        this.nextRound(s);
      }
    }
  }

  aiAction(): DondurmaAction {
    return { by: 'player', op: 'tick', n: 1 };
  }

  result(s: DondurmaState): DondurmaResult | null {
    if (!s.over) return null;
    const ss = this.config.starScores;
    const stars = s.score >= ss[0]! ? 3 : s.score >= ss[1]! ? 2 : s.score >= ss[2]! ? 1 : 0;
    return { winner: stars >= 1 ? 'player' : 'ai', stars, score: s.score, caught: s.caught, misses: s.misses, lost: s.lost };
  }
}
