// Kendama (specs/minigames/kendama.md, version 1), the second engine `rhythm` game: the chart of cup
// and spike catches is drawn at init, each catch is judged by the timing error the UI measures.
// Pure P0 rules.
import type { TuningMinigamesKendama } from '../../gen/tuning';
import { Prng } from '../../rules/prng';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

export interface KendamaConfig {
  level: number;
  catches: number;
  introCatches: number;
  startGapMs: number[];
  minGapMs: number[];
  speedupEvery: number;
  speedupMs: number;
  spikeExtraMs: number;
  spikePct: number[];
  perfectMs: number;
  goodMs: number;
  okMs: number;
  maxDrops: number;
  perfectPts: number;
  goodPts: number;
  okPts: number;
  spikeMult: number;
  comboStep: number;
  maxMult: number;
  starPct: number[];
}

export interface KendamaState {
  /** 0 cup (tap), 1 spike (swipe up) per catch. */
  kinds: number[];
  next: number;
  score: number;
  combo: number;
  bestCombo: number;
  drops: number;
  perfect: number;
  good: number;
  ok: number;
  misses: number;
  over: boolean;
  rng: number;
}

export type KendamaAction =
  | { by: 'player'; op: 'hit'; input: number; errMs: number }
  | { by: 'player'; op: 'miss' }
  | { by: 'timeout' };

export interface KendamaResult extends RulesResult {
  pct: number;
  bestCombo: number;
  misses: number;
}

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);
const idiv = (a: number, b: number): number => Math.floor(a / b);

export function kendamaConfig(t: TuningMinigamesKendama, level: number): KendamaConfig {
  return {
    level,
    catches: t.catches,
    introCatches: t.introCatches,
    startGapMs: [...t.startGapMs],
    minGapMs: [...t.minGapMs],
    speedupEvery: t.speedupEvery,
    speedupMs: t.speedupMs,
    spikeExtraMs: t.spikeExtraMs,
    spikePct: [...t.spikePct],
    perfectMs: t.perfectMs,
    goodMs: t.goodMs,
    okMs: t.okMs,
    maxDrops: t.maxDrops,
    perfectPts: t.perfectPts,
    goodPts: t.goodPts,
    okPts: t.okPts,
    spikeMult: t.spikeMult,
    comboStep: t.comboStep,
    maxMult: t.maxMult,
    starPct: [...t.starPct],
  };
}

/** Gap (ms) from catch i − 1 to catch i ≥ 1 (spec "Rozestupy"); a spike flies higher. */
export function catchGap(c: KendamaConfig, kinds: readonly number[], i: number): number {
  const l = c.level - 1;
  const base = Math.max(c.minGapMs[l]!, c.startGapMs[l]! - idiv(i, c.speedupEvery) * c.speedupMs);
  return base + (kinds[i] === 1 ? c.spikeExtraMs : 0);
}

/** Catch times (ms from the start) with the first catch at leadInMs. */
export function catchTimes(c: KendamaConfig, kinds: readonly number[], leadInMs: number): number[] {
  const out: number[] = [];
  for (let i = 0; i < c.catches; i++) out.push(i === 0 ? leadInMs : out[i - 1]! + catchGap(c, kinds, i));
  return out;
}

/** Combo multiplier for a combo count. */
const multOf = (c: KendamaConfig, combo: number): number => 1 + Math.min(idiv(combo, c.comboStep), c.maxMult - 1);

/** All perfect with an unbroken combo. */
export function kendamaMax(c: KendamaConfig, kinds: readonly number[]): number {
  let m = 0;
  for (let i = 0; i < c.catches; i++) m += c.perfectPts * (kinds[i] === 1 ? c.spikeMult : 1) * multOf(c, i + 1);
  return m;
}

export class KendamaRules implements Rules<KendamaState, KendamaAction, KendamaResult, KendamaConfig> {
  readonly id = 'kendama';
  readonly specVersion = 1;
  private cfg: KendamaConfig | null = null;

  get config(): KendamaConfig {
    if (!this.cfg) throw new Error('kendama: init first');
    return this.cfg;
  }

  init(config: KendamaConfig, seed: number): KendamaState {
    this.cfg = config;
    const r = new Prng(seed);
    const pct = config.spikePct[config.level - 1]!;
    const kinds: number[] = [];
    for (let i = 0; i < config.catches; i++) kinds.push(i < config.introCatches ? 0 : r.nextInt(100) < pct ? 1 : 0);
    return { kinds, next: 0, score: 0, combo: 0, bestCombo: 0, drops: 0, perfect: 0, good: 0, ok: 0, misses: 0, over: false, rng: r.state };
  }

  legalActions(s: KendamaState): KendamaAction[] {
    if (s.over) return [];
    return [{ by: 'player', op: 'hit', input: s.kinds[s.next]!, errMs: 0 }, { by: 'player', op: 'miss' }];
  }

  apply(s0: KendamaState, a: KendamaAction): KendamaState {
    if (s0.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s0, over: true };
    if (a.by !== 'player') throw new IllegalAction(this.id, a);
    const c = this.config;
    const s: KendamaState = { ...s0 };
    const kind = s.kinds[s.next]!;
    let missed: boolean;
    if (a.op === 'miss') missed = true;
    else if (a.op === 'hit') {
      if ((a.input !== 0 && a.input !== 1) || !isInt(a.errMs)) throw new IllegalAction(this.id, a);
      const e = Math.abs(a.errMs);
      missed = a.input !== kind || e > c.okMs;
      if (!missed) {
        s.combo += 1;
        s.bestCombo = Math.max(s.bestCombo, s.combo);
        const mult = multOf(c, s.combo);
        let base: number;
        if (e <= c.perfectMs) {
          base = c.perfectPts;
          s.perfect += 1;
        } else if (e <= c.goodMs) {
          base = c.goodPts;
          s.good += 1;
        } else {
          base = c.okPts;
          s.ok += 1;
        }
        s.score += base * (kind === 1 ? c.spikeMult : 1) * mult;
      }
    } else throw new IllegalAction(this.id, a);
    if (missed) {
      s.misses += 1;
      s.drops += 1;
      s.combo = 0;
    }
    s.next += 1;
    if (s.next === c.catches || s.drops === c.maxDrops) s.over = true;
    return s;
  }

  aiAction(_s: KendamaState, _level: number, _ai: Prng): KendamaAction {
    throw new Error('kendama: no opponent');
  }

  result(s: KendamaState): KendamaResult | null {
    if (!s.over) return null;
    const c = this.config;
    const max = kendamaMax(c, s.kinds);
    const pct = max > 0 ? idiv(s.score * 100, max) : 0;
    const stars = pct >= c.starPct[0]! ? 3 : pct >= c.starPct[1]! ? 2 : pct >= c.starPct[2]! ? 1 : 0;
    return { winner: stars >= 1 ? 'player' : 'ai', stars, score: s.score, pct, bestCombo: s.bestCombo, misses: s.misses };
  }
}
