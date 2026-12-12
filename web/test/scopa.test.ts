import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng, replay } from '../src/minigames/rules';
import { captures, primiera, ScopaRules, scopaConfig, SETTEBELLO, type ScopaState } from '../src/minigames/scopa/rules';
import { Prng } from '../src/rules/prng';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.scopa;
/** Suits: 0 swords, 1 clubs, 2 coins, 3 cups. */
const K = (value: number, suit: number): number => suit * 10 + value - 1;

describe('scopa rules (specs/minigames/scopa.md)', () => {
  const r = new ScopaRules();
  const s0 = r.init(scopaConfig(tm), 1);
  const at = (p: Partial<ScopaState>): ScopaState => ({ ...s0, turn: 0, first: 0, ...p });

  it('deals three cards each and four open ones', () => {
    expect([s0.hands.map((x) => x.length), s0.table.length, s0.deck.length]).toEqual([[3, 3], 4, 30]);
    expect(new Set([...s0.hands.flat(), ...s0.table, ...s0.deck]).size).toBe(40);
  });

  it('a card of the same value goes before sums', () => {
    const table = [K(7, 0), K(3, 1), K(4, 2), K(2, 3), K(5, 0)];
    expect(captures(table, K(7, 3))).toEqual([[K(7, 0)]]);
    expect(captures(table.slice(1), K(7, 3))).toEqual([[K(3, 1), K(4, 2)], [K(2, 3), K(5, 0)]]);
    expect(captures([K(9, 0)], K(8, 1))).toEqual([]);
  });

  it('a card that can capture has to', () => {
    const s = at({ hands: [[K(5, 0)], [K(1, 0)]], table: [K(2, 3), K(3, 3)] });
    expect(r.legalActions(s)).toEqual([{ by: 'player', op: 'play', card: K(5, 0), take: [K(2, 3), K(3, 3)] }]);
    expect(() => r.apply(s, { by: 'player', op: 'play', card: K(5, 0), take: [] })).toThrow();
  });

  it('emptying the table is a scopa, except with the last card of the deal', () => {
    const play = { by: 'player' as const, op: 'play' as const, card: K(5, 0), take: [K(2, 3), K(3, 3)] };
    const s = r.apply(at({ hands: [[K(5, 0), K(1, 0)], [K(1, 1), K(2, 1)]], table: [K(2, 3), K(3, 3)] }), play);
    expect([s.move.scopa, s.scope, s.table]).toEqual([true, [1, 0], []]);
    const end = r.apply(at({ hands: [[K(5, 0)], []], table: [K(2, 3), K(3, 3)], deck: [] }), play);
    expect([end.phase, end.move.scopa, end.last.scope]).toEqual(['score', false, [0, 0]]);
  });

  it('the rest of the table goes to the last taker; the settebello is a point', () => {
    const s = r.apply(at({ hands: [[K(9, 0)], []], table: [SETTEBELLO], deck: [], taker: 1 }), { by: 'player', op: 'play', card: K(9, 0), take: [] });
    expect([s.last.settebello, s.last.cards]).toEqual([1, [0, 2]]);
  });

  it('primiera needs all four suits', () => {
    expect(primiera([0, 1, 2, 3].map((x) => K(7, x)))).toBe(84);
    expect(primiera([K(7, 0), K(7, 1), K(7, 2), K(6, 2)])).toBe(0);
  });

  it('the AI does not look into the hand of the player or the deck', () => {
    const s = at({ turn: 1, first: 1 });
    const unseen = [...s.hands[0]!, ...s.deck].reverse();
    const other = { ...s, hands: [unseen.slice(0, 3), s.hands[1]!], deck: unseen.slice(3) };
    for (let i = 1; i < 30; i++) expect(r.aiAction(other, 5, aiPrng(i))).toEqual(r.aiAction(s, 5, aiPrng(i)));
  });

  it('whole games end with a winner at the target, or a draw after the last allowed deal', () => {
    for (let seed = 1; seed <= 12; seed++) {
      let s = r.init(scopaConfig(tm), seed);
      const ai = aiPrng(seed);
      const me = new Prng(seed);
      for (let i = 0; !s.over; i++) {
        expect(i).toBeLessThan(tm.maxDeals * 37 + 1);
        s = r.apply(s, s.phase === 'score' ? { by: 'player', op: 'next' } : r.actor(s) === 0 ? r.choose(s, 3, me) : r.aiAction(s, 3, ai));
      }
      expect(s.deal === tm.maxDeals || Math.max(...s.scores) >= tm.target).toBe(true);
    }
  });

  const file = join(root, 'vectors', 'scopa.json');
  it.runIf(existsSync(file))('replays vectors/scopa.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new ScopaRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  });
});
