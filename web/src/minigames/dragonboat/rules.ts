// Dragon boats (specs/minigames/dragonboat.md, version 1), the third engine `rhythm` game: each drum
// beat is judged by the timing error the UI measures; the player picks a normal or a power stroke and
// the rival boats move by the state's rng. Pure P0 rules.
import type { TuningMinigamesDragonboat } from '../../gen/tuning';
import { Prng } from '../../rules/prng';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

export interface DragonboatConfig {
  level: number;
  course: number;
  maxStrokes: number;
  startGapMs: number[];
  minGapMs: number[];
  speedupEvery: number;
  speedupMs: number;
  perfectMs: number;
  goodMs: number;
  okMs: number;
  perfectGain: number;
  goodGain: number;
  okGain: number;
  missGain: number;
  comboStep: number;
  maxBonus: number;
  maxStamina: number;
  powerCost: number;
  regen: number;
  powerPct: number;
  npcBase: number[];
  npcSkill: number[];
  npcJitter: number;
  perfectPts: number;
  goodPts: number;
  okPts: number;
  powerMult: number;
}

export interface DragonboatState {
  next: number;
  dist: number;
  /** Distance of each rival boat. */
  npc: number[];
  stamina: number;
  combo: number;
  bestCombo: number;
  score: number;
  perfect: number;
  good: number;
  ok: number;
  misses: number;
  powers: number;
  over: boolean;
  rng: number;
}

export type DragonboatAction =
  | { by: 'player'; op: 'hit'; input: number; errMs: number }
  | { by: 'player'; op: 'miss' }
  | { by: 'timeout' };

export interface DragonboatResult extends RulesResult {
  place: number;
  dist: number;
  bestCombo: number;
  misses: number;
}

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);
const idiv = (a: number, b: number): number => Math.floor(a / b);

export function dragonboatConfig(t: TuningMinigamesDragonboat, level: number): DragonboatConfig {
  return {
    level,
    course: t.course,
    maxStrokes: t.maxStrokes,
    startGapMs: [...t.startGapMs],
    minGapMs: [...t.minGapMs],
    speedupEvery: t.speedupEvery,
    speedupMs: t.speedupMs,
    perfectMs: t.perfectMs,
    goodMs: t.goodMs,
    okMs: t.okMs,
    perfectGain: t.perfectGain,
    goodGain: t.goodGain,
    okGain: t.okGain,
    missGain: t.missGain,
    comboStep: t.comboStep,
    maxBonus: t.maxBonus,
    maxStamina: t.maxStamina,
    powerCost: t.powerCost,
    regen: t.regen,
    powerPct: t.powerPct,
    npcBase: [...t.npcBase],
    npcSkill: [...t.npcSkill],
    npcJitter: t.npcJitter,
    perfectPts: t.perfectPts,
    goodPts: t.goodPts,
    okPts: t.okPts,
    powerMult: t.powerMult,
  };
}

/** Gap (ms) from beat i − 1 to beat i ≥ 1 (spec "Rozestupy úderů"). */
export function beatGap(c: DragonboatConfig, i: number): number {
  const l = c.level - 1;
  return Math.max(c.minGapMs[l]!, c.startGapMs[l]! - idiv(i, c.speedupEvery) * c.speedupMs);
}

/** Beat times (ms from the start) of all maxStrokes beats, the first at leadInMs. */
export function beatTimes(c: DragonboatConfig, leadInMs: number): number[] {
  const out: number[] = [];
  for (let i = 0; i < c.maxStrokes; i++) out.push(i === 0 ? leadInMs : out[i - 1]! + beatGap(c, i));
  return out;
}

/** 1 + rivals strictly ahead of the player (a tie goes to the player). */
export function placeOf(s: DragonboatState): number {
  return 1 + s.npc.filter((d) => d > s.dist).length;
}

export class DragonboatRules implements Rules<DragonboatState, DragonboatAction, DragonboatResult, DragonboatConfig> {
  readonly id = 'dragonboat';
  readonly specVersion = 1;
  private cfg: DragonboatConfig | null = null;

  get config(): DragonboatConfig {
    if (!this.cfg) throw new Error('dragonboat: init first');
    return this.cfg;
  }

  init(config: DragonboatConfig, seed: number): DragonboatState {
    this.cfg = config;
    const r = new Prng(seed);
    return {
      next: 0,
      dist: 0,
      npc: config.npcSkill.map(() => 0),
      stamina: config.maxStamina,
      combo: 0,
      bestCombo: 0,
      score: 0,
      perfect: 0,
      good: 0,
      ok: 0,
      misses: 0,
      powers: 0,
      over: false,
      rng: r.state,
    };
  }

  legalActions(s: DragonboatState): DragonboatAction[] {
    if (s.over) return [];
    return [
      { by: 'player', op: 'hit', input: 0, errMs: 0 },
      { by: 'player', op: 'hit', input: 1, errMs: 0 },
      { by: 'player', op: 'miss' },
    ];
  }

  apply(s0: DragonboatState, a: DragonboatAction): DragonboatState {
    if (s0.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s0, over: true };
    if (a.by !== 'player') throw new IllegalAction(this.id, a);
    const c = this.config;
    const s: DragonboatState = { ...s0, npc: [...s0.npc] };
    let missed: boolean;
    if (a.op === 'miss') missed = true;
    else if (a.op === 'hit') {
      if ((a.input !== 0 && a.input !== 1) || !isInt(a.errMs)) throw new IllegalAction(this.id, a);
      const e = Math.abs(a.errMs);
      missed = e > c.okMs;
      if (!missed) {
        s.combo += 1;
        s.bestCombo = Math.max(s.bestCombo, s.combo);
        let gain: number, pts: number;
        if (e <= c.perfectMs) {
          gain = c.perfectGain;
          pts = c.perfectPts;
          s.perfect += 1;
        } else if (e <= c.goodMs) {
          gain = c.goodGain;
          pts = c.goodPts;
          s.good += 1;
        } else {
          gain = c.okGain;
          pts = c.okPts;
          s.ok += 1;
        }
        gain += Math.min(idiv(s.combo, c.comboStep), c.maxBonus);
        if (a.input === 1 && s.stamina >= c.powerCost) {
          s.stamina -= c.powerCost;
          s.powers += 1;
          gain = idiv(gain * c.powerPct, 100);
          s.score += pts * c.powerMult;
        } else {
          s.stamina = Math.min(c.maxStamina, s.stamina + c.regen);
          s.score += pts;
        }
        s.dist += gain;
      }
    } else throw new IllegalAction(this.id, a);
    if (missed) {
      s.misses += 1;
      s.combo = 0;
      s.dist += c.missGain;
    }
    const r = new Prng(s.rng);
    const base = c.npcBase[c.level - 1]!;
    for (let k = 0; k < s.npc.length; k++) s.npc[k]! += base + c.npcSkill[k]! + r.nextInt(c.npcJitter + 1);
    s.rng = r.state;
    s.next += 1;
    if (s.dist >= c.course || s.npc.some((d) => d >= c.course) || s.next === c.maxStrokes) s.over = true;
    return s;
  }

  aiAction(_s: DragonboatState, _level: number, _ai: Prng): DragonboatAction {
    throw new Error('dragonboat: no opponent on turn');
  }

  result(s: DragonboatState): DragonboatResult | null {
    if (!s.over) return null;
    const place = placeOf(s);
    const stars = place <= 3 ? 4 - place : 0;
    return { winner: place === 1 ? 'player' : 'ai', stars, score: s.score, place, dist: s.dist, bestCombo: s.bestCombo, misses: s.misses };
  }
}
