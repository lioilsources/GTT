// Engine and tyre sound of client W (specs/audio.md): the P0 module `audio` on the main thread
// (a few integers per drive step), the synthesiser in an AudioWorklet of its own AudioContext,
// the device setting in localStorage and the "Zvuk" block of the Settings app.
import './audio.css';

import type { MessageKey } from '../gen/i18n';
import type { Tuning } from '../gen/tuning';
import type { DriveWorld } from '../drive/driveWorld';
import { fullThrottle } from '../drive/controls';
import { h } from '../minigames/dom';
import { audioConfig, AudioRules, engineProfile, type AudioState, type EngineProfile } from './rules';
import {
  audioAction, engineOutput, parseSoundPrefs, serializeSoundPrefs, SOUND_PREFS_KEY, type EngineOutput, type SoundPrefs,
} from './sound';
import type { EngineMessage } from './worklet';
import workletUrl from './worklet.ts?worker&url';

export * from './sound';
export { audioConfig, AudioRules, engineProfile } from './rules';

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

export interface EngineAudioEnv {
  tuning: Tuning;
  t: T;
  drive: DriveWorld;
  /** True while the radio speaks (specs/radiotalk.md): engine and tyres duck. */
  talking: () => boolean;
}

export interface EngineAudioFeature {
  /** Once per frame after the drive: [steps] fixed steps ran; [paused] = the world stands. */
  update(steps: number, paused: boolean): void;
  /** The Settings block (two rows: switch and volume each). */
  settings(): HTMLElement;
  /** The `audio` perf switch (specs/diag.md v2): off closes the AudioContext with the worklet. */
  setDisabled(off: boolean): void;
  readonly prefs: SoundPrefs;
  /** The P0 state of the driven car (tests, debug). */
  readonly state: AudioState | null;
  readonly output: EngineOutput | 'off';
  /** Share of one core the synthesis takes, null when it does not run. */
  readonly load: number | null;
}

function storage(): Storage | null {
  try {
    return window.localStorage;
  } catch {
    return null;
  }
}

export function installEngineAudio(env: EngineAudioEnv): EngineAudioFeature {
  const { tuning, t, drive } = env;
  const e = tuning.engineAudio;
  let prefs = parseSoundPrefs(storage()?.getItem(SOUND_PREFS_KEY) ?? null, e);
  const supported = e.enabled && typeof AudioWorkletNode !== 'undefined' && typeof AudioContext !== 'undefined';
  let disabled = false;
  let ctx: AudioContext | null = null;
  let node: AudioWorkletNode | null = null;
  let load: number | null = null;
  let profile: EngineProfile | null = null;
  let carKey = '';
  const rules = new AudioRules();
  let state: AudioState | null = null;
  let applied: EngineOutput | 'off' | null = null;
  let appliedVol = '';
  let paused = false;

  const post = (m: EngineMessage): void => node?.port.postMessage(m);
  // Tank thumps (specs/audio.md "Rána"): drained every frame, one per ram.sound.min_gap_s, none in a pause.
  let lastThump = -Infinity;
  const thumps = (isPaused: boolean): void => {
    const imp = drive.ram.impacts;
    const r = tuning.ram.sound;
    if (!isPaused) {
      for (const i of imp) {
        if (drive.time - lastThump < r.minGapS) continue;
        lastThump = drive.time;
        post({ type: 'thump', a: r.gain * Math.min(1, i.mps / r.fullMps) * (i.chain ? r.chainGain : 1) });
      }
    }
    imp.length = 0;
  };
  const on = (): boolean => prefs.engine || prefs.tyres;
  const mode = (): EngineOutput | 'off' =>
    !on() || disabled ? 'off' : engineOutput(paused, typeof document !== 'undefined' && document.hidden, env.talking());

  /** A new car (boarding, garage): its profile and a fresh P0 state (spec "Krokování"). */
  const syncCar = (): void => {
    const s = drive.car.spec;
    const key = `${s.id}|${s.top_speed}`;
    if (key === carKey && state) return;
    carKey = key;
    profile = engineProfile(tuning, s.id, s.class);
    state = rules.init(audioConfig(tuning, profile, s.top_speed), 0);
    post({ type: 'profile', profile });
  };

  /** Creates or resumes the audio graph; call only from a user gesture. */
  const ensureAudio = (): void => {
    if (!supported || disabled || !on()) return;
    if (ctx) {
      if (ctx.state === 'suspended') void ctx.resume().catch(() => {});
      return;
    }
    try {
      ctx = new AudioContext({ latencyHint: 'interactive' });
    } catch {
      return;
    }
    const c = ctx;
    syncCar();
    void c.audioWorklet
      .addModule(workletUrl)
      .then(() => {
        if (ctx !== c || !profile) return;
        node = new AudioWorkletNode(c, 'metropole-engine', { numberOfInputs: 0, numberOfOutputs: 1, outputChannelCount: [2] });
        node.connect(c.destination);
        node.port.onmessage = (ev: MessageEvent<{ type: string; value?: number }>) => {
          if (ev.data.type === 'load') load = ev.data.value ?? null;
        };
        post({ type: 'init', profile, mix: { master: e.master, smoothS: e.smoothS } });
        applied = null;
        appliedVol = '';
        apply();
      })
      .catch(() => {
        node = null;
      });
    void c.resume().catch(() => {});
  };

  const apply = (): void => {
    if (!node) return;
    const m = mode();
    if (m !== applied) {
      post({ type: 'run', on: m === 'play' || m === 'duck', fadeS: e.pauseFadeS });
      applied = m;
    }
    const duck = m === 'duck' ? e.talkDuck : 1;
    const ev = prefs.engine ? prefs.engineVolume * duck : 0, tv = prefs.tyres ? prefs.tyresVolume * duck : 0;
    const key = `${ev}|${tv}`;
    if (key !== appliedVol) {
      post({ type: 'volumes', engine: ev, tyres: tv });
      appliedVol = key;
    }
  };

  const save = (): void => {
    try {
      storage()?.setItem(SOUND_PREFS_KEY, serializeSoundPrefs(prefs));
    } catch {
      // Private mode or full storage: the choice lasts this visit only.
    }
  };
  const setPrefs = (p: SoundPrefs): void => {
    prefs = p;
    save();
    ensureAudio();
    apply();
  };

  // Autoplay policy: the context starts with the first gesture anywhere (and resumes on later ones).
  const gesture = (): void => ensureAudio();
  if (supported && typeof window !== 'undefined') {
    window.addEventListener('pointerdown', gesture, true);
    window.addEventListener('keydown', gesture, true);
    // A hidden tab has no frames: pause right away, not on the next frame.
    document.addEventListener('visibilitychange', () => apply());
  }

  return {
    update(steps, isPaused) {
      paused = isPaused;
      if (disabled || !on()) {
        apply();
        return;
      }
      syncCar();
      thumps(isPaused);
      const s = state;
      if (s && steps > 0 && !isPaused) {
        const c = drive.car, inp = drive.input;
        const a = audioAction({
          forwardSpeed: c.forwardSpeed,
          accel: c.accel,
          power: c.spec.power * c.powerScale,
          fullThrottle: fullThrottle(inp, tuning.drive),
          rearSlip: c.rearSlip,
          braking: c.braking,
          surface: c.layer === 0 ? drive.surface : 'asphalt',
        });
        let next = s;
        for (let i = 0; i < steps; i++) next = rules.apply(next, a);
        state = next;
        post({ type: 'control', rpm: next.rpm, load: next.load, shift: next.shift, squeal: next.squeal, rumble: next.rumble });
      }
      apply();
    },
    settings() {
      const row = (label: MessageKey, onKey: 'engine' | 'tyres', volKey: 'engineVolume' | 'tyresVolume'): HTMLElement => {
        const box = h('input.sound-on', { type: 'checkbox', 'aria-label': t(label) });
        box.checked = prefs[onKey];
        box.addEventListener('change', () => setPrefs({ ...prefs, [onKey]: box.checked }));
        const vol = h('input.sound-volume', { type: 'range', min: '0', max: '100', step: '1', 'aria-label': t(label) });
        vol.value = String(Math.round(prefs[volKey] * 100));
        vol.addEventListener('input', () => setPrefs({ ...prefs, [volKey]: Number(vol.value) / 100 }));
        return h('div.sound-row', {}, h('label.sound-label', {}, box, h('span', {}, t(label))), vol);
      };
      return h('div.sound-settings', {},
        h('p.sound-title', {}, t('soundTitle')),
        row('soundEngine', 'engine', 'engineVolume'),
        row('soundTyres', 'tyres', 'tyresVolume'));
    },
    setDisabled(off) {
      if (off === disabled) return;
      disabled = off;
      if (off) {
        const c = ctx;
        node?.disconnect();
        node = null;
        ctx = null;
        load = null;
        applied = null;
        appliedVol = '';
        if (c) void c.close().catch(() => {});
      }
    },
    get prefs() {
      return prefs;
    },
    get state() {
      return state;
    },
    get output() {
      return mode();
    },
    get load() {
      const m = mode();
      return node && (m === 'play' || m === 'duck') ? load : null;
    },
  };
}
