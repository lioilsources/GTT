import { Prng } from '../../rules/prng';
import type { TuningMinigamesTawla } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/tawla.md, version 1: Egyptian tawla 31 (wahed w talateen), one game. */
export interface TawlaConfig {
  maxTurns: number;
  aiErrorPct: number[];
  /** Best positions of a turn checked against every answering roll (0 = none). */
  aiReplies: number[];
  /** Worth of a pip, a point in the rival's way, a block of two or more such points, a stacked man. */
  aiWeights: number[];
  /** Rival men still on the board for 3 and 2 stars. */
  starMen: number[];
}

export interface TawlaState {
  /** Per side 24 counts: index k = the man is k + 1 pips from bearing off. */
  men: number[][];
  off: number[];
  turn: number;
  /** The roll of this turn and the dice still to play. */
  dice: number[];
  left: number[];
  /** The opening throw (player, opponent); the higher one starts. */
  opening: number[];
  turns: number;
  winner: string;
  byPips: boolean;
  over: boolean;
  rng: number;
}

export type TawlaAction =
  | { by: 'player' | 'ai'; op: 'move'; from: number; die: number }
  | { by: 'player' | 'ai'; op: 'pass' }
  | { by: 'timeout' };

export interface TawlaResult extends RulesResult {
  /** Rival men still on the board when the player won (the café count). */
  men: number;
  byPips: boolean;
  turns: number;
}

export function tawlaConfig(t: TuningMinigamesTawla): TawlaConfig {
  return {
    maxTurns: t.maxTurns, aiErrorPct: [...t.aiErrorPct], aiReplies: [...t.aiReplies], aiWeights: [...t.aiWeights], starMen: [...t.starMen],
  };
}

export const MEN = 15;
/** Every man starts on the point farthest from home. */
export const START_K = 23;
/** One flat position: side · 24 + k. */
export type Pos = number[];
const at = (side: number, k: number): number => side * 24 + k;
/** Point `k` of one side is point `(k + 12) % 24` of the other: both go round the same way. */
export const across = (k: number): number => (k + 12) % 24;

const flat = (s: TawlaState): Pos => [...s.men[0]!, ...s.men[1]!];
const byOf = (side: number): 'player' | 'ai' => (side === 0 ? 'player' : 'ai');

export function pips(men: readonly number[]): number {
  let n = 0;
  for (let k = 0; k < 24; k++) n += men[k]! * (k + 1);
  return n;
}

/** Highest index with a man, −1 when all are off. */
function rear(p: Pos, side: number): number {
  for (let k = 23; k >= 0; k--) if (p[at(side, k)]! > 0) return k;
  return -1;
}

/** Whether `side` holds six points in a row (in the rival's count) with a rival man still behind them. */
function walls(p: Pos, side: number): boolean {
  const foe = 1 - side;
  let run = 0;
  let behind = -1;
  for (let q = 23; q >= 0; q--) if (p[at(foe, q)]! > 0) {
    behind = q;
    break;
  }
  for (let q = 0; q < 24; q++) {
    run = p[at(side, across(q))]! > 0 ? run + 1 : 0;
    if (run >= 6 && behind > q) return true;
  }
  return false;
}

/** Whether a man of `side` may go from `from` with `die` (rules of one step, without the "use both dice" rule). */
export function canStep(p: Pos, side: number, from: number, die: number, back = rear(p, side)): boolean {
  if (p[at(side, from)]! === 0) return false;
  // Until the first man has passed the rival's start, no second man leaves the own start.
  if (from === START_K && p[at(side, START_K)]! < MEN) {
    let gone = false;
    for (let k = 0; k <= 10 && !gone; k++) gone = p[at(side, k)]! > 0;
    if (!gone) return false;
  }
  const to = from - die;
  if (to >= 0) {
    if (p[at(1 - side, across(to))]! > 0) return false;
    const n = p.slice();
    n[at(side, from)]! -= 1;
    n[at(side, to)]! += 1;
    return !walls(n, side);
  }
  return back < 6 && (to === -1 || from === back);
}

/** Men of `side` borne off (a position does not store them, they are what is missing). */
function offOf(p: Pos, side: number): number {
  let n = MEN;
  for (let k = 0; k < 24; k++) n -= p[at(side, k)]!;
  return n;
}

/** The position after one step. */
export function step(p: Pos, side: number, from: number, die: number): Pos {
  const n = p.slice();
  n[at(side, from)]! -= 1;
  const to = from - die;
  if (to >= 0) n[at(side, to)]! += 1;
  return n;
}

interface Step {
  from: number;
  die: number;
}

/** Steps in canonical order: from the rear man forwards, the higher die first. */
function steps(p: Pos, side: number, left: readonly number[]): Step[] {
  const back = rear(p, side);
  const dice = left.length > 1 && left[0] !== left[1] ? [Math.max(left[0]!, left[1]!), Math.min(left[0]!, left[1]!)] : left.slice(0, 1);
  const out: Step[] = [];
  for (let from = back; from >= 0; from--) {
    for (const die of dice) if (canStep(p, side, from, die, back)) out.push({ from, die });
  }
  return out;
}

const without = (left: readonly number[], die: number): number[] => {
  const i = left.indexOf(die);
  return left.filter((_, j) => j !== i);
};

/** How many of the dice in `left` can be played at most. */
function most(p: Pos, side: number, left: readonly number[]): number {
  let best = 0;
  if (!left.length) return 0;
  for (const s of steps(p, side, left)) {
    best = Math.max(best, 1 + most(step(p, side, s.from, s.die), side, without(left, s.die)));
    if (best === left.length) break;
  }
  return best;
}

/** Steps allowed now: the turn must use as many dice as possible, and the higher one when only one can be. */
export function legalSteps(p: Pos, side: number, left: readonly number[]): Step[] {
  const all = steps(p, side, left);
  if (left.length < 2) return all;
  const max = most(p, side, left);
  const ok = all.filter((s) => 1 + most(step(p, side, s.from, s.die), side, without(left, s.die)) === max);
  const high = Math.max(...left);
  return max === 1 && ok.some((s) => s.die === high) ? ok.filter((s) => s.die === high) : ok;
}

interface Turn {
  p: Pos;
  first: Step | null;
}

/** Every position the rest of the turn can end in (longest turns only), with the first step that leads there. */
export function turnsOf(p: Pos, side: number, left: readonly number[]): Turn[] {
  let best = 0;
  let out: Turn[] = [{ p, first: null }];
  const seen = new Set<string>();
  const go = (q: Pos, rest: readonly number[], first: Step | null, used: number): void => {
    const key = `${rest.length}${String.fromCharCode(...q)}${rest.length === 1 ? rest[0] : ''}`;
    if (seen.has(key)) return;
    seen.add(key);
    const next = rest.length ? steps(q, side, rest) : [];
    if (!next.length) {
      if (used > best) {
        best = used;
        out = [];
      }
      if (used === best && used > 0) out.push({ p: q, first });
      return;
    }
    for (const s of next) go(step(q, side, s.from, s.die), without(rest, s.die), first ?? s, used + 1);
  };
  go(p, left, null, 0);
  return out;
}

const WIN = 100000;

export class TawlaRules implements Rules<TawlaState, TawlaAction, TawlaResult, TawlaConfig> {
  readonly id = 'tawla';
  readonly specVersion = 1;
  private cfg: TawlaConfig | null = null;

  private get c(): TawlaConfig {
    if (!this.cfg) throw new Error('tawla: init first');
    return this.cfg;
  }

  init(config: TawlaConfig, seed: number): TawlaState {
    this.cfg = config;
    const r = new Prng(seed);
    let a: number, b: number;
    do {
      a = 1 + r.nextInt(6);
      b = 1 + r.nextInt(6);
    } while (a === b);
    const start = Array<number>(24).fill(0);
    start[START_K] = MEN;
    return this.roll({
      men: [[...start], [...start]], off: [0, 0], turn: a > b ? 0 : 1, dice: [], left: [], opening: [a, b], turns: 0, winner: '',
      byPips: false, over: false, rng: r.state,
    });
  }

  /** Throws the dice for the side on turn; a double is played four times. */
  private roll(s: TawlaState): TawlaState {
    const r = new Prng(s.rng);
    const a = 1 + r.nextInt(6);
    const b = 1 + r.nextInt(6);
    return { ...s, dice: [a, b], left: a === b ? [a, a, a, a] : [a, b], turns: s.turns + 1, rng: r.state };
  }

  legalActions(s: TawlaState): TawlaAction[] {
    if (s.over) return [];
    const by = byOf(s.turn);
    const list = legalSteps(flat(s), s.turn, s.left);
    return list.length ? list.map(({ from, die }) => ({ by, op: 'move' as const, from, die })) : [{ by, op: 'pass' }];
  }

  apply(s: TawlaState, a: TawlaAction): TawlaState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return this.count(s);
    const legal = this.legalActions(s);
    if (!legal.some((l) => same(l, a))) throw new IllegalAction(this.id, a);
    const me = s.turn;
    if (a.op === 'pass') return this.next(s);
    const p = step(flat(s), me, a.from, a.die);
    const off = s.off.map((x, i) => x + (i === me && a.from < a.die ? 1 : 0));
    const n: TawlaState = { ...s, men: [p.slice(0, 24), p.slice(24)], off, left: without(s.left, a.die) };
    if (off[me] === MEN) return { ...n, over: true, winner: byOf(me) };
    // Dice that cannot be played any more end the turn by themselves.
    return n.left.length && legalSteps(p, me, n.left).length ? n : this.next(n);
  }

  private next(s: TawlaState): TawlaState {
    if (s.turns >= this.c.maxTurns) return this.count({ ...s, left: [] });
    return this.roll({ ...s, turn: 1 - s.turn });
  }

  /** The end without a winner on the board: fewer pips to go wins. */
  private count(s: TawlaState): TawlaState {
    const d = pips(s.men[0]!) - pips(s.men[1]!);
    return { ...s, over: true, byPips: true, winner: d < 0 ? 'player' : d > 0 ? 'ai' : 'draw' };
  }

  /** Points of `side` in the rival's way, blocks of them, stacks. */
  private shape(p: Pos, side: number): number {
    const [, way, block, stack] = this.c.aiWeights as number[];
    const foe = 1 - side;
    let behind = -1;
    for (let q = 23; q >= 0; q--) if (p[at(foe, q)]! > 0) {
      behind = q;
      break;
    }
    let v = 0;
    let run = 0;
    for (let q = 0; q < 24; q++) {
      const k = across(q);
      const n = p[at(side, k)]!;
      if (n > 0 && q < behind) {
        v += way!;
        run++;
        if (run > 1) v += block!;
      } else run = 0;
      if (k !== START_K && n > 4) v -= stack! * (n - 4);
    }
    return v;
  }

  /** Worth of a position for `side` after its turn (the rival rolls next). */
  evaluate(p: Pos, side: number): number {
    const foe = 1 - side;
    if (rear(p, side) < 0) return WIN + (MEN - offOf(p, foe)) * 1000;
    const race = (pips(p.slice(at(foe, 0), at(foe, 24))) - pips(p.slice(at(side, 0), at(side, 24)))) * this.c.aiWeights[0]!;
    return race + this.shape(p, side) - this.shape(p, foe);
  }

  /** The rest of the turn that ends best, as its first step. */
  choose(s: TawlaState, level: number, ai: Prng): TawlaAction {
    const me = s.turn;
    const by = byOf(me);
    const p = flat(s);
    const legal = legalSteps(p, me, s.left);
    const err = ai.nextInt(100) < this.c.aiErrorPct[level - 1]!;
    if (!legal.length) return { by, op: 'pass' };
    if (err) return { by, op: 'move', ...legal[ai.nextInt(legal.length)]! };
    if (legal.length === 1) return { by, op: 'move', ...legal[0]! };
    const turns = turnsOf(p, me, s.left).filter((t) => legal.some((l) => l.from === t.first!.from && l.die === t.first!.die));
    const value = turns.map((t) => this.evaluate(t.p, me));
    const order = turns.map((_, i) => i).sort((x, y) => value[y]! - value[x]! || x - y);
    const top = order.slice(0, this.c.aiReplies[level - 1]!);
    let best = order[0]!;
    if (top.length > 1 && value[best]! < WIN) {
      let min = 0;
      top.forEach((i, n) => {
        const v = this.answers(turns[i]!.p, 1 - me);
        if (n === 0 || v < min) {
          min = v;
          best = i;
        }
      });
    }
    return { by, op: 'move', ...turns[best]!.first! };
  }

  /** Sum over all 36 rolls of the best position `side` can reach from `p`. */
  private answers(p: Pos, side: number): number {
    let sum = 0;
    for (let a = 1; a <= 6; a++) {
      for (let b = 1; b <= a; b++) {
        let top = -3 * WIN;
        for (const t of turnsOf(p, side, a === b ? [a, a, a, a] : [a, b])) top = Math.max(top, this.evaluate(t.p, side));
        sum += top * (a === b ? 1 : 2);
      }
    }
    return sum;
  }

  aiAction(s: TawlaState, level: number, ai: Prng): TawlaAction {
    if (s.over) throw new IllegalAction(this.id, { by: 'ai' });
    return this.choose(s, level, ai);
  }

  result(s: TawlaState): TawlaResult | null {
    if (!s.over) return null;
    const winner = s.winner as 'player' | 'ai' | 'draw';
    const men = winner === 'player' ? MEN - s.off[1]! : 0;
    const m = this.c.starMen;
    return {
      winner, stars: winner !== 'player' ? 0 : s.byPips ? 1 : men >= m[0]! ? 3 : men >= m[1]! ? 2 : 1,
      score: men, men, byPips: s.byPips, turns: s.turns,
    };
  }
}

function same(x: TawlaAction, y: TawlaAction): boolean {
  if (x.by !== y.by || !('op' in x) || !('op' in y) || x.op !== y.op) return false;
  return x.op !== 'move' || y.op !== 'move' || (x.from === y.from && x.die === y.die);
}
