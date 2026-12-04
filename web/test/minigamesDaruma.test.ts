import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { swipePower } from '../src/minigames/daruma/game';
import {
  DarumaRules, darumaConfig, darumaMax, LAST_GOOD, LAST_OK, LAST_PERFECT, LAST_STRONG, LAST_WEAK, type DarumaState,
} from '../src/minigames/daruma/rules';
import { replay } from '../src/minigames/rules';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames;

describe('daruma rules (specs/minigames/daruma.md)', () => {
  // Level 1 has no jitter, so the power is exact.
  const cfg = darumaConfig(tm.daruma, 1);
  const r = new DarumaRules();
  const s0 = r.init(cfg, 7);
  const ideal = (s: DarumaState): number => cfg.idealPower[s.blocks[0]!]!;
  const strike = (s: DarumaState, power: number): DarumaState => r.apply(s, { by: 'player', op: 'strike', power });

  it('init builds a tower of weights 0–2, nothing scored', () => {
    expect(s0.tower).toBe(1);
    expect(s0.blocks.length).toBe(cfg.blocks);
    expect(s0.blocks.every((w) => w >= 0 && w <= 2)).toBe(true);
    expect(s0).toMatchObject({ wob: 0, strikes: 0, knocked: 0, score: 0, last: 0, over: false });
    expect(r.legalActions()).toEqual([]);
    expect(r.init(cfg, 7)).toEqual(s0);
  });

  it('a perfect strike knocks the bottom block out and scores', () => {
    const s = strike(s0, ideal(s0));
    expect(s.last).toBe(LAST_PERFECT);
    expect(s.blocks).toEqual(s0.blocks.slice(1));
    expect(s).toMatchObject({ knocked: 1, perfect: 1, strikes: 1, score: cfg.perfectPts, wob: 0 });
  });

  it('good and ok strikes wobble by the error', () => {
    const e = cfg.goodW;
    const g = strike(s0, ideal(s0) + e);
    expect(g.last).toBe(LAST_GOOD);
    expect(g.wob).toBe(e * cfg.wobStep);
    const w = cfg.window[0]!;
    const o = strike(s0, ideal(s0) - w);
    expect(o.last).toBe(LAST_OK);
    expect(o.score).toBe(cfg.okPts);
  });

  it('a weak strike leaves the block and wobbles; a strong one knocks it with no points', () => {
    const w = cfg.window[0]!;
    const weak = { ...s0, blocks: [2, ...s0.blocks.slice(1)] };
    const a = strike(weak, cfg.idealPower[2]! - w - 1);
    expect(a.last).toBe(LAST_WEAK);
    expect(a.blocks).toEqual(weak.blocks);
    expect(a.wob).toBe(cfg.weakWob);
    expect(a.knocked).toBe(0);
    const strong = { ...s0, blocks: [0, ...s0.blocks.slice(1)] };
    const b = strike(strong, cfg.idealPower[0]! + w + 2);
    expect(b.last).toBe(LAST_STRONG);
    expect(b.knocked).toBe(1);
    expect(b.score).toBe(0);
    expect(b.wob).toBe(cfg.strongWob + 2 * cfg.strongStep);
  });

  it('wobble settles between strikes and weak strikes topple the tower', () => {
    let s: DarumaState = { ...s0, blocks: [2, 2, 2, 2, 2] };
    let n = 0;
    while (s.tower === 1) {
      s = strike(s, 1);
      n++;
    }
    expect(n).toBe(5);
    expect(s).toMatchObject({ toppled: 1, tower: 2, wob: 0, knocked: 0 });
    expect(s.blocks.length).toBe(cfg.blocks);
  });

  it('three perfect towers end the game with full marks', () => {
    let s = s0;
    while (!s.over) s = r.apply(s, r.aiAction(s));
    expect(s).toMatchObject({ cleared: cfg.towers, toppled: 0, tower: cfg.towers + 1 });
    expect(s.score).toBe(darumaMax(cfg));
    expect(r.result(s)).toEqual({ winner: 'player', stars: 3, score: darumaMax(cfg), pct: 100, cleared: 3, toppled: 0, knocked: 15 });
    expect(() => r.aiAction(s)).toThrow();
  });

  it('jitter draws from the state rng at every level', () => {
    const c5 = darumaConfig(tm.daruma, 5);
    const r5 = new DarumaRules();
    const a = r5.init(c5, 3);
    const b = r5.apply(a, { by: 'player', op: 'strike', power: 50 });
    expect(b.rng).not.toBe(a.rng);
    const c = strike(s0, 50);
    expect(c.rng).not.toBe(s0.rng); // a draw even with jitter 0
  });

  it('timeout ends, illegal strikes throw', () => {
    const t = r.apply(s0, { by: 'timeout' });
    expect(t.over).toBe(true);
    expect(r.result(t)).toMatchObject({ winner: 'ai', stars: 0, score: 0, pct: 0 });
    expect(() => r.apply(t, { by: 'player', op: 'strike', power: 50 })).toThrow();
    expect(() => strike(s0, 0)).toThrow();
    expect(() => strike(s0, 101)).toThrow();
    expect(() => strike(s0, 2.5)).toThrow();
    expect(() => r.apply(s0, { by: 'ai', op: 'strike', power: 50 } as never)).toThrow();
  });

  it('swipe power maps the swipe length to 1–100', () => {
    expect(swipePower(300, 1000, 600)).toBe(50);
    expect(swipePower(-600, 1000, 600)).toBe(100);
    expect(swipePower(5000, 1000, 600)).toBe(100);
    expect(swipePower(1, 1000, 600)).toBe(1);
  });

  const file = join(root, 'vectors', 'daruma.json');
  it.runIf(existsSync(file))('replays vectors/daruma.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ name: string; config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new DarumaRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i]), `${c.name} step ${i}`).toBe(canonical(st.state)));
      expect(canonical(out.result), c.name).toBe(canonical(c.result));
    }
  });
});
