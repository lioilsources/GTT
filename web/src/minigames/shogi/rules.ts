import { Prng } from '../../rules/prng';
import type { TuningMinigamesShogi } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/shogi.md, version 1: minishogi 5×5 with drops, automatic promotion. */
export interface ShogiConfig {
  aiDepth: number[];
  aiErrorPct: number[];
  maxPlies: number;
  fastPlies: number;
}

export type Side = 'player' | 'ai';

export interface ShogiState {
  /** 25 chars, row 0 on top: '.', upper case player, lower case AI. */
  board: string;
  /** Pieces in hand, counts in the order [P, S, G, B, R]. */
  hand: number[];
  aiHand: number[];
  turn: Side;
  plies: number;
  over: boolean;
  winner: '' | Side | 'draw';
  byCount: boolean;
  rng: number;
}

export type ShogiMove = { by: Side; from: number; to: number };
export type ShogiDrop = { by: Side; drop: number; to: number };
export type ShogiAction = ShogiMove | ShogiDrop | { by: 'timeout' };

export interface ShogiResult extends RulesResult {
  byCount: boolean;
  player: number;
  ai: number;
  plies: number;
}

export function shogiConfig(t: TuningMinigamesShogi): ShogiConfig {
  return { aiDepth: [...t.aiDepth], aiErrorPct: [...t.aiErrorPct], maxPlies: t.maxPlies, fastPlies: t.fastPlies };
}

export const START_BOARD = 'rbsgk....p.....P....KGSBR';
/** Hand order: index = drop kind. */
export const HAND = ['p', 's', 'g', 'b', 'r'] as const;
const N = 5;
const VALUE: Record<string, number> = { p: 1, s: 5, g: 6, b: 8, r: 10, t: 6, e: 6, h: 11, d: 13, k: 0 };
const BASE: Record<string, string> = { t: 'p', e: 's', h: 'b', d: 'r' };
const PROMOTE: Record<string, string> = { p: 't', s: 'e', b: 'h', r: 'd' };
const ORTH = [[-1, 0], [1, 0], [0, -1], [0, 1]] as const;
const DIAG = [[-1, -1], [-1, 1], [1, -1], [1, 1]] as const;
const INF = 1 << 30;

/** +1 player piece, −1 AI piece, 0 empty. */
const owner = (ch: string): number => (ch === '.' ? 0 : ch === ch.toUpperCase() ? 1 : -1);
const sideSign = (s: Side): number => (s === 'player' ? 1 : -1);
const other = (s: Side): Side => (s === 'player' ? 'ai' : 'player');
/** The opponent's last row: promotion zone and no pawn drops there. */
const zone = (sg: number): number => (sg === 1 ? 0 : N - 1);

/** Single steps (dr, dc) of a stepping piece for side sg; forward is r − sg. */
function steps(p: string, sg: number): Array<readonly [number, number]> {
  const f = -sg;
  switch (p) {
    case 'k':
      return [...ORTH, ...DIAG];
    case 'g':
    case 't':
    case 'e':
      return [[f, 0], [f, -1], [f, 1], [0, -1], [0, 1], [-f, 0]];
    case 's':
      return [[f, 0], [f, -1], [f, 1], [-f, -1], [-f, 1]];
    case 'p':
      return [[f, 0]];
    case 'h':
      return [...ORTH];
    case 'd':
      return [...DIAG];
    default:
      return [];
  }
}

function slides(p: string): ReadonlyArray<readonly [number, number]> {
  return p === 'b' || p === 'h' ? DIAG : p === 'r' || p === 'd' ? ORTH : [];
}

/** Target squares of the piece on i (unsorted). */
function targets(b: string[], i: number): number[] {
  const ch = b[i]!;
  const sg = owner(ch);
  const p = ch.toLowerCase();
  const r0 = Math.floor(i / N), c0 = i % N;
  const t: number[] = [];
  for (const [dr, dc] of steps(p, sg)) {
    const r = r0 + dr, c = c0 + dc;
    if (r < 0 || r >= N || c < 0 || c >= N) continue;
    const x = r * N + c;
    if (owner(b[x]!) !== sg) t.push(x);
  }
  for (const [dr, dc] of slides(p)) {
    for (let r = r0 + dr, c = c0 + dc; r >= 0 && r < N && c >= 0 && c < N; r += dr, c += dc) {
      const x = r * N + c;
      const o = owner(b[x]!);
      if (o === sg) break;
      t.push(x);
      if (o !== 0) break;
    }
  }
  return t;
}

/** Pseudo-legal board moves of side sg as [from, to], ascending by from, then to. */
function pseudo(b: string[], sg: number): Array<[number, number]> {
  const out: Array<[number, number]> = [];
  for (let i = 0; i < 25; i++) {
    if (owner(b[i]!) !== sg) continue;
    const t = targets(b, i).sort((a, z) => a - z);
    for (const x of t) out.push([i, x]);
  }
  return out;
}

/** True when side sg's king is attacked (a missing king counts as attacked). */
function inCheck(b: string[], sg: number): boolean {
  const k = b.indexOf(sg === 1 ? 'K' : 'k');
  if (k < 0) return true;
  for (let i = 0; i < 25; i++) {
    if (owner(b[i]!) === -sg && targets(b, i).includes(k)) return true;
  }
  return false;
}

/** A position: board plus both hands. */
interface Pos {
  b: string[];
  hand: number[];
  aiHand: number[];
}

/** Internal action: kind 0 board move (a = from), kind 1 drop (a = hand index). */
type Act = [kind: 0 | 1, a: number, to: number];

function play(pos: Pos, sg: number, [kind, a, to]: Act): Pos {
  const b = [...pos.b];
  const hand = [...pos.hand], aiHand = [...pos.aiHand];
  const mine = sg === 1 ? hand : aiHand;
  if (kind === 1) {
    mine[a]! -= 1;
    const p = HAND[a]!;
    b[to] = sg === 1 ? p.toUpperCase() : p;
  } else {
    const cap = b[to]!;
    if (cap !== '.') {
      const lp = cap.toLowerCase();
      const base = BASE[lp] ?? lp;
      mine[HAND.indexOf(base as (typeof HAND)[number])]! += 1;
    }
    let p = b[a]!.toLowerCase();
    const z = zone(sg);
    if (PROMOTE[p] && (Math.floor(a / N) === z || Math.floor(to / N) === z)) p = PROMOTE[p]!;
    b[to] = sg === 1 ? p.toUpperCase() : p;
    b[a] = '.';
  }
  return { b, hand, aiHand };
}

/** Legal actions of side sg: board moves (from, to), then drops (kind, to). */
function legal(pos: Pos, sg: number): Act[] {
  const out: Act[] = [];
  for (const [f, t] of pseudo(pos.b, sg)) {
    const n = play(pos, sg, [0, f, t]);
    if (!inCheck(n.b, sg)) out.push([0, f, t]);
  }
  const mine = sg === 1 ? pos.hand : pos.aiHand;
  // A drop only adds a piece, so it can uncover nothing: outside check every drop is safe.
  const checked = inCheck(pos.b, sg);
  const ownPawn = sg === 1 ? 'P' : 'p';
  for (let k = 0; k < HAND.length; k++) {
    if ((mine[k] ?? 0) <= 0) continue;
    for (let to = 0; to < 25; to++) {
      if (pos.b[to] !== '.') continue;
      if (k === 0) {
        if (Math.floor(to / N) === zone(sg)) continue;
        const c = to % N;
        let nifu = false;
        for (let r = 0; r < N; r++) if (pos.b[r * N + c] === ownPawn) nifu = true;
        if (nifu) continue;
      }
      if (checked && inCheck(play(pos, sg, [1, k, to]).b, sg)) continue;
      out.push([1, k, to]);
    }
  }
  return out;
}

function materialOf(pos: Pos, sg: number): number {
  let m = 0;
  for (const ch of pos.b) if (owner(ch) === sg) m += VALUE[ch.toLowerCase()]!;
  const h = sg === 1 ? pos.hand : pos.aiHand;
  for (let k = 0; k < HAND.length; k++) m += (h[k] ?? 0) * VALUE[HAND[k]!]!;
  return m;
}

const posOf = (s: ShogiState): Pos => ({ b: s.board.split(''), hand: s.hand, aiHand: s.aiHand });

export function material(s: ShogiState, side: Side): number {
  return materialOf(posOf(s), sideSign(side));
}

function search(pos: Pos, sg: number, plies: number, d: number, maxPlies: number, alpha: number, beta: number): number {
  const ms = legal(pos, sg);
  if (ms.length === 0) return -(100000 + d);
  if (plies >= maxPlies) return 0;
  if (d === 0) return (materialOf(pos, sg) - materialOf(pos, -sg)) * 100;
  let best = -INF;
  for (const m of ms) {
    const v = -search(play(pos, sg, m), -sg, plies + 1, d - 1, maxPlies, -beta, -alpha);
    if (v > best) best = v;
    if (best > alpha) alpha = best;
    if (alpha >= beta) break;
  }
  return best;
}

const toAction = (side: Side, [kind, a, to]: Act): ShogiMove | ShogiDrop =>
  kind === 0 ? { by: side, from: a, to } : { by: side, drop: a, to };

export class ShogiRules implements Rules<ShogiState, ShogiAction, ShogiResult, ShogiConfig> {
  readonly id = 'shogi';
  readonly specVersion = 1;
  private cfg: ShogiConfig | null = null;

  private get c(): ShogiConfig {
    if (!this.cfg) throw new Error('shogi: init first');
    return this.cfg;
  }

  init(config: ShogiConfig, seed: number): ShogiState {
    this.cfg = config;
    return {
      board: START_BOARD, hand: [0, 0, 0, 0, 0], aiHand: [0, 0, 0, 0, 0], turn: 'player', plies: 0,
      over: false, winner: '', byCount: false, rng: new Prng(seed).state,
    };
  }

  legalActions(s: ShogiState): ShogiAction[] {
    if (s.over) return [];
    return legal(posOf(s), sideSign(s.turn)).map((m) => toAction(s.turn, m));
  }

  /** True when the side to move is in check. */
  check(s: ShogiState): boolean {
    return inCheck(s.board.split(''), sideSign(s.turn));
  }

  apply(s: ShogiState, a: ShogiAction): ShogiState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') {
      const p = material(s, 'player'), q = material(s, 'ai');
      return { ...s, over: true, byCount: true, winner: p > q ? 'player' : q > p ? 'ai' : 'draw' };
    }
    if (a.by !== s.turn) throw new IllegalAction(this.id, a);
    const pos = posOf(s);
    const sg = sideSign(s.turn);
    const isDrop = 'drop' in a;
    const m = legal(pos, sg).find(([kind, x, to]) =>
      isDrop ? kind === 1 && x === (a as ShogiDrop).drop && to === a.to : kind === 0 && x === (a as ShogiMove).from && to === a.to);
    if (!m) throw new IllegalAction(this.id, a);
    const np = play(pos, sg, m);
    const n: ShogiState = {
      ...s, board: np.b.join(''), hand: np.hand, aiHand: np.aiHand, turn: other(s.turn), plies: s.plies + 1,
    };
    if (legal(np, -sg).length === 0) return { ...n, over: true, winner: s.turn };
    if (n.plies >= this.c.maxPlies) return { ...n, over: true, winner: 'draw' };
    return n;
  }

  aiAction(s: ShogiState, level: number, ai: Prng): ShogiAction {
    if (s.over) throw new IllegalAction(this.id, { by: s.turn });
    const c = this.c;
    const lv = Math.min(Math.max(level, 1), 5);
    const err = c.aiErrorPct[lv - 1] ?? 0;
    const depth = Math.max(1, c.aiDepth[lv - 1] ?? 1);
    const pos = posOf(s);
    const sg = sideSign(s.turn);
    const ms = legal(pos, sg);
    if (ai.nextInt(100) < err) return toAction(s.turn, ms[ai.nextInt(ms.length)]!);
    let best = -INF, bestI = 0, alpha = -INF;
    for (let i = 0; i < ms.length; i++) {
      const v = -search(play(pos, sg, ms[i]!), -sg, s.plies + 1, depth - 1, c.maxPlies, -INF, -alpha);
      if (v > best) {
        best = v;
        bestI = i;
      }
      if (v > alpha) alpha = v;
    }
    return toAction(s.turn, ms[bestI]!);
  }

  result(s: ShogiState): ShogiResult | null {
    if (!s.over) return null;
    const winner = s.winner === '' ? 'draw' : s.winner;
    const player = material(s, 'player'), ai = material(s, 'ai');
    const stars = winner !== 'player' ? 0 : s.byCount ? 1 : s.plies <= this.c.fastPlies ? 3 : 2;
    return { winner, stars, score: player * 10, byCount: s.byCount, player, ai, plies: s.plies };
  }
}
