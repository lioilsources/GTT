import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng, replay } from '../src/minigames/rules';
import { BAR, NardRules, nardConfig, pips, START, type NardState } from '../src/minigames/nard/rules';
import { Prng } from '../src/rules/prng';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.nard;

describe('nard rules (specs/minigames/nard.md)', () => {
  const r = new NardRules();
  const s0 = r.init(nardConfig(tm), 1);
  const men = (m: Record<number, number>): number[] => Array.from({ length: 25 }, (_, k) => m[k] ?? 0);
  const at = (me: number[], foe: number[], left: number[], p: Partial<NardState> = {}): NardState =>
    ({ ...s0, men: [me, foe], off: [15 - me.reduce((a, b) => a + b, 0), 15 - foe.reduce((a, b) => a + b, 0)], turn: 0, dice: left.slice(0, 2), left, ...p });
  const steps = (s: NardState): number[][] => r.legalActions(s).map((a) => ('op' in a && a.op === 'move' ? [a.from, a.die] : []));

  it('starts with 167 pips each; the higher opening die starts and throws anew', () => {
    expect([pips(s0.men[0]!), pips(s0.men[1]!)]).toEqual([167, 167]);
    expect(s0.opening[0]).not.toBe(s0.opening[1]);
    expect(s0.turn).toBe(s0.opening[0]! > s0.opening[1]! ? 0 : 1);
    expect(s0.left.slice(0, 2)).toEqual(s0.dice);
  });

  it('a man on the bar enters first; two rivals close a point; nothing to play means a pass', () => {
    const foe = men({ 5: 2, 0: 13 });
    expect(steps(at(men({ [BAR]: 1, 5: 14 }), foe, [6, 2]))).toEqual([[BAR, 2]]);
    expect(r.legalActions(at(men({ [BAR]: 1, 5: 14 }), foe, [6, 1]))).toEqual([{ by: 'player', op: 'pass' }]);
  });

  it('a single rival man is hit and goes to the bar', () => {
    const foe = [...START];
    foe[23] = 1;
    foe[22] = 1;
    const n = r.apply(at([...START], foe, [5, 2]), { by: 'player', op: 'move', from: 5, die: 5 });
    expect([n.men[1]![BAR], n.men[1]![23], n.men[0]![0], n.left]).toEqual([1, 0, 1, [2]]);
  });

  it('when only one die can be played, it has to be the higher one', () => {
    // From 10 either die goes, the rest of the throw is closed by the point on 3.
    const s = at(men({ 10: 1 }), men({ 20: 2, 0: 13 }), [5, 2]);
    expect(steps(s)).toEqual([[10, 5]]);
  });

  it('bears off with the exact die, or with a higher one from the rear point', () => {
    expect(steps(at(men({ 3: 1, 1: 1 }), men({ 0: 15 }), [6, 2])).sort()).toEqual([[1, 2], [3, 2], [3, 6]]);
  });

  it('a win without a man of the loser off is a mars', () => {
    const s = r.apply(at(men({ 0: 1 }), men({ 10: 15 }), [1]), { by: 'player', op: 'move', from: 0, die: 1 });
    expect([s.over, r.result(s)!.winner, r.result(s)!.mars]).toEqual([true, 'player', true]);
  });

  it('whole games keep fifteen men a side and end', () => {
    for (let seed = 1; seed <= 12; seed++) {
      let s = r.init(nardConfig(tm), seed);
      const ai = aiPrng(seed);
      const me = new Prng(seed);
      for (let i = 0; !s.over; i++) {
        expect(i).toBeLessThan(tm.maxTurns * 4 + 1);
        for (const x of [0, 1]) expect(s.men[x]!.reduce((a, b) => a + b, s.off[x]!)).toBe(15);
        s = r.apply(s, s.turn === 0 ? r.choose(s, 3, me) : r.aiAction(s, 3, ai));
      }
    }
  });

  const file = join(root, 'vectors', 'nard.json');
  it.runIf(existsSync(file))('replays vectors/nard.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new NardRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  });
});
