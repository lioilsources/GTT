import { Prng } from '../../rules/prng';
import type { TuningMinigamesCongklak } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/congklak.md, version 1. */
export interface CongklakConfig {
  shells: number;
  /** Most moves of one turn (a move into the own store gives another), and of the very first turn. */
  turnMoves: number;
  firstMoves: number;
  aiDepth: number[];
  aiErrorPct: number[];
  aiNodes: number;
  starMargins: number[];
}

/** How the last move went: hole, laps (pick-ups), how it ended and the shells captured. */
export interface CongklakMove {
  by: number;
  hole: number;
  laps: number;
  end: string;
  taken: number;
}

export interface CongklakState {
  /** Per side 7 holes; index k = the hole is k + 1 steps from the own store. */
  holes: number[][];
  store: number[];
  turn: number;
  /** Moves left in this turn, this one included. */
  left: number;
  plies: number;
  move: CongklakMove;
  over: boolean;
  rng: number;
}

export type CongklakAction = { by: 'player' | 'ai'; hole: number } | { by: 'timeout' };

export interface CongklakResult extends RulesResult {
  stores: number[];
}

export function congklakConfig(t: TuningMinigamesCongklak): CongklakConfig {
  return {
    shells: t.shells, turnMoves: t.turnMoves, firstMoves: t.firstMoves, aiDepth: [...t.aiDepth], aiErrorPct: [...t.aiErrorPct], aiNodes: t.aiNodes, starMargins: [...t.starMargins],
  };
}

export const HOLES = 7;
/** Flat board: side · 8 + k, k = 7 is the store of the side. */
export type Board = number[];
const STORE = 7;
export const cell = (side: number, k: number): number => side * 8 + k;
const boardOf = (s: CongklakState): Board => [...s.holes[0]!, s.store[0]!, ...s.holes[1]!, s.store[1]!];
const byOf = (side: number): 'player' | 'ai' => (side === 0 ? 'player' : 'ai');

/** The cell after `c` when `side` sows: own holes 6 … 0, own store, rival holes 6 … 0, own hole 6. */
function after(c: number, side: number): number {
  const k = c % 8;
  const owner = c >= 8 ? 1 : 0;
  if (k === STORE) return cell(1 - side, 6);
  if (k > 0) return c - 1;
  return owner === side ? cell(side, STORE) : cell(side, 6);
}

/**
 * Sows hole `k` of `side` on `b` in place, lap after lap. `seen` (UI) is called after every shell
 * with the cell and the shells still in the hand, and after every pick-up with the emptied cell.
 */
export function sow(b: Board, side: number, k: number, seen?: (cell: number, hand: number) => void): Omit<CongklakMove, 'by' | 'hole'> {
  let c = cell(side, k);
  let hand = b[c]!;
  let laps = 1;
  b[c] = 0;
  seen?.(c, hand);
  for (;;) {
    while (hand > 0) {
      c = after(c, side);
      b[c]! += 1;
      hand--;
      seen?.(c, hand);
    }
    if (c % 8 === STORE) return { laps, end: 'store', taken: 0 };
    if (b[c]! > 1) {
      hand = b[c]!;
      b[c] = 0;
      laps++;
      seen?.(c, hand);
      continue;
    }
    const foe = cell(1 - side, 6 - (c % 8));
    if (c >= 8 !== (side === 1) || b[foe] === 0) return { laps, end: 'empty', taken: 0 };
    const taken = b[foe]! + 1;
    b[foe] = 0;
    b[c] = 0;
    b[cell(side, STORE)]! += taken;
    return { laps, end: 'take', taken };
  }
}

const empty = (b: Board, side: number): boolean => {
  for (let k = 0; k < HOLES; k++) if (b[cell(side, k)]! > 0) return false;
  return true;
};

/** The side on turn has nothing to sow: shells left in the holes go to the store of their side. */
function sweep(b: Board): void {
  for (const side of [0, 1]) {
    for (let k = 0; k < HOLES; k++) {
      b[cell(side, STORE)]! += b[cell(side, k)]!;
      b[cell(side, k)] = 0;
    }
  }
}

const INF = 1 << 30;

export class CongklakRules implements Rules<CongklakState, CongklakAction, CongklakResult, CongklakConfig> {
  readonly id = 'congklak';
  readonly specVersion = 1;
  private cfg: CongklakConfig | null = null;
  private nodes = 0;

  private get c(): CongklakConfig {
    if (!this.cfg) throw new Error('congklak: init first');
    return this.cfg;
  }

  init(config: CongklakConfig, seed: number): CongklakState {
    this.cfg = config;
    const r = new Prng(seed);
    const turn = r.nextInt(2);
    const row = (): number[] => Array<number>(HOLES).fill(config.shells);
    return {
      holes: [row(), row()], store: [0, 0], turn, left: config.firstMoves, plies: 0, move: { by: -1, hole: -1, laps: 0, end: '', taken: 0 }, over: false, rng: r.state,
    };
  }

  legalActions(s: CongklakState): CongklakAction[] {
    if (s.over) return [];
    const by = byOf(s.turn);
    return s.holes[s.turn]!.flatMap((n, hole) => (n > 0 ? [{ by, hole }] : []));
  }

  apply(s: CongklakState, a: CongklakAction): CongklakState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true };
    const me = s.turn;
    if (a.by !== byOf(me) || !Number.isInteger(a.hole) || !((s.holes[me]![a.hole] ?? 0) > 0)) throw new IllegalAction(this.id, a);
    const b = boardOf(s);
    const m = sow(b, me, a.hole);
    const again = m.end === 'store' && s.left > 1;
    const turn = again ? me : 1 - me;
    const over = empty(b, turn);
    if (over) sweep(b);
    return {
      ...s, holes: [b.slice(0, 7), b.slice(8, 15)], store: [b[7]!, b[15]!], turn, left: again ? s.left - 1 : this.c.turnMoves,
      plies: s.plies + 1, move: { by: me, hole: a.hole, ...m }, over,
    };
  }

  /** Negamax over moves: after a move into the own store the same side may go on. */
  private search(b: Board, side: number, left: number, depth: number, alpha: number, beta: number): number {
    this.nodes++;
    const diff = b[cell(side, STORE)]! - b[cell(1 - side, STORE)]!;
    if (empty(b, side)) {
      let rest = 0;
      for (let k = 0; k < HOLES; k++) rest += b[cell(1 - side, k)]!;
      return diff - rest;
    }
    if (depth === 0 || this.nodes > this.c.aiNodes) return diff;
    let best = -INF;
    for (let k = 0; k < HOLES; k++) {
      if (b[cell(side, k)] === 0) continue;
      const n = b.slice();
      const again = sow(n, side, k).end === 'store' && left > 1;
      const v = again ? this.search(n, side, left - 1, depth - 1, alpha, beta)
        : -this.search(n, 1 - side, this.c.turnMoves, depth - 1, -beta, -alpha);
      if (v > best) best = v;
      if (v > alpha) alpha = v;
      if (alpha >= beta) break;
    }
    return best;
  }

  choose(s: CongklakState, level: number, ai: Prng): CongklakAction {
    const me = s.turn;
    const by = byOf(me);
    const legal = s.holes[me]!.flatMap((n, k) => (n > 0 ? [k] : []));
    if (ai.nextInt(100) < this.c.aiErrorPct[level - 1]!) return { by, hole: legal[ai.nextInt(legal.length)]! };
    this.nodes = 0;
    const depth = this.c.aiDepth[level - 1]!;
    let alpha = -INF;
    let best = legal[0]!;
    for (const k of legal) {
      const n = boardOf(s);
      const again = sow(n, me, k).end === 'store' && s.left > 1;
      const v = again ? this.search(n, me, s.left - 1, depth - 1, alpha, INF)
        : -this.search(n, 1 - me, this.c.turnMoves, depth - 1, -INF, -alpha);
      if (v > alpha) {
        alpha = v;
        best = k;
      }
    }
    return { by, hole: best };
  }

  aiAction(s: CongklakState, level: number, ai: Prng): CongklakAction {
    if (s.over) throw new IllegalAction(this.id, { by: 'ai' });
    return this.choose(s, level, ai);
  }

  result(s: CongklakState): CongklakResult | null {
    if (!s.over) return null;
    const d = s.store[0]! - s.store[1]!;
    const m = this.c.starMargins;
    return {
      winner: d > 0 ? 'player' : d === 0 ? 'draw' : 'ai',
      stars: d <= 0 ? 0 : d >= m[0]! ? 3 : d >= m[1]! ? 2 : 1,
      score: s.store[0]!, stores: [...s.store],
    };
  }
}
