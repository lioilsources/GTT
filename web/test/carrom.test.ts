import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng } from '../src/minigames/rules';
import {
  CarromRules, canPlace, carromConfig, defaultPlace, left,
  type CarromShot, type CarromState, type Side,
} from '../src/minigames/carrom/rules';

const tm = Tuning.fromJson(parse(readFileSync(join(__dirname, '..', '..', 'content', 'tuning.yaml'), 'utf8'))).minigames;

describe('carrom rules (specs/minigames/carrom.md)', () => {
  const c = carromConfig(tm.carrom);
  const B = c.board, mid = B / 2;
  const game = (): { r: CarromRules; s: CarromState } => {
    const r = new CarromRules();
    return { r, s: r.init(c) };
  };
  /** Keeps only the listed coins, at the given places. */
  const only = (s: CarromState, at: Record<number, [number, number]>, more: Partial<CarromState> = {}): CarromState => ({
    ...s, shots: 5, ...more,
    coins: s.coins.map((k, i) => (at[i] ? { x: at[i]![0], y: at[i]![1], on: true } : { ...k, on: false })),
  });
  /** A coin on the line from the striker at (sx, base) to the bottom left pocket: a sure pot. */
  const sx = 200000;
  const onLine = (t: number): [number, number] => [Math.round(22250 + t * (sx - 22250)), Math.round(22250 + t * (c.baseY - 22250))];
  const pot = (by: Side = 'player', power = 30): CarromShot => {
    const [x, y] = onLine(0.3);
    return { by, op: 'shot', sx, x, y, power };
  };
  const far: [number, number] = [mid, 600000], far2: [number, number] = [mid + 100000, 600000];

  it('racks the queen in the middle and nine coins a side around her', () => {
    const { s } = game();
    expect(s.coins.length).toBe(19);
    expect(s.coins[0]).toEqual({ x: mid, y: mid, on: true });
    expect([left(s.coins, 'player'), left(s.coins, 'ai')]).toEqual([9, 9]);
    for (let i = 0; i < 19; i++) for (let j = i + 1; j < 19; j++) {
      const a = s.coins[i]!, b = s.coins[j]!;
      expect((a.x - b.x) ** 2 + (a.y - b.y) ** 2).toBeGreaterThanOrEqual(4 * c.coinR * c.coinR);
    }
    expect(defaultPlace(c, s.coins, 'player')).toBe(mid);
    expect(canPlace(c, s.coins, 'player', mid)).toBe(true);
  });

  it('an own coin keeps the turn, a rival coin alone passes it', () => {
    const { r, s } = game();
    const a = r.apply(only(s, { 1: onLine(0.3), 2: far, 10: far2, 11: [mid - 100000, 600000] }), pot());
    expect([a.turn, a.last.pots, a.last.foul, left(a.coins, 'player')]).toEqual(['player', [1], false, 1]);
    const b = r.apply(only(s, { 10: onLine(0.3), 2: far, 11: far2 }), pot());
    expect([b.turn, b.last.pots, b.last.foul, left(b.coins, 'ai')]).toEqual(['ai', [10], false, 1]);
  });

  it('the queen waits for a cover: an own coin next covers her, else she goes back', () => {
    const { r, s } = game();
    const q = r.apply(only(s, { 0: onLine(0.3), 1: far, 2: far2, 10: [mid, 500000] }), pot());
    expect([q.queen, q.turn, q.coins[0]!.on]).toEqual(['pending', 'player', false]);
    const cover = r.apply({ ...q, coins: q.coins.map((k, i) => (i === 1 ? { x: onLine(0.3)[0], y: onLine(0.3)[1], on: true } : k)) }, pot());
    expect([cover.queen, cover.turn]).toEqual(['player', 'player']);
    const miss = r.apply(q, { by: 'player', op: 'shot', sx: mid, x: mid, y: c.baseY + 1000, power: 5 });
    expect([miss.queen, miss.turn, miss.coins[0]]).toEqual(['', 'ai', { x: mid, y: mid, on: true }]);
  });

  it('the queen with an own coin in one shot is covered at once', () => {
    const { r, s } = game();
    // Queen right in front of the pocket, the coin behind her on the same line.
    const a = r.apply(only(s, { 0: onLine(0.12), 1: onLine(0.3), 2: far, 10: far2 }), pot('player', 40));
    expect(a.last.pots.sort()).toEqual([0, 1]);
    expect([a.queen, a.turn]).toEqual(['player', 'player']);
  });

  it('a pocketed striker is a foul: the shot comes back with a penalty coin', () => {
    const { r, s } = game();
    // Coin 1 already down, coin 2 goes with the striker into the pocket.
    const st = only(s, { 2: onLine(0.3), 3: far, 10: far2, 11: [mid - 100000, 600000] });
    const a = r.apply(st, pot('player', 60));
    expect(a.last.striker).toBe(true);
    expect(a.last.foul).toBe(true);
    expect([a.turn, a.coins[2]!.on, a.coins[1]!.on]).toEqual(['ai', true, true]);
    const e = r.apply(only(s, { 3: far, 10: far2 }), { by: 'player', op: 'shot', sx, x: 22250, y: 22250, power: 50 });
    expect([e.last.striker, e.last.foul, e.turn, left(e.coins, 'player')]).toEqual([true, true, 'ai', 2]);
  });

  it('the last coin before the queen is covered is a foul; with the queen covered it wins', () => {
    const { r, s } = game();
    const early = r.apply(only(s, { 0: [mid, mid], 1: onLine(0.3), 10: far2 }), pot());
    expect([early.last.foul, early.over, early.turn, early.coins[1]!.on]).toEqual([true, false, 'ai', true]);
    const won = r.apply(only(s, { 1: onLine(0.3), 10: far2, 11: far }, { queen: 'player' }), pot());
    expect([won.over, won.winner]).toEqual([true, 'player']);
    expect(r.result(won)).toEqual({ winner: 'player', stars: 2, score: 5, playerCoins: 9, aiCoins: 7, queen: 'player' });
    const theirs = r.apply(only(s, { 1: onLine(0.3), 10: far2, 11: far }, { queen: 'ai' }), pot());
    expect(r.result(theirs)).toEqual({ winner: 'player', stars: 1, score: 2, playerCoins: 9, aiCoins: 7, queen: 'ai' });
    const rival = r.apply(only(s, { 10: onLine(0.3), 1: far2 }, { queen: 'player' }), pot());
    expect([rival.last.foul, rival.over, rival.coins[10]!.on]).toEqual([true, false, true]);
  });

  it('rejects illegal shots', () => {
    const { r, s } = game();
    const shot = (a: Partial<CarromShot>): CarromShot => ({ by: 'player', op: 'shot', sx: mid, x: mid, y: mid, power: 50, ...a });
    expect(() => r.apply(s, shot({ by: 'ai' }))).toThrow();
    expect(() => r.apply(s, shot({ power: 0 }))).toThrow();
    expect(() => r.apply(s, shot({ power: 101 }))).toThrow();
    expect(() => r.apply(s, shot({ sx: mid + c.baseHalf + 1 }))).toThrow();
    expect(() => r.apply(s, shot({ sx: mid + 0.5 }))).toThrow();
    expect(() => r.apply(s, shot({ x: mid, y: c.baseY }))).toThrow();
    const blocked = only(s, { 1: [mid, c.baseY + c.coinR], 10: far });
    expect(() => r.apply(blocked, shot({}))).toThrow();
    expect(defaultPlace(c, blocked.coins, 'player')).not.toBe(mid);
    expect(() => r.apply(r.apply(s, { by: 'timeout' }), shot({}))).toThrow();
  });

  it('time out and max shots go by pocketed coins and the queen', () => {
    const { r, s } = game();
    const t = r.apply(only(s, { 1: far, 10: far2, 11: [mid, 300000] }, { queen: 'ai' }), { by: 'timeout' });
    // Player 8 down, rival 7 down + 3 for the queen.
    expect(r.result(t)).toEqual({ winner: 'ai', stars: 0, score: 0, playerCoins: 8, aiCoins: 7, queen: 'ai' });
  });

  it('whole boards end with AI on both sides', () => {
    for (let seed = 1; seed <= 3; seed++) {
      const r = new CarromRules();
      let s = r.init(c);
      const rng = aiPrng(seed);
      while (!s.over) {
        s = r.apply(s, r.aiAction(s, seed + 1, rng));
        expect(s.coins.every((k) => !k.on || (k.x > 0 && k.y > 0 && k.x < B && k.y < B))).toBe(true);
        expect(s.shots).toBeLessThanOrEqual(c.maxShots);
      }
      expect(r.result(s)).not.toBeNull();
    }
  });
});
