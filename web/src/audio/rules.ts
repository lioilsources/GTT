import type { Prng } from '../rules/prng';
import type { Tuning } from '../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../minigames/rules';

/**
 * Engine and tyre sound, specs/audio.md v1 (P0, vector module `audio`): a virtual gearbox, rpm and
 * load of the engine, squeal and rumble of the tyres, from integer inputs once per fixed drive step.
 * The sound made of it is P2 (./synth.ts).
 */
export interface AudioConfig {
  gearCms: number[];
  idleRpm: number;
  maxRpm: number;
  upLowRpm: number;
  upHighRpm: number;
  downRpm: number;
  revRpm: number;
  stopCms: number;
  loadStepPm: number;
  rpmUpStep: number;
  rpmDownStep: number;
  shiftSteps: number;
  slipMinCms: number;
  slipFullCms: number;
  squealMinPm: number;
  brakePm: number;
  brakeMinCms: number;
  attackPm: number;
  releasePm: number;
}

export interface AudioState {
  gear: number;
  rpm: number;
  load: number;
  shift: number;
  squeal: number;
  rumble: number;
  last: '' | 'up' | 'down';
}

export type AudioAction = {
  by: 'player';
  op: 'step';
  speedCms: number;
  throttlePm: number;
  slipCms: number;
  brake: boolean;
  surface: string;
};

/** Engine character of one car (tuning `engine_audio.classes` / `engine_audio.cars`). */
export interface EngineProfile {
  kind: 'piston' | 'electric' | 'none';
  cyl: number;
  idleRpm: number;
  maxRpm: number;
  gears: number;
  pitch: number;
  rough: number;
  tone: number;
  gain: number;
}

interface RawProfile {
  kind: string;
  cyl: number;
  idle_rpm: number;
  max_rpm: number;
  gears: number;
  pitch: number;
  rough: number;
  tone: number;
  gain: number;
}

const profileOf = (p: RawProfile): EngineProfile => ({
  kind: p.kind === 'electric' || p.kind === 'none' ? p.kind : 'piston',
  cyl: p.cyl,
  idleRpm: p.idle_rpm,
  maxRpm: p.max_rpm,
  gears: p.gears,
  pitch: p.pitch,
  rough: p.rough,
  tone: p.tone,
  gain: p.gain,
});

/** Profile of a car: `engine_audio.cars.<id>`, else its class, else `sedan` (spec "Config"). */
export function engineProfile(t: Tuning, carId: string, carClass: string): EngineProfile {
  const e = t.engineAudio;
  const cars = e.cars.toJson() as Record<string, RawProfile>;
  const classes = e.classes.toJson() as Record<string, RawProfile>;
  return profileOf(cars[carId] ?? classes[carClass] ?? (classes['sedan'] as RawProfile));
}

/** The P0 config of the driven car ([topSpeed] m/s after garage upgrades). */
export function audioConfig(t: Tuning, p: EngineProfile, topSpeed: number): AudioConfig {
  const e = t.engineAudio, hz = t.drive.stepHz;
  const topCms = Math.round(topSpeed * 100);
  const gearCms: number[] = [];
  for (let g = 1; g <= p.gears; g++) gearCms.push(Math.max(1, Math.round(topCms * e.topMargin * Math.pow(g / p.gears, e.gearCurve))));
  const perStep = (total: number, s: number): number => Math.max(1, Math.round(total / (s * hz)));
  return {
    gearCms,
    idleRpm: p.idleRpm,
    maxRpm: p.maxRpm,
    upLowRpm: Math.round(e.upLow * p.maxRpm),
    upHighRpm: Math.round(e.upHigh * p.maxRpm),
    downRpm: Math.round(e.down * p.maxRpm),
    revRpm: Math.round(e.rev * p.maxRpm),
    stopCms: Math.round(e.stopMps * 100),
    loadStepPm: perStep(1000, e.loadS),
    rpmUpStep: perStep(p.maxRpm, e.rpmUpS),
    rpmDownStep: perStep(p.maxRpm, e.rpmDownS),
    shiftSteps: Math.round(e.shiftS * hz),
    slipMinCms: Math.round(t.skids.minSlipMps * 100),
    slipFullCms: Math.round(e.fullSlipMps * 100),
    squealMinPm: Math.round(e.squealMin * 1000),
    brakePm: Math.round(e.brakeSqueal * 1000),
    brakeMinCms: Math.round(t.skids.brakeMinMps * 100),
    attackPm: perStep(1000, e.attackS),
    releasePm: perStep(1000, e.releaseS),
  };
}

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);

const CONFIG_INTS = [
  'idleRpm', 'maxRpm', 'upLowRpm', 'upHighRpm', 'downRpm', 'revRpm', 'stopCms', 'loadStepPm', 'rpmUpStep', 'rpmDownStep',
  'shiftSteps', 'slipMinCms', 'slipFullCms', 'squealMinPm', 'brakePm', 'brakeMinCms', 'attackPm', 'releasePm',
] as const;

/** Throws when [c] breaks the spec's "init selže" list. */
export function checkAudioConfig(c: AudioConfig): void {
  const bad = (): never => {
    throw new Error('audio: bad config');
  };
  if (!Array.isArray(c.gearCms) || c.gearCms.length === 0) bad();
  let prev = 0;
  for (const g of c.gearCms) {
    if (!isInt(g) || g <= prev) bad();
    prev = g;
  }
  for (const k of CONFIG_INTS) if (!isInt(c[k])) bad();
  if (c.idleRpm < 0 || c.idleRpm >= c.maxRpm) bad();
  if (c.downRpm >= c.upLowRpm || c.upLowRpm > c.upHighRpm || c.upHighRpm > c.maxRpm) bad();
  if (c.slipMinCms >= c.slipFullCms) bad();
  if (c.squealMinPm < 0 || c.squealMinPm > 1000 || c.brakePm < 0 || c.brakePm > 1000) bad();
  if (c.loadStepPm < 1 || c.rpmUpStep < 1 || c.rpmDownStep < 1 || c.attackPm < 1 || c.releasePm < 1 || c.shiftSteps < 0) bad();
}

export function audioInit(c: AudioConfig): AudioState {
  return { gear: 1, rpm: c.idleRpm, load: 0, shift: 0, squeal: 0, rumble: 0, last: '' };
}

const clamp = (x: number, lo: number, hi: number): number => Math.min(hi, Math.max(lo, x));
const approach = (x: number, target: number, up: number, down: number): number =>
  x < target ? Math.min(target, x + up) : Math.max(target, x - down);

/** One step (spec "Pravidla step"); mutates and returns [s]. Integers in, integers out. */
export function audioStep(c: AudioConfig, s: AudioState, a: AudioAction): AudioState {
  s.last = '';
  s.shift = Math.max(0, s.shift - 1);
  s.load += clamp(a.throttlePm - s.load, -c.loadStepPm, c.loadStepPm);
  const v = Math.abs(a.speedCms), G = c.gearCms.length;
  const r = (g: number): number => Math.floor((v * c.maxRpm) / (c.gearCms[g - 1] as number));
  if (v < c.stopCms || a.speedCms < 0) {
    s.gear = 1;
  } else if (s.shift === 0) {
    const up = c.upLowRpm + Math.floor(((c.upHighRpm - c.upLowRpm) * s.load) / 1000);
    if (s.gear < G && r(s.gear) >= up) {
      s.gear++;
      s.last = 'up';
      s.shift = c.shiftSteps;
    } else if (s.gear > 1 && r(s.gear) < c.downRpm) {
      s.gear--;
      s.last = 'down';
      s.shift = c.shiftSteps;
    }
  }
  const launch = s.gear === 1 ? c.idleRpm + Math.floor(((c.revRpm - c.idleRpm) * s.load) / 1000) : c.idleRpm;
  const target = Math.min(v < c.stopCms ? launch : Math.max(launch, r(s.gear)), c.maxRpm);
  s.rpm += clamp(target - s.rpm, -c.rpmDownStep, c.rpmUpStep);
  let sq = 0;
  if (a.slipCms >= c.slipMinCms) {
    const span = c.slipFullCms - c.slipMinCms;
    sq = c.squealMinPm + Math.floor(((1000 - c.squealMinPm) * Math.min(a.slipCms - c.slipMinCms, span)) / span);
  }
  if (a.brake && v > c.brakeMinCms) sq = Math.max(sq, c.brakePm);
  const hard = a.surface === 'asphalt';
  s.squeal = approach(s.squeal, hard ? sq : 0, c.attackPm, c.releasePm);
  s.rumble = approach(s.rumble, hard ? 0 : sq, c.attackPm, c.releasePm);
  return s;
}

export class AudioRules implements Rules<AudioState, AudioAction, RulesResult, AudioConfig> {
  readonly id = 'audio';
  readonly specVersion = 1;
  private cfg: AudioConfig | null = null;

  get config(): AudioConfig {
    if (!this.cfg) throw new Error('audio: init first');
    return this.cfg;
  }

  init(config: AudioConfig, _seed: number): AudioState {
    checkAudioConfig(config);
    this.cfg = config;
    return audioInit(config);
  }

  legalActions(_s: AudioState): AudioAction[] {
    return [{ by: 'player', op: 'step', speedCms: 0, throttlePm: 0, slipCms: 0, brake: false, surface: 'asphalt' }];
  }

  apply(state: AudioState, a: AudioAction): AudioState {
    if (
      a.by !== 'player' || a.op !== 'step' || !isInt(a.speedCms) || !isInt(a.throttlePm) || !isInt(a.slipCms) ||
      typeof a.brake !== 'boolean' || typeof a.surface !== 'string' || a.surface === '' ||
      a.throttlePm < 0 || a.throttlePm > 1000 || a.slipCms < 0
    ) {
      throw new IllegalAction(this.id, a);
    }
    return audioStep(this.config, { ...state }, a);
  }

  aiAction(_s: AudioState, _level: number, _ai: Prng): AudioAction {
    throw new Error('audio: no opponent');
  }

  result(_s: AudioState): RulesResult | null {
    return null;
  }
}
