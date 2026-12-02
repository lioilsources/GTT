import type { Prng } from '../rules/prng';
import type { TuningDrive } from '../gen/tuning';
import type { Drivetrain } from './drivetrain';
import { IllegalAction, type Rules, type RulesResult } from '../minigames/rules';

/**
 * Quick 180 (J-turn) and donut gate, specs/drive.md v6 "Brána otočky a donutu" (P0, vector module
 * `drive`): decides from integer inputs, one action per fixed drive step, when the spin or the donut
 * starts, ends or is called off. The motion itself is physics (Car.drive, steps 3b and 3c, P1).
 */
export interface UturnConfig {
  minSpeedCms: number;
  minSteerPm: number;
  windowSteps: number;
  maxSteps: number;
  turnMrad: number;
  cooldownSteps: number;
  /** v5 donut. */
  donutMaxCms: number;
  donutSteerPm: number;
  lapMrad: number;
  /** v6: throttle (boost) keeps the donut going without the handbrake (rear-wheel drive). */
  throttleHold: boolean;
}

export type UturnPhase = 'drive' | 'spin' | 'donut';
export type UturnLast = '' | 'start' | 'turn' | 'abort' | 'donut' | 'lap' | 'donutEnd';

export interface UturnState {
  phase: UturnPhase;
  hb: boolean;
  held: number;
  dir: number;
  spin: number;
  cool: number;
  turns: number;
  aborts: number;
  donuts: number;
  lap: number;
  laps: number;
  last: UturnLast;
}

export type UturnAction = {
  by: 'player';
  op: 'step';
  handbrake: boolean;
  /** v6: boost or the throttle key is held. */
  throttle: boolean;
  steerPm: number;
  speedCms: number;
  rotMrad: number;
  hit: boolean;
};

/**
 * Config from tuning: seconds become fixed drive steps (round(s · step_hz)); v6 `throttleHold` from
 * the car's drivetrain ([d] null = no drivetrain, false).
 */
export function uturnConfig(t: TuningDrive, d: Drivetrain | null = null): UturnConfig {
  const u = t.uturn, steps = (s: number): number => Math.round(s * t.stepHz);
  return {
    minSpeedCms: Math.round(u.minMps * 100),
    minSteerPm: Math.round(u.minSteer * 1000),
    windowSteps: steps(u.windowS),
    maxSteps: steps(u.maxS),
    turnMrad: u.turnMrad,
    cooldownSteps: steps(u.cooldownS),
    donutMaxCms: Math.round(t.donut.maxMps * 100),
    donutSteerPm: Math.round(t.donut.minSteer * 1000),
    lapMrad: t.donut.lapMrad,
    throttleHold: d?.donutThrottleHold ?? false,
  };
}

export function uturnInit(): UturnState {
  return { phase: 'drive', hb: false, held: 0, dir: 0, spin: 0, cool: 0, turns: 0, aborts: 0, donuts: 0, lap: 0, laps: 0, last: '' };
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
    } else if (a.handbrake && s.cool === 0 && Math.abs(a.speedCms) <= c.donutMaxCms && Math.abs(a.steerPm) >= c.donutSteerPm) {
      // v5 donut: slow or standing, handbrake + full lock.
      s.phase = 'donut';
      s.dir = a.steerPm > 0 ? -1 : 1;
      s.lap = 0;
      s.donuts++;
      s.last = 'donut';
    }
    return s;
  }
  if (s.phase === 'donut') {
    if (a.hit) {
      s.phase = 'drive';
      s.dir = 0;
      s.last = 'abort';
      s.aborts++;
      s.cool = c.cooldownSteps;
    } else if ((!a.handbrake && !(c.throttleHold && a.throttle)) || Math.abs(a.steerPm) < c.donutSteerPm) {
      s.phase = 'drive';
      s.dir = 0;
      s.last = 'donutEnd';
    } else {
      s.dir = a.steerPm > 0 ? -1 : 1;
      if (a.rotMrad >= (s.lap + 1) * c.lapMrad) {
        s.lap++;
        s.laps++;
        s.last = 'lap';
      }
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
  readonly specVersion = 6;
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
    return [{ by: 'player', op: 'step', handbrake: false, throttle: false, steerPm: 0, speedCms: 0, rotMrad: 0, hit: false }];
  }

  apply(state: UturnState, a: UturnAction): UturnState {
    if (
      a.by !== 'player' || a.op !== 'step' || typeof a.handbrake !== 'boolean' || typeof a.throttle !== 'boolean' || typeof a.hit !== 'boolean' ||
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
