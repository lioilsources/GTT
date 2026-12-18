import { Prng } from '../../rules/prng';
import type { TuningMinigamesMakruk } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/makruk.md, version 1: Thai chess, full moves, simplified counting rules. */
export interface MakrukConfig {
  aiDepth: number[];
  aiErrorPct: number[];
  quietLimit: number;
  barePlies: number;
  maxPlies: number;
  fastPlies: number;
}

export type Side = 'player' | 'ai';

export interface MakrukState {
  /** 64 chars (8 × 8), row 0 on top: '.', upper case player (light), lower case AI (dark). */
  board: string;
  turn: Side;
  plies: number;
  /** Plies since the last capture or pawn (bia) move. */
  quiet: number;
  /** Plies counted while exactly one side has a bare khun, else 0. */
  bare: number;
  over: boolean;
  winner: '' | Side | 'draw';
  byCount: boolean;
  rng: number;
}

export type MakrukMove = { by: Side; from: number; to: number };
export type MakrukAction = MakrukMove | { by: 'timeout' };

export interface MakrukResult extends RulesResult {
  byCount: boolean;
  player: number;
  ai: number;
  plies: number;
}

export function makrukConfig(t: TuningMinigamesMakruk): MakrukConfig {
  return {
    aiDepth: [...t.aiDepth], aiErrorPct: [...t.aiErrorPct], quietLimit: t.quietLimit,
    barePlies: t.barePlies, maxPlies: t.maxPlies, fastPlies: t.fastPlies,
  };
}

export const SIZE = 8;
export const START_BOARD =
  'rnskmsnr' + '........' + 'pppppppp' + '........' + '........' + 'PPPPPPPP' + '........' + 'RNSMKSNR';
const VALUE: Record<string, number> = { k: 0, m: 2, s: 3, n: 3, r: 5, p: 1 };
const KING = [[-1, -1], [-1, 0], [-1, 1], [0, -1], [0, 1], [1, -1], [1, 0], [1, 1]] as const;
const DIAG = [[-1, -1], [-1, 1], [1, -1], [1, 1]] as const;
const ORTH = [[-1, 0], [1, 0], [0, -1], [0, 1]] as const;
const KNIGHT = [[-2, -1], [-2, 1], [-1, -2], [-1, 2], [1, -2], [1, 2], [2, -1], [2, 1]] as const;
const INF = 1 << 30;

/** +1 player piece, −1 AI piece, 0 empty. */
export const owner = (ch: string): number => (ch === '.' ? 0 : ch === ch.toUpperCase() ? 1 : -1);
const sideSign = (s: Side): number => (s === 'player' ? 1 : -1);
const other = (s: Side): Side => (s === 'player' ? 'ai' : 'player');
const onBoard = (r: number, c: number): boolean => r >= 0 && r < SIZE && c >= 0 && c < SIZE;
/** Promotion row of side sg: the third row from the far side. */
export const promoRow = (sg: number): number => (sg === 1 ? 2 : 5);

/** Target squares of the piece on i (unsorted). */
function targets(b: string[], i: number): number[] {
  const ch = b[i]!;
  const sg = owner(ch);
  const r0 = Math.floor(i / SIZE), c0 = i % SIZE;
  const f = -sg;
  const t: number[] = [];
  const add = (r: number, c: number): void => {
    if (!onBoard(r, c)) return;
    const x = r * SIZE + c;
    if (owner(b[x]!) !== sg) t.push(x);
  };
  switch (ch.toLowerCase()) {
    case 'k':
      for (const [dr, dc] of KING) add(r0 + dr, c0 + dc);
      break;
    case 'm':
      for (const [dr, dc] of DIAG) add(r0 + dr, c0 + dc);
      break;
    case 's':
      for (const [dr, dc] of DIAG) add(r0 + dr, c0 + dc);
      add(r0 + f, c0);
      break;
    case 'n':
      for (const [dr, dc] of KNIGHT) add(r0 + dr, c0 + dc);
      break;
    case 'r':
      for (const [dr, dc] of ORTH) {
        for (let r = r0 + dr, c = c0 + dc; onBoard(r, c); r += dr, c += dc) {
          const o = owner(b[r * SIZE + c]!);
          if (o === sg) break;
          t.push(r * SIZE + c);
          if (o !== 0) break;
        }
      }
      break;
    case 'p':
      if (onBoard(r0 + f, c0) && b[(r0 + f) * SIZE + c0] === '.') t.push((r0 + f) * SIZE + c0);
      for (const dc of [-1, 1]) {
        if (onBoard(r0 + f, c0 + dc) && owner(b[(r0 + f) * SIZE + c0 + dc]!) === -sg) t.push((r0 + f) * SIZE + c0 + dc);
      }
      break;
  }
  return t;
}

/** True when side sg's khun is attacked (a missing khun counts as attacked). */
function inCheck(b: string[], sg: number): boolean {
  const k = b.indexOf(sg === 1 ? 'K' : 'k');
  if (k < 0) return true;
  for (let i = 0; i < b.length; i++) {
    if (owner(b[i]!) === -sg && targets(b, i).includes(k)) return true;
  }
  return false;
}

/** The move on a copy; a bia reaching its promotion row becomes a met. */
function play(b: string[], from: number, to: number): string[] {
  const n = [...b];
  let ch = n[from]!;
  if (ch.toLowerCase() === 'p' && Math.floor(to / SIZE) === promoRow(owner(ch))) ch = owner(ch) === 1 ? 'M' : 'm';
  n[to] = ch;
  n[from] = '.';
  return n;
}

/** Legal moves of side sg as [from, to], ascending by from, then to. */
function legal(b: string[], sg: number): Array<[number, number]> {
  const out: Array<[number, number]> = [];
  for (let i = 0; i < b.length; i++) {
    if (owner(b[i]!) !== sg) continue;
    for (const x of targets(b, i).sort((a, z) => a - z)) {
      if (!inCheck(play(b, i, x), sg)) out.push([i, x]);
    }
  }
  return out;
}

function materialOf(b: string[], sg: number): number {
  let m = 0;
  for (const ch of b) if (owner(ch) === sg) m += VALUE[ch.toLowerCase()]!;
  return m;
}

/** Pieces of side sg besides the khun. */
function others(b: string[], sg: number): number {
  let n = 0;
  for (const ch of b) if (owner(ch) === sg && ch.toLowerCase() !== 'k') n++;
  return n;
}

/** quiet and bare after the move from → to on b (nb = the board after it). */
function counters(b: string[], nb: string[], from: number, to: number, quiet: number, bare: number): [number, number] {
  const q = b[to] !== '.' || b[from]!.toLowerCase() === 'p' ? 0 : quiet + 1;
  const p = others(nb, 1), a = others(nb, -1);
  return [q, (p === 0) !== (a === 0) ? bare + 1 : 0];
}

const twoKings = (b: string[]): boolean => others(b, 1) === 0 && others(b, -1) === 0;

function evaluate(b: string[], sg: number): number {
  let v = 0;
  for (let i = 0; i < b.length; i++) {
    const ch = b[i]!;
    const o = owner(ch);
    if (o === 0) continue;
    const r = Math.floor(i / SIZE);
    const adv = ch === 'P' ? 5 - r : ch === 'p' ? r - 2 : 0;
    v += o * sg * (VALUE[ch.toLowerCase()]! * 100 + adv * 10);
  }
  return v;
}

export function material(s: MakrukState, side: Side): number {
  return materialOf(s.board.split(''), sideSign(side));
}

export class MakrukRules implements Rules<MakrukState, MakrukAction, MakrukResult, MakrukConfig> {
  readonly id = 'makruk';
  readonly specVersion = 1;
  private cfg: MakrukConfig | null = null;

  private get c(): MakrukConfig {
    if (!this.cfg) throw new Error('makruk: init first');
    return this.cfg;
  }

  init(config: MakrukConfig, seed: number): MakrukState {
    this.cfg = config;
    return {
      board: START_BOARD, turn: 'player', plies: 0, quiet: 0, bare: 0, over: false, winner: '', byCount: false,
      rng: new Prng(seed).state,
    };
  }

  legalActions(s: MakrukState): MakrukAction[] {
    if (s.over) return [];
    return legal(s.board.split(''), sideSign(s.turn)).map(([from, to]) => ({ by: s.turn, from, to }));
  }

  /** True when the side to move is in check. */
  check(s: MakrukState): boolean {
    return inCheck(s.board.split(''), sideSign(s.turn));
  }

  apply(s: MakrukState, a: MakrukAction): MakrukState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') {
      const p = material(s, 'player'), q = material(s, 'ai');
      return { ...s, over: true, byCount: true, winner: p > q ? 'player' : q > p ? 'ai' : 'draw' };
    }
    if (a.by !== s.turn) throw new IllegalAction(this.id, a);
    const b = s.board.split('');
    const sg = sideSign(s.turn);
    if (!legal(b, sg).some(([f, t]) => f === a.from && t === a.to)) throw new IllegalAction(this.id, a);
    const nb = play(b, a.from, a.to);
    const [quiet, bare] = counters(b, nb, a.from, a.to, s.quiet, s.bare);
    const n: MakrukState = { ...s, board: nb.join(''), turn: other(s.turn), plies: s.plies + 1, quiet, bare };
    const c = this.c;
    if (legal(nb, -sg).length === 0) return { ...n, over: true, winner: inCheck(nb, -sg) ? s.turn : 'draw' };
    if (twoKings(nb) || bare >= c.barePlies || quiet >= c.quietLimit || n.plies >= c.maxPlies) {
      return { ...n, over: true, winner: 'draw' };
    }
    return n;
  }

  private search(b: string[], sg: number, plies: number, quiet: number, bare: number, d: number, alpha: number, beta: number): number {
    const c = this.c;
    const ms = legal(b, sg);
    if (ms.length === 0) return inCheck(b, sg) ? -(100000 + d) : 0;
    if (twoKings(b) || bare >= c.barePlies || quiet >= c.quietLimit || plies >= c.maxPlies) return 0;
    if (d === 0) return evaluate(b, sg);
    let best = -INF;
    for (const [f, t] of ms) {
      const nb = play(b, f, t);
      const [q, br] = counters(b, nb, f, t, quiet, bare);
      const v = -this.search(nb, -sg, plies + 1, q, br, d - 1, -beta, -alpha);
      if (v > best) best = v;
      if (best > alpha) alpha = best;
      if (alpha >= beta) break;
    }
    return best;
  }

  aiAction(s: MakrukState, level: number, ai: Prng): MakrukAction {
    if (s.over) throw new IllegalAction(this.id, { by: s.turn });
    const c = this.c;
    const lv = Math.min(Math.max(level, 1), 5);
    const err = c.aiErrorPct[lv - 1] ?? 0;
    const depth = Math.max(1, c.aiDepth[lv - 1] ?? 1);
    const b = s.board.split('');
    const sg = sideSign(s.turn);
    const ms = legal(b, sg);
    const act = ([from, to]: [number, number]): MakrukMove => ({ by: s.turn as Side, from, to });
    if (ai.nextInt(100) < err) return act(ms[ai.nextInt(ms.length)]!);
    let best = -INF, bestI = 0, alpha = -INF;
    for (let i = 0; i < ms.length; i++) {
      const [f, t] = ms[i]!;
      const nb = play(b, f, t);
      const [q, br] = counters(b, nb, f, t, s.quiet, s.bare);
      const v = -this.search(nb, -sg, s.plies + 1, q, br, depth - 1, -INF, -alpha);
      if (v > best) {
        best = v;
        bestI = i;
      }
      if (v > alpha) alpha = v;
    }
    return act(ms[bestI]!);
  }

  result(s: MakrukState): MakrukResult | null {
    if (!s.over) return null;
    const winner = s.winner === '' ? 'draw' : s.winner;
    const player = material(s, 'player'), ai = material(s, 'ai');
    const stars = winner !== 'player' ? 0 : s.byCount ? 1 : s.plies <= this.c.fastPlies ? 3 : 2;
    return { winner, stars, score: player * 10, byCount: s.byCount, player, ai, plies: s.plies };
  }
}
