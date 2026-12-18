import { Prng } from '../../rules/prng';
import type { TuningMinigamesLoteria } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/loteria.md, version 1. */
export interface LoteriaConfig {
  rivals: number;
  rounds: number;
  aiMissPct: number[];
  starWins: number;
}

export interface LoteriaState {
  /** 16 cards per seat (0 the player, 1.. the NPCs), cell i = row i div 4, column i mod 4. */
  boards: number[][];
  /** Beans per seat as a bit mask of the cells. */
  marks: number[];
  /** The 54 cards in calling order; the caller's card is deck[called − 1]. */
  deck: number[];
  called: number;
  round: number;
  phase: string;
  wins: number[];
  /** Seat that won the round, −1 while it runs or when nobody did. */
  winner: number;
  /** Index of the winner's shape, else −1. */
  shape: number;
  beans: number;
  misses: number;
  fouls: number;
  over: boolean;
  rng: number;
}

export type LoteriaAction =
  | { by: 'player'; op: 'mark'; cell: number }
  | { by: 'player'; op: 'loteria' }
  | { by: 'ai'; op: 'call'; marks: boolean[] }
  | { by: 'player'; op: 'next' }
  | { by: 'timeout' };

export interface LoteriaResult extends RulesResult {
  wins: number[];
}

export const LOTERIA_CARDS = 54;
export const LOTERIA_CELLS = 16;

const mask = (cells: number[]): number => cells.reduce((m, c) => m | (1 << c), 0);

/** The 16 winning shapes in spec order: rows, columns, diagonals, corners, middle, corner squares. */
export const LOTERIA_SHAPES: readonly number[] = [
  mask([0, 1, 2, 3]), mask([4, 5, 6, 7]), mask([8, 9, 10, 11]), mask([12, 13, 14, 15]),
  mask([0, 4, 8, 12]), mask([1, 5, 9, 13]), mask([2, 6, 10, 14]), mask([3, 7, 11, 15]),
  mask([0, 5, 10, 15]), mask([3, 6, 9, 12]), mask([0, 3, 12, 15]), mask([5, 6, 9, 10]),
  mask([0, 1, 4, 5]), mask([2, 3, 6, 7]), mask([8, 9, 12, 13]), mask([10, 11, 14, 15]),
];

/** First complete shape of a bean mask, or −1. */
export function shapeOf(marks: number): number {
  return LOTERIA_SHAPES.findIndex((m) => (marks & m) === m);
}

export function loteriaConfig(t: TuningMinigamesLoteria): LoteriaConfig {
  return { rivals: t.rivals, rounds: t.rounds, aiMissPct: [...t.aiMissPct], starWins: t.starWins };
}

export class LoteriaRules implements Rules<LoteriaState, LoteriaAction, LoteriaResult, LoteriaConfig> {
  readonly id = 'loteria';
  readonly specVersion = 1;
  private cfg: LoteriaConfig | null = null;

  private get c(): LoteriaConfig {
    if (!this.cfg) throw new Error('loteria: init first');
    return this.cfg;
  }

  init(config: LoteriaConfig, seed: number): LoteriaState {
    this.cfg = config;
    const r = new Prng(seed);
    const seats = config.rivals + 1;
    return this.newRound({
      boards: [], marks: [], deck: [], called: 0, round: 1, phase: 'play', wins: Array<number>(seats).fill(0),
      winner: -1, shape: -1, beans: 0, misses: 0, fouls: 0, over: false, rng: r.state,
    });
  }

  private newRound(s: LoteriaState): LoteriaState {
    const r = new Prng(s.rng);
    const all = (): number[] => Array.from({ length: LOTERIA_CARDS }, (_, i) => i);
    const boards = Array.from({ length: this.c.rivals + 1 }, () => r.shuffle(all()).slice(0, LOTERIA_CELLS));
    const deck = r.shuffle(all());
    return { ...s, boards, marks: boards.map(() => 0), deck, called: 1, phase: 'play', winner: -1, shape: -1, rng: r.state };
  }

  /** The card lying with the caller. */
  current(s: LoteriaState): number {
    return s.deck[s.called - 1]!;
  }

  legalActions(s: LoteriaState): LoteriaAction[] {
    if (s.over) return [];
    if (s.phase === 'score') return [{ by: 'player', op: 'next' }];
    const out: LoteriaAction[] = [];
    for (let i = 0; i < LOTERIA_CELLS; i++) if (!(s.marks[0]! & (1 << i))) out.push({ by: 'player', op: 'mark', cell: i });
    out.push({ by: 'player', op: 'loteria' });
    return out;
  }

  private win(s: LoteriaState, seat: number, shape: number): LoteriaState {
    const wins = [...s.wins];
    wins[seat]! += 1;
    return { ...s, wins, winner: seat, shape, phase: 'score' };
  }

  apply(s: LoteriaState, a: LoteriaAction): LoteriaState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true };
    if (s.phase === 'score') {
      if (a.by !== 'player' || a.op !== 'next') throw new IllegalAction(this.id, a);
      return s.round >= this.c.rounds ? { ...s, over: true } : this.newRound({ ...s, round: s.round + 1 });
    }
    if (a.by === 'ai') {
      if (a.op !== 'call' || !Array.isArray(a.marks) || a.marks.length !== this.c.rivals) throw new IllegalAction(this.id, a);
      const card = this.current(s);
      const marks = [...s.marks];
      for (let seat = 1; seat <= this.c.rivals; seat++) {
        const cell = s.boards[seat]!.indexOf(card);
        if (a.marks[seat - 1] && cell >= 0) marks[seat]! |= 1 << cell;
      }
      const mine = s.boards[0]!.indexOf(card);
      const misses = s.misses + (mine >= 0 && !(marks[0]! & (1 << mine)) ? 1 : 0);
      const t = { ...s, marks, misses };
      for (let seat = 1; seat <= this.c.rivals; seat++) {
        const shape = shapeOf(marks[seat]!);
        if (shape >= 0) return this.win(t, seat, shape);
      }
      if (s.called >= LOTERIA_CARDS) return { ...t, phase: 'score', winner: -1, shape: -1 };
      return { ...t, called: s.called + 1 };
    }
    if (a.op === 'mark') {
      const i = a.cell;
      if (!Number.isInteger(i) || i < 0 || i >= LOTERIA_CELLS || s.marks[0]! & (1 << i)) throw new IllegalAction(this.id, a);
      const card = s.boards[0]![i]!;
      if (card === this.current(s)) {
        const marks = [...s.marks];
        marks[0]! |= 1 << i;
        return { ...s, marks, beans: s.beans + 1 };
      }
      const late = s.deck.slice(0, s.called - 1).includes(card);
      return late ? s : { ...s, fouls: s.fouls + 1 };
    }
    if (a.op === 'loteria') {
      const shape = shapeOf(s.marks[0]!);
      return shape >= 0 ? this.win(s, 0, shape) : { ...s, fouls: s.fouls + 1 };
    }
    throw new IllegalAction(this.id, a);
  }

  /** What a tap on a cell would do now: a bean, too late, or a mistake. */
  tapKind(s: LoteriaState, cell: number): 'bean' | 'late' | 'foul' {
    const card = s.boards[0]![cell]!;
    if (card === this.current(s)) return 'bean';
    return s.deck.slice(0, s.called - 1).includes(card) ? 'late' : 'foul';
  }

  aiAction(s: LoteriaState, level: number, ai: Prng): LoteriaAction {
    if (s.over || s.phase !== 'play') throw new IllegalAction(this.id, { by: 'ai' });
    const card = this.current(s);
    const miss = this.c.aiMissPct[level - 1]!;
    const marks: boolean[] = [];
    for (let seat = 1; seat <= this.c.rivals; seat++) {
      const cell = s.boards[seat]!.indexOf(card);
      marks.push(cell >= 0 && !(s.marks[seat]! & (1 << cell)) ? ai.nextInt(100) >= miss : false);
    }
    return { by: 'ai', op: 'call', marks };
  }

  result(s: LoteriaState): LoteriaResult | null {
    if (!s.over) return null;
    const mine = s.wins[0]!;
    const d = mine - Math.max(...s.wins.slice(1));
    return {
      winner: d > 0 ? 'player' : d === 0 ? 'draw' : 'ai',
      stars: d > 0 ? (mine >= this.c.starWins ? 3 : 2) : d === 0 && mine > 0 ? 1 : 0,
      score: Math.max(0, 10 * mine + s.beans - s.fouls),
      wins: [...s.wins],
    };
  }
}
