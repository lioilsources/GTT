import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { parse } from 'yaml';
import { describe, expect, it } from 'vitest';

import { FRAME_SECTIONS, FrameProfile } from '../src/diag/frameProfile';
import { parsePerfOff, parsePerfSwitches, PERF_OFF_KEY, PERF_SWITCHES, PerfSwitches } from '../src/diag/perfSwitches';
import { perfLines, perfOverlayLines } from '../src/diag/perfUi';
import { t as tr, type MessageKey } from '../src/gen/i18n';
import { Tuning } from '../src/gen/tuning';

// specs/diag.md v2 (F-115), client W.
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const t = (k: MessageKey, a?: Record<string, string | number>): string => tr('cs', k, a);

class MemStore {
  readonly m = new Map<string, string>();
  getItem(k: string): string | null {
    return this.m.get(k) ?? null;
  }
  setItem(k: string, v: string): void {
    this.m.set(k, v);
  }
}

describe('frame breakdown (specs/diag.md v2 "Rozpis snímku")', () => {
  it('has the spec parts in order', () => {
    expect([...FRAME_SECTIONS]).toEqual(['input', 'box2d', 'traffic', 'trams', 'drive', 'police', 'hooks', 'coop', 'camera', 'stream', 'peds', 'hud', 'world2d', 'world3d', 'overlays']);
  });

  it('EMA per part, the max of the last window, steps; paused frames are dropped', () => {
    let clock = 0;
    const p = new FrameProfile(tuning.diag.perfEma, tuning.diag.perfWindowS, () => clock);
    // First frame sets the average.
    let s = p.now();
    clock += 4;
    s = p.lap('box2d', s);
    clock += 1;
    p.lap('world3d', s);
    p.endFrame(1 / 60, 2, 4);
    expect(p.avg('box2d')).toBeCloseTo(4);
    expect(p.avg('world3d')).toBeCloseTo(1);
    expect(p.frameAvgMs).toBeCloseTo(1000 / 60);
    expect(p.stepsAvg).toBe(2);
    expect(p.substeps).toBe(4);
    // Next frames: EMA with perf_ema.
    p.add('box2d', 8);
    p.endFrame(1 / 60, 1, 4);
    expect(p.avg('box2d')).toBeCloseTo(4 + (8 - 4) * tuning.diag.perfEma);
    expect(p.avg('world3d')).toBeCloseTo(1 - tuning.diag.perfEma);
    // A paused frame does not count.
    p.add('box2d', 100);
    p.discard();
    p.endFrame(1 / 60, 1, 4);
    expect(p.avg('box2d')).toBeLessThan(8);
    expect(p.ranked()[0]).toBe('box2d');
    // The max column rolls after perf_window_s.
    for (let i = 0; i < 60 * tuning.diag.perfWindowS; i++) p.endFrame(1 / 60, 1, 4);
    expect(p.max('box2d')).toBeCloseTo(8);
    expect(p.stepsMax).toBe(2);
    for (let i = 0; i < 60 * tuning.diag.perfWindowS + 1; i++) p.endFrame(1 / 60, 1, 4);
    expect(p.max('box2d')).toBe(0);
  });

  it('text lines: label and frame, steps and bodies, radio, counts, parts by average', () => {
    const p = new FrameProfile(0.5, 2, () => 0);
    p.add('peds', 3);
    p.add('box2d', 12);
    p.endFrame(0.025, 3, 2);
    const lines = perfLines(t, 'Q1*', p, 140, { cars: 9, peds: 20, trams: 2, parked: 30, chunks: 25, skids: 4, trail: 50 });
    expect(lines[0]).toBe(`Q1* · ${t('perfFrame', { avg: '25.0', max: '0.00' })}`);
    expect(lines[1]).toBe(t('perfSteps', { avg: '3.0', max: 0, sub: 2, bodies: 140 }));
    expect(lines[2]).toBe(t('perfRadioIdle'));
    expect(lines[3]).toContain('9');
    expect(lines[4]).toBe(t('perfHead'));
    expect(lines[5]).toBe(`${t('perfPartBox2d')}: 12.0 / 0.00`);
    expect(lines[6]).toBe(`${t('perfPartPeds')}: 3.00 / 0.00`);
    expect(lines).toHaveLength(5 + FRAME_SECTIONS.length);
    p.radioLoad = 0.123;
    expect(perfLines(t, 'Q2', p, 0, { cars: 0, peds: 0, trams: 0, parked: 0, chunks: 0, skids: 0, trail: 0 })[2]).toBe(t('perfRadio', { pct: 12 }));
    for (const l of lines) expect(l).not.toMatch(/\{[a-z]+\}/);
  });

  it('FPS overlay: perf_top parts and steps · bodies', () => {
    const p = new FrameProfile(1, 2, () => 0);
    p.add('stream', 1);
    p.add('box2d', 5);
    p.add('world3d', 3);
    p.add('hud', 0.5);
    p.endFrame(1 / 60, 2, 4);
    const [top, steps] = perfOverlayLines(t, p, tuning.diag.perfTop, 77);
    expect(top).toBe(`${t('perfPartBox2d')} 5.0  ${t('perfPartWorld3d')} 3.0  ${t('perfPartStream')} 1.0`);
    expect(steps).toBe(t('perfOverlaySteps', { steps: 2, bodies: 77 }));
  });
});

describe('perf switches (specs/diag.md v2 "Přepínače výkonu", W)', () => {
  it('parses the stored text and the address parameter; unknown names are ignored', () => {
    expect([...PERF_SWITCHES]).toEqual(['radio', 'coop', 'traffic', 'peds', 'trams', 'trees', 'audio']);
    expect([...parsePerfSwitches('{"off":["traffic","x","peds"]}')]).toEqual(['traffic', 'peds']);
    for (const bad of [null, '', 'x', '{"off":"traffic"}', '[]']) expect(parsePerfSwitches(bad).size).toBe(0);
    expect([...parsePerfOff('radio, traffic,nope')]).toEqual(['radio', 'traffic']);
    expect(parsePerfOff(null).size).toBe(0);
  });

  it('stores under metropole:perf_off and reads it back on the next start', () => {
    const s = new MemStore();
    const a = new PerfSwitches(s);
    expect(PERF_SWITCHES.every((x) => a.on(x))).toBe(true);
    let heard = 0;
    a.listeners.push(() => heard++);
    a.set('traffic', false);
    a.set('trees', false);
    a.set('trees', false);
    expect(heard).toBe(2);
    expect(JSON.parse(s.getItem(PERF_OFF_KEY)!)).toEqual({ off: ['traffic', 'trees'] });
    const b = new PerfSwitches(s);
    expect(b.on('traffic')).toBe(false);
    expect(b.on('radio')).toBe(true);
    b.set('traffic', true);
    expect(new PerfSwitches(s).off).toEqual(new Set(['trees']));
  });

  it('?perf_off= switches off without storing; the panel cannot turn it on', () => {
    const s = new MemStore();
    const a = new PerfSwitches(s, parsePerfOff('radio'));
    expect(a.on('radio')).toBe(false);
    expect(a.forced('radio')).toBe(true);
    a.set('peds', false);
    expect(a.off).toEqual(new Set(['radio', 'peds']));
    expect(JSON.parse(s.getItem(PERF_OFF_KEY)!)).toEqual({ off: ['peds'] });
    // Works without storage too.
    const c = new PerfSwitches(null);
    c.set('coop', false);
    expect(c.on('coop')).toBe(false);
  });
});
