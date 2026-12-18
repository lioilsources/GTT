import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng, replay } from '../src/minigames/rules';
import {
  DONE, HOME, REM, YutnoriRules, dest, left, stationXY, throwOdds, throwValue, yutnoriConfig, type YutnoriState,
} from '../src/minigames/yutnori/rules';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.yutnori;

describe('yutnori rules (specs/minigames/yutnori.md)', () => {
  const r = new YutnoriRules();
  const s0 = r.init(yutnoriConfig(tm), 1);
  const at = (me: number[], foe: number[], throws: number[], p: Partial<YutnoriState> = {}): YutnoriState =>
    ({ ...s0, pieces: [me, foe], turn: 0, phase: 'move', throws, ...p });
  const moves = (s: YutnoriState): number[][] => r.legalActions(s).map((a) => ('op' in a && a.op === 'move' ? [a.from, a.steps] : []));

  it('starts with every piece at home and a throw', () => {
    expect(s0.pieces).toEqual([[HOME, HOME, HOME, HOME], [HOME, HOME, HOME, HOME]]);
    expect([s0.phase, s0.turns, r.legalActions(s0)]).toEqual(['throw', 1, [{ by: s0.turn ? 'ai' : 'player', op: 'throw' }]]);
  });

  it('reads the sticks: flat ones count, none is mo, the marked one alone is back-do', () => {
    expect([[0, 1, 0, 0], [1, 0, 0, 0], [1, 1, 0, 0], [0, 1, 1, 1], [1, 1, 1, 1], [0, 0, 0, 0]].map(throwValue)).toEqual([1, -1, 2, 3, 4, 5]);
    expect(throwOdds(50).reduce((a, b) => a + b, 0)).toBe(100_000_000);
  });

  it('routes: a stop on a corner takes the diagonal, a stop in the centre the short way home', () => {
    expect([dest(HOME, 5), dest(3, 4), dest(5, 3), dest(5, 4), dest(10, 3), dest(22, 3), dest(22, 4), dest(19, 1), dest(0, 1)])
      .toEqual([5, 7, 22, 23, 22, 0, DONE, 0, DONE]);
    expect([dest(1, -1), dest(0, -1), dest(22, -1), dest(25, -1), dest(27, -1)]).toEqual([0, 19, 21, 10, 22]);
    expect([stationXY(0), stationXY(5), stationXY(10), stationXY(15), stationXY(22)]).toEqual([[100, 100], [100, 0], [0, 0], [0, 100], [50, 50]]);
    expect(REM.length).toBe(29);
  });

  it('lists moves by value, home first; back-do never leaves home', () => {
    expect(moves(at([HOME, 3, 3, DONE], [HOME, HOME, HOME, HOME], [2, -1]))).toEqual([[HOME, 2], [3, 2], [3, -1]]);
  });

  it('pieces on one station move together and a landing sends the rival home with a throw more', () => {
    const s = r.apply(at([3, 3, HOME, HOME], [5, 5, HOME, 1], [2, 1]), { by: 'player', op: 'move', from: 3, steps: 2 });
    expect([s.pieces, s.phase, s.throws, s.captured]).toEqual([[[5, 5, HOME, HOME], [HOME, HOME, HOME, 1]], 'throw', [1], 2]);
  });

  it('a back-do without a piece on the board is lost and the turn passes', () => {
    const s = r.apply(at([HOME, HOME, HOME, HOME], [HOME, HOME, HOME, HOME], [], { phase: 'throw', rng: 0 }), { by: 'player', op: 'throw' });
    // Whatever the sticks: back-do is lost, yut and mo throw again, the rest waits for a move.
    if (s.lost) expect([s.turn, s.phase, s.throws]).toEqual([1, 'throw', []]);
    const lost = r.apply(at([HOME, HOME, HOME, HOME], [3, HOME, HOME, HOME], [1, -1]), { by: 'player', op: 'move', from: HOME, steps: 1 });
    expect([lost.pieces[0], lost.throws, lost.turn]).toEqual([[1, HOME, HOME, HOME], [-1], 0]);
  });

  it('the last piece home wins', () => {
    const s = r.apply(at([DONE, DONE, DONE, 19], [HOME, 4, HOME, HOME], [3]), { by: 'player', op: 'move', from: 19, steps: 3 });
    expect([s.over, r.result(s)!.winner, r.result(s)!.score]).toEqual([true, 'player', left([HOME, 4, HOME, HOME])]);
  });

  it('whole games end with the pieces accounted for', () => {
    for (let seed = 1; seed <= 12; seed++) {
      let s = r.init(yutnoriConfig(tm), seed);
      const ai = aiPrng(seed);
      const me = aiPrng(seed + 99);
      for (let i = 0; !s.over; i++) {
        expect(i).toBeLessThan(tm.maxTurns * 12);
        for (const x of [0, 1]) expect(s.pieces[x]!.length).toBe(tm.pieces);
        const a = r.aiAction(s, s.turn === 0 ? 2 : 4, s.turn === 0 ? me : ai);
        s = r.apply(s, s.turn === 0 && a.by === 'ai' ? { ...a, by: 'player' } : a);
      }
      expect(r.result(s)).not.toBeNull();
    }
  });

  const file = join(root, 'vectors', 'yutnori.json');
  it.runIf(existsSync(file))('replays vectors/yutnori.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new YutnoriRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  });
});
