import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng, replay } from '../src/minigames/rules';
import { TawlaRules, across, pips, tawlaConfig, type TawlaState } from '../src/minigames/tawla/rules';
import { Prng } from '../src/rules/prng';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.tawla;

describe('tawla rules (specs/minigames/tawla.md)', () => {
  const r = new TawlaRules();
  const s0 = r.init(tawlaConfig(tm), 1);
  const men = (m: Record<number, number>): number[] => Array.from({ length: 24 }, (_, k) => m[k] ?? 0);
  const at = (me: number[], foe: number[], left: number[], p: Partial<TawlaState> = {}): TawlaState =>
    ({ ...s0, men: [me, foe], off: [15 - me.reduce((a, b) => a + b, 0), 15 - foe.reduce((a, b) => a + b, 0)], turn: 0, dice: left.slice(0, 2), left, ...p });
  const steps = (s: TawlaState): number[][] => r.legalActions(s).map((a) => ('op' in a && a.op === 'move' ? [a.from, a.die] : []));

  it('starts with all fifteen men on the far point, 360 pips each, diagonally apart', () => {
    expect([pips(s0.men[0]!), pips(s0.men[1]!)]).toEqual([360, 360]);
    expect([s0.men[0]![23], s0.men[1]![23], across(23)]).toEqual([15, 15, 11]);
    expect(s0.turn).toBe(s0.opening[0]! > s0.opening[1]! ? 0 : 1);
  });

  it('the second man leaves the start only after the first has passed the rival start', () => {
    const foe = men({ 23: 15 });
    // The runner on 14 has not passed point 11 yet: only it may move.
    expect(steps(at(men({ 23: 14, 14: 1 }), foe, [5, 2]))).toEqual([[14, 5], [14, 2]]);
    expect(steps(at(men({ 23: 14, 9: 1 }), foe, [5, 2]))).toEqual([[23, 5], [23, 2], [9, 5], [9, 2]]);
  });

  it('one rival man holds a point, nobody is hit', () => {
    // The rival's 5 is the player's 17; its 0 is the player's 12.
    // 23 → 17 is closed by a single man; the 1 first opens 22 → 16.
    expect(steps(at(men({ 23: 1, 0: 14 }), men({ 5: 1, 0: 14 }), [6, 1]))).toEqual([[23, 1]]);
    const n = r.apply(at(men({ 20: 1, 0: 14 }), men({ 5: 1, 0: 14 }), [2, 1]), { by: 'player', op: 'move', from: 20, die: 2 });
    expect([n.men[0]![18], n.men[1]![5]]).toEqual([1, 1]);
  });

  it('a sixth point in a row may not wall in a rival man behind it', () => {
    // Player points 5-9 and a man on 12 to put on 10: the rival's 17-22, its man on 23 behind.
    const me = men({ 5: 2, 6: 2, 7: 2, 8: 2, 9: 2, 12: 1, 0: 4 });
    expect(steps(at(me, men({ 23: 1, 1: 14 }), [2])).some(([f, d]) => f === 12 && d === 2)).toBe(false);
    // Without a rival man behind, the wall is allowed.
    expect(steps(at(me, men({ 1: 15 }), [2])).some(([f, d]) => f === 12 && d === 2)).toBe(true);
  });

  it('when only one die can be played, it has to be the higher one', () => {
    // From 10 either die goes; the rest would land on 3, held by the rival (its 15).
    const s = at(men({ 10: 1 }), men({ 15: 1, 0: 14 }), [5, 2]);
    expect(steps(s)).toEqual([[10, 5]]);
  });

  it('the winner scores the rival men still on the board', () => {
    const s = r.apply(at(men({ 0: 1 }), men({ 3: 11 }), [1], { off: [14, 4] }), { by: 'player', op: 'move', from: 0, die: 1 });
    expect([s.over, r.result(s)!.winner, r.result(s)!.score, r.result(s)!.stars]).toEqual([true, 'player', 11, 3]);
  });

  it('whole games keep fifteen men a side and end', () => {
    for (let seed = 1; seed <= 8; seed++) {
      let s = r.init(tawlaConfig(tm), seed);
      const ai = aiPrng(seed);
      const me = new Prng(seed);
      for (let i = 0; !s.over; i++) {
        expect(i).toBeLessThan(tm.maxTurns * 4 + 1);
        for (const x of [0, 1]) expect(s.men[x]!.reduce((a, b) => a + b, s.off[x]!)).toBe(15);
        for (let k = 0; k < 24; k++) expect(s.men[0]![k]! > 0 && s.men[1]![across(k)]! > 0).toBe(false);
        s = r.apply(s, s.turn === 0 ? { ...r.choose(s, 3, me), by: 'player' } as never : r.aiAction(s, 3, ai));
      }
    }
  });

  const file = join(root, 'vectors', 'tawla.json');
  it.runIf(existsSync(file))('replays vectors/tawla.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new TawlaRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  });
});
