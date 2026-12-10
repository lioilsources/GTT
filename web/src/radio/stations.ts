import type { MessageKey } from '../gen/i18n';
import type { TuningRadio } from '../gen/tuning';
import type { OverlayKind } from '../pause';
import type { RadioStationRules } from './rules';
import type { RadioMix, RadioSound, RadioStation } from './synth';

/**
 * Pure glue of the radio (specs/radio.md "Ve hře"): stations from tuning, when it plays, the device
 * setting and the HUD cycle. No DOM, no audio.
 */

/** One station as tuning has it (every `radio.stations.<id>` has the same fields). */
interface TuningStation extends RadioStationRules, Omit<RadioSound, 'snare'> {
  snare: boolean;
}

/** Stations in dial order (the key order of `radio.stations`). */
export function radioStations(t: TuningRadio): RadioStation[] {
  return Object.entries(t.stations as unknown as Record<string, TuningStation>).map(([id, s]) => ({
    id,
    rules: {
      scale: [...s.scale], degrees: [...s.degrees], keys: [...s.keys], phrase: s.phrase, form: [...s.form], fill: [...s.fill],
      kick: [...s.kick], clap: [...s.clap], hat: [...s.hat], stab: [...s.stab], bass: [...s.bass], lead: [...s.lead],
      bassMoves: [...s.bassMoves], leadTones: [...s.leadTones], padTones: [...s.padTones],
    },
    sound: {
      bpm: s.bpm, swing: s.swing, root: s.root, padOctave: s.padOctave, leadOctave: s.leadOctave, leadWave: s.leadWave,
      bassWave: s.bassWave, snare: s.snare, kickLevel: s.kickLevel, kickDecay: s.kickDecay, clapLevel: s.clapLevel,
      hatLevel: s.hatLevel, hatOpen: s.hatOpen, bassLevel: s.bassLevel, bassCutoff: s.bassCutoff, bassEnv: s.bassEnv,
      bassLen: s.bassLen, padLevel: s.padLevel, padCutoff: s.padCutoff, padAttack: s.padAttack, padLen: s.padLen,
      leadLevel: s.leadLevel, leadCutoff: s.leadCutoff, leadLen: s.leadLen, delayMix: s.delayMix, reverbMix: s.reverbMix,
      pump: s.pump, gainDb: s.gainDb,
    },
  }));
}

export function radioMix(t: TuningRadio): RadioMix {
  return { fadeS: t.fadeS, pauseFadeS: t.pauseFadeS, ceilingDb: t.ceilingDb, masterDb: t.masterDb, reverbSize: t.reverbSize, reverbDamp: t.reverbDamp };
}

export const stationNameKey = (id: string): MessageKey => `radioStation_${id}` as MessageKey;
export const stationGenreKey = (id: string): MessageKey => `radioGenre_${id}` as MessageKey;

// ---------- when it plays

export type RadioOutput = 'play' | 'duck' | 'pause';

/** Overlays under which the radio keeps playing, quieter (spec "Kdy hraje"). */
const ducking: ReadonlySet<string> = new Set(['photo', 'postcard', 'dialogue', 'arrival', 'booth', 'shop', 'travel']);

/**
 * play | duck | pause for the open overlays (specs/pause.md kinds). The phone with the Radio app
 * open plays; any other pausing overlay pauses; pause wins over duck.
 */
export function radioOutput(open: Iterable<OverlayKind>, phoneApp: string | null, hidden = false): RadioOutput {
  if (hidden) return 'pause';
  let duck = false;
  for (const k of open) {
    if (k === 'toast') continue;
    if (k === 'phone') {
      if (phoneApp !== 'radio') return 'pause';
      continue;
    }
    if (ducking.has(k)) duck = true;
    else return 'pause';
  }
  return duck ? 'duck' : 'play';
}

// ---------- device setting

export interface RadioPrefs {
  on: boolean;
  station: string;
  volume: number;
}

export const RADIO_PREFS_KEY = 'metropole:radio';

export function defaultPrefs(t: TuningRadio, ids: readonly string[]): RadioPrefs {
  return { on: false, station: ids[0] ?? '', volume: t.volume };
}

/** Reads the setting text; anything unreadable is the default, an unknown station the first one. */
export function parsePrefs(text: string | null, t: TuningRadio, ids: readonly string[]): RadioPrefs {
  const d = defaultPrefs(t, ids);
  if (!text) return d;
  try {
    const j = JSON.parse(text) as Record<string, unknown>;
    if (typeof j !== 'object' || j === null) return d;
    const volume = typeof j['volume'] === 'number' && Number.isFinite(j['volume']) ? Math.max(0, Math.min(1, j['volume'])) : d.volume;
    const station = typeof j['station'] === 'string' && ids.includes(j['station']) ? j['station'] : d.station;
    return { on: j['on'] === true, station, volume };
  } catch {
    return d;
  }
}

export function serializePrefs(p: RadioPrefs): string {
  return JSON.stringify({ on: p.on, station: p.station, volume: Math.round(p.volume * 100) / 100 });
}

/**
 * The HUD tap (spec "UI"): off → on with the last station; playing → the next station; after the
 * last one → off.
 */
export function hudCycle(p: RadioPrefs, ids: readonly string[]): RadioPrefs {
  if (!p.on) return { ...p, on: true };
  const i = ids.indexOf(p.station);
  if (i < 0 || i + 1 >= ids.length) return { ...p, on: false, station: ids[0] ?? p.station };
  return { ...p, station: ids[i + 1] as string };
}

/**
 * Controller d-pad → / ← (spec "UI", specs/gamepad.md v2): no "off" position. Off → on with the last
 * station; playing → the next / previous station, wrapping around (after the last the first, before
 * the first the last).
 */
export function padCycle(p: RadioPrefs, ids: readonly string[], dir: 1 | -1): RadioPrefs {
  if (!p.on) return { ...p, on: true, station: ids.includes(p.station) ? p.station : (ids[0] ?? p.station) };
  const n = ids.length;
  if (n === 0) return p;
  const i = ids.indexOf(p.station);
  const next = i < 0 ? 0 : (i + dir + n) % n;
  return { ...p, station: ids[next] as string };
}

/** Controller X (spec "UI"): off → on with the last station, on → off. */
export function padToggle(p: RadioPrefs): RadioPrefs {
  return { ...p, on: !p.on };
}
