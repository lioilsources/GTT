import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng, replay } from '../src/minigames/rules';
import { CongklakRules, congklakConfig, sow, type CongklakState } from '../src/minigames/congklak/rules';
import { Prng } from '../src/rules/prng';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.congklak;

describe('congklak rules (specs/minigames/congklak.md)', () => {
  const r = new CongklakRules();
  const s0 = r.init(congklakConfig(tm), 1);
  const at = (p: Partial<CongklakState>): CongklakState => ({ ...s0, turn: 0, left: 2, ...p });
  const FULL = [3, 3, 3, 3, 3, 3, 3];

  it('starts with seven shells in every hole', () => {
    expect([s0.holes, s0.store]).toEqual([[Array(7).fill(7), Array(7).fill(7)], [0, 0]]);
  });

  it('sowing fills the own store and passes by the store of the rival', () => {
    const b = [0, 0, 0, 0, 0, 0, 14, 0, 0, 0, 0, 0, 0, 0, 0, 5];
    sow(b, 0, 6);
    expect(b[15]).toBe(5);
    expect(b[7]).toBeGreaterThan(0);
    expect(b.reduce((a, x) => a + x, 0)).toBe(19);
  });

  it('the last shell into a full hole goes on with the next lap', () => {
    const b = [0, 2, 1, 0, 0, 0, 0, 0, 3, 3, 3, 3, 3, 3, 0, 0];
    expect(sow(b, 0, 2)).toEqual({ laps: 2, end: 'empty', taken: 0 });
  });

  it('the last shell into an own empty hole captures the hole opposite', () => {
    const b = [0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0];
    expect([sow(b, 0, 1), b[7], b[14]]).toEqual([{ laps: 1, end: 'take', taken: 5 }, 5, 0]);
  });

  it('a move into the own store gives one more move, never more than the limit', () => {
    const holes = [[1, 1, 3, 3, 3, 3, 3], FULL];
    const n = r.apply(at({ holes }), { by: 'player', hole: 0 });
    expect([n.move.end, n.turn, n.left]).toEqual(['store', 0, 1]);
    expect(r.apply({ ...n, holes }, { by: 'player', hole: 0 }).turn).toBe(1);
  });

  it('whole games keep all 98 shells and end', () => {
    for (let seed = 1; seed <= 12; seed++) {
      let s = r.init(congklakConfig(tm), seed);
      const ai = aiPrng(seed);
      const me = new Prng(seed);
      for (let i = 0; !s.over; i++) {
        expect(i).toBeLessThan(400);
        expect([...s.holes.flat(), ...s.store].reduce((a, b) => a + b, 0)).toBe(98);
        s = r.apply(s, s.turn === 0 ? r.choose(s, 2, me) : r.aiAction(s, 2, ai));
      }
      expect(s.store[0]! + s.store[1]!).toBe(98);
    }
  });

  const file = join(root, 'vectors', 'congklak.json');
  it.runIf(existsSync(file))('replays vectors/congklak.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new CongklakRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  });
});
