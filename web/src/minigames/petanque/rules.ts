import { Prng } from '../../rules/prng';
import type { TuningMinigamesPetanque } from '../../gen/tuning';
import { IllegalAction, withRng, type Rules, type RulesResult } from '../rules';
import { isqrt, off, shotVelocity, simulate, trunc, type Body, type World } from '../physics';

/** specs/minigames/petanque.md, version 1 (physics: specs/minigames/fyzika.md v1). */
export interface PetanqueConfig {
  laneW: number;
  laneH: number;
  circleY: number;
  bouleR: number;
  jackR: number;
  bouleM: number;
  jackM: number;
  jackDx: number;
  jackY0: number;
  jackY1: number;
  boules: number;
  target: number;
  maxEnds: number;
  eBody: number;
  decBoule: number;
  decJack: number;
  lobSpeed: number;
  maxSteps: number;
  scatterRoll: number[];
  scatterLob: number[];
  aiScatterRoll: number[];
  aiScatterLob: number[];
  aiRolls: number[];
  aiLobs: number[];
  aiLobCost: number;
  starMargins: number[];
}

export type Side = 'player' | 'ai';
export type ThrowKind = 'roll' | 'lob';

export interface Pt {
  x: number;
  y: number;
}

export interface Boule extends Pt {
  by: Side;
  /** False once it left the lane (dead). */
  on: boolean;
}

export interface PetanqueState {
  end: number;
  jack: Pt;
  /** Boules of this end in throwing order. */
  boules: Boule[];
  left: { player: number; ai: number };
  turn: Side;
  starter: Side;
  scores: { player: number; ai: number };
  /** The last throw and where it was really aimed after the scatter. */
  last: { by: '' | Side; kind: '' | ThrowKind; x: number; y: number };
  /** How the previous end finished: `winner` "" = no points; `void` = the jack left the lane. */
  lastEnd: { winner: '' | Side; pts: number; void: boolean };
  over: boolean;
  rng: number;
}

export type PetanqueThrow = { by: Side; op: 'throw'; kind: ThrowKind; x: number; y: number; level?: number };
export type PetanqueAction = PetanqueThrow | { by: 'timeout' };

export interface PetanqueResult extends RulesResult {
  playerPts: number;
  aiPts: number;
}

export function petanqueConfig(t: TuningMinigamesPetanque): PetanqueConfig {
  return {
    laneW: t.laneW,
    laneH: t.laneH,
    circleY: t.circleY,
    bouleR: t.bouleR,
    jackR: t.jackR,
    bouleM: t.bouleM,
    jackM: t.jackM,
    jackDx: t.jackDx,
    jackY0: t.jackY0,
    jackY1: t.jackY1,
    boules: t.boules,
    target: t.target,
    maxEnds: t.maxEnds,
    eBody: t.eBody,
    decBoule: t.decBoule,
    decJack: t.decJack,
    lobSpeed: t.lobSpeed,
    maxSteps: t.maxSteps,
    scatterRoll: [...t.scatterRoll],
    scatterLob: [...t.scatterLob],
    aiScatterRoll: [...t.aiScatterRoll],
    aiScatterLob: [...t.aiScatterLob],
    aiRolls: [...t.aiRolls],
    aiLobs: [...t.aiLobs],
    aiLobCost: t.aiLobCost,
    starMargins: [...t.starMargins],
  };
}

const opp = (s: Side): Side => (s === 'player' ? 'ai' : 'player');
const dist2 = (a: Pt, b: Pt): number => (a.x - b.x) ** 2 + (a.y - b.y) ** 2;

/** Centre of the throwing circle. */
export const circle = (c: PetanqueConfig): Pt => ({ x: trunc(c.laneW, 2), y: c.circleY });

const inside = (c: PetanqueConfig, x: number, y: number): boolean => x >= 0 && x <= c.laneW && y >= 0 && y <= c.laneH;

/** What one throw did, before the rules are applied. `boules` includes the thrown one (last). */
export interface ThrowOutcome {
  jack: Pt;
  jackOn: boolean;
  boules: Boule[];
}

/** Speed of a rolled boule that stops after `d` on an empty lane. */
export function rollSpeed(c: PetanqueConfig, d: number): number {
  const h = trunc(c.decBoule, 2);
  return Math.max(1, isqrt(2 * c.decBoule * d + h * h) - h);
}

/**
 * Builds the world of a throw at the exact point (x, y) (scatter already added) and simulates it.
 * Body 0 is the jack, body i + 1 boule i, the thrown boule last; `onStep` (UI) sees every step.
 */
export function simulateThrow(
  c: PetanqueConfig,
  jack: Pt,
  boules: Boule[],
  by: Side,
  kind: ThrowKind,
  x: number,
  y: number,
  onStep?: (bodies: Body[]) => void,
): ThrowOutcome {
  const o = circle(c);
  const v = shotVelocity(o.x, o.y, x, y, kind === 'roll' ? rollSpeed(c, isqrt(dist2(o, { x, y }))) : c.lobSpeed)!;
  const from = kind === 'roll' ? o : { x, y };
  const bodies: Body[] = [
    { x: jack.x, y: jack.y, vx: 0, vy: 0, r: c.jackR, m: c.jackM, on: true },
    ...boules.map((b) => ({ x: b.x, y: b.y, vx: 0, vy: 0, r: c.bouleR, m: c.bouleM, on: b.on })),
    { x: from.x, y: from.y, vx: v.vx, vy: v.vy, r: c.bouleR, m: c.bouleM, on: true },
  ];
  const world: World = {
    bodies,
    statics: [],
    eBody: c.eBody,
    capture(w) {
      for (const b of w.bodies) if (b.on && !inside(c, b.x, b.y)) off(b);
      return false;
    },
    dec: (i) => (i === 0 ? c.decJack : c.decBoule),
  };
  simulate(world, c.maxSteps, onStep && ((w) => onStep(w.bodies)));
  const owners = [...boules.map((b) => b.by), by];
  return {
    jack: { x: bodies[0]!.x, y: bodies[0]!.y },
    jackOn: bodies[0]!.on,
    boules: owners.map((w, i) => ({ by: w, x: bodies[i + 1]!.x, y: bodies[i + 1]!.y, on: bodies[i + 1]!.on })),
  };
}

/** Squared distance of a side's best boule to the jack, −1 when it has none on the lane. */
export function bestDist2(jack: Pt, boules: Boule[], side: Side): number {
  let best = -1;
  for (const b of boules) {
    if (b.by !== side || !b.on) continue;
    const d = dist2(b, jack);
    if (best < 0 || d < best) best = d;
  }
  return best;
}

/** Who holds the point and how many boules count for it. */
export function standing(jack: Pt, boules: Boule[]): { winner: '' | Side; pts: number } {
  const p = bestDist2(jack, boules, 'player'), a = bestDist2(jack, boules, 'ai');
  if (p === a) return { winner: '', pts: 0 };
  const winner: Side = a < 0 || (p >= 0 && p < a) ? 'player' : 'ai';
  const rival = winner === 'player' ? a : p;
  return { winner, pts: boules.filter((b) => b.by === winner && b.on && (rival < 0 || dist2(b, jack) < rival)).length };
}

/** Points of an end whose jack left the lane: the boules of the only side that still has some. */
function voidEnd(left: { player: number; ai: number }): { winner: '' | Side; pts: number } {
  if (left.player > 0 && left.ai === 0) return { winner: 'player', pts: left.player };
  if (left.ai > 0 && left.player === 0) return { winner: 'ai', pts: left.ai };
  return { winner: '', pts: 0 };
}

/** Aim points of the AI's rolls around the jack, in units of (bouleR + jackR) / 2. */
const ROLLS = [[0, -2], [0, 0], [-2, -1], [2, -1], [0, -4], [-3, 0], [3, 0], [0, 2], [0, -6]] as const;

export class PetanqueRules implements Rules<PetanqueState, PetanqueAction, PetanqueResult, PetanqueConfig> {
  readonly id = 'petanque';
  readonly specVersion = 1;
  private cfg: PetanqueConfig | null = null;

  init(config: PetanqueConfig, seed: number): PetanqueState {
    this.cfg = config;
    const { value: jack, rng } = withRng(new Prng(seed).state, (r) => this.placeJack(r));
    return {
      end: 1,
      jack,
      boules: [],
      left: { player: config.boules, ai: config.boules },
      turn: 'player',
      starter: 'player',
      scores: { player: 0, ai: 0 },
      last: { by: '', kind: '', x: 0, y: 0 },
      lastEnd: { winner: '', pts: 0, void: false },
      over: false,
      rng,
    };
  }

  get config(): PetanqueConfig {
    if (!this.cfg) throw new Error('petanque: init first');
    return this.cfg;
  }

  private placeJack(r: Prng): Pt {
    const c = this.config;
    const x = trunc(c.laneW, 2) + r.nextInt(2 * c.jackDx + 1) - c.jackDx;
    return { x, y: c.jackY0 + r.nextInt(c.jackY1 - c.jackY0 + 1) };
  }

  legalActions(): PetanqueAction[] {
    return [];
  }

  apply(s: PetanqueState, a: PetanqueAction): PetanqueState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true };
    const c = this.config, o = circle(c);
    if (
      a.op !== 'throw' || a.by !== s.turn || (a.kind !== 'roll' && a.kind !== 'lob') ||
      !Number.isInteger(a.x) || !Number.isInteger(a.y) || (a.by === 'player' && (a.y <= o.y || !c.scatterRoll[(a.level ?? 0) - 1]))
    ) throw new IllegalAction(this.id, a);
    let { x, y } = a;
    let rng = s.rng;
    if (a.by === 'player') {
      const sc = (a.kind === 'roll' ? c.scatterRoll : c.scatterLob)[a.level! - 1]!;
      const e = withRng(rng, (r) => ({ ex: r.nextInt(2 * sc + 1) - sc, ey: r.nextInt(2 * sc + 1) - sc }));
      x += e.value.ex;
      y += e.value.ey;
      rng = e.rng;
    }
    if (x === o.x && y === o.y) y += 1;
    const out = simulateThrow(c, s.jack, s.boules, a.by, a.kind, x, y);
    const left = { ...s.left };
    left[a.by]--;
    const n: PetanqueState = { ...s, jack: out.jack, boules: out.boules, left, last: { by: a.by, kind: a.kind, x, y }, rng };
    if (!out.jackOn) return this.finishEnd(n, voidEnd(left), true);
    if (left.player + left.ai === 0) return this.finishEnd(n, standing(out.jack, out.boules), false);
    // The side farther from the jack throws (no boule = farthest; level = the other side).
    const hold = standing(out.jack, out.boules).winner;
    let turn = opp(hold === '' ? a.by : hold);
    if (left[turn] === 0) turn = opp(turn);
    return { ...n, turn };
  }

  private finishEnd(s: PetanqueState, e: { winner: '' | Side; pts: number }, isVoid: boolean): PetanqueState {
    const c = this.config;
    const scores = { ...s.scores };
    if (e.winner !== '') scores[e.winner] += e.pts;
    const lastEnd = { winner: e.winner, pts: e.pts, void: isVoid };
    if (Math.max(scores.player, scores.ai) >= c.target || s.end >= c.maxEnds) return { ...s, scores, lastEnd, over: true };
    const starter = e.winner === '' ? s.starter : e.winner;
    const { value: jack, rng } = withRng(s.rng, (r) => this.placeJack(r));
    return {
      ...s, scores, lastEnd, rng, jack, starter, turn: starter, end: s.end + 1, boules: [], left: { player: c.boules, ai: c.boules },
    };
  }

  /** Value of an AI throw for the standing of the end (spec "AI" 3). */
  private value(s: PetanqueState, kind: ThrowKind, x: number, y: number): number {
    const c = this.config;
    const out = simulateThrow(c, s.jack, s.boules, 'ai', kind, x, y);
    const e = out.jackOn ? standing(out.jack, out.boules) : voidEnd({ player: s.left.player, ai: s.left.ai - 1 });
    const d2 = out.jackOn ? bestDist2(out.jack, out.boules, 'ai') : -1;
    const near = d2 < 0 ? 5000 : trunc(isqrt(d2), 1000);
    return (e.winner === 'ai' ? e.pts : -e.pts) * 10000 - near - (kind === 'lob' ? c.aiLobCost : 0);
  }

  aiAction(s: PetanqueState, level: number, ai: Prng): PetanqueAction {
    const c = this.config, o = circle(c);
    const u = trunc(c.bouleR + c.jackR, 2);
    const tries: Array<{ kind: ThrowKind; x: number; y: number }> = ROLLS.slice(0, c.aiRolls[level - 1]!).map(([i, j]) => ({
      kind: 'roll', x: s.jack.x + i * u, y: s.jack.y + j * u,
    }));
    const own = bestDist2(s.jack, s.boules, 'ai');
    s.boules
      .map((b, i) => ({ b, i, d: dist2(b, s.jack) }))
      .filter((e) => e.b.by === 'player' && e.b.on && (own < 0 || e.d < own))
      .sort((a, b) => a.d - b.d || a.i - b.i)
      .slice(0, c.aiLobs[level - 1]!)
      .forEach(({ b }) => {
        // Land one radius short of the boule, on the line from the circle.
        const L = Math.max(1, isqrt(dist2(b, o)));
        tries.push({ kind: 'lob', x: b.x - trunc((b.x - o.x) * c.bouleR, L), y: b.y - trunc((b.y - o.y) * c.bouleR, L) });
      });
    let best = tries[0]!, bestV = -Infinity;
    for (const k of tries) {
      const v = this.value(s, k.kind, k.x, k.y);
      if (v > bestV) {
        bestV = v;
        best = k;
      }
    }
    const sc = (best.kind === 'roll' ? c.aiScatterRoll : c.aiScatterLob)[level - 1]!;
    const ex = ai.nextInt(2 * sc + 1) - sc;
    const ey = ai.nextInt(2 * sc + 1) - sc;
    return { by: 'ai', op: 'throw', kind: best.kind, x: best.x + ex, y: best.y + ey };
  }

  result(s: PetanqueState): PetanqueResult | null {
    if (!s.over) return null;
    const { player, ai } = s.scores;
    const winner = player > ai ? 'player' : ai > player ? 'ai' : 'draw';
    const m = this.config.starMargins;
    const stars = winner !== 'player' ? 0 : player - ai >= m[0]! ? 3 : player - ai >= m[1]! ? 2 : 1;
    return { winner, stars, score: player, playerPts: player, aiPts: ai };
  }
}
