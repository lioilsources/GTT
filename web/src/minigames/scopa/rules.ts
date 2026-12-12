import { Prng } from '../../rules/prng';
import type { TuningMinigamesScopa } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/scopa.md, version 1. */
export interface ScopaConfig {
  target: number;
  maxDeals: number;
  aiErrorPct: number[];
  aiSamples: number[];
  aiDepth: number[];
  /** Worth of a captured card, a coin, the settebello, one step of primiera, a scopa. */
  aiWeights: number[];
  starMargins: number[];
}

/** The last card played: who, which, what it took, and whether it swept the table. */
export interface ScopaMove {
  by: number;
  card: number;
  take: number[];
  scopa: boolean;
}

/** The last scoring: what both sides took (pairs), who has the settebello (−1 before the first one). */
export interface ScopaLast {
  cards: number[];
  coins: number[];
  settebello: number;
  prime: number[];
  scope: number[];
  gain: number[];
}

export interface ScopaState {
  hands: number[][];
  table: number[];
  deck: number[];
  taken: number[][];
  scope: number[];
  /** Who captured last in the deal (takes the rest of the table), −1 nobody yet. */
  taker: number;
  first: number;
  turn: number;
  move: ScopaMove;
  phase: string;
  scores: number[];
  deal: number;
  last: ScopaLast;
  over: boolean;
  rng: number;
}

export type ScopaAction =
  | { by: 'player' | 'ai'; op: 'play'; card: number; take: number[] }
  | { by: 'player'; op: 'next' }
  | { by: 'timeout' };

export interface ScopaResult extends RulesResult {
  scores: number[];
}

export function scopaConfig(t: TuningMinigamesScopa): ScopaConfig {
  return {
    target: t.target, maxDeals: t.maxDeals, aiErrorPct: [...t.aiErrorPct], aiSamples: [...t.aiSamples], aiDepth: [...t.aiDepth],
    aiWeights: [...t.aiWeights], starMargins: [...t.starMargins],
  };
}

/** Card 0–39: suit = c div 10 (swords, clubs, coins, cups), value = c mod 10 + 1 (8 knave, 9 knight, 10 king). */
export const suitOf = (c: number): number => Math.floor(c / 10);
export const valueOf = (c: number): number => (c % 10) + 1;
export const COINS = 2;
/** The seven of coins. */
export const SETTEBELLO = 26;
/** Primiera points by card value 1–10. */
const PRIME = [16, 12, 13, 14, 15, 18, 21, 10, 10, 10];
export const primeOf = (c: number): number => PRIME[c % 10]!;

/** The primiera of a pile: the best card of every suit added up, 0 without all four suits. */
export function primiera(cards: readonly number[]): number {
  const best = [0, 0, 0, 0];
  for (const c of cards) best[suitOf(c)] = Math.max(best[suitOf(c)]!, primeOf(c));
  return best.includes(0) ? 0 : best.reduce((a, b) => a + b, 0);
}

/**
 * What `card` may take from the table: single cards of its value when there are any, else every set of
 * cards adding up to it, in table order. Empty when it takes nothing.
 */
export function captures(table: readonly number[], card: number): number[][] {
  const v = valueOf(card);
  const same = table.filter((c) => valueOf(c) === v);
  if (same.length) return same.map((c) => [c]);
  const out: number[][] = [];
  const pick: number[] = [];
  const go = (i: number, left: number): void => {
    if (left === 0) {
      out.push([...pick]);
      return;
    }
    for (let j = i; j < table.length; j++) {
      const x = valueOf(table[j]!);
      if (x > left) continue;
      pick.push(table[j]!);
      go(j + 1, left - x);
      pick.pop();
    }
  };
  go(0, v);
  return out;
}

const byOf = (side: number): 'player' | 'ai' => (side === 0 ? 'player' : 'ai');
const asc = (a: number, b: number): number => a - b;
const NO_LAST: ScopaLast = { cards: [0, 0], coins: [0, 0], settebello: -1, prime: [0, 0], scope: [0, 0], gain: [0, 0] };

export class ScopaRules implements Rules<ScopaState, ScopaAction, ScopaResult, ScopaConfig> {
  readonly id = 'scopa';
  readonly specVersion = 1;
  private cfg: ScopaConfig | null = null;

  private get c(): ScopaConfig {
    if (!this.cfg) throw new Error('scopa: init first');
    return this.cfg;
  }

  init(config: ScopaConfig, seed: number): ScopaState {
    this.cfg = config;
    const r = new Prng(seed);
    const first = r.nextInt(2);
    return this.newDeal({
      hands: [], table: [], deck: [], taken: [], scope: [0, 0], taker: -1, first, turn: first,
      move: { by: -1, card: -1, take: [], scopa: false }, phase: 'play', scores: [0, 0], deal: 1, last: NO_LAST, over: false, rng: r.state,
    });
  }

  private newDeal(s: ScopaState): ScopaState {
    const r = new Prng(s.rng);
    let deck: number[];
    // Three or four kings on the table would make a scopa impossible: deal again.
    do deck = r.shuffle(Array.from({ length: 40 }, (_, i) => i));
    while (deck.slice(0, 4).filter((c) => valueOf(c) === 10).length > 2);
    return {
      ...s, table: deck.slice(0, 4), hands: [deck.slice(4, 7).sort(asc), deck.slice(7, 10).sort(asc)], deck: deck.slice(10),
      taken: [[], []], scope: [0, 0], taker: -1, turn: s.first, move: { by: -1, card: -1, take: [], scopa: false }, phase: 'play', rng: r.state,
    };
  }

  actor(s: ScopaState): number {
    return s.phase === 'score' ? 0 : s.turn;
  }

  legalActions(s: ScopaState): ScopaAction[] {
    if (s.over) return [];
    if (s.phase === 'score') return [{ by: 'player', op: 'next' }];
    const by = byOf(s.turn);
    return s.hands[s.turn]!.flatMap((card) => {
      const sets = captures(s.table, card);
      return (sets.length ? sets : [[]]).map((take) => ({ by, op: 'play' as const, card, take }));
    });
  }

  /** True when the points decide the game (checked at the end of a deal). */
  decided(s: ScopaState): boolean {
    const [a, b] = s.scores as [number, number];
    return (Math.max(a, b) >= this.c.target && a !== b) || s.deal >= this.c.maxDeals;
  }

  apply(s: ScopaState, a: ScopaAction): ScopaState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true };
    if (a.by !== byOf(this.actor(s)) || !this.legalActions(s).some((l) => same(l, a))) throw new IllegalAction(this.id, a);
    if (a.op === 'next') {
      if (this.decided(s)) return { ...s, over: true };
      return this.newDeal({ ...s, deal: s.deal + 1, first: 1 - s.first });
    }
    const me = s.turn;
    const took = a.take.length > 0;
    const hands = s.hands.map((h, i) => (i === me ? h.filter((c) => c !== a.card) : h));
    const end = !s.deck.length && !hands[0]!.length && !hands[1]!.length;
    const table = took ? s.table.filter((c) => !a.take.includes(c)) : [...s.table, a.card];
    const scopa = took && !table.length && !end;
    const n: ScopaState = {
      ...s, hands, table, taken: s.taken.map((t, i) => (i === me && took ? [...t, a.card, ...a.take] : t)),
      scope: s.scope.map((x, i) => x + (i === me && scopa ? 1 : 0)), taker: took ? me : s.taker,
      move: { by: me, card: a.card, take: [...a.take], scopa }, turn: 1 - me,
    };
    if (end) return this.score(n);
    if (!hands[0]!.length && !hands[1]!.length) {
      return { ...n, hands: [n.deck.slice(0, 3).sort(asc), n.deck.slice(3, 6).sort(asc)], deck: n.deck.slice(6) };
    }
    return n;
  }

  private score(s: ScopaState): ScopaState {
    const taken = s.taken.map((t, i) => (i === s.taker ? [...t, ...s.table] : t));
    const cards = taken.map((t) => t.length);
    const coins = taken.map((t) => t.filter((c) => suitOf(c) === COINS).length);
    const prime = taken.map(primiera);
    const settebello = taken.findIndex((t) => t.includes(SETTEBELLO));
    const more = (p: number[], i: number): number => (p[i]! > p[1 - i]! ? 1 : 0);
    const gain = [0, 1].map((i) => more(cards, i) + more(coins, i) + (settebello === i ? 1 : 0) + more(prime, i) + s.scope[i]!);
    return {
      ...s, table: [], taken, phase: 'score', scores: s.scores.map((v, i) => v + gain[i]!),
      last: { cards, coins, settebello, prime, scope: [...s.scope], gain },
    };
  }

  /** What a pile grows by when `cards` are captured, in the weights of the AI. */
  private worth(cards: readonly number[]): number {
    const [card, coin, seven, prime] = this.c.aiWeights as [number, number, number, number, number];
    let v = 0;
    for (const c of cards) {
      v += card + (suitOf(c) === COINS ? coin : 0) + (c === SETTEBELLO ? seven : 0) + Math.max(0, primeOf(c) - 14) * prime;
    }
    return v;
  }

  /** Gain of playing `card` for `take`: the captured worth and the scopa, or minus the worth of a card given away. */
  private gain(table: readonly number[], card: number, take: readonly number[], lastCard: boolean): number {
    if (!take.length) return -Math.floor(this.worth([card]) / 2);
    return this.worth([card]) + this.worth(take) + (take.length === table.length && !lastCard ? this.c.aiWeights[4]! : 0);
  }

  /** The greedy card of `hand`: the best gain, ties → the first in order. */
  private greedy(table: readonly number[], hand: readonly number[], lastCard: boolean): { card: number; take: number[]; gain: number } {
    let best: { card: number; take: number[]; gain: number } | null = null;
    for (const card of hand) {
      const sets = captures(table, card);
      for (const take of sets.length ? sets : [[]]) {
        const gain = this.gain(table, card, take, lastCard);
        if (!best || gain > best.gain) best = { card, take, gain };
      }
    }
    return best!;
  }

  /** The decision of the side on turn: every play followed by a few greedy plies against sampled hands. */
  choose(s: ScopaState, level: number, ai: Prng): ScopaAction {
    const me = s.turn;
    const legal = this.legalActions(s) as Array<{ by: 'player' | 'ai'; op: 'play'; card: number; take: number[] }>;
    if (ai.nextInt(100) < this.c.aiErrorPct[level - 1]!) return legal[ai.nextInt(legal.length)]!;
    if (legal.length === 1) return legal[0]!;
    const known = new Set([...s.hands[me]!, ...s.table, ...s.taken[0]!, ...s.taken[1]!]);
    const unseen = Array.from({ length: 40 }, (_, i) => i).filter((c) => !known.has(c));
    const k = s.hands[1 - me]!.length;
    const samples = s.deck.length ? this.c.aiSamples[level - 1]! : 1;
    const depth = this.c.aiDepth[level - 1]!;
    const sum = legal.map(() => 0);
    for (let n = 0; n < samples; n++) {
      for (let i = 0; i < k && s.deck.length; i++) {
        const j = i + ai.nextInt(unseen.length - i);
        const x = unseen[i]!;
        unseen[i] = unseen[j]!;
        unseen[j] = x;
      }
      legal.forEach((a, i) => {
        const hands = [0, 1].map((p) => (p === me ? s.hands[me]!.filter((c) => c !== a.card) : unseen.slice(0, k)));
        const final = (): boolean => !s.deck.length && !hands[0]!.length && !hands[1]!.length;
        let table = [...s.table];
        let v = this.gain(table, a.card, a.take, final());
        table = a.take.length ? table.filter((c) => !a.take.includes(c)) : [...table, a.card];
        let side = 1 - me;
        for (let d = 1; d < depth && hands[side]!.length; d++) {
          const last = !s.deck.length && hands[side]!.length === 1 && !hands[1 - side]!.length;
          const g = this.greedy(table, hands[side]!, last);
          v += side === me ? g.gain : -g.gain;
          hands[side] = hands[side]!.filter((c) => c !== g.card);
          table = g.take.length ? table.filter((c) => !g.take.includes(c)) : [...table, g.card];
          side = 1 - side;
        }
        sum[i]! += v;
      });
    }
    let b = 0;
    for (let i = 1; i < legal.length; i++) if (sum[i]! > sum[b]!) b = i;
    return legal[b]!;
  }

  aiAction(s: ScopaState, level: number, ai: Prng): ScopaAction {
    if (s.over || this.actor(s) === 0) throw new IllegalAction(this.id, { by: 'ai' });
    return this.choose(s, level, ai);
  }

  result(s: ScopaState): ScopaResult | null {
    if (!s.over) return null;
    const d = s.scores[0]! - s.scores[1]!;
    const m = this.c.starMargins;
    return {
      winner: d > 0 ? 'player' : d === 0 ? 'draw' : 'ai',
      stars: d <= 0 ? 0 : d >= m[0]! ? 3 : d >= m[1]! ? 2 : 1,
      score: s.scores[0]!, scores: [...s.scores],
    };
  }
}

function same(x: ScopaAction, y: ScopaAction): boolean {
  if (x.by !== y.by || !('op' in x) || !('op' in y) || x.op !== y.op) return false;
  if (x.op !== 'play' || y.op !== 'play') return true;
  return x.card === y.card && Array.isArray(y.take) && x.take.length === y.take.length && x.take.every((c, i) => c === y.take[i]);
}
