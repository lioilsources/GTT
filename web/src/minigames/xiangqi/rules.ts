import { Prng } from '../../rules/prng';
import type { TuningMinigamesXiangqi } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/xiangqi.md, version 1: Chinese chess, full rules, ply cap instead of perpetual-check rules. */
export interface XiangqiConfig {
  aiDepth: number[];
  aiErrorPct: number[];
  maxPlies: number;
  fastPlies: number;
}

export type Side = 'player' | 'ai';

export interface XiangqiState {
  /** 90 chars (10 rows × 9 columns), row 0 on top: '.', upper case player (red), lower case AI (black). */
  board: string;
  turn: Side;
  plies: number;
  over: boolean;
  winner: '' | Side | 'draw';
  byCount: boolean;
  rng: number;
}

export type XiangqiMove = { by: Side; from: number; to: number };
export type XiangqiAction = XiangqiMove | { by: 'timeout' };

export interface XiangqiResult extends RulesResult {
  byCount: boolean;
  player: number;
  ai: number;
  plies: number;
}

export function xiangqiConfig(t: TuningMinigamesXiangqi): XiangqiConfig {
  return { aiDepth: [...t.aiDepth], aiErrorPct: [...t.aiErrorPct], maxPlies: t.maxPlies, fastPlies: t.fastPlies };
}

export const ROWS = 10;
export const COLS = 9;
export const START_BOARD =
  'rheakaehr' + '.........' + '.c.....c.' + 'p.p.p.p.p' + '.........' +
  '.........' + 'P.P.P.P.P' + '.C.....C.' + '.........' + 'RHEAKAEHR';
const VALUE: Record<string, number> = { k: 0, a: 2, e: 2, h: 4, r: 9, c: 4, p: 1 };
const ORTH = [[-1, 0], [1, 0], [0, -1], [0, 1]] as const;
const DIAG = [[-1, -1], [-1, 1], [1, -1], [1, 1]] as const;
const INF = 1 << 30;

/** +1 player piece, −1 AI piece, 0 empty. */
export const owner = (ch: string): number => (ch === '.' ? 0 : ch === ch.toUpperCase() ? 1 : -1);
const sideSign = (s: Side): number => (s === 'player' ? 1 : -1);
const other = (s: Side): Side => (s === 'player' ? 'ai' : 'player');
const onBoard = (r: number, c: number): boolean => r >= 0 && r < ROWS && c >= 0 && c < COLS;
/** Own half of the board: player rows 5–9, AI rows 0–4. */
const ownHalf = (r: number, sg: number): boolean => (sg === 1 ? r >= 5 : r <= 4);
const inPalace = (r: number, c: number, sg: number): boolean =>
  c >= 3 && c <= 5 && (sg === 1 ? r >= 7 : r <= 2);

/** Target squares of the piece on i (unsorted). */
function targets(b: string[], i: number): number[] {
  const ch = b[i]!;
  const sg = owner(ch);
  const p = ch.toLowerCase();
  const r0 = Math.floor(i / COLS), c0 = i % COLS;
  const t: number[] = [];
  const add = (r: number, c: number): void => {
    if (!onBoard(r, c)) return;
    const x = r * COLS + c;
    if (owner(b[x]!) !== sg) t.push(x);
  };
  const empty = (r: number, c: number): boolean => b[r * COLS + c] === '.';
  switch (p) {
    case 'k':
      for (const [dr, dc] of ORTH) if (inPalace(r0 + dr, c0 + dc, sg)) add(r0 + dr, c0 + dc);
      break;
    case 'a':
      for (const [dr, dc] of DIAG) if (inPalace(r0 + dr, c0 + dc, sg)) add(r0 + dr, c0 + dc);
      break;
    case 'e':
      for (const [dr, dc] of DIAG) {
        const r = r0 + 2 * dr, c = c0 + 2 * dc;
        if (onBoard(r, c) && ownHalf(r, sg) && empty(r0 + dr, c0 + dc)) add(r, c);
      }
      break;
    case 'h':
      for (const [dr, dc] of ORTH) {
        if (!onBoard(r0 + dr, c0 + dc) || !empty(r0 + dr, c0 + dc)) continue;
        if (dr !== 0) {
          add(r0 + 2 * dr, c0 - 1);
          add(r0 + 2 * dr, c0 + 1);
        } else {
          add(r0 - 1, c0 + 2 * dc);
          add(r0 + 1, c0 + 2 * dc);
        }
      }
      break;
    case 'r':
      for (const [dr, dc] of ORTH) {
        for (let r = r0 + dr, c = c0 + dc; onBoard(r, c); r += dr, c += dc) {
          const o = owner(b[r * COLS + c]!);
          if (o === sg) break;
          t.push(r * COLS + c);
          if (o !== 0) break;
        }
      }
      break;
    case 'c':
      for (const [dr, dc] of ORTH) {
        let r = r0 + dr, c = c0 + dc;
        for (; onBoard(r, c) && empty(r, c); r += dr, c += dc) t.push(r * COLS + c);
        // (r, c) is the screen; the first piece beyond it is captured when it is the opponent's.
        for (r += dr, c += dc; onBoard(r, c); r += dr, c += dc) {
          if (empty(r, c)) continue;
          if (owner(b[r * COLS + c]!) === -sg) t.push(r * COLS + c);
          break;
        }
      }
      break;
    case 'p': {
      const f = -sg;
      add(r0 + f, c0);
      if (!ownHalf(r0, sg)) {
        add(r0, c0 - 1);
        add(r0, c0 + 1);
      }
      break;
    }
  }
  return t;
}

/** True when side sg's general is attacked or faces the other general (a missing general counts as attacked). */
function inCheck(b: string[], sg: number): boolean {
  const k = b.indexOf(sg === 1 ? 'K' : 'k');
  const ok = b.indexOf(sg === 1 ? 'k' : 'K');
  if (k < 0) return true;
  if (ok >= 0 && ok % COLS === k % COLS) {
    const lo = Math.min(k, ok), hi = Math.max(k, ok);
    let open = true;
    for (let x = lo + COLS; x < hi; x += COLS) if (b[x] !== '.') open = false;
    if (open) return true;
  }
  for (let i = 0; i < b.length; i++) {
    if (owner(b[i]!) === -sg && targets(b, i).includes(k)) return true;
  }
  return false;
}

function play(b: string[], from: number, to: number): string[] {
  const n = [...b];
  n[to] = n[from]!;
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

/** Material of side sg: a soldier across the river counts 2. */
function materialOf(b: string[], sg: number): number {
  let m = 0;
  for (let i = 0; i < b.length; i++) {
    const ch = b[i]!;
    if (owner(ch) !== sg) continue;
    const p = ch.toLowerCase();
    m += p === 'p' && !ownHalf(Math.floor(i / COLS), sg) ? 2 : VALUE[p]!;
  }
  return m;
}

export function material(s: XiangqiState, side: Side): number {
  return materialOf(s.board.split(''), sideSign(side));
}

function search(b: string[], sg: number, plies: number, d: number, maxPlies: number, alpha: number, beta: number): number {
  const ms = legal(b, sg);
  if (ms.length === 0) return -(100000 + d);
  if (plies >= maxPlies) return 0;
  if (d === 0) return (materialOf(b, sg) - materialOf(b, -sg)) * 100;
  let best = -INF;
  for (const [f, t] of ms) {
    const v = -search(play(b, f, t), -sg, plies + 1, d - 1, maxPlies, -beta, -alpha);
    if (v > best) best = v;
    if (best > alpha) alpha = best;
    if (alpha >= beta) break;
  }
  return best;
}

export class XiangqiRules implements Rules<XiangqiState, XiangqiAction, XiangqiResult, XiangqiConfig> {
  readonly id = 'xiangqi';
  readonly specVersion = 1;
  private cfg: XiangqiConfig | null = null;

  private get c(): XiangqiConfig {
    if (!this.cfg) throw new Error('xiangqi: init first');
    return this.cfg;
  }

  init(config: XiangqiConfig, seed: number): XiangqiState {
    this.cfg = config;
    return { board: START_BOARD, turn: 'player', plies: 0, over: false, winner: '', byCount: false, rng: new Prng(seed).state };
  }

  legalActions(s: XiangqiState): XiangqiAction[] {
    if (s.over) return [];
    return legal(s.board.split(''), sideSign(s.turn)).map(([from, to]) => ({ by: s.turn, from, to }));
  }

  /** True when the side to move is in check. */
  check(s: XiangqiState): boolean {
    return inCheck(s.board.split(''), sideSign(s.turn));
  }

  apply(s: XiangqiState, a: XiangqiAction): XiangqiState {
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
    const n: XiangqiState = { ...s, board: nb.join(''), turn: other(s.turn), plies: s.plies + 1 };
    if (legal(nb, -sg).length === 0) return { ...n, over: true, winner: s.turn };
    if (n.plies >= this.c.maxPlies) return { ...n, over: true, winner: 'draw' };
    return n;
  }

  aiAction(s: XiangqiState, level: number, ai: Prng): XiangqiAction {
    if (s.over) throw new IllegalAction(this.id, { by: s.turn });
    const c = this.c;
    const lv = Math.min(Math.max(level, 1), 5);
    const err = c.aiErrorPct[lv - 1] ?? 0;
    const depth = Math.max(1, c.aiDepth[lv - 1] ?? 1);
    const b = s.board.split('');
    const sg = sideSign(s.turn);
    const ms = legal(b, sg);
    const act = ([from, to]: [number, number]): XiangqiMove => ({ by: s.turn as Side, from, to });
    if (ai.nextInt(100) < err) return act(ms[ai.nextInt(ms.length)]!);
    let best = -INF, bestI = 0, alpha = -INF;
    for (let i = 0; i < ms.length; i++) {
      const [f, t] = ms[i]!;
      const v = -search(play(b, f, t), -sg, s.plies + 1, depth - 1, c.maxPlies, -INF, -alpha);
      if (v > best) {
        best = v;
        bestI = i;
      }
      if (v > alpha) alpha = v;
    }
    return act(ms[bestI]!);
  }

  result(s: XiangqiState): XiangqiResult | null {
    if (!s.over) return null;
    const winner = s.winner === '' ? 'draw' : s.winner;
    const player = material(s, 'player'), ai = material(s, 'ai');
    const stars = winner !== 'player' ? 0 : s.byCount ? 1 : s.plies <= this.c.fastPlies ? 3 : 2;
    return { winner, stars, score: player * 10, byCount: s.byCount, player, ai, plies: s.plies };
  }
}
