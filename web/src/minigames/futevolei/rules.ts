import { Prng } from '../../rules/prng';
import type { TuningMinigamesFutevolei } from '../../gen/tuning';
import { IllegalAction, withRng, type Rules } from '../rules';
import { duelResult, isInt, scatterShot, type DuelResult, type Side } from '../kulicky/rules';
import { nohejbalOver, type NohejbalShot } from '../nohejbal/rules';

/** specs/minigames/futevolei.md, version 1. */
export interface FutevoleiConfig {
  halfWidth: number;
  depth: number;
  winPoints: number;
  winBy: number;
  maxPoints: number;
  scatter: number[];
  serveExtra: number;
  aiScatter: number[];
  aiReach: number[];
  playerReach: number;
  reachMin: number;
  sandDrag: number;
  recover: number;
  aiRecover: number[];
  aiMargin: number[];
  aiSmart: number[];
  starMargins: number[];
}

export interface FutevoleiState {
  playerPts: number;
  aiPts: number;
  turn: Side;
  server: Side;
  rally: number;
  /** Player and rival positions in their own halves (cm, y back from the net). */
  px: number;
  py: number;
  ax: number;
  ay: number;
  lastShot: NohejbalShot;
  over: boolean;
  rng: number;
}

export type FutevoleiAction = { by: Side; x: number; y: number; level: number } | { by: 'timeout' };

export function futevoleiConfig(t: TuningMinigamesFutevolei): FutevoleiConfig {
  return {
    halfWidth: t.halfWidth,
    depth: t.depth,
    winPoints: t.winPoints,
    winBy: t.winBy,
    maxPoints: t.maxPoints,
    scatter: [...t.scatter],
    serveExtra: t.serveExtra,
    aiScatter: [...t.aiScatter],
    aiReach: [...t.aiReach],
    playerReach: t.playerReach,
    reachMin: t.reachMin,
    sandDrag: t.sandDrag,
    recover: t.recover,
    aiRecover: [...t.aiRecover],
    aiMargin: [...t.aiMargin],
    aiSmart: [...t.aiSmart],
    starMargins: [...t.starMargins],
  };
}

/** Reach of the side receiving the next ball, tired by the rally so far. */
export function futevoleiReach(c: FutevoleiConfig, receiver: Side, level: number, rally: number): number {
  const base = receiver === 'ai' ? c.aiReach[level - 1]! : c.playerReach;
  return Math.max(c.reachMin, base - c.sandDrag * rally);
}

/** Where a receiver stands when the ball arrives: `pct` % of the way back to the centre. */
export function futevoleiRecover(c: FutevoleiConfig, x: number, y: number, pct: number): { x: number; y: number } {
  const home = Math.trunc(c.depth / 2);
  return { x: x + Math.trunc((0 - x) * pct / 100), y: y + Math.trunc((home - y) * pct / 100) };
}

/** Corner k of a half kept m inside the lines (as nohejbal's AI). */
export function futevoleiCorner(c: FutevoleiConfig, k: number, m: number): { x: number; y: number } {
  return { x: (k % 2 === 0 ? -1 : 1) * (c.halfWidth - m), y: k < 2 ? m : c.depth - m };
}

export class FutevoleiRules implements Rules<FutevoleiState, FutevoleiAction, DuelResult, FutevoleiConfig> {
  readonly id = 'futevolei';
  readonly specVersion = 1;
  private cfg: FutevoleiConfig | null = null;

  init(config: FutevoleiConfig, seed: number): FutevoleiState {
    this.cfg = config;
    const home = Math.trunc(config.depth / 2);
    return {
      playerPts: 0,
      aiPts: 0,
      turn: 'player',
      server: 'player',
      rally: 0,
      px: 0,
      py: home,
      ax: 0,
      ay: home,
      lastShot: { by: '', x: 0, y: 0, in: false, reached: false },
      over: false,
      rng: new Prng(seed).state,
    };
  }

  get config(): FutevoleiConfig {
    if (!this.cfg) throw new Error('futevolei: init first');
    return this.cfg;
  }

  legalActions(): FutevoleiAction[] {
    return [];
  }

  apply(s: FutevoleiState, a: FutevoleiAction): FutevoleiState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true };
    const c = this.config;
    const table = a.by === 'player' ? c.scatter : c.aiScatter;
    if (
      a.by !== s.turn || !isInt(a.x) || !isInt(a.y) || !isInt(a.level) ||
      a.level < 1 || a.level > table.length || a.level > c.aiReach.length || a.level > c.aiRecover.length
    ) {
      throw new IllegalAction(this.id, a);
    }
    const L = a.level - 1;
    const sc = table[L]! + (s.rally === 0 ? c.serveExtra : 0);
    const { value: p, rng } = withRng(s.rng, (r) => scatterShot(r, a.x, a.y, sc));
    const inCourt = Math.abs(p.x) <= c.halfWidth && p.y >= 0 && p.y <= c.depth;
    const other: Side = a.by === 'player' ? 'ai' : 'player';
    const q = a.by === 'player' ? c.aiRecover[L]! : c.recover;
    const r0 = a.by === 'player' ? { x: s.ax, y: s.ay } : { x: s.px, y: s.py };
    const rv = futevoleiRecover(c, r0.x, r0.y, q);
    const R = futevoleiReach(c, other, a.level, s.rally);
    const dx = p.x - rv.x, dy = p.y - rv.y;
    const reached = inCourt && dx * dx + dy * dy <= R * R;
    const lastShot: NohejbalShot = { by: a.by, x: p.x, y: p.y, in: inCourt, reached };
    if (reached) {
      const pos = other === 'ai' ? { ax: p.x, ay: p.y } : { px: p.x, py: p.y };
      return { ...s, ...pos, lastShot, turn: other, rally: s.rally + 1, rng };
    }
    // Out: point to the receiver; in but out of reach: point to the hitter.
    const winner: Side = inCourt ? a.by : other;
    const playerPts = s.playerPts + (winner === 'player' ? 1 : 0);
    const aiPts = s.aiPts + (winner === 'ai' ? 1 : 0);
    const home = Math.trunc(c.depth / 2);
    return {
      ...s,
      playerPts,
      aiPts,
      px: 0,
      py: home,
      ax: 0,
      ay: home,
      lastShot,
      server: winner,
      turn: winner,
      rally: 0,
      over: nohejbalOver(c, playerPts, aiPts),
      rng,
    };
  }

  /** A random corner, or (aiSmart %) the corner farthest from the player. */
  aiAction(s: FutevoleiState, level: number, ai: Prng): FutevoleiAction {
    const c = this.config;
    const m = c.aiMargin[level - 1]!;
    let k = ai.nextInt(4);
    const smart = ai.nextInt(100) < c.aiSmart[level - 1]!;
    if (smart) {
      let best = -1;
      for (let i = 0; i < 4; i++) {
        const p = futevoleiCorner(c, i, m);
        const d = (p.x - s.px) ** 2 + (p.y - s.py) ** 2;
        if (d > best) {
          best = d;
          k = i;
        }
      }
    }
    const p = futevoleiCorner(c, k, m);
    return { by: 'ai', x: p.x, y: p.y, level };
  }

  result(s: FutevoleiState): DuelResult | null {
    if (!s.over) return null;
    return duelResult(s.playerPts, s.aiPts, this.config.starMargins);
  }
}
