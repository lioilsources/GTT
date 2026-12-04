// Daruma otoshi (specs/minigames/daruma.md, version 1): knock the bottom block out of a wobbling
// tower. An integer model of strike power, window and wobble (no physics). Pure P0 rules.
import type { TuningMinigamesDaruma } from '../../gen/tuning';
import { Prng } from '../../rules/prng';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

export interface DarumaConfig {
  level: number;
  towers: number;
  blocks: number;
  idealPower: number[];
  window: number[];
  perfectW: number;
  goodW: number;
  jitter: number[];
  settlePct: number;
  wobStep: number;
  weakWob: number;
  strongWob: number;
  strongStep: number;
  wobMax: number;
  perfectPts: number;
  goodPts: number;
  okPts: number;
  clearBonus: number;
  starPct: number[];
}

export interface DarumaState {
  tower: number;
  /** Weights of the remaining blocks from the bottom: 0 light, 1 medium, 2 heavy. */
  blocks: number[];
  wob: number;
  strikes: number;
  knocked: number;
  perfect: number;
  good: number;
  ok: number;
  /** Last strike: 0 none, 1 perfect, 2 good, 3 ok, 4 weak, 5 strong. */
  last: number;
  cleared: number;
  toppled: number;
  score: number;
  over: boolean;
  rng: number;
}

export type DarumaAction = { by: 'player'; op: 'strike'; power: number } | { by: 'timeout' };

export interface DarumaResult extends RulesResult {
  pct: number;
  cleared: number;
  toppled: number;
  knocked: number;
}

export const LAST_NONE = 0, LAST_PERFECT = 1, LAST_GOOD = 2, LAST_OK = 3, LAST_WEAK = 4, LAST_STRONG = 5;

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);
const idiv = (a: number, b: number): number => Math.floor(a / b);

export function darumaConfig(t: TuningMinigamesDaruma, level: number): DarumaConfig {
  return {
    level,
    towers: t.towers,
    blocks: t.blocks,
    idealPower: [...t.idealPower],
    window: [...t.window],
    perfectW: t.perfectW,
    goodW: t.goodW,
    jitter: [...t.jitter],
    settlePct: t.settlePct,
    wobStep: t.wobStep,
    weakWob: t.weakWob,
    strongWob: t.strongWob,
    strongStep: t.strongStep,
    wobMax: t.wobMax,
    perfectPts: t.perfectPts,
    goodPts: t.goodPts,
    okPts: t.okPts,
    clearBonus: t.clearBonus,
    starPct: [...t.starPct],
  };
}

/** Level index 0–4 (level clipped to 1–5). */
const lvl = (c: DarumaConfig): number => Math.max(1, Math.min(5, c.level)) - 1;

/** A new tower's block weights, bottom first. */
function newTower(c: DarumaConfig, r: Prng): number[] {
  const out: number[] = [];
  for (let k = 0; k < c.blocks; k++) out.push(r.nextInt(3));
  return out;
}

export function darumaMax(c: DarumaConfig): number {
  return c.towers * (c.blocks * c.perfectPts + c.clearBonus);
}

export class DarumaRules implements Rules<DarumaState, DarumaAction, DarumaResult, DarumaConfig> {
  readonly id = 'daruma';
  readonly specVersion = 1;
  private cfg: DarumaConfig | null = null;

  get config(): DarumaConfig {
    if (!this.cfg) throw new Error('daruma: init first');
    return this.cfg;
  }

  init(config: DarumaConfig, seed: number): DarumaState {
    this.cfg = config;
    const r = new Prng(seed);
    const blocks = newTower(config, r);
    return {
      tower: 1, blocks, wob: 0, strikes: 0, knocked: 0, perfect: 0, good: 0, ok: 0, last: LAST_NONE,
      cleared: 0, toppled: 0, score: 0, over: false, rng: r.state,
    };
  }

  legalActions(): DarumaAction[] {
    return [];
  }

  legal(s: DarumaState, a: DarumaAction): boolean {
    if (s.over || a.by !== 'player' || a.op !== 'strike') return false;
    return isInt(a.power) && a.power >= 1 && a.power <= 100;
  }

  apply(s0: DarumaState, a: DarumaAction): DarumaState {
    if (s0.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s0, over: true };
    if (!this.legal(s0, a)) throw new IllegalAction(this.id, a);
    const c = this.config;
    const L = lvl(c);
    const r = new Prng(s0.rng);
    const s: DarumaState = { ...s0, blocks: [...s0.blocks] };
    const j = c.jitter[L]!;
    const p = a.power + r.nextInt(2 * j + 1) - j;
    const d = p - c.idealPower[s.blocks[0]!]!;
    const w = c.window[L]!;
    s.wob = idiv(s.wob * c.settlePct, 100);
    let out = true;
    if (d < -w) {
      s.wob += c.weakWob;
      s.last = LAST_WEAK;
      out = false;
    } else if (d > w) {
      s.wob += c.strongWob + (d - w) * c.strongStep;
      s.last = LAST_STRONG;
    } else {
      const e = Math.abs(d);
      s.wob += e * c.wobStep;
      if (e <= c.perfectW) {
        s.score += c.perfectPts;
        s.perfect += 1;
        s.last = LAST_PERFECT;
      } else if (e <= c.goodW) {
        s.score += c.goodPts;
        s.good += 1;
        s.last = LAST_GOOD;
      } else {
        s.score += c.okPts;
        s.ok += 1;
        s.last = LAST_OK;
      }
    }
    if (out) {
      s.blocks.shift();
      s.knocked += 1;
    }
    s.strikes += 1;
    let ended = false;
    if (s.wob >= c.wobMax) {
      s.toppled += 1;
      ended = true;
    } else if (s.blocks.length === 0) {
      s.cleared += 1;
      s.score += c.clearBonus;
      ended = true;
    }
    if (ended) {
      s.tower += 1;
      if (s.tower > c.towers) s.over = true;
      else {
        s.blocks = newTower(c, r);
        s.wob = 0;
      }
    }
    s.rng = r.state;
    return s;
  }

  aiAction(s: DarumaState): DarumaAction {
    if (s.over) throw new IllegalAction(this.id, { by: 'ai' });
    return { by: 'player', op: 'strike', power: this.config.idealPower[s.blocks[0]!]! };
  }

  result(s: DarumaState): DarumaResult | null {
    if (!s.over) return null;
    const c = this.config;
    const max = darumaMax(c);
    const pct = max > 0 ? idiv(s.score * 100, max) : 0;
    const stars = pct >= c.starPct[0]! ? 3 : pct >= c.starPct[1]! ? 2 : pct >= c.starPct[2]! ? 1 : 0;
    return { winner: stars >= 1 ? 'player' : 'ai', stars, score: s.score, pct, cleared: s.cleared, toppled: s.toppled, knocked: s.knocked };
  }
}

