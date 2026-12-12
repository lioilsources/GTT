import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { bounds, layoutLine } from '../src/minigames/domino/layout';
import { dominoConfig, DominoRules, handPips, has, TILES, type DominoState } from '../src/minigames/domino/rules';
import { aiPrng, replay } from '../src/minigames/rules';
import { Prng } from '../src/rules/prng';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.domino;
/** Tile id of a-b. */
const T = (a: number, b: number): number => TILES.findIndex((t) => t[0] === Math.min(a, b) && t[1] === Math.max(a, b));

describe('domino rules (specs/minigames/domino.md)', () => {
  const r = new DominoRules();
  const s0 = r.init(dominoConfig(tm), 1);
  const at = (p: Partial<DominoState>): DominoState => ({ ...s0, line: [], first: 0, turn: 0, ...p });

  it('deals ten different tiles of the 55 to each seat', () => {
    expect(TILES.length).toBe(55);
    expect(s0.hands.map((h) => h.length)).toEqual([10, 10, 10, 10]);
    expect(new Set(s0.hands.flat()).size).toBe(40);
    expect(s0.turn).toBe(s0.starter);
  });

  it('tiles join by the same number on either end, turned as they lie', () => {
    const s = at({ hands: [[T(3, 5), T(0, 1), T(2, 5)], [T(2, 9)], [T(1, 1)], [T(8, 8)]], line: [[5, 2]] });
    expect(r.legalActions(s)).toEqual([
      { by: 'player', op: 'play', tile: T(3, 5), side: 'l' },
      { by: 'player', op: 'play', tile: T(2, 5), side: 'l' },
      { by: 'player', op: 'play', tile: T(2, 5), side: 'r' },
    ]);
    const l = r.apply(s, { by: 'player', op: 'play', tile: T(3, 5), side: 'l' });
    expect([l.line, l.first, l.turn, r.ends(l)]).toEqual([[[3, 5], [5, 2]], 1, 1, [3, 2]]);
    const e = r.apply(s, { by: 'player', op: 'play', tile: T(2, 5), side: 'r' });
    expect(e.line).toEqual([[5, 2], [2, 5]]);
  });

  it('a pass is allowed only without a fitting tile and reveals the missing numbers', () => {
    const s = at({ hands: [[T(0, 1)], [T(5, 9)], [T(1, 1)], [T(8, 8)]], line: [[5, 2]] });
    expect(r.legalActions(s)).toEqual([{ by: 'player', op: 'pass' }]);
    const n = r.apply(s, { by: 'player', op: 'pass' });
    expect([n.turn, n.passed[0], n.voids[0]]).toEqual([1, true, [2, 5]]);
    expect(() => r.apply(n, { by: 'ai', op: 'pass' })).toThrow();
  });

  it('going out scores both hands of the rivals, the winner starts the next deal', () => {
    const s = at({ hands: [[T(2, 5)], [T(5, 9)], [T(1, 1)], [T(8, 8)]], line: [[5, 2]], scores: [10, 20] });
    const n = r.apply(s, { by: 'player', op: 'play', tile: T(2, 5), side: 'l' });
    expect([n.phase, n.last, n.scores, n.starter]).toEqual(['score', { how: 'out', seat: 0, team: 0, points: 30, pips: [0, 14, 2, 16] }, [40, 20], 0]);
    const d = r.apply(n, { by: 'player', op: 'next' });
    expect([d.deal, d.phase, d.turn, d.line]).toEqual([2, 'play', 0, []]);
  });

  it('a blocked game goes to the pair of the lightest hand; a tie between the pairs scores nothing', () => {
    const block = (hands: number[][]): DominoState =>
      r.apply(at({ hands, line: [[4, 2]], starter: 3 }), { by: 'player', op: 'play', tile: T(2, 4), side: 'r' });
    const a = block([[T(2, 4), T(9, 9)], [T(0, 1)], [T(7, 7)], [T(8, 8)]]);
    expect([a.last.how, a.last.team, a.last.points, a.scores, a.starter]).toEqual(['block', 1, 32, [0, 32], 1]);
    const t = block([[T(2, 4), T(0, 1)], [T(0, 1)], [T(7, 7)], [T(8, 8)]]);
    expect([t.last.team, t.last.points, t.scores, t.starter]).toEqual([-1, 0, [0, 0], 3]);
  });

  it('the game ends at the target or after the last deal; stars by the lead', () => {
    const s = at({ phase: 'score', scores: [120, 20] });
    const n = r.apply(s, { by: 'player', op: 'next' });
    expect([n.over, r.result(n)]).toEqual([true, { winner: 'player', stars: 3, score: 120, scores: [120, 20] }]);
    expect(r.apply(at({ phase: 'score', scores: [40, 40], deal: tm.maxDeals }), { by: 'player', op: 'next' }).over).toBe(true);
    expect(r.result(r.apply(at({ scores: [5, 9] }), { by: 'timeout' }))).toEqual({ winner: 'ai', stars: 0, score: 5, scores: [5, 9] });
  });

  it('whole games of the AI end and keep the tiles together; the line fits together and never overlaps', () => {
    for (let seed = 1; seed <= 12; seed++) {
      let s = r.init(dominoConfig(tm), seed);
      const ai = aiPrng(seed);
      const me = new Prng(seed);
      for (let i = 0; !s.over; i++) {
        expect(i).toBeLessThan(1500);
        if (s.phase === 'score') {
          expect(s.hands.flat().length + s.line.length).toBe(40);
          expect(s.last.pips).toEqual(s.hands.map(handPips));
          for (let k = 1; k < s.line.length; k++) expect(s.line[k]![0]).toBe(s.line[k - 1]![1]);
          for (const w of [13, 18]) {
            const p = layoutLine(s.line, s.first, w);
            const used = new Set<string>();
            for (const t of p) {
              for (let dx = 0; dx < (t.vertical ? 2 : 4); dx++) for (let dy = 0; dy < (t.vertical ? 4 : 2); dy++) used.add(`${t.x * 2 + dx},${t.y * 2 + dy}`);
            }
            expect(used.size).toBe(p.length * 8);
            const [x0, , x1] = bounds(p);
            expect(x1 - x0).toBeLessThanOrEqual(w + 1);
          }
        }
        const a = s.phase === 'score' ? { by: 'player' as const, op: 'next' as const }
          : r.actor(s) === 0 ? r.choose(s, 3, me) : r.aiAction(s, 3, ai);
        s = r.apply(s, a);
      }
    }
  });

  it('the AI goes out when it can', () => {
    const s = at({ turn: 1, hands: [[T(0, 0)], [T(2, 5)], [T(1, 1)], [T(8, 8)]], line: [[5, 3]] });
    const a = r.aiAction(s, 5, aiPrng(1));
    expect(has((a as { tile: number }).tile, 5)).toBe(true);
    expect(() => r.aiAction(at({}), 5, aiPrng(1))).toThrow();
  });

  const file = join(root, 'vectors', 'domino.json');
  it.runIf(existsSync(file))('replays vectors/domino.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new DominoRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  });
});
