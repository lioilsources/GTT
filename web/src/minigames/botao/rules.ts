import { Prng } from '../../rules/prng';
import type { TuningMinigamesBotao } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';
import { clamp, isqrt, normalizedAim, off, rect, shotVelocity, simulate, trunc, type Body, type World } from '../physics';

/** specs/minigames/botao.md, version 1 (physics: specs/minigames/fyzika.md v1). */
export interface BotaoConfig {
  w: number;
  h: number;
  ballR: number;
  buttonR: number;
  ballM: number;
  buttonM: number;
  goalHalf: number;
  formation: number[];
  eBody: number;
  eWall: number;
  decBall: number;
  decButton: number;
  maxSpeed: number;
  maxSteps: number;
  goals: number;
  maxFlicks: number;
  aiCandidates: number[];
  aiScatter: number[];
  aiPowerBase: number;
  aiPowerPerM: number;
  starMargins: number[];
}

export type Side = 'player' | 'ai';

export interface Pt {
  x: number;
  y: number;
}

export interface BotaoLast {
  by: '' | Side;
  b: number;
  goal: '' | Side;
}

export interface BotaoState {
  ball: Pt;
  player: Pt[];
  ai: Pt[];
  turn: Side;
  playerGoals: number;
  aiGoals: number;
  flicks: number;
  last: BotaoLast;
  over: boolean;
}

export type BotaoFlick = { by: Side; op: 'flick'; b: number; x: number; y: number; power: number };
export type BotaoAction = BotaoFlick | { by: 'timeout' };

export interface BotaoResult extends RulesResult {
  playerGoals: number;
  aiGoals: number;
}

/** Wall thickness (spec "Hřiště", T). */
const T = 20000;

export function botaoConfig(t: TuningMinigamesBotao): BotaoConfig {
  return {
    w: t.w,
    h: t.h,
    ballR: t.ballR,
    buttonR: t.buttonR,
    ballM: t.ballM,
    buttonM: t.buttonM,
    goalHalf: t.goalHalf,
    formation: [...t.formation],
    eBody: t.eBody,
    eWall: t.eWall,
    decBall: t.decBall,
    decButton: t.decButton,
    maxSpeed: t.maxSpeed,
    maxSteps: t.maxSteps,
    goals: t.goals,
    maxFlicks: t.maxFlicks,
    aiCandidates: [...t.aiCandidates],
    aiScatter: [...t.aiScatter],
    aiPowerBase: t.aiPowerBase,
    aiPowerPerM: t.aiPowerPerM,
    starMargins: [...t.starMargins],
  };
}

const opp = (s: Side): Side => (s === 'player' ? 'ai' : 'player');

/** Buttons per team. */
export const teamSize = (c: BotaoConfig): number => Math.floor(c.formation.length / 2);

/** Home spot of button i of a side (the AI mirrors the player's formation). */
export function home(c: BotaoConfig, side: Side, i: number): Pt {
  const x = c.formation[2 * i]!, y = c.formation[2 * i + 1]!;
  return side === 'player' ? { x, y } : { x: c.w - x, y: c.h - y };
}

export function kickoff(c: BotaoConfig): { ball: Pt; player: Pt[]; ai: Pt[] } {
  const n = teamSize(c);
  return {
    ball: { x: Math.floor(c.w / 2), y: Math.floor(c.h / 2) },
    player: Array.from({ length: n }, (_, i) => home(c, 'player', i)),
    ai: Array.from({ length: n }, (_, i) => home(c, 'ai', i)),
  };
}

/** Index of a side's button b in the physics world. */
export const bodyIndex = (c: BotaoConfig, side: Side, b: number): number => 1 + b + (side === 'ai' ? teamSize(c) : 0);

/** What one flick did, before the rules are applied. */
export interface FlickOutcome {
  bodies: Body[];
  goal: '' | Side;
}

/** Builds the world of a flick and simulates it; `onStep` (UI) sees the bodies after every step. */
export function simulateFlick(
  c: BotaoConfig,
  s: BotaoState,
  by: Side,
  b: number,
  ax: number,
  ay: number,
  power: number,
  onStep?: (bodies: Body[]) => void,
): FlickOutcome {
  const { w, h } = c;
  const mid = Math.floor(w / 2), g = c.goalHalf;
  const btn = (p: Pt): Body => ({ x: p.x, y: p.y, vx: 0, vy: 0, r: c.buttonR, m: c.buttonM, on: true });
  const bodies: Body[] = [
    { x: s.ball.x, y: s.ball.y, vx: 0, vy: 0, r: c.ballR, m: c.ballM, on: true },
    ...s.player.map(btn),
    ...s.ai.map(btn),
  ];
  const me = bodies[bodyIndex(c, by, b)]!;
  const v = shotVelocity(me.x, me.y, ax, ay, trunc(power * c.maxSpeed, 100))!;
  me.vx = v.vx;
  me.vy = v.vy;
  let goal: '' | Side = '';
  const e = c.eWall;
  const world: World = {
    bodies,
    statics: [
      rect(-T, -T, 0, h + T, e),
      rect(w, -T, w + T, h + T, e),
      rect(0, -T, mid - g, 0, e),
      rect(mid + g, -T, w, 0, e),
      rect(0, h, mid - g, h + T, e),
      rect(mid + g, h, w, h + T, e),
    ],
    eBody: c.eBody,
    capture(wd) {
      for (let i = 0; i < wd.bodies.length; i++) {
        const o = wd.bodies[i]!;
        if (!o.on || (o.y >= 0 && o.y <= h) || Math.abs(o.x - mid) > g) continue;
        off(o);
        if (i === 0) {
          goal = o.y < 0 ? 'ai' : 'player';
          return true;
        }
      }
      return false;
    },
    dec: (i) => (i === 0 ? c.decBall : c.decButton),
  };
  simulate(world, c.maxSteps, onStep && ((wd) => onStep(wd.bodies)));
  return { bodies, goal };
}

/** Applies a whole flick (simulation and rules 2–4) by `by`, ignoring whose turn it is. */
export function playFlick(c: BotaoConfig, s: BotaoState, by: Side, b: number, ax: number, ay: number, power: number): BotaoState {
  const out = simulateFlick(c, s, by, b, ax, ay, power);
  const n = teamSize(c);
  let { playerGoals, aiGoals } = s;
  let pos: { ball: Pt; player: Pt[]; ai: Pt[] };
  let turn: Side;
  if (out.goal !== '') {
    if (out.goal === 'player') playerGoals++;
    else aiGoals++;
    pos = kickoff(c);
    turn = opp(out.goal);
  } else {
    const at = (side: Side, i: number): Pt => {
      const o = out.bodies[bodyIndex(c, side, i)]!;
      return o.on ? { x: o.x, y: o.y } : home(c, side, i);
    };
    pos = {
      ball: { x: out.bodies[0]!.x, y: out.bodies[0]!.y },
      player: Array.from({ length: n }, (_, i) => at('player', i)),
      ai: Array.from({ length: n }, (_, i) => at('ai', i)),
    };
    turn = opp(by);
  }
  const flicks = s.flicks + 1;
  const over = playerGoals >= c.goals || aiGoals >= c.goals || flicks >= c.maxFlicks;
  return { ...pos, turn, playerGoals, aiGoals, flicks, last: { by, b, goal: out.goal }, over };
}

interface Candidate {
  b: number;
  x: number;
  y: number;
  power: number;
  ease: number;
}

export class BotaoRules implements Rules<BotaoState, BotaoAction, BotaoResult, BotaoConfig> {
  readonly id = 'botao';
  readonly specVersion = 1;
  private cfg: BotaoConfig | null = null;

  init(config: BotaoConfig, _seed?: number): BotaoState {
    this.cfg = config;
    return {
      ...kickoff(config),
      turn: 'player',
      playerGoals: 0,
      aiGoals: 0,
      flicks: 0,
      last: { by: '', b: -1, goal: '' },
      over: false,
    };
  }

  get config(): BotaoConfig {
    if (!this.cfg) throw new Error('botao: init first');
    return this.cfg;
  }

  legalActions(): BotaoAction[] {
    return [];
  }

  apply(s: BotaoState, a: BotaoAction): BotaoState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true };
    const n = teamSize(this.config);
    const ok =
      a.op === 'flick' && a.by === s.turn &&
      [a.b, a.x, a.y, a.power].every((v) => Number.isInteger(v)) &&
      a.b >= 0 && a.b < n && a.power >= 1 && a.power <= 100;
    if (!ok) throw new IllegalAction(this.id, a);
    const me = (a.by === 'player' ? s.player : s.ai)[a.b]!;
    if (a.x === me.x && a.y === me.y) throw new IllegalAction(this.id, a);
    return playFlick(this.config, s, a.by, a.b, a.x, a.y, a.power);
  }

  /** The AI's candidate flicks before sorting (specs "AI" 1–2). */
  candidates(s: BotaoState): Candidate[] {
    const c = this.config;
    const mid = Math.floor(c.w / 2), g2 = Math.floor(c.goalHalf / 2);
    const targets: Pt[] = [{ x: mid, y: 0 }, { x: mid - g2, y: 0 }, { x: mid + g2, y: 0 }];
    const B = s.ball;
    const reach = c.ballR + c.buttonR;
    const list: Candidate[] = [];
    s.ai.forEach((P, b) => {
      for (const T of targets) {
        const L = isqrt((T.x - B.x) ** 2 + (T.y - B.y) ** 2);
        if (L === 0) continue;
        const gx = B.x - trunc((T.x - B.x) * reach, L), gy = B.y - trunc((T.y - B.y) * reach, L);
        const Lc = isqrt((gx - P.x) ** 2 + (gy - P.y) ** 2);
        if (Lc === 0) continue;
        const ease = Lc + L;
        const power = clamp(c.aiPowerBase + trunc(ease * c.aiPowerPerM, 100000), 20, 100);
        list.push({ b, x: gx, y: gy, power, ease });
      }
    });
    return list;
  }

  /** Value of a simulated AI flick (specs "AI" 4). */
  private value(before: BotaoState, after: BotaoState): number {
    if (after.aiGoals > before.aiGoals) return 100000;
    if (after.playerGoals > before.playerGoals) return -100000;
    const mid = Math.floor(this.config.w / 2);
    return -isqrt((after.ball.x - mid) ** 2 + after.ball.y ** 2);
  }

  aiAction(s: BotaoState, level: number, ai: Prng): BotaoAction {
    const c = this.config;
    const sorted = this.candidates(s)
      .map((k, i) => ({ k, i }))
      .sort((a, b) => a.k.ease - b.k.ease || a.i - b.i)
      .map((e) => e.k);
    const tried = sorted.slice(0, c.aiCandidates[level - 1]!);
    let best: { b: number; x: number; y: number; power: number };
    if (tried.length === 0) {
      best = { b: 0, x: s.ball.x, y: s.ball.y, power: 50 };
    } else {
      let bestV = -Infinity;
      best = tried[0]!;
      for (const k of tried) {
        const v = this.value(s, playFlick(c, s, 'ai', k.b, k.x, k.y, k.power));
        if (v > bestV) {
          bestV = v;
          best = k;
        }
      }
    }
    const me = s.ai[best.b]!;
    const sc = c.aiScatter[level - 1]!;
    const n = normalizedAim(me.x, me.y, best.x, best.y) ?? { x: best.x, y: best.y };
    const ex = ai.nextInt(2 * sc + 1) - sc;
    const ey = ai.nextInt(2 * sc + 1) - sc;
    return { by: 'ai', op: 'flick', b: best.b, x: n.x + ex, y: n.y + ey, power: best.power };
  }

  result(s: BotaoState): BotaoResult | null {
    if (!s.over) return null;
    const { playerGoals, aiGoals } = s;
    const winner = playerGoals > aiGoals ? 'player' : aiGoals > playerGoals ? 'ai' : 'draw';
    const m = playerGoals - aiGoals;
    const sm = this.config.starMargins;
    const stars = winner !== 'player' ? 0 : m >= sm[0]! ? 3 : m >= sm[1]! ? 2 : 1;
    return { winner, stars, score: playerGoals, playerGoals, aiGoals };
  }
}
