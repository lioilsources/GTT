import type { Prng } from '../rules/prng';
import type { TuningDrive } from '../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../minigames/rules';

/**
 * Quick 180 (J-turn) gate, specs/drive.md v3 "Brána otočky" (P0, vector module `drive`): decides
 * from integer inputs, one action per fixed drive step, when the spin starts, ends or is called
 * off. The spin itself is physics (Car.drive, step 3b, P1).
 */
export interface UturnConfig {
  minSpeedCms: number;
  minSteerPm: number;
  windowSteps: number;
  maxSteps: number;
  turnMrad: number;
  cooldownSteps: number;
}

export type UturnPhase = 'drive' | 'spin';
export type UturnLast = '' | 'start' | 'turn' | 'abort';

export interface UturnState {
  phase: UturnPhase;
  hb: boolean;
  held: number;
  dir: number;
  spin: number;
  cool: number;
  turns: number;
  aborts: number;
  last: UturnLast;
}

export type UturnAction = {
  by: 'player';
  op: 'step';
  handbrake: boolean;
  steerPm: number;
  speedCms: number;
  rotMrad: number;
  hit: boolean;
};

/** Config from tuning: seconds become fixed drive steps (round(s · step_hz)). */
export function uturnConfig(t: TuningDrive): UturnConfig {
  const u = t.uturn, steps = (s: number): number => Math.round(s * t.stepHz);
  return {
    minSpeedCms: Math.round(u.minMps * 100),
    minSteerPm: Math.round(u.minSteer * 1000),
    windowSteps: steps(u.windowS),
    maxSteps: steps(u.maxS),
    turnMrad: u.turnMrad,
    cooldownSteps: steps(u.cooldownS),
  };
}

export function uturnInit(): UturnState {
  return { phase: 'drive', hb: false, held: 0, dir: 0, spin: 0, cool: 0, turns: 0, aborts: 0, last: '' };
}

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);

/** One step of the gate; mutates and returns [s]. */
export function uturnStep(c: UturnConfig, s: UturnState, a: UturnAction): UturnState {
  s.last = '';
  s.cool = Math.max(0, s.cool - 1);
  s.held = a.handbrake ? (s.hb ? Math.min(s.held + 1, c.windowSteps + 1) : 0) : 0;
  s.hb = a.handbrake;
  if (s.phase === 'drive') {
    if (a.handbrake && s.held <= c.windowSteps && s.cool === 0 && a.speedCms >= c.minSpeedCms && Math.abs(a.steerPm) >= c.minSteerPm) {
      s.phase = 'spin';
      s.dir = a.steerPm > 0 ? -1 : 1;
      s.spin = 0;
      s.last = 'start';
    }
    return s;
  }
  s.spin++;
  let end: UturnLast = '';
  if (a.hit) end = 'abort';
  else if (a.rotMrad >= c.turnMrad) end = 'turn';
  else if (s.spin >= c.maxSteps) end = 'abort';
  if (end !== '') {
    if (end === 'turn') s.turns++;
    else s.aborts++;
    s.last = end;
    s.phase = 'drive';
    s.dir = 0;
    s.spin = 0;
    s.cool = c.cooldownSteps;
  }
  return s;
}

export class UturnRules implements Rules<UturnState, UturnAction, RulesResult, UturnConfig> {
  readonly id = 'drive';
  readonly specVersion = 3;
  private cfg: UturnConfig | null = null;

  get config(): UturnConfig {
    if (!this.cfg) throw new Error('drive: init first');
    return this.cfg;
  }

  init(config: UturnConfig, _seed: number): UturnState {
    this.cfg = config;
    return uturnInit();
  }

  legalActions(_s: UturnState): UturnAction[] {
    return [{ by: 'player', op: 'step', handbrake: false, steerPm: 0, speedCms: 0, rotMrad: 0, hit: false }];
  }

  apply(state: UturnState, a: UturnAction): UturnState {
    if (
      a.by !== 'player' || a.op !== 'step' || typeof a.handbrake !== 'boolean' || typeof a.hit !== 'boolean' ||
      !isInt(a.steerPm) || !isInt(a.speedCms) || !isInt(a.rotMrad) || a.steerPm < -1000 || a.steerPm > 1000 || a.rotMrad < 0
    ) {
      throw new IllegalAction(this.id, a);
    }
    return uturnStep(this.config, { ...state }, a);
  }

  aiAction(_s: UturnState, _level: number, _ai: Prng): UturnAction {
    throw new Error('drive: no opponent');
  }

  result(_s: UturnState): RulesResult | null {
    return null;
  }
}
