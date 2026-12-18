// Backyard cricket (specs/minigames/kriket.md, version 1): bowl, shot or leave, the bin as the wicket.
// Pure P0 rules; the bowler is aiAction, the timing error comes from the UI.
import type { TuningMinigamesKriket } from '../../gen/tuning';
import { Prng } from '../../rules/prng';
import { IllegalAction, withRng, type Rules, type RulesResult } from '../rules';

export interface KriketConfig {
  level: number;
  maxBalls: number;
  maxWickets: number;
  binPct: number[];
  flightMin: number[];
  flightVar: number[];
  perfectMs: number;
  goodMs: number;
  okMs: number;
  edgeMs: number;
  catchPct: number[];
  tipRun: boolean;
  runoutPct: number[];
  firstBallSafe: boolean;
  starRuns: number[];
}

export type KriketLast =
  | '' | 'four' | 'two' | 'one' | 'tip' | 'edge' | 'miss' | 'leave' | 'caught' | 'runout' | 'bowled' | 'reprieve';

export interface KriketBall {
  /** 0 left, 1 at the bin, 2 right (as the batter sees it). */
  line: number;
  flightMs: number;
}

export interface KriketState {
  phase: 'bowl' | 'bat' | 'over';
  balls: number;
  wickets: number;
  runs: number;
  fours: number;
  /** A new batter who has not faced a ball yet. */
  fresh: boolean;
  ball: KriketBall;
  last: KriketLast;
  rng: number;
}

export type KriketAction =
  | { by: 'ai'; op: 'bowl'; line: number; flightMs: number }
  | { by: 'player'; op: 'shot'; dir: number; errMs: number }
  | { by: 'player'; op: 'leave' }
  | { by: 'timeout' };

export interface KriketResult extends RulesResult {
  fours: number;
  wickets: number;
}

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);
const isThird = (v: unknown): v is number => isInt(v) && v >= 0 && v <= 2;

export function kriketConfig(t: TuningMinigamesKriket, level: number): KriketConfig {
  return {
    level,
    maxBalls: t.maxBalls,
    maxWickets: t.maxWickets,
    binPct: [...t.binPct],
    flightMin: [...t.flightMin],
    flightVar: [...t.flightVar],
    perfectMs: t.perfectMs,
    goodMs: t.goodMs,
    okMs: t.okMs,
    edgeMs: t.edgeMs,
    catchPct: [...t.catchPct],
    tipRun: t.tipRun,
    runoutPct: [...t.runoutPct],
    firstBallSafe: t.firstBallSafe,
    starRuns: [...t.starRuns],
  };
}

/** Timing grade of a shot before the direction: 3 perfect … 0 edge, −1 miss. */
export function shotGrade(c: KriketConfig, errMs: number): number {
  const e = Math.abs(errMs);
  return e <= c.perfectMs ? 3 : e <= c.goodMs ? 2 : e <= c.okMs ? 1 : e <= c.edgeMs ? 0 : -1;
}

export class KriketRules implements Rules<KriketState, KriketAction, KriketResult, KriketConfig> {
  readonly id = 'kriket';
  readonly specVersion = 1;
  private cfg: KriketConfig | null = null;

  get config(): KriketConfig {
    if (!this.cfg) throw new Error('kriket: init first');
    return this.cfg;
  }

  init(config: KriketConfig, seed: number): KriketState {
    this.cfg = config;
    return {
      phase: 'bowl', balls: 0, wickets: 0, runs: 0, fours: 0, fresh: true,
      ball: { line: 0, flightMs: 0 }, last: '', rng: new Prng(seed).state,
    };
  }

  legalActions(s: KriketState): KriketAction[] {
    if (s.phase !== 'bat') return [];
    return [
      { by: 'player', op: 'leave' },
      { by: 'player', op: 'shot', dir: 0, errMs: 0 },
      { by: 'player', op: 'shot', dir: 1, errMs: 0 },
      { by: 'player', op: 'shot', dir: 2, errMs: 0 },
    ];
  }

  apply(s0: KriketState, a: KriketAction): KriketState {
    if (s0.phase === 'over') throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s0, phase: 'over' };
    const c = this.config;
    const s: KriketState = { ...s0, ball: { ...s0.ball } };
    if (a.by === 'ai') {
      if (s.phase !== 'bowl' || a.op !== 'bowl' || !isThird(a.line) || !isInt(a.flightMs) || a.flightMs < 1) {
        throw new IllegalAction(this.id, a);
      }
      s.ball = { line: a.line, flightMs: a.flightMs };
      s.phase = 'bat';
      s.last = '';
      return s;
    }
    if (a.by !== 'player' || s.phase !== 'bat') throw new IllegalAction(this.id, a);
    if (a.op === 'leave') {
      if (s.ball.line === 1) this.out(s, 'bowled');
      else this.ballDone(s, 'leave', 0, false);
      return s;
    }
    if (a.op !== 'shot' || !isThird(a.dir) || !isInt(a.errMs)) throw new IllegalAction(this.id, a);
    let g = shotGrade(c, a.errMs);
    if (g >= 0) g -= Math.abs(a.dir - s.ball.line);
    const roll = (): number => {
      const { value, rng } = withRng(s.rng, (r) => r.nextInt(100));
      s.rng = rng;
      return value;
    };
    if (g === 3) {
      s.fours += 1;
      this.ballDone(s, 'four', 4, false);
    } else if (g === 2) this.ballDone(s, 'two', 2, false);
    else if (g === 1) {
      if (roll() < c.catchPct[c.level - 1]!) this.out(s, 'caught');
      else this.ballDone(s, 'one', 1, false);
    } else if (g === 0) {
      if (!c.tipRun) this.ballDone(s, 'edge', 0, false);
      else if (roll() < c.runoutPct[c.level - 1]!) this.out(s, 'runout');
      else this.ballDone(s, 'tip', 1, false);
    } else if (s.ball.line === 1) this.out(s, 'bowled');
    else this.ballDone(s, 'miss', 0, false);
    return s;
  }

  /** An out, unless it is a new batter's first ball and that is safe. */
  private out(s: KriketState, last: KriketLast): void {
    if (this.config.firstBallSafe && s.fresh) this.ballDone(s, 'reprieve', 0, false);
    else this.ballDone(s, last, 0, true);
  }

  private ballDone(s: KriketState, last: KriketLast, runs: number, wicket: boolean): void {
    const c = this.config;
    s.runs += runs;
    if (wicket) s.wickets += 1;
    s.balls += 1;
    s.fresh = wicket;
    s.last = last;
    s.phase = s.balls === c.maxBalls || s.wickets === c.maxWickets ? 'over' : 'bowl';
  }

  aiAction(s: KriketState, level: number, ai: Prng): KriketAction {
    if (s.phase !== 'bowl') throw new Error('kriket: not bowling');
    const c = this.config;
    const onBin = ai.nextInt(100) < c.binPct[level - 1]!;
    const side = ai.nextInt(2);
    const flightMs = c.flightMin[level - 1]! + ai.nextInt(c.flightVar[level - 1]! + 1);
    return { by: 'ai', op: 'bowl', line: onBin ? 1 : 2 * side, flightMs };
  }

  result(s: KriketState): KriketResult | null {
    if (s.phase !== 'over') return null;
    const r = this.config.starRuns;
    const stars = s.runs >= r[0]! ? 3 : s.runs >= r[1]! ? 2 : s.runs >= r[2]! ? 1 : 0;
    return { winner: stars >= 1 ? 'player' : 'ai', stars, score: s.runs, fours: s.fours, wickets: s.wickets };
  }
}
