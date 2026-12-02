import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { parse } from 'yaml';
import { describe, expect, it } from 'vitest';

import { ControlInput, createScheme, handButton, SchemeC, type ControlScheme } from '../src/drive/controls';
import { readUturnHint, UTURN_HINT_KEY, UturnHint, uturnHintKey, writeUturnHint } from '../src/drive/uturnHint';
import { Tuning } from '../src/gen/tuning';

// specs/controls.md v3 (handbrake button in A, B, C) and specs/drive.md v4 "Nápověda otočky".
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const W = 400, H = 860;
const centre = (r: { left: number; top: number; width: number; height: number }): { x: number; y: number } =>
  ({ x: r.left + r.width / 2, y: r.top + r.height / 2 });
const read = (s: ControlScheme): ControlInput => {
  const out = new ControlInput();
  s.update(out);
  return out;
};

describe('handbrake button (controls v3)', () => {
  it('C keeps its rect; A and B use the same one', () => {
    expect(SchemeC.handButton(W, H)).toEqual(handButton(W, H));
  });

  it('A: a finger on the button is the handbrake and never steers; the thumb elsewhere steers', () => {
    const a = createScheme('a', tuning.controls);
    a.down(1, centre(handButton(W, H)), W, H);
    a.move(1, { x: W, y: 300 }, W, H);
    let o = read(a);
    expect(o.handbrake).toBe(true);
    expect(o.steer).toBe(0);
    a.down(2, { x: 200, y: 600 }, W, H);
    a.move(2, { x: 300, y: 600 }, W, H);
    o = read(a);
    expect(o.handbrake).toBe(true);
    expect(o.steer).toBe(1);
    a.up(1);
    o = read(a);
    expect(o.handbrake).toBe(false);
    expect(o.steer).toBe(1);
    // The old way still works: a second finger anywhere.
    a.down(3, { x: 300, y: 200 }, W, H);
    expect(read(a).handbrake).toBe(true);
  });

  it('B: the button is the handbrake, not the left half; a held half still steers', () => {
    const b = createScheme('b', tuning.controls);
    b.down(1, { x: 350, y: 500 }, W, H);
    b.down(2, centre(handButton(W, H)), W, H);
    const o = read(b);
    expect(o.handbrake).toBe(true);
    expect(o.steer).toBe(1);
    expect(o.brake).toBe(0);
    b.up(2);
    expect(read(b).handbrake).toBe(false);
  });
});

describe('U-turn hint (drive v4)', () => {
  const u = tuning.drive.uturn, dt = 1 / 60;
  const hold = (h: UturnHint, s: number, speed: number, turned = false): ('show' | 'used' | null)[] => {
    const ev: ('show' | 'used' | null)[] = [];
    for (let i = 0; i < Math.round(s / dt); i++) ev.push(h.step(dt, true, speed, turned));
    return ev;
  };
  it('a press at U-turn speed held hint_after_s without a turn shows it once per press', () => {
    const h = new UturnHint(tuning.drive, 0);
    const ev = hold(h, u.hintAfterS + 0.5, u.minMps + 1);
    expect(ev.filter((e) => e === 'show')).toHaveLength(1);
    expect(h.shown).toBe(1);
    expect(h.step(dt, false, 20, false)).toBeNull();
    expect(hold(h, u.hintAfterS + 0.1, u.minMps + 1)).toContain('show');
    expect(h.shown).toBe(2);
  });
  it('slow presses, short taps and pauses show nothing', () => {
    const h = new UturnHint(tuning.drive, 0);
    expect(hold(h, 2, u.minMps - 1)).not.toContain('show');
    h.step(dt, false, 20, false);
    expect(hold(h, u.hintAfterS * 0.5, 20)).not.toContain('show');
    h.step(dt, false, 20, false);
    h.step(dt, true, 20, false);
    for (let i = 0; i < 200; i++) expect(h.step(0, true, 20, false)).toBeNull();
  });
  it('a turn means the player knows it: used, then never again; hint_max caps it', () => {
    const h = new UturnHint(tuning.drive, 0);
    expect(h.step(dt, true, 20, true)).toBe('used');
    expect(h.shown).toBe(u.hintMax);
    expect(hold(h, 2, 20)).not.toContain('show');
    const g = new UturnHint(tuning.drive, u.hintMax);
    expect(hold(g, 2, 20)).not.toContain('show');
  });
  it('text per scheme, store round trip', () => {
    expect(uturnHintKey('a', false)).toBe('uturnHintA');
    expect(uturnHintKey('b', false)).toBe('uturnHintB');
    expect(uturnHintKey('c', false)).toBe('uturnHintC');
    expect(uturnHintKey('c', true)).toBe('uturnHintKeys');
    const m = new Map<string, string>();
    const store = { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v) };
    expect(readUturnHint(store)).toBe(0);
    writeUturnHint(store, 2);
    expect(m.get(UTURN_HINT_KEY)).toBe('2');
    expect(readUturnHint(store)).toBe(2);
    expect(readUturnHint(null)).toBe(0);
  });
});
