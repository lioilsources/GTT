import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { moveTile, sortSlots, syncSlots } from '../src/minigames/okey/rack';
import {
  cover, FAKE, kindOf, okeyConfig, OkeyRules, okeyOf, pairs, wins, type OkeyState,
} from '../src/minigames/okey/rules';
import { aiPrng } from '../src/minigames/rules';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.okey;

/** Tile of colour c (0 red, 1 blue, 2 black, 3 yellow), number n, copy 0 or 1. */
const T = (c: number, n: number, copy = 0): number => c * 13 + n - 1 + copy * 52;
// Okey kind for these hand tests: yellow 13 (indicator yellow 12); tiles of it are wild.
const OK = 3 * 13 + 12;
const W1 = T(3, 13), W2 = T(3, 13, 1);

describe('okey rules (specs/minigames/okey.md)', () => {
  it('deals 15 to the starter and 14 to the rest, 48 in the pile, the indicator sets the okey', () => {
    for (const seed of [1, 2, 3, 99]) {
      const r = new OkeyRules();
      const s = r.init(okeyConfig(tm, 3), seed);
      expect(s.racks[s.turn]!.length).toBe(15);
      expect(s.racks.reduce((a, rk) => a + rk.length, 0)).toBe(57);
      expect(s.stock.length).toBe(48);
      expect(kindOf(s.indicator)).not.toBe(FAKE);
      expect(s.phase).toBe('discard');
      const all = [...s.racks.flat(), ...s.stock, s.indicator].sort((a, b) => a - b);
      expect(all).toEqual(Array.from({ length: 106 }, (_, i) => i));
    }
    expect(okeyOf(T(0, 5))).toBe(T(0, 6));
    expect(okeyOf(T(2, 13, 1))).toBe(T(2, 1));
  });

  it('runs, groups and wilds; 13 does not lead to 1', () => {
    expect(cover([T(0, 1), T(0, 2), T(0, 3)], OK)).toBe(3);
    expect(cover([T(0, 12), T(0, 13), T(0, 1)], OK)).toBe(0);
    expect(cover([T(0, 7), T(1, 7), T(2, 7), T(3, 7)], OK)).toBe(4);
    expect(cover([T(0, 7), T(0, 7, 1), T(2, 7)], OK)).toBe(0);
    expect(cover([T(0, 7), W1, T(2, 7)], OK)).toBe(3);
    expect(cover([T(1, 4), W1, T(1, 6), T(1, 7)], OK)).toBe(4);
    // The false joker is the okey kind itself (yellow 13), not wild.
    expect(cover([T(3, 11), T(3, 12), 104], OK)).toBe(3);
    expect(cover([T(0, 11), T(0, 12), 104], OK)).toBe(0);
    const hand = [
      T(0, 1), T(0, 2), T(0, 3), T(0, 4),
      T(1, 9), T(2, 9), T(3, 9),
      T(2, 10), T(2, 11), T(2, 12),
      T(1, 5), T(1, 6), W1, W2,
    ];
    expect(wins(hand, OK)).toBe('set');
    expect(wins([...hand.slice(0, 13), T(3, 1)], OK)).toBe('');
  });

  it('seven pairs win, a wild pairs with anything', () => {
    const p = [1, 2, 3, 4, 5, 6].flatMap((n) => [T(0, n), T(0, n, 1)]);
    expect(pairs([...p, T(1, 1), T(1, 1, 1)], OK)).toBe(true);
    expect(pairs([...p, T(1, 1), W1], OK)).toBe(true);
    expect(pairs([...p, T(1, 1), T(1, 2)], OK)).toBe(false);
    expect(wins([...p.slice(0, 10), T(2, 1), T(2, 1, 1), T(3, 5), W1], OK)).toBe('pairs');
  });

  it('draw or take on the left, discard passes the turn, finish ends the game', () => {
    const r = new OkeyRules();
    const s0 = r.init(okeyConfig(tm, 3), 7);
    const hand = [
      T(0, 1), T(0, 2), T(0, 3), T(0, 4),
      T(1, 9), T(2, 9), T(3, 9),
      T(2, 10), T(2, 11), T(2, 12),
      T(1, 5), T(1, 6), T(1, 7), T(3, 1),
    ];
    const s: OkeyState = { ...s0, okey: OK, turn: 0, phase: 'draw', racks: [hand, [], [], []], piles: [[], [], [], [T(1, 8)]] };
    expect(r.legalActions(s).map((a) => ('op' in a ? a.op : ''))).toEqual(['draw', 'take']);
    const took = r.apply(s, { by: 'player', op: 'take' });
    expect(took.piles[3]).toEqual([]);
    expect(took.phase).toBe('discard');
    const legal = r.legalActions(took);
    expect(legal[0]).toEqual({ by: 'player', op: 'finish', tile: T(3, 1) });
    expect(legal.filter((a) => 'op' in a && a.op === 'discard').length).toBe(15);
    const end = r.apply(took, legal[0]!);
    expect([end.over, end.winner, end.how]).toEqual([true, 0, 'set']);
    expect(r.result(end)).toEqual({ winner: 'player', stars: 3, score: 300, seat: 0, how: 'set', cover: 14 });

    const drew = r.apply(s, { by: 'player', op: 'draw' });
    expect(drew.stock.length).toBe(s.stock.length - 1);
    const next = r.apply(drew, { by: 'player', op: 'discard', tile: T(3, 1) });
    expect([next.turn, next.phase, next.piles[0]]).toEqual([1, 'draw', [T(3, 1)]]);
    expect(() => r.apply(next, { by: 'player', op: 'draw' })).toThrow();
  });

  it('an empty pile ends the round after the discard; stars by cover', () => {
    const r = new OkeyRules();
    const s0 = r.init(okeyConfig(tm, 3), 7);
    const s: OkeyState = { ...s0, turn: 0, phase: 'discard', stock: [] };
    const end = r.apply(s, { by: 'player', op: 'discard', tile: s.racks[0]![0]! });
    expect([end.over, end.how, end.winner]).toEqual([true, 'stock', -1]);
    expect(r.result(end)!.winner).toBe('draw');
    expect([1, 2]).toContain(r.result(end)!.stars);
    const to = r.apply(s0, { by: 'timeout' });
    expect(to.how).toBe('timeout');
    expect([0, 1]).toContain(r.result(to)!.stars);
  });

  it('the NPC finishes when it can and games end at every level', () => {
    for (const level of [1, 3, 5]) {
      const r = new OkeyRules();
      let s = r.init(okeyConfig(tm, level), level * 11);
      const ai = aiPrng(level * 11);
      let n = 0;
      while (!s.over && n < 400) {
        const a = r.aiAction(s, s.turn === 0 ? 5 : level, ai);
        s = r.apply(s, a);
        n++;
      }
      expect(s.over).toBe(true);
      expect(['set', 'pairs', 'stock']).toContain(s.how);
    }
  });
});

describe('okey rack layout (UI)', () => {
  it('keeps the arrangement, fills gaps, moves by swap', () => {
    const a = syncSlots([], [5, 9, 20], 12);
    expect(a.slice(0, 4)).toEqual([5, 9, 20, -1]);
    const b = moveTile(a, 5, 13);
    expect([b[0], b[13]]).toEqual([-1, 5]);
    const c = syncSlots(b, [9, 20, 33], 12);
    expect([c[0], c[13]]).toEqual([33, -1]);
  });

  it('sorts runs and groups in blocks, single tiles after them, wilds last', () => {
    const rack = [T(1, 4), T(0, 2), T(0, 3), T(0, 1), T(1, 5), W1, T(2, 4)];
    const runs = sortSlots(rack, OK, 'runs', 12);
    expect(runs.slice(0, 10)).toEqual([T(0, 1), T(0, 2), T(0, 3), -1, T(1, 4), T(1, 5), -1, T(2, 4), -1, W1]);
    const groups = sortSlots(rack, OK, 'groups', 12);
    expect(groups.slice(0, 9)).toEqual([T(1, 4), T(2, 4), -1, T(0, 1), T(0, 2), T(0, 3), T(1, 5), -1, W1]);
    expect(groups.filter((x) => x >= 0).length).toBe(7);
  });
});
