import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { pausingOverlays, type OverlayKind } from '../src/pause';
import { phoneAppIds } from '../src/phone/phone';
import { RadioRules, radioSemi, type RadioAction, type RadioState } from '../src/radio/rules';
import { hudCycle, parsePrefs, radioMix, radioOutput, radioStations, serializePrefs } from '../src/radio/stations';
import { RadioSynth } from '../src/radio/synth';
import { replay } from '../src/minigames/rules';
import { canonical, rulesModules, type VectorFile } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const rt = tuning.radio;
const stations = radioStations(rt);
const ids = stations.map((s) => s.id);
const bar: RadioAction = { by: 'player', op: 'bar' };
const tune = (station: number): RadioAction => ({ by: 'player', op: 'tune', station });

describe('radio rules (specs/radio.md P0)', () => {
  it('is registered for vector replay', () => {
    expect(rulesModules['radio']!().specVersion).toBe(1);
  });

  // Direct replay so the rules are checked even while parity.yaml says web: todo.
  it('replays vectors/radio.json', () => {
    const v = JSON.parse(readFileSync(join(root, 'vectors', 'radio.json'), 'utf8')) as VectorFile;
    for (const c of v.cases) {
      const got = replay(new RadioRules() as never, c).states;
      c.steps.forEach((s, i) => expect(canonical(got[i]), `${c.name} step ${i}`).toBe(canonical(s.state)));
    }
  });

  it('semi() walks the scale and its octaves', () => {
    const minor = [0, 2, 3, 5, 7, 8, 10];
    expect([0, 1, 2, 6, 7, 9, 14].map((d) => radioSemi(minor, d))).toEqual([0, 2, 3, 10, 12, 15, 24]);
  });

  it('every tuning station is valid and plays a whole song', () => {
    const r = new RadioRules();
    let s: RadioState = r.init({ stations: stations.map((x) => x.rules) }, 5);
    stations.forEach((st, i) => {
      s = r.apply(s, tune(i));
      expect(s.bar % st.rules.phrase).toBe(0);
      for (let b = 0; b < st.rules.phrase * st.rules.form.length; b++) {
        s = r.apply(s, bar);
        expect(st.rules.form).toContain(s.mask);
        expect(s.pad.length).toBe(st.rules.padTones.length);
        expect(s.bass.every((n) => n >= -1)).toBe(true);
      }
    });
  });

  it('a section repeats its pattern and moves only with the chord', () => {
    const r = new RadioRules();
    const techno = stations.findIndex((s) => s.id === 'techno');
    let s = r.apply(r.init({ stations: stations.map((x) => x.rules) }, 11), tune(techno));
    s = r.apply(s, bar);
    const first = { kick: s.kick, hat: s.hat, bass: s.bass.map((n) => (n < 0 ? n : n - s.chord)) };
    s = r.apply(s, bar);
    expect([s.kick, s.hat]).toEqual([first.kick, first.hat]);
    expect(s.bass.map((n) => (n < 0 ? n : n - s.chord)).map((n) => n >= 0)).toEqual(first.bass.map((n) => n >= 0));
  });

  it('rejects an unknown station, op or player', () => {
    const r = new RadioRules();
    const s = r.init({ stations: stations.map((x) => x.rules) }, 1);
    expect(() => r.apply(s, tune(stations.length))).toThrow();
    expect(() => r.apply(s, tune(-1))).toThrow();
    expect(() => r.apply(s, tune(1.5))).toThrow();
    expect(() => r.apply(s, { by: 'player', op: 'skip' } as unknown as RadioAction)).toThrow();
    expect(() => r.apply(s, { by: 'ai', op: 'bar' } as unknown as RadioAction)).toThrow();
    expect(r.legalActions(s)).toHaveLength(1 + stations.length);
  });

  it('rejects a broken config', () => {
    const bad = { ...stations[0]!.rules, kick: [100] };
    expect(() => new RadioRules().init({ stations: [bad] }, 1)).toThrow();
    expect(() => new RadioRules().init({ stations: [] }, 1)).toThrow();
    expect(() => new RadioRules().init({ stations: [{ ...stations[0]!.rules, fill: [16] }] }, 1)).toThrow();
  });
});

describe('radio in the game (specs/radio.md P2)', () => {
  it('has the seven stations in dial order', () => {
    expect(ids).toEqual(['minimal', 'ambient', 'techno', 'trance', 'deephouse', 'dnb', 'synthwave']);
  });

  it('plays, ducks and pauses under the overlays of specs/pause.md', () => {
    const duck = ['photo', 'postcard', 'dialogue', 'arrival', 'booth', 'shop', 'travel'];
    for (const k of pausingOverlays) {
      const want = k === 'phone' ? 'pause' : duck.includes(k) ? 'duck' : 'pause';
      expect(radioOutput([k], null), k).toBe(want);
    }
    expect(radioOutput([], null)).toBe('play');
    expect(radioOutput(['toast'], null)).toBe('play');
    expect(radioOutput(['phone'], 'radio')).toBe('play');
    expect(radioOutput(['phone'], 'map')).toBe('pause');
    expect(radioOutput(['photo', 'minigame'] as OverlayKind[], null)).toBe('pause');
    expect(radioOutput([], null, true)).toBe('pause');
  });

  it('keeps the device setting and survives garbage', () => {
    const d = parsePrefs(null, rt, ids);
    expect(d).toEqual({ on: false, station: 'minimal', volume: rt.volume });
    const p = { on: true, station: 'dnb', volume: 0.42 };
    expect(parsePrefs(serializePrefs(p), rt, ids)).toEqual(p);
    expect(parsePrefs('{nope', rt, ids)).toEqual(d);
    expect(parsePrefs('{"on":true,"station":"polka","volume":7}', rt, ids)).toEqual({ on: true, station: 'minimal', volume: 1 });
  });

  it('the HUD tap: on, next stations, off after the last', () => {
    let p = parsePrefs(null, rt, ids);
    p = hudCycle(p, ids);
    expect([p.on, p.station]).toEqual([true, 'minimal']);
    const seen = [p.station];
    for (let i = 1; i < ids.length; i++) seen.push((p = hudCycle(p, ids)).station);
    expect(seen).toEqual(ids);
    p = hudCycle(p, ids);
    expect([p.on, p.station]).toEqual([false, 'minimal']);
  });

  it('the Radio app sits before Settings', () => {
    expect(phoneAppIds.indexOf('radio')).toBe(phoneAppIds.indexOf('settings') - 1);
  });
});

describe('radio synthesis (P2)', () => {
  const sr = 24000;
  const mix = radioMix(rt);
  const ceiling = Math.pow(10, mix.ceilingDb / 20);
  const render = (synth: RadioSynth, s: number) => {
    const n = Math.round(s * sr);
    const l = new Float32Array(n), r = new Float32Array(n);
    for (let o = 0; o < n; o += 128) synth.render(l, r, Math.min(128, n - o), o);
    return { l, r };
  };
  const rms = (a: Float32Array) => Math.sqrt(a.reduce((x, v) => x + v * v, 0) / a.length);

  it.each(ids.map((id, i) => [id, i] as const))('%s: 6 s without NaN, under the ceiling, not silent', (_id, i) => {
    const synth = new RadioSynth(sr, stations, mix, 7);
    synth.setVolume(1);
    synth.setRunning(true);
    synth.tune(i);
    const { l, r } = render(synth, 6);
    let peak = 0;
    for (let k = 0; k < l.length; k++) peak = Math.max(peak, Math.abs(l[k]!), Math.abs(r[k]!));
    expect(Number.isFinite(peak)).toBe(true);
    expect(peak).toBeLessThanOrEqual(ceiling + 1e-6);
    expect(rms(l)).toBeGreaterThan(0.005);
  });

  it('pause fades to silence and stops the sequencer; play goes on from there', () => {
    const synth = new RadioSynth(sr, stations, mix, 3);
    synth.setVolume(1);
    synth.setRunning(true);
    synth.tune(2);
    render(synth, 2);
    synth.setRunning(false);
    render(synth, 0.5);
    const bar = synth.state!.bar;
    const quiet = render(synth, 2);
    expect(rms(quiet.l)).toBe(0);
    expect(synth.state!.bar).toBe(bar);
    synth.setRunning(true);
    expect(rms(render(synth, 1).l)).toBeGreaterThan(0.005);
  });

  it('a station change cross-fades and leaves one station on air', () => {
    const synth = new RadioSynth(sr, stations, mix, 9);
    synth.setVolume(1);
    synth.setRunning(true);
    synth.tune(0);
    render(synth, 1);
    synth.tune(3);
    synth.tune(5);
    const { l } = render(synth, rt.fadeS + 0.5);
    expect(synth.station).toBe(5);
    // No hard cut: the first 10 ms after the change move smoothly.
    let jump = 0;
    for (let k = 1; k < 240; k++) jump = Math.max(jump, Math.abs(l[k]! - l[k - 1]!));
    expect(jump).toBeLessThan(0.5);
  });

  it('runs far faster than real time', () => {
    const synth = new RadioSynth(48000, stations, mix, 1);
    synth.setVolume(1);
    synth.setRunning(true);
    synth.tune(3);
    const t0 = performance.now();
    const n = 48000 * 5;
    const l = new Float32Array(128), r = new Float32Array(128);
    for (let o = 0; o < n; o += 128) synth.render(l, r, 128);
    const ms = performance.now() - t0;
    // Spec: ≥ 50× real time on a Mac; CI runners are slower, so 10× here.
    expect(ms).toBeLessThan(5000 / 10);
  });
});
