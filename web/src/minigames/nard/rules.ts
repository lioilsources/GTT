import { Prng } from '../../rules/prng';
import type { TuningMinigamesNard } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/nard.md, version 1. */
export interface NardConfig {
  maxTurns: number;
  aiErrorPct: number[];
  /** Best positions of a turn checked against every answering roll (0 = none). */
  aiReplies: number[];
  /** Worth of a pip, a blot in danger, a home point, a prime, an anchor, a stacked man, a man on the bar. */
  aiWeights: number[];
  starPips: number[];
}

export interface NardState {
  /** Per side 25 counts: index k = the man is k + 1 pips from bearing off, 24 = the bar. */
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

export type NardAction =
  | { by: 'player' | 'ai'; op: 'move'; from: number; die: number }
  | { by: 'player' | 'ai'; op: 'pass' }
  | { by: 'timeout' };

export interface NardResult extends RulesResult {
  mars: boolean;
  byPips: boolean;
  turns: number;
}

export function nardConfig(t: TuningMinigamesNard): NardConfig {
  return {
    maxTurns: t.maxTurns, aiErrorPct: [...t.aiErrorPct], aiReplies: [...t.aiReplies], aiWeights: [...t.aiWeights], starPips: [...t.starPips],
  };
}

export const BAR = 24;
export const MEN = 15;
/** One flat position: side · 25 + k. */
export type Pos = number[];
const at = (side: number, k: number): number => side * 25 + k;

export const START: readonly number[] = (() => {
  const m = Array<number>(25).fill(0);
  m[23] = 2;
  m[12] = 5;
  m[7] = 3;
  m[5] = 5;
  return m;
})();

const flat = (s: NardState): Pos => [...s.men[0]!, ...s.men[1]!];
const byOf = (side: number): 'player' | 'ai' => (side === 0 ? 'player' : 'ai');

export function pips(men: readonly number[]): number {
  let n = 0;
  for (let k = 0; k < 25; k++) n += men[k]! * (k + 1);
  return n;
}

/** Highest index with a man, −1 when all are off. */
function rear(p: Pos, side: number): number {
  for (let k = BAR; k >= 0; k--) if (p[at(side, k)]! > 0) return k;
  return -1;
}

/** Whether a man of `side` may go from `from` with `die` (rules of one step, without the "use both dice" rule). */
export function canStep(p: Pos, side: number, from: number, die: number, back = rear(p, side)): boolean {
  if (p[at(side, from)]! === 0 || (back === BAR && from !== BAR)) return false;
  const to = from - die;
  if (to >= 0) return p[at(1 - side, 23 - to)]! < 2;
  return back < 6 && (to === -1 || from === back);
}

/** The position after one step; a single rival man on the target goes to the bar. */
export function step(p: Pos, side: number, from: number, die: number): Pos {
  const n = p.slice();
  n[at(side, from)]! -= 1;
  const to = from - die;
  if (to >= 0) {
    n[at(side, to)]! += 1;
    const foe = at(1 - side, 23 - to);
    if (n[foe] === 1) {
      n[foe] = 0;
      n[at(1 - side, BAR)]! += 1;
    }
  }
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

/** Rolls out of 36 that hit a man at this distance on an open board (index = pips). */
const HITS = [0, 11, 12, 14, 15, 15, 17, 6, 6, 5, 3, 2, 3, 0, 0, 1, 1, 0, 1, 0, 1, 0, 0, 0, 1];
const WIN = 100000;

export class NardRules implements Rules<NardState, NardAction, NardResult, NardConfig> {
  readonly id = 'nard';
  readonly specVersion = 1;
  private cfg: NardConfig | null = null;

  private get c(): NardConfig {
    if (!this.cfg) throw new Error('nard: init first');
    return this.cfg;
  }

  init(config: NardConfig, seed: number): NardState {
    this.cfg = config;
    const r = new Prng(seed);
    let a: number, b: number;
    do {
      a = 1 + r.nextInt(6);
      b = 1 + r.nextInt(6);
    } while (a === b);
    return this.roll({
      men: [[...START], [...START]], off: [0, 0], turn: a > b ? 0 : 1, dice: [], left: [], opening: [a, b], turns: 0, winner: '',
      byPips: false, over: false, rng: r.state,
    });
  }

  /** Throws the dice for the side on turn; a double is played four times. */
  private roll(s: NardState): NardState {
    const r = new Prng(s.rng);
    const a = 1 + r.nextInt(6);
    const b = 1 + r.nextInt(6);
    return { ...s, dice: [a, b], left: a === b ? [a, a, a, a] : [a, b], turns: s.turns + 1, rng: r.state };
  }

  legalActions(s: NardState): NardAction[] {
    if (s.over) return [];
    const by = byOf(s.turn);
    const list = legalSteps(flat(s), s.turn, s.left);
    return list.length ? list.map(({ from, die }) => ({ by, op: 'move' as const, from, die })) : [{ by, op: 'pass' }];
  }

  apply(s: NardState, a: NardAction): NardState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return this.count(s);
    const legal = this.legalActions(s);
    if (!legal.some((l) => same(l, a))) throw new IllegalAction(this.id, a);
    const me = s.turn;
    if (a.op === 'pass') return this.next(s);
    const p = step(flat(s), me, a.from, a.die);
    const off = s.off.map((x, i) => x + (i === me && a.from < a.die ? 1 : 0));
    const n: NardState = { ...s, men: [p.slice(0, 25), p.slice(25)], off, left: without(s.left, a.die) };
    if (off[me] === MEN) return { ...n, over: true, winner: byOf(me) };
    // Dice that cannot be played any more end the turn by themselves.
    return n.left.length && legalSteps(p, me, n.left).length ? n : this.next(n);
  }

  private next(s: NardState): NardState {
    if (s.turns >= this.c.maxTurns) return this.count({ ...s, left: [] });
    return this.roll({ ...s, turn: 1 - s.turn });
  }

  /** The end without a winner on the board: fewer pips to go wins. */
  private count(s: NardState): NardState {
    const d = pips(s.men[0]!) - pips(s.men[1]!);
    return { ...s, over: true, byPips: true, winner: d < 0 ? 'player' : d > 0 ? 'ai' : 'draw' };
  }

  /** Points of `side` alone: made points, primes, anchors, stacks. */
  private shape(p: Pos, side: number): number {
    const [, , home, prime, anchor, stack] = this.c.aiWeights as number[];
    let v = 0;
    let run = 0;
    let made = 0;
    for (let k = 0; k < 24; k++) {
      const n = p[at(side, k)]!;
      if (n >= 2) {
        run++;
        if (k < 6) made++;
        if (k < 12 && run > 2) v += prime! * (run - 2);
        if (k === 18 || k === 19 || k === 20) v += anchor!;
      } else run = 0;
      if (n > 4) v -= stack! * (n - 4);
    }
    return v + made * home! + p[at(1 - side, BAR)]! * made * this.c.aiWeights[6]!;
  }

  /** How much the single men of `side` risk: hitting rolls × the pips a hit costs. */
  private danger(p: Pos, side: number): number {
    let v = 0;
    for (let k = 0; k < 24; k++) {
      if (p[at(side, k)] !== 1) continue;
      let shots = 0;
      for (let j = 24 - k; j < 25; j++) if (p[at(1 - side, j)]! > 0) shots += HITS[j + k - 23]!;
      v += Math.min(shots, 36) * (24 - k + 8);
    }
    return v;
  }

  /** Worth of a position for `side` after its turn (the rival rolls next). */
  evaluate(p: Pos, side: number): number {
    const foe = 1 - side;
    const a = rear(p, side);
    const b = rear(p, foe);
    const [pip, blot] = this.c.aiWeights as [number, number];
    if (a < 0) {
      let left = 0;
      for (let k = 0; k < 25; k++) left += p[at(foe, k)]!;
      return WIN + (left === MEN ? WIN : 0);
    }
    const race = (pips(p.slice(at(foe, 0), at(foe, 25))) - pips(p.slice(at(side, 0), at(side, 25)))) * pip;
    if (a + b < 23) {
      // No contact: pips, and men already off against wasted ones.
      let in0 = 0;
      for (let k = 0; k < 25; k++) in0 += p[at(foe, k)]! - p[at(side, k)]!;
      return race + in0 * pip * 2;
    }
    return race - Math.floor((this.danger(p, side) * blot) / 36) + Math.floor((this.danger(p, foe) * blot) / 144)
      + this.shape(p, side) - this.shape(p, foe);
  }

  /** The rest of the turn that ends best, as its first step. */
  choose(s: NardState, level: number, ai: Prng): NardAction {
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

  aiAction(s: NardState, level: number, ai: Prng): NardAction {
    if (s.over) throw new IllegalAction(this.id, { by: 'ai' });
    return this.choose(s, level, ai);
  }

  result(s: NardState): NardResult | null {
    if (!s.over) return null;
    const winner = s.winner as 'player' | 'ai' | 'draw';
    const mars = !s.byPips && winner !== 'draw' && s.off[winner === 'player' ? 1 : 0] === 0;
    const lead = pips(s.men[1]!) - pips(s.men[0]!);
    const m = this.c.starPips;
    return {
      winner, stars: winner !== 'player' ? 0 : s.byPips ? 1 : mars || lead >= m[0]! ? 3 : lead >= m[1]! ? 2 : 1,
      score: winner === 'player' ? lead * (mars ? 2 : 1) : 0, mars, byPips: s.byPips, turns: s.turns,
    };
  }
}

function same(x: NardAction, y: NardAction): boolean {
  if (x.by !== y.by || !('op' in x) || !('op' in y) || x.op !== y.op) return false;
  return x.op !== 'move' || y.op !== 'move' || (x.from === y.from && x.die === y.die);
}
