import { RadioLayer, RadioRules, radioSteps, type RadioState, type RadioStationRules } from './rules';

/**
 * specs/radio.md "Zvuk" (P2): the synthesiser behind the sequencer. Pure TypeScript without DOM
 * so it runs in the AudioWorklet (worklet.ts) and in Node for the offline renders. Every voice is
 * a few multiplies per sample; nothing allocates per sample, only once per bar (rules.apply).
 */

/** Sound of one station (the P2 part of `radio.stations.<id>` in tuning). */
export interface RadioSound {
  bpm: number;
  swing: number;
  root: number;
  padOctave: number;
  leadOctave: number;
  leadWave: number;
  snare: boolean;
  kickLevel: number;
  kickDecay: number;
  clapLevel: number;
  hatLevel: number;
  hatOpen: number;
  bassLevel: number;
  bassCutoff: number;
  bassEnv: number;
  bassLen: number;
  bassWave: number;
  padLevel: number;
  padCutoff: number;
  padAttack: number;
  /** Steps of a chord stab; 0 = held chords that change with the bar's chord. */
  padLen: number;
  leadLevel: number;
  leadCutoff: number;
  leadLen: number;
  delayMix: number;
  reverbMix: number;
  pump: number;
  /** Loudness trim so every station sits at the same level (calibrated offline, spec "Hlasitost"). */
  gainDb: number;
}

export interface RadioStation {
  id: string;
  rules: RadioStationRules;
  sound: RadioSound;
}

/** Mixer numbers shared by all stations (`radio.*` in tuning). */
export interface RadioMix {
  fadeS: number;
  pauseFadeS: number;
  ceilingDb: number;
  masterDb: number;
  reverbSize: number;
  reverbDamp: number;
}

const TAU = Math.PI * 2;
const midiHz = (m: number) => 440 * Math.pow(2, (m - 69) / 12);
const dbGain = (db: number) => Math.pow(10, db / 20);
/** Per-sample multiplier that decays to 1/e in `s` seconds. */
const decay = (s: number, sr: number) => (s <= 0 ? 0 : Math.exp(-1 / (s * sr)));

/** Fast deterministic white noise in [-1, 1) (sound only, not the rules PRNG). */
class Noise {
  private x = 0x2545f491;
  next(): number {
    let x = this.x;
    x ^= x << 13;
    x ^= x >>> 17;
    x ^= x << 5;
    this.x = x;
    return (x | 0) / 2147483648;
  }
}

function blep(t: number, dt: number): number {
  if (t < dt) {
    t /= dt;
    return t + t - t * t - 1;
  }
  if (t > 1 - dt) {
    t = (t - 1) / dt;
    return t * t + t + t + 1;
  }
  return 0;
}

/** Band-limited oscillator: 0 sine, 1 triangle, 2 saw, 3 square. */
function osc(wave: number, ph: number, dt: number): number {
  switch (wave) {
    case 0:
      return Math.sin(TAU * ph);
    case 1:
      return ph < 0.5 ? 4 * ph - 1 : 3 - 4 * ph;
    case 2:
      return 2 * ph - 1 - blep(ph, dt);
    default: {
      let v = ph < 0.5 ? 1 : -1;
      v += blep(ph, dt);
      const p2 = ph + 0.5 >= 1 ? ph - 0.5 : ph + 0.5;
      v -= blep(p2, dt);
      return v;
    }
  }
}

/** Topology-preserving state variable filter (Zavalishin). */
class Svf {
  private ic1 = 0;
  private ic2 = 0;
  private a1 = 0;
  private a2 = 0;
  private a3 = 0;
  private k = 1;
  low = 0;
  band = 0;
  high = 0;

  set(fc: number, q: number, sr: number): void {
    const g = Math.tan((Math.PI * Math.min(fc, sr * 0.45)) / sr);
    this.k = 1 / q;
    this.a1 = 1 / (1 + g * (g + this.k));
    this.a2 = g * this.a1;
    this.a3 = g * this.a2;
  }

  run(x: number): void {
    const v3 = x - this.ic2;
    const v1 = this.a1 * this.ic1 + this.a2 * v3;
    const v2 = this.ic2 + this.a2 * this.ic1 + this.a3 * v3;
    this.ic1 = 2 * v1 - this.ic1;
    this.ic2 = 2 * v2 - this.ic2;
    this.low = v2;
    this.band = v1;
    this.high = x - this.k * v1 - v2;
  }
}

class Kick {
  private ph = 0;
  private amp = 0;
  private pitch = 0;
  private click = 0;
  private ampK = 0;
  private pitchK = 0;
  private clickK = 0;
  private last = 0;
  private tail = 0;
  private readonly tailK: number;
  constructor(private readonly sr: number) {
    this.tailK = decay(0.001, sr);
  }

  trigger(vel: number, decayS: number): void {
    // The previous hit's last sample dies in 1 ms instead of jumping to zero (no click).
    this.tail = this.last;
    this.amp = vel;
    this.pitch = 1;
    this.click = vel * 0.5;
    this.ph = 0;
    this.ampK = decay(decayS, this.sr);
    this.pitchK = decay(0.03, this.sr);
    this.clickK = decay(0.002, this.sr);
  }

  run(n: Noise): number {
    this.tail *= this.tailK;
    if (this.amp < 1e-4) return (this.last = this.tail);
    const f = 48 + 110 * this.pitch;
    this.ph += f / this.sr;
    if (this.ph >= 1) this.ph -= 1;
    const v = Math.tanh(1.6 * Math.sin(TAU * this.ph)) * this.amp + n.next() * this.click + this.tail;
    this.amp *= this.ampK;
    this.pitch *= this.pitchK;
    this.click *= this.clickK;
    return (this.last = v);
  }
}

/** Clap (three quick bursts through a band-pass) or snare (noise + tone). */
class Clap {
  private t = 0;
  private amp = 0;
  private tone = 0;
  private ph = 0;
  private readonly bp = new Svf();
  private readonly hp = new Svf();
  private ampK = 0;
  private toneK = 0;
  private snare = false;
  constructor(private readonly sr: number) {
    this.bp.set(1300, 1.2, sr);
    this.hp.set(1800, 0.7, sr);
  }

  trigger(vel: number, snare: boolean): void {
    this.snare = snare;
    this.t = 0;
    this.amp = vel;
    this.tone = snare ? vel * 0.9 : 0;
    this.ph = 0;
    this.ampK = decay(snare ? 0.11 : 0.13, this.sr);
    this.toneK = decay(0.045, this.sr);
  }

  run(n: Noise): number {
    if (this.amp < 1e-4) return 0;
    const ms = (this.t++ * 1000) / this.sr;
    let v: number;
    if (this.snare) {
      this.hp.run(n.next());
      this.ph += 185 / this.sr;
      if (this.ph >= 1) this.ph -= 1;
      v = this.hp.high * this.amp * 0.8 + Math.sin(TAU * this.ph) * this.tone;
      this.tone *= this.toneK;
    } else {
      this.bp.run(n.next());
      // Three short slaps before the tail.
      const burst = ms < 30 ? (ms % 10 < 1 ? 1 : Math.exp(-(ms % 10) / 2.5)) : 1;
      v = this.bp.band * this.amp * burst * 2.2;
    }
    this.amp *= this.ampK;
    return v;
  }
}

class Hat {
  private amp = 0;
  private ampK = 0;
  private readonly hp = new Svf();
  constructor(private readonly sr: number) {
    this.hp.set(7600, 0.9, sr);
  }

  trigger(vel: number, decayS: number): void {
    this.amp = vel;
    this.ampK = decay(decayS, this.sr);
  }

  run(n: Noise): number {
    if (this.amp < 1e-4) return 0;
    this.hp.run(n.next());
    const v = this.hp.high * this.amp;
    this.amp *= this.ampK;
    return v;
  }
}

/** Mono synth voice with a filter envelope (bass and lead). */
class Mono {
  private ph = 0;
  private sub = 0;
  private hz = 0;
  private amp = 0;
  private target = 0;
  private env = 0;
  private gate = 0;
  private envK = 0;
  private readonly lp = new Svf();
  private ctl = 0;
  constructor(private readonly sr: number) {}

  trigger(midi: number, gateSamples: number, envS: number): void {
    this.hz = midiHz(midi);
    this.target = 1;
    this.env = 1;
    this.gate = gateSamples;
    this.envK = decay(envS, this.sr);
  }

  run(wave: number, cutoff: number, envAmt: number, q: number, subMix: number): number {
    if (this.gate > 0) {
      this.gate--;
      if (this.gate <= 0) this.target = 0;
    }
    // ~2 ms attack, ~25 ms release: no clicks at note edges.
    this.amp += (this.target - this.amp) * (this.target > this.amp ? 0.012 : 0.0018);
    if (this.amp < 1e-5 && this.target === 0) return 0;
    const dt = this.hz / this.sr;
    this.ph += dt;
    if (this.ph >= 1) this.ph -= 1;
    this.sub += dt * 0.5;
    if (this.sub >= 1) this.sub -= 1;
    if ((this.ctl++ & 15) === 0) this.lp.set(cutoff * (1 + envAmt * this.env), q, this.sr);
    this.env *= this.envK;
    this.lp.run(osc(wave, this.ph, dt) + subMix * Math.sin(TAU * this.sub));
    return this.lp.low * this.amp;
  }
}

/** Chord pad: two detuned saws per note, stereo; held chords swell, stabs pluck and release. */
class Pad {
  private readonly ph = new Float64Array(16);
  private readonly hz = new Float64Array(16);
  private count = 0;
  private amp = 0;
  private atk = 0;
  private gate = -1;
  private release = false;
  private relK = 0;
  private readonly offK: number;
  private readonly stabK: number;
  private env = 0;
  private readonly envK: number;
  private readonly lpL = new Svf();
  private readonly lpR = new Svf();
  private lfo = 0;
  private ctl = 0;
  outL = 0;
  outR = 0;
  constructor(private readonly sr: number) {
    this.offK = decay(0.25, sr);
    this.stabK = decay(0.12, sr);
    this.envK = decay(0.12, sr);
  }

  private notes(midis: readonly number[]): void {
    this.release = false;
    if (this.amp < 1e-3) this.amp = 0;
    this.count = Math.min(8, midis.length);
    for (let i = 0; i < this.count; i++) {
      const f = midiHz(midis[i] as number);
      this.hz[2 * i] = f * 0.9965;
      this.hz[2 * i + 1] = f * 1.0035;
    }
  }

  /** Held chord: oscillators keep their phase (no click); from silence it swells in `attackS`. */
  chord(midis: readonly number[], attackS: number): void {
    this.notes(midis);
    this.gate = -1;
    this.atk = 1 / Math.max(1, attackS * this.sr);
  }

  /** A short chord hit of [gateSamples], then a quick release. */
  stab(midis: readonly number[], gateSamples: number): void {
    this.notes(midis);
    this.gate = Math.max(1, Math.round(gateSamples));
    this.atk = 1 / (0.004 * this.sr);
    this.env = 1;
  }

  /** Pad layer off: fades out in ~0.25 s. */
  off(): void {
    this.release = true;
    this.relK = this.offK;
  }

  run(cutoff: number): void {
    if (this.count === 0) {
      this.outL = this.outR = 0;
      return;
    }
    if (this.gate > 0 && --this.gate === 0) {
      this.release = true;
      this.relK = this.stabK;
    }
    if (this.release) {
      this.amp *= this.relK;
      if (this.amp < 1e-4) {
        this.count = 0;
        this.amp = 0;
        this.outL = this.outR = 0;
        return;
      }
    } else if (this.amp < 1) this.amp = Math.min(1, this.amp + this.atk);
    this.env *= this.envK;
    let l = 0;
    let r = 0;
    for (let i = 0; i < this.count * 2; i++) {
      const dt = (this.hz[i] as number) / this.sr;
      let p = (this.ph[i] as number) + dt;
      if (p >= 1) p -= 1;
      this.ph[i] = p;
      const v = 2 * p - 1 - blep(p, dt);
      if (i & 1) r += v;
      else l += v;
    }
    if ((this.ctl++ & 31) === 0) {
      this.lfo += (32 * 0.08) / this.sr;
      if (this.lfo >= 1) this.lfo -= 1;
      const c = cutoff * (1 + 0.35 * Math.sin(TAU * this.lfo) + 2 * this.env);
      this.lpL.set(c, 0.8, this.sr);
      this.lpR.set(c * 1.04, 0.8, this.sr);
    }
    const g = (this.amp * 0.5) / Math.sqrt(this.count);
    this.lpL.run(l);
    this.lpR.run(r);
    this.outL = this.lpL.low * g;
    this.outR = this.lpR.low * g;
  }
}

class Comb {
  private readonly buf: Float32Array;
  private i = 0;
  private store = 0;
  constructor(len: number) {
    this.buf = new Float32Array(len);
  }
  run(x: number, fb: number, damp: number): number {
    const y = this.buf[this.i] as number;
    this.store = y * (1 - damp) + this.store * damp;
    this.buf[this.i] = x + this.store * fb;
    if (++this.i >= this.buf.length) this.i = 0;
    return y;
  }
}

class Allpass {
  private readonly buf: Float32Array;
  private i = 0;
  constructor(len: number) {
    this.buf = new Float32Array(len);
  }
  run(x: number): number {
    const b = this.buf[this.i] as number;
    const y = b - x;
    this.buf[this.i] = x + b * 0.5;
    if (++this.i >= this.buf.length) this.i = 0;
    return y;
  }
}

/** Freeverb-style stereo reverb. */
class Reverb {
  private readonly cl: Comb[];
  private readonly cr: Comb[];
  private readonly al: Allpass[];
  private readonly ar: Allpass[];
  outL = 0;
  outR = 0;
  constructor(sr: number, private readonly fb: number, private readonly damp: number) {
    const k = sr / 44100;
    const combs = [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617];
    const aps = [556, 441, 341, 225];
    this.cl = combs.map((c) => new Comb(Math.round(c * k)));
    this.cr = combs.map((c) => new Comb(Math.round((c + 23) * k)));
    this.al = aps.map((a) => new Allpass(Math.round(a * k)));
    this.ar = aps.map((a) => new Allpass(Math.round((a + 23) * k)));
  }
  run(inL: number, inR: number): void {
    const x = (inL + inR) * 0.015;
    let l = 0;
    let r = 0;
    for (let i = 0; i < 8; i++) {
      l += (this.cl[i] as Comb).run(x, this.fb, this.damp);
      r += (this.cr[i] as Comb).run(x, this.fb, this.damp);
    }
    for (let i = 0; i < 4; i++) {
      l = (this.al[i] as Allpass).run(l);
      r = (this.ar[i] as Allpass).run(r);
    }
    this.outL = l;
    this.outR = r;
  }
}

/** Tempo-synced ping-pong delay with a darkening feedback path. */
class Delay {
  private readonly l: Float32Array;
  private readonly r: Float32Array;
  private i = 0;
  private len = 1;
  private lpL = 0;
  private lpR = 0;
  outL = 0;
  outR = 0;
  constructor(sr: number) {
    this.l = new Float32Array(Math.ceil(sr * 1.5));
    this.r = new Float32Array(Math.ceil(sr * 1.5));
  }
  setTime(samples: number): void {
    this.len = Math.max(1, Math.min(this.l.length - 1, Math.round(samples)));
  }
  run(inL: number, inR: number): void {
    let j = this.i - this.len;
    if (j < 0) j += this.l.length;
    const dl = this.l[j] as number;
    const dr = this.r[j] as number;
    this.lpL += (dl - this.lpL) * 0.35;
    this.lpR += (dr - this.lpR) * 0.35;
    this.l[this.i] = inL + this.lpR * 0.42;
    this.r[this.i] = inR * 0.3 + this.lpL * 0.42;
    if (++this.i >= this.l.length) this.i = 0;
    this.outL = dl;
    this.outR = dr;
  }
}

/** One station on the air: its rules state, voices and the current bar. */
class Channel {
  readonly rules = new RadioRules();
  state: RadioState;
  private readonly kick: Kick;
  private readonly clap: Clap;
  private readonly hat: Hat;
  private readonly bass: Mono;
  private readonly lead: Mono;
  private readonly pad: Pad;
  private readonly noise = new Noise();
  private readonly stepLen: number;
  private stepPos = 0;
  private step = radioSteps;
  private pump = 1;
  private readonly pumpK: number;
  private lastChord = Number.NaN;
  private lastPadMask = 0;
  private firstBar = true;
  /** Called when a new song starts (specs/radiotalk.md; not the bar the station was tuned in on). */
  onSong: (() => void) | null = null;
  gain = 0;
  fade = 0;
  outL = 0;
  outR = 0;
  sendDelayL = 0;
  sendRevL = 0;
  sendRevR = 0;

  constructor(
    readonly station: number,
    readonly s: RadioStation,
    stations: RadioStationRules[],
    seed: number,
    private readonly sr: number,
  ) {
    this.state = this.rules.init({ stations }, seed);
    this.state = this.rules.apply(this.state, { by: 'player', op: 'tune', station });
    this.kick = new Kick(sr);
    this.clap = new Clap(sr);
    this.hat = new Hat(sr);
    this.bass = new Mono(sr);
    this.lead = new Mono(sr);
    this.pad = new Pad(sr);
    this.stepLen = (sr * 60) / s.sound.bpm / 4;
    this.pumpK = 1 - Math.exp(-1 / (0.09 * sr));
    this.trim = dbGain(s.sound.gainDb);
  }

  private readonly trim: number;

  get stepSamples(): number {
    return this.stepLen;
  }

  private onStep(): void {
    if (this.step >= radioSteps) {
      this.step = 0;
      this.state = this.rules.apply(this.state, { by: 'player', op: 'bar' });
      const r = this.s.rules;
      const idx = this.state.bar - 1;
      if (!this.firstBar && idx % r.phrase === 0 && Math.floor(idx / r.phrase) % r.form.length === 0) this.onSong?.();
      this.firstBar = false;
    }
    const st = this.state;
    const snd = this.s.sound;
    const i = this.step;
    const bit = 1 << i;
    const m = st.mask;
    const rnd = 0.88 + 0.12 * Math.abs(this.noise.next());
    if (m & RadioLayer.kick && st.kick & bit) {
      this.kick.trigger(snd.kickLevel, snd.kickDecay);
      this.pump = 1 - snd.pump;
    }
    if (m & RadioLayer.clap && st.clap & bit) this.clap.trigger(snd.clapLevel * rnd, snd.snare);
    if (m & RadioLayer.hat && st.hat & bit) {
      const off = i % 4 === 2;
      this.hat.trigger(snd.hatLevel * (off ? 1 : 0.55) * rnd, off ? snd.hatOpen : 0.028);
    }
    if (m & RadioLayer.bass) {
      const b = st.bass[i] as number;
      if (b >= 0) this.bass.trigger(snd.root + b, snd.bassLen * this.stepLen, 0.08 + 0.02 * snd.bassLen);
    }
    if (m & RadioLayer.lead) {
      const l = st.lead[i] as number;
      if (l >= 0) this.lead.trigger(snd.root + 12 * snd.leadOctave + l, snd.leadLen * this.stepLen, 0.12 + 0.03 * snd.leadLen);
    }
    const padOn = (m & RadioLayer.pad) !== 0;
    if (snd.padLen > 0) {
      if (padOn && st.stab & bit) this.pad.stab(st.pad.map((p) => snd.root + 12 * snd.padOctave + p), snd.padLen * this.stepLen);
    } else if (i === 0) {
      if (padOn && (st.chord !== this.lastChord || !this.lastPadMask)) {
        this.pad.chord(st.pad.map((p) => snd.root + 12 * snd.padOctave + p), snd.padAttack);
        this.lastChord = st.chord;
      }
      if (!padOn && this.lastPadMask) this.pad.off();
      this.lastPadMask = padOn ? 1 : 0;
    }
    this.step++;
  }

  /** One stereo sample into out*, sends into send*. */
  run(): void {
    const snd = this.s.sound;
    if (this.stepPos <= 0) {
      this.onStep();
      // Swing: odd sixteenths come later by `swing` % of a step.
      const swing = (snd.swing / 100) * this.stepLen;
      this.stepPos += this.step % 2 === 1 ? this.stepLen + swing : this.stepLen - swing;
    }
    this.stepPos -= 1;
    this.pump += (1 - this.pump) * this.pumpK;
    const n = this.noise;
    const k = this.kick.run(n);
    const c = this.clap.run(n);
    const h = this.hat.run(n);
    const b = this.bass.run(snd.bassWave, snd.bassCutoff, snd.bassEnv, 1.1, 0.6) * snd.bassLevel;
    const l = this.lead.run(snd.leadWave, snd.leadCutoff, 1.5, 0.9, 0) * snd.leadLevel;
    this.pad.run(snd.padCutoff);
    const pl = this.pad.outL * snd.padLevel;
    const pr = this.pad.outR * snd.padLevel;
    const duck = this.pump;
    const t = this.trim;
    const mono = k + c + b * duck;
    this.outL = (mono + h * 0.8 + pl * duck + l * 0.9) * t;
    this.outR = (mono + h * 1.0 + pr * duck + l * 0.9) * t;
    this.sendDelayL = (l + (snd.padLen > 0 ? (pl + pr) * 0.5 : 0)) * snd.delayMix * t;
    this.sendRevL = (pl + l + c * 0.5 + h * 0.3) * snd.reverbMix * t;
    this.sendRevR = (pr + l + c * 0.5 + h * 0.3) * snd.reverbMix * t;
  }
}

/**
 * The radio: up to two stations on the air (the tuned one and the one fading out), the shared
 * reverb and delay, the master volume and a look-ahead limiter under `ceilingDb`.
 */
export class RadioSynth {
  private readonly channels: Channel[] = [];
  private readonly reverb: Reverb;
  private readonly delay: Delay;
  private readonly rulesList: RadioStationRules[];
  private seed: number;
  private volume = 0;
  private volumeTarget = 0;
  private running = 0;
  private runningTarget = 0;
  private readonly volK: number;
  private readonly runK: number;
  private readonly fadeStep: number;
  private readonly ceiling: number;
  private readonly master: number;
  private readonly look: Float32Array;
  private lookI = 0;
  private env = 0;
  private gain = 1;
  private readonly envK: number;
  private readonly gainK: number;
  private dcL = 0;
  private dcR = 0;
  private dcXl = 0;
  private dcXr = 0;
  /** Peak absolute output before the safety clip, for tests and the meter. */
  peak = 0;
  /** Songs started on the tuned station since this synth was made (specs/radiotalk.md). */
  songs = 0;
  private volStep = 0;

  constructor(
    readonly sr: number,
    readonly stations: RadioStation[],
    readonly mix: RadioMix,
    seed: number,
  ) {
    this.seed = seed >>> 0;
    this.rulesList = stations.map((s) => s.rules);
    this.reverb = new Reverb(sr, 0.7 + 0.28 * mix.reverbSize, mix.reverbDamp);
    this.delay = new Delay(sr);
    this.volK = 1 - Math.exp(-1 / (0.05 * sr));
    this.runK = 1 - Math.exp(-1 / (Math.max(0.005, mix.pauseFadeS / 4) * sr));
    this.fadeStep = 1 / Math.max(1, mix.fadeS * sr);
    this.ceiling = dbGain(mix.ceilingDb);
    this.master = dbGain(mix.masterDb);
    this.look = new Float32Array(Math.round(sr * 0.003) * 2);
    this.envK = Math.exp(-1 / (0.12 * sr));
    this.gainK = 1 - Math.exp(-1 / (0.0008 * sr));
  }

  /** Index of the tuned station, -1 when nothing is on the air. */
  get station(): number {
    const c = this.channels[this.channels.length - 1];
    return c ? c.station : -1;
  }

  /** The tuned station's sequencer state (tests, debug). */
  get state(): RadioState | null {
    return this.channels[this.channels.length - 1]?.state ?? null;
  }

  /** Tunes in station [i]: it fades in over `fadeS` while the previous one fades out. */
  tune(i: number): void {
    if (i < 0 || i >= this.stations.length) return;
    this.seed = (Math.imul(this.seed, 1664525) + 1013904223) >>> 0;
    const ch = new Channel(i, this.stations[i] as RadioStation, this.rulesList, this.seed, this.sr);
    ch.fade = this.channels.length === 0 || this.running < 1e-3 ? 1 : 0;
    // At most one station fades out; an older fading one is dropped.
    while (this.channels.length > 1) this.channels.shift();
    this.channels.push(ch);
    ch.onSong = () => {
      if (this.channels[this.channels.length - 1] === ch) this.songs++;
    };
    this.delay.setTime(3 * ch.stepSamples);
  }

  /** Master volume 0..1: smoothed over 50 ms, or a linear ramp over [fadeS] seconds. */
  setVolume(v: number, fadeS = 0): void {
    this.volumeTarget = Math.max(0, Math.min(1, v));
    this.volStep = fadeS > 0 ? Math.abs(this.volumeTarget - this.volume) / (fadeS * this.sr) : 0;
  }

  /** Plays or pauses: a pause fades out in `pauseFadeS`, then the sequencer stops where it was. */
  setRunning(on: boolean): void {
    this.runningTarget = on ? 1 : 0;
  }

  /** Renders [n] stereo frames into [l] and [r] from [offset]. */
  render(l: Float32Array, r: Float32Array, n: number, offset = 0): void {
    const look = this.look;
    const half = look.length / 2;
    for (let f = 0; f < n; f++) {
      this.running += (this.runningTarget - this.running) * this.runK;
      if (this.runningTarget === 0 && this.running < 1e-4) this.running = 0;
      if (this.volStep > 0) {
        const d = this.volumeTarget - this.volume;
        this.volume = Math.abs(d) <= this.volStep ? this.volumeTarget : this.volume + Math.sign(d) * this.volStep;
        if (this.volume === this.volumeTarget) this.volStep = 0;
      } else this.volume += (this.volumeTarget - this.volume) * this.volK;
      let x = 0;
      let y = 0;
      if (this.running > 0) {
        let dL = 0;
        let rL = 0;
        let rR = 0;
        const last = this.channels.length - 1;
        for (let c = 0; c <= last; c++) {
          const ch = this.channels[c] as Channel;
          ch.fade = c === last ? Math.min(1, ch.fade + this.fadeStep) : Math.max(0, ch.fade - this.fadeStep);
          // Equal-power cross-fade.
          const g = Math.sin((ch.fade * Math.PI) / 2);
          ch.run();
          x += ch.outL * g;
          y += ch.outR * g;
          dL += ch.sendDelayL * g;
          rL += ch.sendRevL * g;
          rR += ch.sendRevR * g;
        }
        if (last > 0 && (this.channels[0] as Channel).fade <= 0) this.channels.shift();
        this.delay.run(dL, 0);
        this.reverb.run(rL + this.delay.outL * 0.5, rR + this.delay.outR * 0.5);
        x += this.delay.outL + this.reverb.outL;
        y += this.delay.outR + this.reverb.outR;
      }
      // DC blocker.
      this.dcL = x - this.dcXl + 0.9995 * this.dcL;
      this.dcXl = x;
      this.dcR = y - this.dcXr + 0.9995 * this.dcR;
      this.dcXr = y;
      const g = this.master * this.volume * this.running;
      x = this.dcL * g;
      y = this.dcR * g;
      // Look-ahead limiter: the gain is computed on the input and applied 3 ms later.
      const a = Math.max(Math.abs(x), Math.abs(y));
      this.env = Math.max(a, this.env * this.envK);
      const want = this.env > this.ceiling ? this.ceiling / this.env : 1;
      this.gain += (want - this.gain) * (want < this.gain ? this.gainK : this.gainK * 0.02);
      const i2 = this.lookI * 2;
      const ox = look[i2] as number;
      const oy = look[i2 + 1] as number;
      look[i2] = x;
      look[i2 + 1] = y;
      if (++this.lookI >= half) this.lookI = 0;
      let ol = ox * this.gain;
      let or = oy * this.gain;
      const p = Math.max(Math.abs(ol), Math.abs(or));
      if (p > this.peak) this.peak = p;
      // Safety: soft knee above the ceiling, never past it.
      const c = this.ceiling;
      if (ol > c * 0.9 || ol < -c * 0.9) ol = Math.sign(ol) * (c * 0.9 + c * 0.1 * Math.tanh((Math.abs(ol) - c * 0.9) / (c * 0.1)));
      if (or > c * 0.9 || or < -c * 0.9) or = Math.sign(or) * (c * 0.9 + c * 0.1 * Math.tanh((Math.abs(or) - c * 0.9) / (c * 0.1)));
      l[offset + f] = ol;
      r[offset + f] = or;
    }
  }
}
