// Car radio of client W (specs/radio.md): the AudioWorklet with the sequencer and the synthesiser,
// the Radio phone app, the HUD button with its toast, play / duck / pause under overlays and the
// device setting in localStorage. Audio starts only inside a user gesture (autoplay policy).
import './radio.css';

import type { MessageKey } from '../gen/i18n';
import type { TuningRadio } from '../gen/tuning';
import { h } from '../minigames/dom';
import type { OverlayRegistry } from '../pause';
import { registerPhoneApp } from '../phone/phone';
import {
  hudCycle, padCycle, padToggle, parsePrefs, RADIO_PREFS_KEY, radioMix, radioOutput, radioStations, serializePrefs, stationGenreKey, stationNameKey,
  type RadioOutput, type RadioPrefs,
} from './stations';
import { ASSET_BASE_URL } from '../config';
import { talkCity, TalkSession } from './talkSession';
import type { RadioMessage } from './worklet';
import workletUrl from './worklet.ts?worker&url';

export * from './stations';

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

export interface RadioEnv {
  tuning: TuningRadio;
  t: T;
  overlays: OverlayRegistry;
  /** The HUD button row. */
  buttons: HTMLElement;
  /** The open phone app id, or null (home screen / closed). */
  phoneApp: () => string | null;
  /** City of this game: host breaks in its language (specs/radiotalk.md). */
  cityId: string;
}

export interface RadioFeature {
  /** Once per frame (also while a minigame is up): applies play / duck / pause. */
  update(dt: number): void;
  readonly prefs: RadioPrefs;
  /** The output mode now applied (tests, debug). */
  readonly output: RadioOutput | 'off';
  /**
   * The `radio` switch of specs/diag.md v2: off stops the radio and closes its AudioContext with
   * the worklet; on again it starts with the next gesture (the panel tap is one).
   */
  setDisabled(off: boolean): void;
  /** Share of one core the synthesis takes (0..1), null when it does not run. */
  readonly load: number | null;
  /** True while a host break plays (specs/radiotalk.md); the engine sound ducks under it. */
  readonly talking: boolean;
  /** Controller d-pad → / ← (specs/radio.md "UI"): next (1) / previous (−1) station without "off", with the toast. */
  padCycle(dir: 1 | -1): void;
  /** Controller X (specs/radio.md "UI"): on with the last station / off, with the toast. */
  toggle(): void;
}

const NOTE_SVG =
  '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M9 17.5V6.2l10-2.4v11.2a3 3 0 1 1-2-2.8V7.4L11 8.9v8.6a3 3 0 1 1-2-2.8z"/></svg>';

function storage(): Storage | null {
  try {
    return window.localStorage;
  } catch {
    return null;
  }
}

/** True when this browser can run the radio (AudioWorklet in a secure context). */
export function radioSupported(): boolean {
  return typeof AudioWorkletNode !== 'undefined' && typeof AudioContext !== 'undefined' && window.isSecureContext !== false;
}

export function installRadio(env: RadioEnv): RadioFeature {
  const { tuning, t } = env;
  const stations = radioStations(tuning);
  const ids = stations.map((s) => s.id);
  let prefs = parsePrefs(storage()?.getItem(RADIO_PREFS_KEY) ?? null, tuning, ids);
  const supported = radioSupported() && tuning.enabled;

  let ctx: AudioContext | null = null;
  let disabled = false;
  let load: number | null = null;
  let node: AudioWorkletNode | null = null;
  let tuned = -1;
  let applied: RadioOutput | 'off' | null = null;
  let appliedVolume = -1;
  // ---------- host breaks (specs/radiotalk.md)
  let talk: TalkSession | null = null;
  let talking: { sources: AudioBufferSourceNode[]; gain: GainNode } | null = null;
  const clips = new Map<string, Promise<AudioBuffer | null>>();
  const talkOn = tuning.talk.enabled;
  if (talkOn) {
    void fetch(`${ASSET_BASE_URL}assets/radio/talk.json`, { cache: 'no-cache' })
      .then((r) => (r.ok ? r.json() : null))
      .then((j: unknown) => {
        const c = talkCity(j, env.cityId);
        if (c) talk = new TalkSession(c, tuning.talk, (Math.random() * 0x100000000) >>> 0);
      })
      .catch(() => {});
  }
  const clip = (c: AudioContext, path: string): Promise<AudioBuffer | null> => {
    let p = clips.get(path);
    if (!p) {
      p = fetch(`${ASSET_BASE_URL}assets/${path}`)
        .then((r) => (r.ok ? r.arrayBuffer() : Promise.reject(new Error(String(r.status)))))
        .then((b) => c.decodeAudioData(b))
        .catch(() => null);
      clips.set(path, p);
    }
    return p;
  };
  const speechGain = (): number => prefs.volume * tuning.talk.gain * (mode() === 'duck' ? tuning.duck : 1);
  const stopTalk = (): void => {
    if (!talking) return;
    for (const s of talking.sources) {
      try {
        s.stop();
      } catch {
        // already ended
      }
    }
    talking.gain.disconnect();
    talking = null;
    appliedVolume = -1;
    apply(tuning.talk.fadeS);
  };
  /** A song ended on the tuned station: maybe a host break (only while it plays, not ducked). */
  const onSong = (): void => {
    const c = ctx;
    if (!talk || talking || !c || mode() !== 'play') return;
    const next = talk.song();
    if (!next) return;
    void Promise.all(next.map((p) => clip(c, p))).then(([intro, joke]) => {
      if (!intro || !joke || talking || mode() !== 'play') return;
      const gain = c.createGain();
      gain.gain.value = speechGain();
      gain.connect(c.destination);
      const t0 = c.currentTime + tuning.talk.fadeS;
      const a = c.createBufferSource();
      a.buffer = intro;
      const b = c.createBufferSource();
      b.buffer = joke;
      a.connect(gain);
      b.connect(gain);
      a.start(t0);
      b.start(t0 + intro.duration + tuning.talk.gapS);
      b.onended = () => {
        if (talking?.gain === gain) stopTalk();
      };
      talking = { sources: [a, b], gain };
      appliedVolume = -1;
      apply(tuning.talk.fadeS);
    });
  };

  const post = (m: RadioMessage): void => node?.port.postMessage(m);
  const save = (): void => {
    try {
      storage()?.setItem(RADIO_PREFS_KEY, serializePrefs(prefs));
    } catch {
      // Private mode or full storage: the choice lasts this visit only.
    }
  };

  /** Creates or resumes the audio graph; call only from a user gesture. */
  const ensureAudio = (): void => {
    if (!supported || disabled) return;
    if (ctx) {
      if (ctx.state === 'suspended') void ctx.resume().catch(() => {});
      return;
    }
    try {
      ctx = new AudioContext({ latencyHint: 'playback' });
    } catch {
      return;
    }
    const c = ctx;
    void c.audioWorklet
      .addModule(workletUrl)
      .then(() => {
        node = new AudioWorkletNode(c, 'metropole-radio', { numberOfInputs: 0, numberOfOutputs: 1, outputChannelCount: [2] });
        node.connect(c.destination);
        node.port.onmessage = (e: MessageEvent<{ type: string; value?: number }>) => {
          if (e.data.type === 'song') onSong();
          else if (e.data.type === 'load') load = e.data.value ?? null;
        };
        post({ type: 'init', stations, mix: radioMix(tuning), seed: (Math.random() * 0x100000000) >>> 0 });
        tuned = -1;
        applied = null;
        apply();
      })
      .catch(() => {
        node = null;
      });
    void c.resume().catch(() => {});
  };

  const mode = (): RadioOutput | 'off' =>
    prefs.on && !disabled ? radioOutput(env.overlays.kinds, env.phoneApp(), typeof document !== 'undefined' && document.hidden) : 'off';

  /** Sends what changed: the station, run / stop, the volume ([fadeS] = a ramp for host breaks). */
  function apply(fadeS = 0): void {
    if (!node) return;
    const m = mode();
    // A pause or the radio off drops a host break; a duck lowers it with the music.
    if (talking && m !== 'play' && m !== 'duck') stopTalk();
    if (talking) talking.gain.gain.value = speechGain();
    const idx = Math.max(0, ids.indexOf(prefs.station));
    if (prefs.on && idx !== tuned) {
      post({ type: 'tune', station: idx });
      tuned = idx;
    }
    if (m !== applied) {
      post({ type: 'run', on: m === 'play' || m === 'duck' });
      applied = m;
    }
    const v = (m === 'duck' ? prefs.volume * tuning.duck : prefs.volume) * (talking ? tuning.talk.duck : 1);
    if (v !== appliedVolume) {
      post({ type: 'volume', value: v, fadeS });
      appliedVolume = v;
    }
  }

  // ---------- toast and HUD button
  const toast = h('div.pill', { id: 'radio-toast', hidden: true });
  document.body.append(toast);
  let toastS = 0;
  const showToast = (): void => {
    toast.textContent = prefs.on
      ? t('radioToast', { station: t(stationNameKey(prefs.station)), genre: t(stationGenreKey(prefs.station)) })
      : t(supported ? 'radioOff' : 'radioUnsupported');
    toast.hidden = false;
    toastS = tuning.toastS;
  };
  const btn = h('button.round', { id: 'btn-radio', type: 'button' });
  btn.innerHTML = NOTE_SVG;
  btn.title = t('radioNext');
  btn.setAttribute('aria-label', t('radioNext'));
  const paintBtn = (): void => void btn.classList.toggle('on', prefs.on && supported);
  paintBtn();
  env.buttons.append(btn);

  const listeners: Array<() => void> = [];
  const changed = (): void => {
    save();
    paintBtn();
    apply();
    for (const l of listeners) l();
  };
  const setPrefs = (p: RadioPrefs): void => {
    prefs = p;
    if (p.on) ensureAudio();
    changed();
  };
  /** Applies a change of the HUD button or the controller and shows the toast. */
  const press = (next: (p: RadioPrefs) => RadioPrefs): void => {
    if (supported) setPrefs(next(prefs));
    showToast();
  };
  btn.addEventListener('click', () => press((p) => hudCycle(p, ids)));

  // Saved as on: start with the first gesture anywhere (autoplay policy).
  const firstGesture = (): void => {
    if (prefs.on) ensureAudio();
    window.removeEventListener('pointerdown', firstGesture, true);
    window.removeEventListener('keydown', firstGesture, true);
  };
  if (prefs.on && supported) {
    window.addEventListener('pointerdown', firstGesture, true);
    window.addEventListener('keydown', firstGesture, true);
  }
  // A hidden tab has no frames: pause right away, not on the next frame.
  document.addEventListener('visibilitychange', () => apply());

  // ---------- the Radio app (specs/radio.md "UI")
  registerPhoneApp('radio', (host) => {
    const rows = stations.map((s) =>
      h('button.radio-row', { type: 'button', onclick: () => setPrefs({ ...prefs, on: true, station: s.id }) },
        h('span.radio-name', {}, t(stationNameKey(s.id))),
        h('span.radio-genre', {}, `${t(stationGenreKey(s.id))} · ${t('radioBpm', { bpm: s.sound.bpm })}`)));
    const play = h('button.radio-play', { type: 'button', onclick: () => setPrefs({ ...prefs, on: !prefs.on }) });
    const vol = h('input.radio-volume', { type: 'range', min: '0', max: '100', step: '1', 'aria-label': t('radioVolume') });
    vol.value = String(Math.round(prefs.volume * 100));
    vol.addEventListener('input', () => {
      prefs = { ...prefs, volume: Number(vol.value) / 100 };
      changed();
    });
    const paint = (): void => {
      stations.forEach((s, i) => void rows[i]!.classList.toggle('on', prefs.on && prefs.station === s.id));
      play.textContent = t(prefs.on ? 'radioStop' : 'radioPlay');
    };
    paint();
    listeners.push(paint);
    host.append(
      h('div.radio-app', {},
        ...(supported ? [] : [h('p.radio-note', {}, t('radioUnsupported'))]),
        h('div.radio-list', {}, ...rows),
        h('div.radio-controls', {}, play, h('label.radio-vol', {}, h('span', {}, t('radioVolume')), vol)),
        h('p.radio-note', {}, t('radioPrivacy')),
        h('p.radio-note', {}, t('radioCredits'))));
    return () => {
      const i = listeners.indexOf(paint);
      if (i >= 0) listeners.splice(i, 1);
    };
  });

  return {
    update(dt) {
      // Before the first gesture there is no audio graph yet; apply() then does nothing.
      apply();
      if (toastS > 0 && (toastS -= dt) <= 0) toast.hidden = true;
    },
    get prefs() {
      return prefs;
    },
    get output() {
      return mode();
    },
    get load() {
      const m = mode();
      return node && (m === 'play' || m === 'duck') ? load : null;
    },
    get talking() {
      return talking !== null;
    },
    padCycle: (dir) => press((p) => padCycle(p, ids, dir)),
    toggle: () => press(padToggle),
    setDisabled(off) {
      if (off === disabled) return;
      disabled = off;
      if (off) {
        apply();
        if (talking) stopTalk();
        const c = ctx;
        node?.disconnect();
        node = null;
        ctx = null;
        load = null;
        tuned = -1;
        applied = null;
        appliedVolume = -1;
        if (c) void c.close().catch(() => {});
      } else if (prefs.on) {
        ensureAudio();
      }
    },
  };
}
