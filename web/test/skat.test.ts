import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng, replay } from '../src/minigames/rules';
import { beats, GRAND, pointsOf, skatConfig, SkatRules, type SkatState } from '../src/minigames/skat/rules';
import { Prng } from '../src/rules/prng';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.skat;
const [D, H, S, C] = [0, 1, 2, 3];
/** Card of a suit by its face. */
const K = (suit: number, face: string): number => suit * 8 + ['7', '8', '9', 'Q', 'K', '10', 'A', 'J'].indexOf(face);

describe('skat rules (specs/minigames/skat.md)', () => {
  const r = new SkatRules();
  const s0 = r.init(skatConfig(tm), 1);
  const at = (p: Partial<SkatState>): SkatState => ({ ...s0, ...p });

  it('deals 3 × 10 cards and two hidden ones; the pack is worth 120', () => {
    expect([...s0.hands.map((h) => h.length), s0.skat.length]).toEqual([10, 10, 10, 2]);
    expect(new Set([...s0.hands.flat(), ...s0.skat]).size).toBe(32);
    expect(Array.from({ length: 32 }, (_, i) => pointsOf(i)).reduce((a, b) => a + b, 0)).toBe(120);
  });

  it('jacks are the top trumps by suit, 10 beats the king, other suits do not win', () => {
    expect(beats(K(S, 'J'), K(H, 'J'), H)).toBe(true);
    expect(beats(K(D, 'J'), K(H, 'A'), H)).toBe(true);
    expect(beats(K(C, '10'), K(C, 'K'), H)).toBe(true);
    expect(beats(K(H, '7'), K(C, 'A'), H)).toBe(true);
    expect(beats(K(H, '7'), K(C, 'A'), GRAND)).toBe(false);
    expect(beats(K(D, 'J'), K(C, 'A'), GRAND)).toBe(true);
  });

  it('one round of bids: only higher ones, grand ends it, all passes force the forehand', () => {
    const a = r.apply(s0, { by: 'player', op: 'bid', bid: 1 });
    expect(r.legalActions(a).map((x) => (x as { bid: number }).bid)).toEqual([0, 2]);
    const g = r.apply(a, { by: 'ai', op: 'bid', bid: 2 });
    expect([g.solo, g.trump, g.phase, g.hands[1]!.length, g.skat, g.forced]).toEqual([1, GRAND, 'discard', 12, [], false]);
    const w = r.apply(r.apply(a, { by: 'ai', op: 'bid', bid: 0 }), { by: 'ai', op: 'bid', bid: 0 });
    expect([w.solo, w.phase, w.trump]).toEqual([0, 'trump', -1]);
    let f = s0;
    for (const by of ['player', 'ai', 'ai'] as const) f = r.apply(f, { by, op: 'bid', bid: 0 });
    expect([f.solo, f.forced, f.phase]).toEqual([0, true, 'trump']);
  });

  it('the discard counts for the soloist and the forehand leads', () => {
    const s = at({ phase: 'discard', solo: 1, trump: C, turn: 1, forehand: 0, hands: [s0.hands[0]!, [K(H, '10'), K(H, 'A'), K(C, 'J')], []] });
    const n = r.apply(s, { by: 'ai', op: 'discard', cards: [K(H, '10'), K(H, 'A')] });
    expect([n.points, n.phase, n.turn, n.hands[1], n.skat]).toEqual([[21, 0], 'play', 0, [K(C, 'J')], [K(H, '10'), K(H, 'A')]]);
    expect(() => r.apply(s, { by: 'ai', op: 'discard', cards: [K(H, 'A'), K(H, '10')] })).toThrow();
  });

  it('suit must be followed, a jack belongs to the trumps', () => {
    const s = at({ phase: 'play', solo: 0, trump: C, turn: 0, leader: 2, trick: [K(H, '7')], hands: [[K(H, 'J'), K(H, 'A'), K(S, '7')], [], []] });
    expect(r.legalCards(s)).toEqual([K(H, 'A')]);
    expect(r.legalCards({ ...s, trick: [K(C, '7')] })).toEqual([K(H, 'J')]);
    expect(r.legalCards({ ...s, trick: [K(D, '7')] }).length).toBe(3);
  });

  it('scores the deal: 61 wins, 90 doubles, a lost bid costs twice, a forced game once', () => {
    const end = (points: number[], forced: boolean): SkatState => {
      const s = at({
        phase: 'play', solo: 0, trump: C, forced, tricks: 9, leader: 0, turn: 0, points, trick: [],
        hands: [[K(C, 'A')], [K(D, '7')], [K(D, '8')]],
      });
      const a = r.apply(s, { by: 'player', op: 'play', card: K(C, 'A') });
      return r.apply(r.apply(a, { by: 'ai', op: 'play', card: K(D, '7') }), { by: 'ai', op: 'play', card: K(D, '8') });
    };
    const b = tm.base[C]!;
    expect(end([50, 59], false).last).toEqual({ solo: 0, trump: C, points: 61, won: true, schneider: false, value: b });
    expect(end([79, 30], false).last).toMatchObject({ won: true, schneider: true, value: 2 * b });
    expect(end([49, 60], false).last).toMatchObject({ won: false, schneider: false, value: -2 * b });
    expect(end([49, 60], true).last.value).toBe(-b);
    expect(end([19, 90], false).last).toMatchObject({ schneider: true, value: -4 * b });
    expect(end([50, 59], false).scores).toEqual([b, 0, 0]);
  });

  it('result: lead over the better rival, never a negative score', () => {
    const res = (scores: number[]) => r.result(r.apply(at({ scores }), { by: 'timeout' }));
    expect(res([50, 5, 0])).toEqual({ winner: 'player', stars: 3, score: 50, scores: [50, 5, 0] });
    expect(res([0, 0, -20])).toMatchObject({ winner: 'draw', stars: 0 });
    expect(res([-24, 0, 10])).toMatchObject({ winner: 'ai', stars: 0, score: 0 });
  });

  it('advice: pass with a poor hand, grand with jacks and aces', () => {
    expect(r.advice([K(D, '7'), K(D, '8'), K(H, '7'), K(H, '8'), K(S, '7'), K(S, '8'), K(S, '9'), K(C, '7'), K(C, '8'), K(C, 'Q')]).bid).toBe(0);
    const good = [K(C, 'J'), K(S, 'J'), K(H, 'J'), K(D, 'J'), K(C, 'A'), K(C, '10'), K(S, 'A'), K(S, '10'), K(H, 'A'), K(D, 'A')];
    expect(r.advice(good).bid).toBe(2);
    const suit = [K(C, 'J'), K(S, 'J'), K(C, 'A'), K(C, '10'), K(C, 'K'), K(C, '9'), K(C, '8'), K(D, '7'), K(D, '8'), K(H, 'Q')];
    expect(r.advice(suit)).toEqual({ bid: 1, suit: C });
  });

  it('whole games of the AI end with 120 points in every deal', () => {
    for (let seed = 1; seed <= 12; seed++) {
      let s = r.init(skatConfig(tm), seed);
      const ai = aiPrng(seed);
      const me = new Prng(seed);
      for (let i = 0; !s.over; i++) {
        expect(i).toBeLessThan(400);
        if (s.phase === 'score') expect(s.points[0]! + s.points[1]!).toBe(120);
        const a = s.phase === 'score' ? { by: 'player' as const, op: 'next' as const }
          : r.actor(s) === 0 ? r.choose(s, 3, me) : r.aiAction(s, 4, ai);
        s = r.apply(s, a);
      }
      expect(s.deal).toBe(tm.deals);
    }
  });

  const file = join(root, 'vectors', 'skat.json');
  it.runIf(existsSync(file))('replays vectors/skat.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new SkatRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  });
});
