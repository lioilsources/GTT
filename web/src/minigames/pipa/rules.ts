import { Prng } from '../../rules/prng';
import type { TuningMinigamesPipa } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/pipa.md, version 1. */
export interface PipaConfig {
  level: number;
  w: number;
  baseP: number;
  baseA: number;
  startY: number;
  minY: number;
  maxY: number;
  margin: number;
  speed: number;
  aiSpeed: number[];
  climb: number;
  sink: number;
  stamMax: number;
  drain: number;
  regen: number;
  lineHp: number;
  pullPower: number;
  highBonus: number;
  windTicks: number;
  windMax: number;
  crossGap: number;
  aiReact: number[];
  aiJitter: number[];
  aiRest: number[];
  aiPull: number[];
  roundTicks: number;
  winsNeeded: number;
  maxRounds: number;
  cutPoints: number;
  starScores: number[];
}

export type PipaEnd = '' | 'cut' | 'lost' | 'draw';

export interface PipaState {
  tick: number;
  round: number;
  rt: number;
  px: number;
  py: number;
  tx: number;
  pull: boolean;
  stam: number;
  ax: number;
  ay: number;
  atx: number;
  apull: boolean;
  astam: number;
  pLine: number;
  aLine: number;
  cross: boolean;
  wind: number;
  pWins: number;
  aWins: number;
  score: number;
  last: PipaEnd;
  over: boolean;
  rng: number;
}

export type PipaAction =
  | { by: 'player'; op: 'steer'; x: number }
  | { by: 'player'; op: 'pull'; on: boolean }
  | { by: 'player'; op: 'tick'; n: number }
  | { by: 'timeout' };

export interface PipaResult extends RulesResult {
  pWins: number;
  aWins: number;
}

export function pipaConfig(t: TuningMinigamesPipa, level: number): PipaConfig {
  return {
    level,
    w: t.w,
    baseP: t.baseP,
    baseA: t.baseA,
    startY: t.startY,
    minY: t.minY,
    maxY: t.maxY,
    margin: t.margin,
    speed: t.speed,
    aiSpeed: [...t.aiSpeed],
    climb: t.climb,
    sink: t.sink,
    stamMax: t.stamMax,
    drain: t.drain,
    regen: t.regen,
    lineHp: t.lineHp,
    pullPower: t.pullPower,
    highBonus: t.highBonus,
    windTicks: t.windTicks,
    windMax: t.windMax,
    crossGap: t.crossGap,
    aiReact: [...t.aiReact],
    aiJitter: [...t.aiJitter],
    aiRest: [...t.aiRest],
    aiPull: [...t.aiPull],
    roundTicks: t.roundTicks,
    winsNeeded: t.winsNeeded,
    maxRounds: t.maxRounds,
    cutPoints: t.cutPoints,
    starScores: [...t.starScores],
  };
}

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);
const clamp = (v: number, a: number, b: number): number => Math.min(b, Math.max(a, v));
const toward = (v: number, t: number, k: number): number => (Math.abs(t - v) <= k ? t : v + k * Math.sign(t - v));

/** Orientation of c against the line a→b. */
function orient(ax: number, ay: number, bx: number, by: number, cx: number, cy: number): number {
  return (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
}

/** The two lines (person on the roof → kite) cross strictly. */
export function pipaCrossed(c: PipaConfig, px: number, py: number, ax: number, ay: number): boolean {
  const o1 = orient(c.baseP, 0, px, py, c.baseA, 0);
  const o2 = orient(c.baseP, 0, px, py, ax, ay);
  const o3 = orient(c.baseA, 0, ax, ay, c.baseP, 0);
  const o4 = orient(c.baseA, 0, ax, ay, px, py);
  return o1 * o2 < 0 && o3 * o4 < 0;
}

export class PipaRules implements Rules<PipaState, PipaAction, PipaResult, PipaConfig> {
  readonly id = 'pipa';
  readonly specVersion = 1;
  private cfg: PipaConfig | null = null;

  init(config: PipaConfig, seed: number): PipaState {
    this.cfg = config;
    const s = {
      tick: 0,
      round: 1,
      pWins: 0,
      aWins: 0,
      score: 0,
      last: '',
      over: false,
      rng: new Prng(seed).state,
    } as PipaState;
    this.newRound(s);
    return s;
  }

  get config(): PipaConfig {
    if (!this.cfg) throw new Error('pipa: init first');
    return this.cfg;
  }

  legalActions(): PipaAction[] {
    return [];
  }

  apply(s0: PipaState, a: PipaAction): PipaState {
    if (s0.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s0, over: true };
    if (a.by !== 'player') throw new IllegalAction(this.id, a);
    const c = this.config;
    const s: PipaState = { ...s0 };
    if (a.op === 'steer') {
      if (!isInt(a.x)) throw new IllegalAction(this.id, a);
      s.tx = clamp(a.x, c.margin, c.w - c.margin);
      return s;
    }
    if (a.op === 'pull') {
      if (typeof a.on !== 'boolean') throw new IllegalAction(this.id, a);
      s.pull = a.on;
      return s;
    }
    if (a.op !== 'tick' || !isInt(a.n) || a.n < 1) throw new IllegalAction(this.id, a);
    for (let k = 0; k < a.n && !s.over; k++) this.tick(s);
    return s;
  }

  private newRound(s: PipaState): void {
    const c = this.config;
    s.rt = 0;
    s.px = s.tx = c.baseP - 50;
    s.ax = s.atx = c.baseA + 50;
    s.py = s.ay = c.startY;
    s.pull = s.apull = false;
    s.stam = s.astam = c.stamMax;
    s.pLine = s.aLine = c.lineHp;
    s.cross = false;
    s.wind = 0;
  }

  private tick(s: PipaState): void {
    const c = this.config;
    const L = c.level - 1;
    const r = new Prng(s.rng);
    s.tick += 1;
    s.rt += 1;
    if ((s.rt - 1) % c.windTicks === 0) s.wind = r.nextInt(2 * c.windMax + 1) - c.windMax;
    if ((s.rt - 1) % c.aiReact[L]! === 0) {
      const j = r.nextInt(2 * c.aiJitter[L]! + 1) - c.aiJitter[L]!;
      s.atx = clamp(s.px - c.crossGap + j, c.margin, c.w - c.margin);
      const roll = r.nextInt(100);
      s.apull = s.astam > c.aiRest[L]! && (s.cross || s.ay <= s.py) && roll < c.aiPull[L]!;
    }
    s.rng = r.state;
    // Kites: the player's, then the rival's.
    const pEff = s.pull && s.stam > 0;
    s.px = clamp(toward(s.px, s.tx, c.speed) + s.wind, c.margin, c.w - c.margin);
    if (pEff) {
      s.py = Math.min(c.maxY, s.py + c.climb);
      s.stam = Math.max(0, s.stam - c.drain);
    } else {
      s.py = Math.max(c.minY, s.py - c.sink);
      s.stam = Math.min(c.stamMax, s.stam + c.regen);
    }
    const aEff = s.apull && s.astam > 0;
    s.ax = clamp(toward(s.ax, s.atx, c.aiSpeed[L]!) + s.wind, c.margin, c.w - c.margin);
    if (aEff) {
      s.ay = Math.min(c.maxY, s.ay + c.climb);
      s.astam = Math.max(0, s.astam - c.drain);
    } else {
      s.ay = Math.max(c.minY, s.ay - c.sink);
      s.astam = Math.min(c.stamMax, s.astam + c.regen);
    }
    s.cross = pipaCrossed(c, s.px, s.py, s.ax, s.ay);
    if (s.cross) {
      const fp = (pEff ? c.pullPower : 0) + (s.py > s.ay ? c.highBonus : 0);
      const fa = (aEff ? c.pullPower : 0) + (s.ay > s.py ? c.highBonus : 0);
      if (fp > fa) s.aLine = Math.max(0, s.aLine - (fp - fa));
      else if (fa > fp) s.pLine = Math.max(0, s.pLine - (fa - fp));
    }
    let ended = false;
    if (s.aLine === 0) {
      s.pWins += 1;
      s.score += c.cutPoints + s.pLine;
      s.last = 'cut';
      ended = true;
    } else if (s.pLine === 0) {
      s.aWins += 1;
      s.last = 'lost';
      ended = true;
    } else if (s.rt === c.roundTicks) {
      s.last = 'draw';
      ended = true;
    }
    if (!ended) return;
    if (s.pWins === c.winsNeeded || s.aWins === c.winsNeeded || s.round === c.maxRounds) {
      s.over = true;
      return;
    }
    s.round += 1;
    this.newRound(s);
  }

  aiAction(): PipaAction {
    return { by: 'player', op: 'tick', n: 1 };
  }

  result(s: PipaState): PipaResult | null {
    if (!s.over) return null;
    const winner = s.pWins > s.aWins ? 'player' : s.aWins > s.pWins ? 'ai' : 'draw';
    const ss = this.config.starScores;
    const stars = winner !== 'player' ? 0 : s.score >= ss[0]! ? 3 : s.score >= ss[1]! ? 2 : 1;
    return { winner, stars, score: s.score, pWins: s.pWins, aWins: s.aWins };
  }
}
