import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { IllegalAction, replay } from '../src/minigames/rules';
import { canonical, rulesModules, type VectorFile } from '../src/rules/vectors';
import { audioConfig, AudioRules, engineProfile, type AudioAction, type EngineProfile } from '../src/audio/rules';
import { audioAction, engineOutput, parseSoundPrefs, serializeSoundPrefs } from '../src/audio/sound';
import { EngineSynth } from '../src/audio/synth';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const e = tuning.engineAudio;
const step = (speedCms: number, throttlePm = 0, slipCms = 0, brake = false, surface = 'asphalt'): AudioAction =>
  ({ by: 'player', op: 'step', speedCms, throttlePm, slipCms, brake, surface });

describe('engine and tyre sound rules (specs/audio.md P0)', () => {
  it('is registered and replays vectors/audio.json', () => {
    expect(rulesModules['audio']!().specVersion).toBe(1);
    const v = JSON.parse(readFileSync(join(root, 'vectors', 'audio.json'), 'utf8')) as VectorFile;
    expect(v.cases.length).toBeGreaterThanOrEqual(9);
    for (const c of v.cases) {
      const got = replay(new AudioRules() as never, c).states;
      c.steps.forEach((s, i) => expect(canonical(got[i]), `${c.name} step ${i}`).toBe(canonical(s.state)));
    }
  });

  it('config from tuning: the same numbers as packages/drive_core/test/engine_audio_test.dart', () => {
    const cfg = (id: string, cls: string, top: number) => audioConfig(tuning, engineProfile(tuning, id, cls), top);
    expect(cfg('taxi_metro', 'taxi', 36)).toEqual({
      gearCms: [1260, 2047, 2719, 3326, 3888], idleRpm: 750, maxRpm: 6000, upLowRpm: 2700, upHighRpm: 5520, downRpm: 1500, revRpm: 3300,
      stopCms: 50, loadStepPm: 111, rpmUpStep: 167, rpmDownStep: 250, shiftSteps: 11, slipMinCms: 250, slipFullCms: 700, squealMinPm: 250,
      brakePm: 600, brakeMinCms: 1200, attackPm: 278, releasePm: 67,
    });
    expect(cfg('mini_tatu', 'mini', 28).gearCms).toEqual([1146, 1861, 2472, 3024]);
    expect(cfg('mini_tatu', 'mini', 28).maxRpm).toBe(5000);
    expect(engineProfile(tuning, 'kolo', 'micro').kind).toBe('none');
    expect(cfg('kolo', 'micro', 9).gearCms).toEqual([972]);
    // Unknown class falls back to sedan.
    expect(engineProfile(tuning, 'nope', 'nope' as never).cyl).toBe(6);
  });

  it('every car of content/cars has a profile with a valid config', () => {
    const r = new AudioRules();
    for (const f of ['taxi_metro', 'mini_tatu', 'lidovka', 'sedan_sokol', 'van_dolmus', 'bus_city', 'super_lumen', 'micro_suzume', 'kolo']) {
      const car = JSON.parse(readFileSync(join(root, 'content', 'cars', `${f}.json`), 'utf8')) as { id: string; class: string; top_speed: number };
      expect(() => r.init(audioConfig(tuning, engineProfile(tuning, car.id, car.class), car.top_speed), 0), f).not.toThrow();
    }
  });

  it('rejects illegal actions and bad configs', () => {
    const r = new AudioRules();
    const s = r.init(audioConfig(tuning, engineProfile(tuning, 'taxi_metro', 'taxi'), 36), 0);
    expect(() => r.apply(s, step(0, 1001))).toThrow(IllegalAction);
    expect(() => r.apply(s, step(0, -1))).toThrow(IllegalAction);
    expect(() => r.apply(s, step(0, 0, -5))).toThrow(IllegalAction);
    expect(() => r.apply(s, step(0.5))).toThrow(IllegalAction);
    expect(() => r.apply(s, step(0, 0, 0, false, ''))).toThrow(IllegalAction);
    expect(() => r.apply(s, { ...step(0), op: 'tick' } as never)).toThrow(IllegalAction);
    const good = audioConfig(tuning, engineProfile(tuning, 'taxi_metro', 'taxi'), 36);
    expect(() => r.init({ ...good, gearCms: [] }, 0)).toThrow();
    expect(() => r.init({ ...good, gearCms: [100, 100] }, 0)).toThrow();
    expect(() => r.init({ ...good, downRpm: good.upLowRpm }, 0)).toThrow();
    expect(() => r.init({ ...good, idleRpm: good.maxRpm }, 0)).toThrow();
  });

  it('a 5-gear taxi cruises at city pace in a high gear and revs out under full throttle', () => {
    const r = new AudioRules();
    let s = r.init(audioConfig(tuning, engineProfile(tuning, 'taxi_metro', 'taxi'), 36), 0);
    for (let i = 0; i < 300; i++) s = r.apply(s, step(1400, 120));
    expect(s.gear).toBe(4);
    expect(s.rpm).toBeGreaterThan(2000);
    expect(s.rpm).toBeLessThan(3000);
    let ups = 0;
    s = r.init(r.config, 0);
    for (let v = 0; v <= 3500; v += 10) {
      s = r.apply(s, step(v, 1000));
      if (s.last === 'up') ups++;
    }
    expect(ups).toBe(4);
    expect(s.gear).toBe(5);
  });
});

describe('engine and tyre sound in the game (specs/audio.md P1)', () => {
  it('engineOutput: pause beats duck', () => {
    expect(engineOutput(false, false, false)).toBe('play');
    expect(engineOutput(false, false, true)).toBe('duck');
    expect(engineOutput(true, false, true)).toBe('pause');
    expect(engineOutput(false, true, false)).toBe('pause');
  });

  it('device setting: default, broken, clamped', () => {
    const d = parseSoundPrefs(null, e);
    expect(d).toEqual({ engine: true, engineVolume: e.engineVolume, tyres: true, tyresVolume: e.tyresVolume });
    expect(parseSoundPrefs('{nope', e)).toEqual(d);
    expect(parseSoundPrefs('[]', e)).toEqual(d);
    const p = parseSoundPrefs('{"engine": false, "engineVolume": 3, "tyres": "x", "tyresVolume": -1}', e);
    expect(p).toEqual({ engine: false, engineVolume: 1, tyres: true, tyresVolume: 0 });
    expect(parseSoundPrefs(serializeSoundPrefs(p), e)).toEqual(p);
  });

  it('the step action from the car', () => {
    const base = { forwardSpeed: 14.237, accel: 2, power: 8, fullThrottle: false, rearSlip: 3.019, braking: false, surface: 'grass' };
    expect(audioAction(base)).toEqual(step(1423, 250, 301, false, 'grass'));
    expect(audioAction({ ...base, fullThrottle: true }).throttlePm).toBe(1000);
    expect(audioAction({ ...base, accel: -3 }).throttlePm).toBe(0);
    expect(audioAction({ ...base, accel: 20 }).throttlePm).toBe(1000);
    expect(audioAction({ ...base, forwardSpeed: -2.5 }).speedCms).toBe(-250);
  });
});

const RATE = 48000;
const mix = { master: e.master, smoothS: e.smoothS };

/** Renders [s] seconds with the controls of [ctl] (one call per 1/60 s block), returns the samples. */
function render(p: EngineProfile, s: number, ctl: (t: number) => { rpm: number; load: number; squeal?: number; rumble?: number; shift?: number }): Float32Array {
  const syn = new EngineSynth(RATE, p, mix);
  syn.setVolumes(1, 1);
  const out = new Float32Array(Math.round(s * RATE));
  const block = RATE / 60;
  for (let i = 0; i < out.length; i += block) {
    const c = ctl(i / RATE);
    syn.set({ rpm: c.rpm, load: c.load, shift: c.shift ?? 0, squeal: c.squeal ?? 0, rumble: c.rumble ?? 0 });
    syn.render(out.subarray(i, i + block), Math.min(block, out.length - i));
  }
  return out;
}
const rms = (a: Float32Array, from = 0, to = a.length): number => {
  let s = 0;
  for (let i = from; i < to; i++) s += (a[i] as number) ** 2;
  return Math.sqrt(s / (to - from));
};

describe('engine and tyre synthesiser (specs/audio.md P2)', () => {
  const taxi = engineProfile(tuning, 'taxi_metro', 'taxi');

  it('rpm sweep: finite, within ±1, louder and brighter with rpm and load', () => {
    const out = render(taxi, 2, (t) => ({ rpm: 750 + (6000 - 750) * (t / 2), load: t < 1 ? 200 : 1000 }));
    let peak = 0;
    for (const x of out) {
      expect(Number.isFinite(x)).toBe(true);
      peak = Math.max(peak, Math.abs(x));
    }
    expect(peak).toBeLessThanOrEqual(1);
    expect(rms(out, RATE * 1.5, RATE * 2)).toBeGreaterThan(rms(out, RATE * 0.1, RATE * 0.5));
  });

  it('golden: the same numbers as the Dart synthesiser (packages/drive_core)', () => {
    const out = render(taxi, 1, (t) => ({ rpm: Math.round(800 + 4000 * t), load: 600, squeal: t > 0.5 ? 800 : 0 }));
    expect(rms(out, 0, RATE / 2)).toBeCloseTo(GOLDEN.engine, 5);
    expect(rms(out, RATE / 2, RATE)).toBeCloseTo(GOLDEN.squeal, 5);
  });

  it('no engine and no slip is silence; slip squeals; rumble off asphalt', () => {
    const kolo = engineProfile(tuning, 'kolo', 'micro');
    expect(rms(render(kolo, 0.5, () => ({ rpm: 500, load: 1000 })))).toBe(0);
    expect(rms(render(kolo, 0.5, () => ({ rpm: 0, load: 0, squeal: 1000 })))).toBeGreaterThan(0.05);
    expect(rms(render(kolo, 0.5, () => ({ rpm: 0, load: 0, rumble: 1000 })))).toBeGreaterThan(0.01);
  });

  it('electric: silent at rest, a whine when moving', () => {
    const ev = engineProfile(tuning, 'super_lumen', 'supersport');
    expect(rms(render(ev, 0.3, () => ({ rpm: 0, load: 0 })))).toBeLessThan(1e-3);
    expect(rms(render(ev, 0.3, () => ({ rpm: 8000, load: 800 })), RATE * 0.1)).toBeGreaterThan(0.02);
  });

  it('pause fades to silence', () => {
    const syn = new EngineSynth(RATE, taxi, mix);
    syn.setVolumes(1, 1);
    syn.set({ rpm: 3000, load: 800, shift: 0, squeal: 500, rumble: 0 });
    const a = new Float32Array(RATE);
    syn.render(a, a.length);
    syn.setRunning(false, e.pauseFadeS);
    syn.render(a, a.length);
    expect(syn.silent).toBe(true);
    expect(rms(a, RATE / 2)).toBeLessThan(1e-4);
  });

  it('renders far faster than real time (spec "Výkon")', () => {
    const syn = new EngineSynth(RATE, taxi, mix);
    syn.setVolumes(1, 1);
    syn.set({ rpm: 4000, load: 1000, shift: 0, squeal: 700, rumble: 0 });
    const a = new Float32Array(RATE * 10);
    const t0 = performance.now();
    syn.render(a, a.length);
    const ms = performance.now() - t0;
    expect(ms).toBeLessThan(10_000 / 20); // ≥ 20× real time even on a slow CI runner (spec: ≥ 100× on a Mac)
  });
});

/** RMS of the golden render (shared with the Dart test). */
const GOLDEN = { engine: 0.0730056304, squeal: 0.1322962174 };
