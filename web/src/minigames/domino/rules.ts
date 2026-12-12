import { Prng } from '../../rules/prng';
import type { TuningMinigamesDomino } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/domino.md, version 1. */
export interface DominoConfig {
  hand: number;
  target: number;
  maxDeals: number;
  aiErrorPct: number[];
  partnerErrorPct: number;
  starMargins: number[];
}

/** How the last deal ended; `pips` = what each seat still held, `team` −1 = nobody scored. */
export interface DominoLast {
  how: string;
  seat: number;
  team: number;
  points: number;
  pips: number[];
}

export interface DominoState {
  hands: number[][];
  /** The played tiles from left to right, each turned as it lies: [left half, right half]. */
  line: number[][];
  /** Index in `line` of the first tile of the deal. */
  first: number;
  turn: number;
  starter: number;
  deal: number;
  /** Seats whose last turn was a pass. */
  passed: boolean[];
  /** Numbers a seat is known not to hold (it passed on them), ascending. */
  voids: number[][];
  scores: number[];
  phase: string;
  last: DominoLast;
  over: boolean;
  rng: number;
}

export type DominoAction =
  | { by: 'player' | 'ai'; op: 'play'; tile: number; side: 'l' | 'r' }
  | { by: 'player' | 'ai'; op: 'pass' }
  | { by: 'player'; op: 'next' }
  | { by: 'timeout' };

export interface DominoResult extends RulesResult {
  scores: number[];
}

export function dominoConfig(t: TuningMinigamesDomino): DominoConfig {
  return {
    hand: t.hand, target: t.target, maxDeals: t.maxDeals, aiErrorPct: [...t.aiErrorPct],
    partnerErrorPct: t.partnerErrorPct, starMargins: [...t.starMargins],
  };
}

/** The double-nine set: tile id → [low, high], ordered 0-0, 0-1 … 0-9, 1-1 … 9-9. */
export const TILES: ReadonlyArray<readonly [number, number]> = Array.from({ length: 10 }, (_, a) =>
  Array.from({ length: 10 - a }, (_, i) => [a, a + i] as const)).flat();

export const pipsOf = (t: number): number => TILES[t]![0] + TILES[t]![1];
export const isDouble = (t: number): boolean => TILES[t]![0] === TILES[t]![1];
export const has = (t: number, n: number): boolean => TILES[t]![0] === n || TILES[t]![1] === n;
/** The other half of a tile that holds `n`. */
const other = (t: number, n: number): number => (TILES[t]![0] === n ? TILES[t]![1] : TILES[t]![0]);
export const handPips = (h: readonly number[]): number => h.reduce((a, t) => a + pipsOf(t), 0);

const byOf = (seat: number): 'player' | 'ai' => (seat === 0 ? 'player' : 'ai');

export class DominoRules implements Rules<DominoState, DominoAction, DominoResult, DominoConfig> {
  readonly id = 'domino';
  readonly specVersion = 1;
  private cfg: DominoConfig | null = null;

  private get c(): DominoConfig {
    if (!this.cfg) throw new Error('domino: init first');
    return this.cfg;
  }

  init(config: DominoConfig, seed: number): DominoState {
    this.cfg = config;
    const r = new Prng(seed);
    const starter = r.nextInt(4);
    return this.newDeal({
      hands: [], line: [], first: 0, turn: 0, starter, deal: 1, passed: [], voids: [], scores: [0, 0], phase: 'play',
      last: { how: '', seat: -1, team: -1, points: 0, pips: [0, 0, 0, 0] }, over: false, rng: r.state,
    });
  }

  private newDeal(s: DominoState): DominoState {
    const r = new Prng(s.rng);
    const deck = r.shuffle(TILES.map((_, i) => i));
    const n = this.c.hand;
    const hands = [0, 1, 2, 3].map((i) => deck.slice(i * n, (i + 1) * n).sort((a, b) => a - b));
    return {
      ...s, hands, line: [], first: 0, turn: s.starter, passed: [false, false, false, false],
      voids: [[], [], [], []], phase: 'play', rng: r.state,
    };
  }

  /** The two open numbers [left, right], or [] on an empty table. */
  ends(s: DominoState): number[] {
    return s.line.length ? [s.line[0]![0]!, s.line[s.line.length - 1]![1]!] : [];
  }

  /** Who decides now: the seat on turn; the score sheet waits for the player. */
  actor(s: DominoState): number {
    return s.phase === 'score' ? 0 : s.turn;
  }

  private plays(s: DominoState, seat: number): Array<{ tile: number; side: 'l' | 'r' }> {
    const e = this.ends(s);
    const out: Array<{ tile: number; side: 'l' | 'r' }> = [];
    for (const tile of s.hands[seat]!) {
      if (!e.length) out.push({ tile, side: 'r' });
      else {
        if (has(tile, e[0]!)) out.push({ tile, side: 'l' });
        if (e[1] !== e[0] && has(tile, e[1]!)) out.push({ tile, side: 'r' });
      }
    }
    return out;
  }

  legalActions(s: DominoState): DominoAction[] {
    if (s.over) return [];
    if (s.phase === 'score') return [{ by: 'player', op: 'next' }];
    const by = byOf(s.turn);
    const p = this.plays(s, s.turn);
    return p.length ? p.map((x) => ({ by, op: 'play' as const, ...x })) : [{ by, op: 'pass' }];
  }

  apply(s: DominoState, a: DominoAction): DominoState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true };
    const legal = this.legalActions(s);
    if (a.by !== byOf(this.actor(s)) || !legal.some((l) => same(l, a))) throw new IllegalAction(this.id, a);
    if (a.op === 'next') {
      if (Math.max(...s.scores) >= this.c.target || s.deal >= this.c.maxDeals) return { ...s, over: true };
      return this.newDeal({ ...s, deal: s.deal + 1 });
    }
    const seat = s.turn;
    if (a.op === 'pass') {
      const e = this.ends(s);
      const known = new Set([...s.voids[seat]!, ...e]);
      return {
        ...s, turn: (seat + 1) % 4,
        passed: s.passed.map((v, i) => (i === seat ? true : v)),
        voids: s.voids.map((v, i) => (i === seat ? [...known].sort((x, y) => x - y) : v)),
      };
    }
    const e = this.ends(s);
    const line = !e.length
      ? [[...TILES[a.tile]!]]
      : a.side === 'l'
        ? [[other(a.tile, e[0]!), e[0]!], ...s.line]
        : [...s.line, [e[1]!, other(a.tile, e[1]!)]];
    const n: DominoState = {
      ...s, line, first: s.first + (a.side === 'l' ? 1 : 0),
      hands: s.hands.map((h, i) => (i === seat ? h.filter((t) => t !== a.tile) : h)),
      passed: s.passed.map((v, i) => (i === seat ? false : v)),
    };
    if (n.hands[seat]!.length === 0) return this.endDeal(n, 'out', seat);
    const [l, r] = this.ends(n) as [number, number];
    if (!n.hands.some((h) => h.some((t) => has(t, l) || has(t, r)))) return this.endDeal(n, 'block', -1);
    return { ...n, turn: (seat + 1) % 4 };
  }

  /** Going out wins; a blocked game goes to the pair of the lightest single hand. */
  private endDeal(s: DominoState, how: string, out: number): DominoState {
    const pips = s.hands.map(handPips);
    let seat = out;
    if (how === 'block') {
      const min = Math.min(...pips);
      const low = [0, 1, 2, 3].filter((i) => pips[i] === min);
      seat = low.every((i) => i % 2 === low[0]! % 2) ? low[0]! : -1;
    }
    const team = seat < 0 ? -1 : seat % 2;
    const points = team < 0 ? 0 : pips[1 - team]! + pips[3 - team]!;
    return {
      ...s, scores: s.scores.map((v, i) => v + (i === team ? points : 0)), phase: 'score',
      starter: seat < 0 ? s.starter : seat, last: { how, seat, team, points, pips },
    };
  }

  private value(s: DominoState, a: { tile: number; side: 'l' | 'r' }, smart: boolean): number {
    const pips = pipsOf(a.tile);
    if (!smart) return pips;
    const seat = s.turn;
    const rest = s.hands[seat]!.filter((t) => t !== a.tile);
    if (!rest.length) return 10000;
    const e = this.ends(s);
    const open = !e.length
      ? [...TILES[a.tile]!]
      : a.side === 'l' ? [other(a.tile, e[0]!), e[1]!] : [e[0]!, other(a.tile, e[1]!)];
    let v = pips + (isDouble(a.tile) ? 10 : 0) + 6 * rest.filter((t) => has(t, open[0]!) || has(t, open[1]!)).length;
    for (const n of new Set(open)) {
      if (s.voids[(seat + 1) % 4]!.includes(n)) v += 14;
      if (s.voids[(seat + 3) % 4]!.includes(n)) v += 7;
      if (s.voids[(seat + 2) % 4]!.includes(n)) v -= 14;
    }
    return v;
  }

  /** The move of the seat on turn: random with the seat's error chance, else the best valued one. */
  choose(s: DominoState, level: number, ai: Prng): DominoAction {
    const legal = this.legalActions(s);
    const partner = s.turn === 2;
    const err = partner ? this.c.partnerErrorPct : this.c.aiErrorPct[level - 1] ?? 0;
    if (ai.nextInt(100) < err) return legal[ai.nextInt(legal.length)]!;
    let best = legal[0]!;
    let bv = -Infinity;
    for (const a of legal) {
      if (!('op' in a) || a.op !== 'play') return a;
      const v = this.value(s, a, partner || level >= 3);
      if (v > bv) {
        best = a;
        bv = v;
      }
    }
    return best;
  }

  aiAction(s: DominoState, level: number, ai: Prng): DominoAction {
    if (s.over || this.actor(s) === 0) throw new IllegalAction(this.id, { by: 'ai' });
    return this.choose(s, level, ai);
  }

  result(s: DominoState): DominoResult | null {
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

function same(x: DominoAction, y: DominoAction): boolean {
  if (x.by !== y.by || !('op' in x) || !('op' in y) || x.op !== y.op) return false;
  return x.op !== 'play' || y.op !== 'play' || (x.tile === y.tile && x.side === y.side);
}
