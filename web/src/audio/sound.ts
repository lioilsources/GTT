/**
 * Pure glue of the engine and tyre sound (specs/audio.md "Ve hře"): when it plays, the device
 * setting and the P0 action of a drive step. No DOM, no WebAudio.
 */
import type { TuningEngineAudio } from '../gen/tuning';
import type { AudioAction } from './rules';

export type EngineOutput = 'play' | 'duck' | 'pause';

/** pause: the world stands or the page is hidden; duck: the radio speaks; play otherwise. */
export function engineOutput(paused: boolean, hidden: boolean, talking: boolean): EngineOutput {
  if (paused || hidden) return 'pause';
  return talking ? 'duck' : 'play';
}

export interface SoundPrefs {
  engine: boolean;
  engineVolume: number;
  tyres: boolean;
  tyresVolume: number;
}

export const SOUND_PREFS_KEY = 'metropole:sound';

export function defaultSoundPrefs(t: TuningEngineAudio): SoundPrefs {
  return { engine: true, engineVolume: t.engineVolume, tyres: true, tyresVolume: t.tyresVolume };
}

const vol = (v: unknown, d: number): number => (typeof v === 'number' && Number.isFinite(v) ? Math.min(1, Math.max(0, v)) : d);

/** Reads the setting text; an unreadable text or field is the default, volumes are clamped to 0..1. */
export function parseSoundPrefs(text: string | null, t: TuningEngineAudio): SoundPrefs {
  const d = defaultSoundPrefs(t);
  if (text === null) return d;
  try {
    const j = JSON.parse(text) as unknown;
    if (j === null || typeof j !== 'object') return d;
    const o = j as Record<string, unknown>;
    return {
      engine: typeof o['engine'] === 'boolean' ? o['engine'] : d.engine,
      engineVolume: vol(o['engineVolume'], d.engineVolume),
      tyres: typeof o['tyres'] === 'boolean' ? o['tyres'] : d.tyres,
      tyresVolume: vol(o['tyresVolume'], d.tyresVolume),
    };
  } catch {
    return d;
  }
}

export function serializeSoundPrefs(p: SoundPrefs): string {
  return JSON.stringify({ engine: p.engine, engineVolume: p.engineVolume, tyres: p.tyres, tyresVolume: p.tyresVolume });
}

/** What the car did in its last drive step (spec "Akce"). */
export interface CarSample {
  forwardSpeed: number;
  accel: number;
  /** spec.power × powerScale: the engine force at full throttle (m/s²). */
  power: number;
  fullThrottle: boolean;
  rearSlip: number;
  braking: boolean;
  surface: string;
}

export function audioAction(c: CarSample): AudioAction {
  const throttlePm = c.fullThrottle ? 1000 : c.accel > 0 && c.power > 0 ? Math.min(1000, Math.floor((1000 * c.accel) / c.power)) : 0;
  return {
    by: 'player',
    op: 'step',
    speedCms: Math.floor(c.forwardSpeed * 100),
    throttlePm: Math.max(0, throttlePm),
    slipCms: Math.max(0, Math.floor(c.rearSlip * 100)),
    brake: c.braking,
    surface: c.surface,
  };
}
