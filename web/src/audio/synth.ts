/**
 * Engine and tyre synthesiser, specs/audio.md v1 "Zvuk" (P2). Pure (no DOM, no WebAudio): the
 * AudioWorklet and the offline render use it alike, and packages/drive_core has the same code
 * in Dart. Mono; the caller copies it to both channels.
 */
import type { EngineProfile } from './rules';

/** Controls from the P0 state (once per frame). */
export interface SynthControl {
  rpm: number;
  /** Promille. */
  load: number;
  /** Steps of the shift left (> 0 = cut the load). */
  shift: number;
  squeal: number;
  rumble: number;
}

export interface SynthMix {
  master: number;
  smoothS: number;
}

const TAU = Math.PI * 2;
/** Samples between retunes of the body resonances. */
const RES_EVERY = 64;
const ENGINE_LEVEL = 3;

interface Res {
  g: number;
  a1: number;
  a2: number;
}

/** Two-pole resonator at [f] Hz with quality [q]; gain normalised to ~1 at the peak. */
function resonator(f: number, q: number, sr: number): Res {
  const w = (TAU * Math.min(f, sr * 0.45)) / sr;
  const r = Math.exp(-w / (2 * q));
  return { g: (1 - r * r) * 0.5, a1: 2 * r * Math.cos(w), a2: r * r };
}

/** Length of the tank thump (specs/audio.md "Rána"). */
const THUMP_S = 0.25;

export class EngineSynth {
  private profile: EngineProfile;
  private maxRpm: number;
  private readonly cylVar: number[] = [];
  // Smoothed controls.
  private rpm = 0;
  private load = 0;
  private sq = 0;
  private rum = 0;
  private engineVol = 0;
  private tyresVol = 0;
  private run = 0;
  // Targets.
  private tRpm = 0;
  private tLoad = 0;
  private tSq = 0;
  private tRum = 0;
  private tEngineVol = 0;
  private tTyresVol = 0;
  private tRun = 1;
  private readonly k: number;
  private kRun: number;
  // Oscillators and filters.
  private phase = 0;
  private cyl = 0;
  private amp = 1;
  private lp1 = 0;
  private r1a = 0;
  private r1b = 0;
  private r2a = 0;
  private r2b = 0;
  private resCount = 0;
  private lpC = 0;
  private readonly rumC: number;
  private tune1: Res = { g: 0, a1: 0, a2: 0 };
  private tune2: Res = { g: 0, a1: 0, a2: 0 };
  private lp2 = 0;
  private sqPhase = 0;
  private walk = 0;
  private roughLp = 0;
  private hissLp = 0;
  private rum1 = 0;
  private rum2 = 0;
  private rng = 1;
  /** Tank impact thump (specs/audio.md "Rána"): time since start (s), strength, own noise and filters. */
  private thT = 1;
  private thA = 0;
  private thRng = 7;
  private thLp = 0;
  private thHpLp = 0;

  constructor(private readonly rate: number, profile: EngineProfile, private readonly mix: SynthMix) {
    this.profile = profile;
    this.maxRpm = Math.max(1, profile.maxRpm);
    this.k = 1 - Math.exp(-1 / (rate * mix.smoothS));
    this.kRun = this.k;
    this.rumC = 1 - Math.exp((-TAU * 150) / rate);
    this.cylinders(profile);
    this.rpm = this.tRpm = profile.idleRpm;
  }

  /** xorshift32 → [0, 1). */
  private rand(): number {
    let x = this.rng;
    x ^= x << 13;
    x ^= x >>> 17;
    x ^= x << 5;
    this.rng = x >>> 0;
    return this.rng / 4294967296;
  }

  private cylinders(p: EngineProfile): void {
    this.cylVar.length = 0;
    for (let i = 0; i < Math.max(1, p.cyl); i++) this.cylVar.push(this.rand());
    this.cyl = 0;
  }

  /** A new car: its profile; rpm keeps gliding from where it is. */
  setProfile(p: EngineProfile): void {
    this.profile = p;
    this.maxRpm = Math.max(1, p.maxRpm);
    this.cylinders(p);
  }

  set(c: SynthControl): void {
    this.tRpm = c.rpm;
    this.tLoad = (c.load / 1000) * (c.shift > 0 ? 0.25 : 1);
    this.tSq = c.squeal / 1000;
    this.tRum = c.rumble / 1000;
  }

  setVolumes(engine: number, tyres: number): void {
    this.tEngineVol = engine;
    this.tTyresVol = tyres;
  }

  /** One thump of strength a (0…1): 70 Hz boom, low noise, a tinny click; 0.25 s. */
  thump(a: number): void {
    this.thT = 0;
    this.thA = Math.max(0, Math.min(1, a));
  }

  private thNoise(): number {
    let x = this.thRng;
    x ^= x << 13;
    x ^= x >>> 17;
    x ^= x << 5;
    this.thRng = x >>> 0;
    return (this.thRng / 4294967296) * 2 - 1;
  }

  /** Run (1) or fade to silence over [fadeS] (0). */
  setRunning(on: boolean, fadeS = 0): void {
    this.tRun = on ? 1 : 0;
    this.kRun = fadeS > 0 ? 1 - Math.exp(-1 / (this.rate * fadeS / 4)) : 1;
  }

  /** True when faded out: the caller may stop calling [render]. */
  get silent(): boolean {
    return this.tRun === 0 && this.run < 1e-4;
  }

  render(out: Float32Array, n: number): void {
    const p = this.profile, k = this.k, sr = this.rate;
    const piston = p.kind === 'piston', electric = p.kind === 'electric';
    for (let i = 0; i < n; i++) {
      this.rpm += (this.tRpm - this.rpm) * k;
      this.load += (this.tLoad - this.load) * k;
      this.sq += (this.tSq - this.sq) * k;
      this.rum += (this.tRum - this.rum) * k;
      this.engineVol += (this.tEngineVol - this.engineVol) * k;
      this.tyresVol += (this.tTyresVol - this.tyresVol) * k;
      this.run += (this.tRun - this.run) * this.kRun;
      const L = this.load, R = Math.max(0, this.rpm) / this.maxRpm;
      const noise = this.rand() * 2 - 1;
      let eng = 0;
      if (piston) {
        const f = (Math.max(0, this.rpm) / 60) * (p.cyl / 2) * p.pitch;
        this.phase += f / sr;
        let kick = 0;
        if (this.phase >= 1) {
          this.phase -= Math.floor(this.phase);
          this.cyl = (this.cyl + 1) % this.cylVar.length;
          this.amp = 1 - p.rough * (0.5 * (this.cylVar[this.cyl] as number) + 0.5 * this.rand());
          // Same energy per second at any rpm: the firing rate alone would add 9 dB from idle to redline.
          kick = this.amp * Math.sqrt(30 / Math.max(f, 30));
        }
        // Two body resonances (exhaust, block) rung by every firing, every RES_EVERY samples retuned.
        if (this.resCount-- <= 0) {
          this.resCount = RES_EVERY;
          this.lpC = 1 - Math.exp((-TAU * p.tone * (1500 + 3000 * R)) / sr);
          this.tune1 = resonator(p.tone * (220 + 260 * R), 4, sr);
          this.tune2 = resonator(p.tone * (650 + 1400 * R * (0.5 + 0.5 * L)), 3, sr);
        }
        const pulse = this.amp * (Math.exp(-12 * this.phase) - (1 - Math.exp(-12)) / 12);
        const x = kick + noise * (0.03 + 0.12 * L) * (0.3 + R);
        const r1 = this.tune1, r2 = this.tune2;
        const y1 = r1.g * x + r1.a1 * this.r1a - r1.a2 * this.r1b;
        this.r1b = this.r1a;
        this.r1a = y1;
        const y2 = r2.g * x + r2.a1 * this.r2a - r2.a2 * this.r2b;
        this.r2b = this.r2a;
        this.r2a = y2;
        const v = 0.15 * pulse + y1 + (1.5 + L) * y2;
        const c = this.lpC;
        this.lp1 += (v - this.lp1) * c;
        this.lp2 += (this.lp1 - this.lp2) * c;
        eng = ENGINE_LEVEL * this.lp2 * p.gain * (0.7 + 0.3 * L) * (0.85 + 0.15 * R);
      } else if (electric) {
        const f = (Math.max(0, this.rpm) / 60) * p.pitch;
        this.phase += f / sr;
        if (this.phase >= 1) this.phase -= Math.floor(this.phase);
        const w = Math.sin(TAU * this.phase) + 0.3 * Math.sin(2 * TAU * this.phase) + noise * 0.05;
        eng = 0.45 * w * p.gain * (0.15 + 0.85 * L) * Math.min(1, 20 * R);
      }
      let tyres = 0;
      if (this.sq > 1e-4) {
        this.walk = Math.max(-120, Math.min(120, this.walk + (this.rand() * 2 - 1) * 6));
        this.sqPhase += (1100 + 400 * this.sq + this.walk) / sr;
        if (this.sqPhase >= 1) this.sqPhase -= Math.floor(this.sqPhase);
        const ph = TAU * this.sqPhase;
        const tone = Math.sin(ph) + 0.4 * Math.sin(2 * ph + 0.3) + 0.15 * Math.sin(3 * ph + 1.1);
        this.roughLp += (noise - this.roughLp) * 0.005;
        const am = Math.max(0.25, Math.min(1.2, 0.75 + 2.5 * this.roughLp));
        this.hissLp += (noise - this.hissLp) * 0.3;
        tyres += this.sq * Math.sqrt(this.sq) * (tone * am * 0.5 + (noise - this.hissLp) * 0.2);
      }
      if (this.rum > 1e-4) {
        const c = this.rumC;
        this.rum1 += (noise - this.rum1) * c;
        this.rum2 += (this.rum1 - this.rum2) * c;
        tyres += this.rum2 * this.rum * 4;
      }
      if (this.thT < THUMP_S) {
        const t = this.thT, nz = this.thNoise();
        this.thLp += (nz - this.thLp) * (1 - Math.exp((-TAU * 400) / sr));
        this.thHpLp += (nz - this.thHpLp) * (1 - Math.exp((-TAU * 2000) / sr));
        tyres += this.thA * (Math.sin(TAU * 70 * t) * Math.exp(-t / 0.09) + this.thLp * 2 * Math.exp(-t / 0.06) + 0.3 * (nz - this.thHpLp) * Math.exp(-t / 0.02));
        this.thT += 1 / sr;
      }
      const x = this.mix.master * this.run * (eng * this.engineVol + tyres * this.tyresVol);
      const y = (x * (27 + x * x)) / (27 + 9 * x * x);
      out[i] = y > 1 ? 1 : y < -1 ? -1 : y;
    }
  }
}
