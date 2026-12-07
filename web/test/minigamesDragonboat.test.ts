import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { glide, inputErr, paddleSwing } from '../src/minigames/dragonboat/game';
import { beatGap, beatTimes, DragonboatRules, dragonboatConfig, placeOf, type DragonboatState } from '../src/minigames/dragonboat/rules';
import { aiPrng } from '../src/minigames/rules';
import { Prng } from '../src/rules/prng';
import { canonical, replayers, replayResult, type VectorFile } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const tm = tuning.minigames;

describe('dragonboat rules (specs/minigames/dragonboat.md)', () => {
  const cfg = dragonboatConfig(tm.dragonboat, 3);

  it('init: no draws, full stamina, one rival per npcSkill entry', () => {
    const r = new DragonboatRules();
    const s = r.init(cfg, 5);
    expect(s.rng).toBe(new Prng(5).state);
    expect(s.npc).toEqual(cfg.npcSkill.map(() => 0));
    expect(s.stamina).toBe(cfg.maxStamina);
    expect(r.legalActions(s).length).toBe(3);
  });

  it('judges strokes, combo bonus, rivals advance by the state rng', () => {
    const r = new DragonboatRules();
    let s = r.init(cfg, 5);
    s = r.apply(s, { by: 'player', op: 'hit', input: 0, errMs: -cfg.perfectMs });
    s = r.apply(s, { by: 'player', op: 'hit', input: 0, errMs: cfg.goodMs });
    s = r.apply(s, { by: 'player', op: 'hit', input: 0, errMs: cfg.okMs });
    expect([s.perfect, s.good, s.ok]).toEqual([1, 1, 1]);
    expect(s.score).toBe(cfg.perfectPts + cfg.goodPts + cfg.okPts);
    expect(s.dist).toBe(cfg.perfectGain + cfg.goodGain + cfg.okGain);
    expect(s.stamina).toBe(cfg.maxStamina);
    // Rivals: base + skill + rng(jitter + 1) per beat, drawn in boat order.
    const p = new Prng(5);
    const exp = cfg.npcSkill.map(() => 0);
    for (let b = 0; b < 3; b++) for (let k = 0; k < exp.length; k++) exp[k]! += cfg.npcBase[2]! + cfg.npcSkill[k]! + p.nextInt(cfg.npcJitter + 1);
    expect(s.npc).toEqual(exp);
    expect(s.rng).toBe(p.state);
    // Late input is a miss: no stamina back, combo reset, inertia only.
    const late = r.apply(s, { by: 'player', op: 'hit', input: 0, errMs: cfg.okMs + 1 });
    expect([late.misses, late.combo, late.dist - s.dist, late.stamina]).toEqual([1, 0, cfg.missGain, s.stamina]);
    // Combo bonus after comboStep strokes.
    let c: DragonboatState = { ...r.init(cfg, 1), combo: cfg.comboStep - 1 };
    c = r.apply(c, { by: 'player', op: 'hit', input: 0, errMs: 0 });
    expect(c.dist).toBe(cfg.perfectGain + 1);
  });

  it('power stroke costs stamina, falls back to a normal stroke when tired', () => {
    const r = new DragonboatRules();
    let s = r.init(cfg, 2);
    s = r.apply(s, { by: 'player', op: 'hit', input: 1, errMs: 0 });
    expect(s.powers).toBe(1);
    expect(s.stamina).toBe(cfg.maxStamina - cfg.powerCost);
    expect(s.dist).toBe(Math.floor((cfg.perfectGain * cfg.powerPct) / 100));
    expect(s.score).toBe(cfg.perfectPts * cfg.powerMult);
    const tired: DragonboatState = { ...r.init(cfg, 2), stamina: cfg.powerCost - 1 };
    const t = r.apply(tired, { by: 'player', op: 'hit', input: 1, errMs: 0 });
    expect([t.powers, t.stamina, t.dist]).toEqual([0, cfg.powerCost - 1 + cfg.regen, cfg.perfectGain]);
  });

  it('race ends at the finish, places and stars; illegal actions throw', () => {
    const r = new DragonboatRules();
    let s = r.init(cfg, 3);
    while (!s.over) s = r.apply(s, { by: 'player', op: 'hit', input: s.stamina >= cfg.powerCost ? 1 : 0, errMs: 0 });
    expect(s.dist >= cfg.course || s.npc.some((d) => d >= cfg.course)).toBe(true);
    expect(r.result(s)).toMatchObject({ place: 1, stars: 3, winner: 'player' });
    let m = r.init(cfg, 3);
    while (!m.over) m = r.apply(m, { by: 'player', op: 'miss' });
    expect(r.result(m)).toMatchObject({ place: 4, stars: 0, winner: 'ai' });
    expect(placeOf({ ...m, dist: m.npc[0]! })).toBe(1 + m.npc.filter((d) => d > m.npc[0]!).length);
    expect(() => r.apply(m, { by: 'player', op: 'miss' })).toThrow();
    const f = r.init(cfg, 1);
    expect(() => r.apply(f, { by: 'player', op: 'hit', input: 2, errMs: 0 })).toThrow();
    expect(() => r.apply(f, { by: 'player', op: 'hit', input: 0, errMs: 1.5 })).toThrow();
    expect(() => r.aiAction(f, 1, aiPrng(1))).toThrow();
    const to = r.apply(f, { by: 'timeout' });
    expect([to.over, to.rng, r.legalActions(to).length]).toEqual([true, f.rng, 0]);
  });

  it('beat gaps shrink to the minimum; UI helpers', () => {
    expect(beatGap(cfg, 1)).toBe(cfg.startGapMs[2]);
    expect(beatGap(cfg, 10_000)).toBe(cfg.minGapMs[2]);
    const times = beatTimes(cfg, 2000);
    expect(times.length).toBe(cfg.maxStrokes);
    expect(times[1]).toBe(2000 + beatGap(cfg, 1));
    expect(inputErr(times, 0, 2000 - cfg.okMs - 1, cfg.okMs)).toBeNull();
    expect(inputErr(times, 0, 2100.7, cfg.okMs)).toBe(100);
    expect(glide(0, 10, 0)).toBe(0);
    expect(glide(0, 10, 1e6)).toBeCloseTo(10);
    expect(paddleSwing(0, -1)).toBe(-1);
    expect(paddleSwing(0, 260)).toBe(1);
  });

  const vf = join(root, 'vectors', 'dragonboat.json');
  it.skipIf(!existsSync(vf))('replays vectors/dragonboat.json', () => {
    const v = JSON.parse(readFileSync(vf, 'utf8')) as VectorFile;
    for (const c of v.cases) {
      const states = replayers['dragonboat']!(c);
      c.steps.forEach((st, i) => expect(canonical(states[i]), `${c.name} step ${i}`).toBe(canonical(st.state)));
      expect(canonical(replayResult('dragonboat', c) ?? null), c.name).toBe(canonical(c.result));
    }
  });
});
