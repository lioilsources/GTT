import { Prng } from '../../rules/prng';
import type { TuningMinigamesYutnori } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/yutnori.md, version 1. */
export interface YutnoriConfig {
  pieces: number;
  flatPct: number;
  maxTurns: number;
  aiErrorPct: number[];
  /** Collected throws planned ahead. */
  aiDepth: number[];
  /** 1 = weigh the danger of being caught. */
  aiWary: number[];
  /** Worth of a step of the way, danger, a piece on a shortcut station, an extra throw. */
  aiWeights: number[];
  starLead: number[];
}

export interface YutnoriState {
  /** Per side the station of every piece: HOME, 0–28, DONE. */
  pieces: number[][];
  turn: number;
  phase: 'throw' | 'move';
  /** Collected throws not played yet, in the order thrown (−1 back-do, 1–5). */
  throws: number[];
  /** The last throw, 1 = flat side up; stick 0 is the marked one. */
  sticks: number[];
  lost: number;
  captured: number;
  turns: number;
  winner: string;
  byRace: boolean;
  over: boolean;
  rng: number;
}

export type YutnoriAction =
  | { by: 'player' | 'ai'; op: 'throw' }
  | { by: 'player' | 'ai'; op: 'move'; from: number; steps: number }
  | { by: 'timeout' };

export interface YutnoriResult extends RulesResult {
  byRace: boolean;
  turns: number;
}

export function yutnoriConfig(t: TuningMinigamesYutnori): YutnoriConfig {
  return {
    pieces: t.pieces, flatPct: t.flatPct, maxTurns: t.maxTurns, aiErrorPct: [...t.aiErrorPct], aiDepth: [...t.aiDepth],
    aiWary: [...t.aiWary], aiWeights: [...t.aiWeights], starLead: [...t.starLead],
  };
}

export const HOME = -1;
export const DONE = 29;
export const STATIONS = 29;
/** The start and goal corner. */
export const START = 0;
/** Stations where a stop turns the next move onto a shortcut. */
export const SHORTCUTS: readonly number[] = [5, 10, 22];

const OUTER: readonly number[] = [...Array.from({ length: 19 }, (_, i) => i + 1), 0, DONE];
const ROUTE_A: readonly number[] = [5, 20, 21, 22, 23, 24, 15, 16, 17, 18, 19, 0, DONE];
const ROUTE_B: readonly number[] = [10, 25, 26, 22, 27, 28, 0, DONE];
const ROUTE_C: readonly number[] = [22, 27, 28, 0, DONE];

/** Back-do: one station back on a fixed map. */
export const BACK: readonly number[] = [19, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 5, 20, 21, 22, 23, 10, 25, 22, 27];
/** Shortest way left to the goal (stations 0–28), HOME 12, DONE 0. */
export const REM: readonly number[] = [1, 11, 10, 9, 8, 7, 11, 10, 9, 8, 7, 10, 9, 8, 7, 6, 5, 4, 3, 2, 6, 5, 4, 8, 7, 6, 5, 3, 2];
export const rem = (pos: number): number => (pos === HOME ? 12 : pos === DONE ? 0 : REM[pos]!);

/** Board position of a station in units 0–100 (x right, y down), shared with the Flutter client. */
export function stationXY(k: number): [number, number] {
  if (k === 0) return [100, 100];
  if (k <= 5) return [100, 100 - 20 * k];
  if (k <= 10) return [100 - 20 * (k - 5), 0];
  if (k <= 15) return [0, 20 * (k - 10)];
  if (k <= 19) return [20 * (k - 15), 100];
  const d = 100 / 6;
  if (k <= 24) {
    const i = k - 19;
    return [100 - i * d, i * d];
  }
  const i = k <= 26 ? k - 24 : k - 23;
  return [i * d, i * d];
}

function routeOf(from: number): readonly number[] {
  if (from === 5 || from === 20 || from === 21 || from === 23 || from === 24) return ROUTE_A;
  if (from === 10 || from === 25 || from === 26 || from === 27 || from === 28) return ROUTE_B;
  if (from === 22) return ROUTE_C;
  return OUTER;
}

/** Where a move of `steps` from `from` ends (DONE past the goal). */
export function dest(from: number, steps: number): number {
  if (steps < 0) return BACK[from]!;
  const r = routeOf(from);
  const i = (from === HOME ? -1 : r.indexOf(from)) + steps;
  return i >= r.length ? DONE : r[i]!;
}

/** The value of a throw from its four sticks. */
export function throwValue(sticks: readonly number[]): number {
  const n = sticks.reduce((a, b) => a + b, 0);
  if (n === 0) return 5;
  if (n === 1) return sticks[0] === 1 ? -1 : 1;
  return n;
}

/** Probabilities of throws in units of 100⁴, index by value: [back-do, do, gae, geol, yut, mo]. */
export function throwOdds(flatPct: number): number[] {
  const f = flatPct, g = 100 - flatPct;
  return [f * g * g * g, 3 * f * g * g * g, 6 * f * f * g * g, 4 * f * f * f * g, f * f * f * f, g * g * g * g];
}
const VALUES: readonly number[] = [-1, 1, 2, 3, 4, 5];
const ODDS_ONE = 100_000_000;
const WIN = 100000;

export const byOf = (side: number): 'player' | 'ai' => (side === 0 ? 'player' : 'ai');
export const left = (pieces: readonly number[]): number => pieces.reduce((a, p) => a + rem(p), 0);

export class YutnoriRules implements Rules<YutnoriState, YutnoriAction, YutnoriResult, YutnoriConfig> {
  readonly id = 'yutnori';
  readonly specVersion = 1;
  private cfg: YutnoriConfig | null = null;

  private get c(): YutnoriConfig {
    if (!this.cfg) throw new Error('yutnori: init first');
    return this.cfg;
  }

  init(config: YutnoriConfig, seed: number): YutnoriState {
    this.cfg = config;
    const r = new Prng(seed);
    const turn = r.nextInt(2);
    const home = Array<number>(config.pieces).fill(HOME);
    return {
      pieces: [[...home], [...home]], turn, phase: 'throw', throws: [], sticks: [0, 0, 0, 0], lost: 0, captured: 0, turns: 1,
      winner: '', byRace: false, over: false, rng: r.state,
    };
  }

  /** Moves as [from, steps] in canonical order: values descending, HOME first, then stations ascending. */
  moves(s: YutnoriState): Array<[number, number]> {
    const mine = s.pieces[s.turn]!;
    const values = [...new Set(s.throws)].sort((a, b) => b - a);
    const out: Array<[number, number]> = [];
    for (const v of values) {
      if (v > 0 && mine.includes(HOME)) out.push([HOME, v]);
      for (let k = 0; k < STATIONS; k++) if (mine.includes(k)) out.push([k, v]);
    }
    return out;
  }

  legalActions(s: YutnoriState): YutnoriAction[] {
    if (s.over) return [];
    const by = byOf(s.turn);
    if (s.phase === 'throw') return [{ by, op: 'throw' }];
    return this.moves(s).map(([from, steps]) => ({ by, op: 'move' as const, from, steps }));
  }

  apply(s: YutnoriState, a: YutnoriAction): YutnoriState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return this.race({ ...s, lost: 0, captured: 0 });
    if (a.by !== byOf(s.turn)) throw new IllegalAction(this.id, a);
    if (a.op === 'throw') {
      if (s.phase !== 'throw') throw new IllegalAction(this.id, a);
      const r = new Prng(s.rng);
      const sticks = [0, 1, 2, 3].map(() => (r.nextInt(100) < this.c.flatPct ? 1 : 0));
      const v = throwValue(sticks);
      const n: YutnoriState = { ...s, sticks, throws: [...s.throws, v], lost: 0, captured: 0, rng: r.state };
      return v >= 4 ? n : this.settle({ ...n, phase: 'move' });
    }
    if (s.phase !== 'move' || !this.moves(s).some(([f, v]) => f === a.from && v === a.steps)) throw new IllegalAction(this.id, a);
    const me = s.turn;
    const to = dest(a.from, a.steps);
    const mine = s.pieces[me]!.slice();
    if (a.from === HOME) mine[mine.indexOf(HOME)] = to;
    else for (let i = 0; i < mine.length; i++) if (mine[i] === a.from) mine[i] = to;
    let foe = s.pieces[1 - me]!;
    let captured = 0;
    if (to !== DONE) {
      captured = foe.filter((p) => p === to).length;
      if (captured) foe = foe.map((p) => (p === to ? HOME : p));
    }
    const i = s.throws.indexOf(a.steps);
    const pieces = me === 0 ? [mine, foe] : [foe, mine];
    const n: YutnoriState = { ...s, pieces, throws: s.throws.filter((_, j) => j !== i), lost: 0, captured };
    if (mine.every((p) => p === DONE)) return { ...n, over: true, winner: byOf(me) };
    if (captured) return { ...n, phase: 'throw' };
    return this.settle(n);
  }

  /** Throws nothing can use are lost; with none left the other side is on turn. */
  private settle(s: YutnoriState): YutnoriState {
    let n = s;
    if (n.throws.length && !this.moves(n).length) n = { ...n, lost: n.throws.length, throws: [] };
    if (n.throws.length) return n;
    if (n.turns >= this.c.maxTurns) return this.race(n);
    return { ...n, turn: 1 - n.turn, phase: 'throw', throws: [], turns: n.turns + 1 };
  }

  /** The end without a winner on the board: the shorter way left wins. */
  private race(s: YutnoriState): YutnoriState {
    const d = left(s.pieces[0]!) - left(s.pieces[1]!);
    return { ...s, over: true, byRace: true, winner: d < 0 ? 'player' : d > 0 ? 'ai' : 'draw' };
  }

  /** Chance (units of 100⁴, at most 100⁴) that `side` lands on station `t` with its next throw. */
  threat(pieces: readonly number[], t: number): number {
    const odds = throwOdds(this.c.flatPct);
    const from = [...new Set(pieces.filter((p) => p !== DONE))];
    let sum = 0;
    for (const f of from) {
      for (let i = 0; i < VALUES.length; i++) {
        const v = VALUES[i]!;
        if (v < 0 && f === HOME) continue;
        if (dest(f, v) === t) sum += odds[i]!;
      }
    }
    return Math.min(sum, ODDS_ONE);
  }

  /** Worth of a state for `me`, the side that just moved. */
  evaluate(s: YutnoriState, me: number, level: number): number {
    if (s.over && s.winner === byOf(me)) return WIN;
    const [step, danger, shortcut, extra] = this.c.aiWeights as [number, number, number, number];
    const mine = s.pieces[me]!, foe = s.pieces[1 - me]!;
    let v = (left(foe) - left(mine)) * step;
    if (this.c.aiWary[level - 1]) {
      for (const t of new Set(mine)) {
        if (t === HOME || t === DONE) continue;
        const n = mine.filter((p) => p === t).length;
        v -= Math.floor((this.threat(foe, t) * n * (12 - REM[t]!) * danger) / ODDS_ONE);
      }
    }
    v += mine.filter((p) => SHORTCUTS.includes(p)).length * shortcut;
    if (!s.over && s.turn === me && s.phase === 'throw') v += extra;
    return v;
  }

  private plan(s: YutnoriState, me: number, depth: number, level: number): number {
    if (depth > 0 && !s.over && s.turn === me && s.phase === 'move') {
      let best = -Infinity;
      for (const a of this.legalActions(s)) best = Math.max(best, this.plan(this.apply(s, a), me, depth - 1, level));
      return best;
    }
    return this.evaluate(s, me, level);
  }

  aiAction(s: YutnoriState, level: number, ai: Prng): YutnoriAction {
    if (s.over) throw new IllegalAction(this.id, { by: 'ai' });
    const legal = this.legalActions(s);
    if (s.phase === 'throw') return legal[0]!;
    const l = level - 1;
    const err = ai.nextInt(100) < this.c.aiErrorPct[l]!;
    if (legal.length === 1) return legal[0]!;
    if (err) return legal[ai.nextInt(legal.length)]!;
    let best = 0;
    let top = -Infinity;
    legal.forEach((a, i) => {
      const v = this.plan(this.apply(s, a), s.turn, this.c.aiDepth[l]! - 1, level);
      if (v > top) {
        top = v;
        best = i;
      }
    });
    return legal[best]!;
  }

  result(s: YutnoriState): YutnoriResult | null {
    if (!s.over) return null;
    const winner = s.winner as 'player' | 'ai' | 'draw';
    const lead = left(s.pieces[1]!) - left(s.pieces[0]!);
    const m = this.c.starLead;
    return {
      winner, stars: winner !== 'player' ? 0 : s.byRace ? 1 : lead >= m[0]! ? 3 : lead >= m[1]! ? 2 : 1,
      score: winner === 'player' ? lead : 0, byRace: s.byRace, turns: s.turns,
    };
  }
}
