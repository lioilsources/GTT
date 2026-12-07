import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { fanOf, handValue, mahjongConfig, MahjongRules, shape, wins, type MahjongState } from '../src/minigames/mahjong/rules';
import { aiPrng, replay } from '../src/minigames/rules';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.mahjong;

/** Tile of kind k, copy 0–3. Kinds: 0–8 dots, 9–17 bamboo, 18–26 characters, 27–30 winds, 31–33 dragons. */
const T = (k: number, copy = 0): number => k * 4 + copy;
const run = (k: number): number[] => [T(k), T(k + 1), T(k + 2)];
const three = (k: number): number[] => [T(k), T(k, 1), T(k, 2)];
const pair = (k: number): number[] => [T(k), T(k, 1)];
const sort = (x: number[]): number[] => [...x].sort((a, b) => a - b);

describe('mahjong rules (specs/minigames/mahjong.md)', () => {
  const r = new MahjongRules();
  const s0 = r.init(mahjongConfig(tm), 1);
  const empty = (): MahjongState => ({
    ...s0, hands: [[], [], [], []], melds: [[], [], [], []], discards: [[], [], [], []], asked: [], last: -1, from: -1,
  });

  it('deals 14 to the dealer and 13 to the rest, 83 in the wall', () => {
    for (const seed of [1, 2, 3, 99]) {
      const s = r.init(mahjongConfig(tm), seed);
      expect(s.hands[s.dealer]!.length).toBe(14);
      expect(s.hands.reduce((a, h) => a + h.length, 0)).toBe(53);
      expect(s.wall.length).toBe(83);
      expect([s.turn, s.phase, s.fresh]).toEqual([s.dealer, 'discard', true]);
    }
  });

  it('shape and winning hands: four sets and a pair, seven pairs, 9 does not lead to 1', () => {
    const h = sort([...run(0), ...run(10), ...three(20), ...three(31), ...pair(27)]);
    expect(shape(h)).toBe(14);
    expect(wins(h, 0)).toBe(true);
    expect(wins(sort([...run(0), ...three(20), ...pair(27)]), 2)).toBe(true);
    const seven = sort([0, 3, 9, 12, 20, 27, 33].flatMap((k) => pair(k)));
    expect(wins(seven, 0)).toBe(true);
    expect(wins(seven, 1)).toBe(false);
    // 8-9-1 of dots is no run.
    expect(shape([T(7), T(8), T(9)])).toBe(0);
    expect(shape(sort([...run(6), T(8, 1), T(8, 2)]))).toBe(5);
    // Honours never make runs.
    expect(shape([T(27), T(28), T(29)])).toBe(0);
  });

  it('fan: self-drawn, concealed, all pungs, flushes, dragons and winds', () => {
    // Pure dots, chows: 1 + self + concealed + 6.
    const pure = sort([...run(0), ...run(3), ...run(6), ...three(1), ...pair(4)]);
    expect(wins(pure, 0)).toBe(true);
    expect(fanOf(pure, [], 0, 0, true)).toBe(1 + 1 + 1 + 6);
    // Half flush with pungs of red dragon and east, dealer seat 0 sits east: 1 + 3 (all pungs) + 3 + 1 + 1 + 1.
    const half = sort([...three(9), ...three(12), ...three(31), ...three(27), ...pair(15)]);
    expect(fanOf(half, [], 0, 0, false)).toBe(1 + 1 + 3 + 3 + 1 + 1 + 1);
    // An exposed chow costs the concealed and all-pungs fan.
    expect(fanOf(sort([...three(12), ...three(31), ...three(27), ...pair(15)]), [{ type: 'chow', tiles: run(9) }], 0, 0, false))
      .toBe(1 + 3 + 1 + 1 + 1);
    const seven = sort([0, 3, 9, 12, 20, 27, 33].flatMap((k) => pair(k)));
    expect(fanOf(seven, [], 1, 0, true)).toBe(1 + 1 + 1 + 4);
  });

  it('a discard asks the win first, then pung, then the chow of the next seat; pass draws for the next seat', () => {
    const s: MahjongState = {
      ...empty(), turn: 0, phase: 'discard', fresh: false,
      hands: [
        sort([T(2, 3), T(30), T(30, 1), T(30, 2)]),
        sort([T(0), T(1), T(9), T(9, 1), T(9, 2)]),
        sort([T(2), T(2, 1), T(20)]),
        sort([...run(3), ...run(12), ...three(20), ...three(31), T(2, 2)]),
      ],
      wall: [T(33), T(33, 1)],
    };
    const n = r.apply(s, { by: 'player', op: 'discard', tile: T(2, 3) });
    expect([n.phase, n.asked, n.last, n.from]).toEqual(['claim', [3, 2, 1], T(2, 3), 0]);
    expect(r.legalActions(n)).toEqual([{ by: 'ai', op: 'win' }, { by: 'ai', op: 'pass' }]);
    const p = r.apply(n, { by: 'ai', op: 'pass' });
    expect(r.legalActions(p).map((a) => (a as { op: string }).op)).toEqual(['pung', 'pass']);
    const q = r.apply(p, { by: 'ai', op: 'pass' });
    expect(r.legalActions(q)).toEqual([{ by: 'ai', op: 'chow', low: 0 }, { by: 'ai', op: 'pass' }]);
    const c = r.apply(q, { by: 'ai', op: 'chow', low: 0 });
    expect([c.turn, c.phase, c.fresh, c.melds[1], c.discards[0]]).toEqual([1, 'discard', false, [{ type: 'chow', tiles: [T(0), T(1), T(2, 3)] }], []]);
    const d = r.apply(q, { by: 'ai', op: 'pass' });
    expect([d.turn, d.phase, d.fresh, d.hands[1]!.includes(T(33)), d.wall.length]).toEqual([1, 'discard', true, true, 1]);
    const w = r.apply(n, { by: 'ai', op: 'win' });
    expect([w.over, w.winner, w.how, r.result(w)!.winner]).toEqual([true, 3, 'discard', 'ai']);
  });

  it('kongs: concealed and added take a replacement from the wall; no kong on an empty wall', () => {
    const s: MahjongState = {
      ...empty(), turn: 0, phase: 'discard', fresh: true,
      hands: [sort([...three(5), T(5, 3), T(9, 3), T(20)]), [], [], []],
      melds: [[{ type: 'pung', tiles: three(9) }], [], [], []],
      wall: [T(33), T(32)],
    };
    const ops = r.legalActions(s).filter((a) => (a as { op: string }).op === 'kong');
    expect(ops).toEqual([{ by: 'player', op: 'kong', tile: T(5) }, { by: 'player', op: 'kong', tile: T(9, 3) }]);
    const c = r.apply(s, ops[0]!);
    expect([c.melds[0]![1], c.hands[0], c.fresh]).toEqual([{ type: 'ckong', tiles: [...three(5), T(5, 3)] }, sort([T(9, 3), T(20), T(33)]), true]);
    const a = r.apply(c, { by: 'player', op: 'kong', tile: T(9, 3) });
    expect([a.melds[0]![0], a.hands[0], a.wall]).toEqual([{ type: 'kong', tiles: [...three(9), T(9, 3)] }, sort([T(20), T(33), T(32)]), []]);
    expect(r.legalActions(a).some((x) => (x as { op: string }).op === 'kong')).toBe(false);
  });

  it('the wall running out ends in a draw; timeout compares shapes', () => {
    const s: MahjongState = { ...empty(), turn: 1, phase: 'discard', fresh: false, hands: [three(0), [T(30)], [], []], wall: [] };
    const n = r.apply(s, { by: 'ai', op: 'discard', tile: T(30) });
    expect([n.over, n.how, r.result(n)!.winner, r.result(n)!.stars]).toEqual([true, 'wall', 'draw', 1]);
    const t = r.apply(s, { by: 'timeout' });
    expect([r.result(t)!.winner, r.result(t)!.stars, r.result(t)!.shape]).toEqual(['player', 1, 3]);
  });

  it('AI: wins when it can, claims only for a gain, discards the least useful tile', () => {
    const s: MahjongState = {
      ...empty(), turn: 1, phase: 'discard', fresh: true,
      hands: [[], sort([...run(0), ...run(10), ...three(20), ...three(31), T(27), T(33)]), [], []],
      wall: [T(5)],
    };
    const cfg = { ...mahjongConfig(tm), aiErrorPct: [0, 0, 0, 0, 0] };
    r.init(cfg, 1);
    const a = r.aiAction(s, 3, aiPrng(1));
    expect(a).toEqual({ by: 'ai', op: 'discard', tile: T(27) });
    expect(handValue(s.hands[1]!.filter((x) => x !== T(27)), 0)).toBeGreaterThan(handValue(s.hands[1]!.filter((x) => x !== T(0)), 0));
    r.init(mahjongConfig(tm), 1);
  });

  const file = join(root, 'vectors', 'mahjong.json');
  it.runIf(existsSync(file))('replays vectors/mahjong.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new MahjongRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  });
});
