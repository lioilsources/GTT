import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { flightLift, inputErr } from '../src/minigames/kendama/game';
import { catchGap, catchTimes, KendamaRules, kendamaConfig, kendamaMax, type KendamaState } from '../src/minigames/kendama/rules';
import { aiPrng } from '../src/minigames/rules';
import { canonical, replayers, replayResult, type VectorFile } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const tm = tuning.minigames;

describe('kendama rules (specs/minigames/kendama.md)', () => {
  const cfg = kendamaConfig(tm.kendama, 3);

  it('chart: intro catches in the cup, one draw per later catch even at spikePct 0', () => {
    const r = new KendamaRules();
    const s = r.init(cfg, 5);
    expect(s.kinds.slice(0, cfg.introCatches).every((k) => k === 0)).toBe(true);
    expect(s.kinds.length).toBe(cfg.catches);
    const l1 = r.init(kendamaConfig(tm.kendama, 1), 5);
    expect(l1.kinds.every((k) => k === 0)).toBe(true);
    expect(l1.rng).toBe(s.rng);
  });

  it('judges catches, spike multiplier, wrong input and late input are drops', () => {
    const r = new KendamaRules();
    let s: KendamaState = { ...r.init(cfg, 5), kinds: new Array(cfg.catches).fill(0) };
    s.kinds[3] = 1;
    s = r.apply(s, { by: 'player', op: 'hit', input: 0, errMs: -cfg.perfectMs });
    s = r.apply(s, { by: 'player', op: 'hit', input: 0, errMs: cfg.goodMs });
    s = r.apply(s, { by: 'player', op: 'hit', input: 0, errMs: cfg.okMs });
    expect([s.perfect, s.good, s.ok, s.score]).toEqual([1, 1, 1, cfg.perfectPts + cfg.goodPts + cfg.okPts]);
    // A tap on a spike catch is a drop.
    s = r.apply(s, { by: 'player', op: 'hit', input: 0, errMs: 0 });
    expect(s.drops).toBe(1);
    expect(s.combo).toBe(0);
    s = r.apply(s, { by: 'player', op: 'hit', input: 0, errMs: cfg.okMs + 1 });
    expect(s.drops).toBe(2);
    s = r.apply(s, { by: 'player', op: 'miss' });
    expect(s.over).toBe(true);
    expect(s.misses).toBe(3);
    expect(r.result(s)).toMatchObject({ misses: 3, winner: 'ai', stars: 0 });
    expect(() => r.apply(s, { by: 'player', op: 'miss' })).toThrow();
    const m = r.init(cfg, 1);
    expect(() => r.apply(m, { by: 'player', op: 'hit', input: 2, errMs: 0 })).toThrow();
    expect(() => r.apply(m, { by: 'player', op: 'hit', input: 0, errMs: 1.5 })).toThrow();
    expect(() => r.aiAction(m, 1, aiPrng(1))).toThrow();
  });

  it('a spike catch scores spikeMult times a cup catch', () => {
    const r = new KendamaRules();
    const base = { ...r.init(cfg, 5), kinds: new Array(cfg.catches).fill(0) };
    const cup = r.apply(base, { by: 'player', op: 'hit', input: 0, errMs: 0 });
    const spikeKinds = [...base.kinds];
    spikeKinds[0] = 1;
    const spike = r.apply({ ...base, kinds: spikeKinds }, { by: 'player', op: 'hit', input: 1, errMs: 0 });
    expect(spike.score).toBe(cup.score * cfg.spikeMult);
  });

  it('all perfect = maxScore = 100 %; gaps shrink to the minimum, a spike adds its extra', () => {
    const r = new KendamaRules();
    let s = r.init(cfg, 3);
    while (!s.over) s = r.apply(s, { by: 'player', op: 'hit', input: s.kinds[s.next]!, errMs: 0 });
    expect(s.score).toBe(kendamaMax(cfg, s.kinds));
    expect(r.result(s)).toMatchObject({ stars: 3, pct: 100, bestCombo: cfg.catches, winner: 'player' });
    const cups = new Array(cfg.catches).fill(0);
    const spikes = new Array(cfg.catches).fill(1);
    expect(catchGap(cfg, cups, 1)).toBe(cfg.startGapMs[2]);
    expect(catchGap(cfg, spikes, 1)).toBe(cfg.startGapMs[2]! + cfg.spikeExtraMs);
    const long = { ...cfg, catches: 10_001 };
    expect(catchGap(long, new Array(10_001).fill(0), 10_000)).toBe(cfg.minGapMs[2]);
    const times = catchTimes(cfg, cups, 1500);
    expect(times[0]).toBe(1500);
    expect(times[1]).toBe(1500 + catchGap(cfg, cups, 1));
    expect(inputErr(times, 0, 1500 - cfg.okMs - 1, cfg.okMs)).toBeNull();
    expect(inputErr(times, 0, 1500 - cfg.okMs, cfg.okMs)).toBe(-cfg.okMs);
    expect(inputErr(times, 0, 1600.7, cfg.okMs)).toBe(100);
    expect(flightLift(0, 1000, 500)).toBe(1);
    expect(flightLift(0, 1000, 0)).toBe(0);
    expect(flightLift(0, 1000, 1000)).toBe(0);
  });

  it('timeout ends the game without changing the score', () => {
    const r = new KendamaRules();
    let s = r.init(cfg, 9);
    s = r.apply(s, { by: 'player', op: 'hit', input: 0, errMs: 0 });
    const t = r.apply(s, { by: 'timeout' });
    expect(t.over).toBe(true);
    expect(t.score).toBe(s.score);
    expect(r.legalActions(t)).toEqual([]);
  });

  const vf = join(root, 'vectors', 'kendama.json');
  it.skipIf(!existsSync(vf))('replays vectors/kendama.json', () => {
    const v = JSON.parse(readFileSync(vf, 'utf8')) as VectorFile;
    for (const c of v.cases) {
      const states = replayers['kendama']!(c);
      c.steps.forEach((st, i) => expect(canonical(states[i]), `${c.name} step ${i}`).toBe(canonical(st.state)));
      expect(canonical(replayResult('kendama', c) ?? null), c.name).toBe(canonical(c.result));
    }
  });
});
