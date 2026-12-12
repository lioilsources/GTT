import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng } from '../src/minigames/rules';
import {
  SnookerRules, canPlace, colourIndex, coloursLeft, redsLeft, snookerConfig, spot, valueOf,
  type SnookerShot, type SnookerState,
} from '../src/minigames/snooker/rules';

const tm = Tuning.fromJson(parse(readFileSync(join(__dirname, '..', '..', 'content', 'tuning.yaml'), 'utf8'))).minigames;

describe('snooker rules (specs/minigames/snooker.md)', () => {
  const c = snookerConfig(tm.snooker);
  const R = c.ballR, W = c.tableW, H = c.tableH, mid = W / 2;
  const col = (v: number): number => colourIndex(c, v);
  const game = (): { r: SnookerRules; s: SnookerState } => {
    const r = new SnookerRules();
    return { r, s: r.init(c) };
  };
  /** Keeps only the listed balls, at the given places. */
  const only = (s: SnookerState, at: Record<number, [number, number]>, more: Partial<SnookerState> = {}): SnookerState => ({
    ...s, shots: 5, inHand: false, ...more,
    balls: s.balls.map((b, i) => (at[i] ? { x: at[i]![0], y: at[i]![1], on: true } : { ...b, on: false })),
  });
  const shot = (x: number, y: number, power: number, by: 'player' | 'ai' = 'player'): SnookerShot => ({ by, op: 'shot', x, y, power });
  /** Ball by the top left pocket, the cue right behind it: a certain pot along the diagonal. */
  const near: [number, number] = [120000, H - 120000], behind: [number, number] = [300000, H - 300000];

  it('racks six reds behind the pink, the colours on their spots and the white in the D', () => {
    const { s } = game();
    expect(s.balls.length).toBe(13);
    expect(redsLeft(c, s.balls)).toBe(6);
    expect(coloursLeft(c, s.balls)).toBe(27);
    for (let v = 2; v <= 7; v++) expect(s.balls[col(v)]).toEqual({ ...spot(c, v), on: true });
    expect(canPlace(c, s.balls, s.balls[0]!.x, s.balls[0]!.y)).toBe(true);
    for (let i = 0; i < 13; i++) for (let j = i + 1; j < 13; j++) {
      expect(Math.hypot(s.balls[i]!.x - s.balls[j]!.x, s.balls[i]!.y - s.balls[j]!.y)).toBeGreaterThanOrEqual(2 * R);
    }
  });

  it('a red scores 1 and puts any colour on; the colour scores its value, comes back and a red is on again', () => {
    const { r, s } = game();
    const a = r.apply(only(s, { 0: behind, 1: near, 2: [mid, 900000], [col(7)]: [mid, 1945000] }), shot(0, H, 35));
    expect(a).toMatchObject({ turn: 'player', on: 0, run: 1, scores: { player: 1, ai: 0 }, last: { firstHit: 1, pts: 1, foul: 0 } });
    const b = r.apply(only(s, { 0: behind, 2: [mid, 900000], [col(5)]: near }, { on: 0, run: 1, scores: { player: 1, ai: 0 } }), shot(0, H, 35));
    expect(b).toMatchObject({ turn: 'player', on: 1, run: 6, scores: { player: 6, ai: 0 }, best: { player: 6, ai: 0 } });
    expect(b.balls[col(5)]).toEqual({ ...spot(c, 5), on: true });
  });

  it('after the last red any colour is on once more, then the colours in order', () => {
    const { r, s } = game();
    const all = { [col(2)]: [710000, 442000], [col(3)]: [360000, 442000] } as Record<number, [number, number]>;
    const a = r.apply(only(s, { 0: behind, [col(7)]: near, ...all }, { on: 0, run: 1 }), shot(0, H, 35));
    expect(a).toMatchObject({ on: 2, turn: 'player' });
    expect(a.balls[col(7)]!.on).toBe(true);
    const b = r.apply(only(s, { 0: behind, [col(2)]: near, [col(3)]: [360000, 442000], [col(7)]: [mid, 1000000] }, { on: 2 }), shot(0, H, 35));
    expect(b).toMatchObject({ on: 3, turn: 'player', last: { pts: 2 } });
    expect(b.balls[col(2)]!.on).toBe(false);
  });

  it('fouls give the rival 4 to 7 points', () => {
    const { r, s } = game();
    const foul = (st: SnookerState, a: SnookerShot): number => {
      const n = r.apply(st, a);
      expect(n.scores.ai).toBe(n.last.foul);
      expect(n.scores.player).toBe(0);
      expect(n.turn).toBe('ai');
      return n.last.foul;
    };
    // Nothing hit with a red on; the black hit first; the pink potted off its foul.
    expect(foul(only(s, { 0: [mid, 300000], 1: [100000, 1500000] }), shot(mid, 200000, 5))).toBe(4);
    expect(foul(only(s, { 0: [mid, 300000], 1: [100000, 1500000], [col(7)]: [mid, 600000] }), shot(mid, 600000, 30))).toBe(7);
    const six = r.apply(only(s, { 0: behind, 1: [100000, 1000000], [col(6)]: near }), shot(0, H, 35));
    expect(six.last).toMatchObject({ foul: 6, pts: 0 });
    expect(six.balls[col(6)]).toEqual({ ...spot(c, 6), on: true });
    // In-off: the white goes back in hand.
    const inOff = r.apply(only(s, { 0: near, 1: [mid, 900000] }), shot(0, H, 40));
    expect(inOff).toMatchObject({ inHand: true, on: 1, last: { foul: 4 } });
    expect(canPlace(c, inOff.balls, inOff.balls[0]!.x, inOff.balls[0]!.y)).toBe(true);
  });

  it('a colour whose spot is taken goes to the highest free spot', () => {
    const { r, s } = game();
    const at = only(s, { 0: behind, [col(5)]: near, 2: [spot(c, 5).x + R, spot(c, 5).y], [col(7)]: [spot(c, 7).x, spot(c, 7).y] }, { on: 0 });
    expect(r.apply(at, shot(0, H, 35)).balls[col(5)]).toEqual({ ...spot(c, 6), on: true });
  });

  it('places the white only in hand, inside the D and clear of the balls', () => {
    const { r, s } = game();
    const p = r.apply(s, { by: 'player', op: 'place', x: mid, y: c.baulkY - 100000 });
    expect(p.balls[0]).toEqual({ x: mid, y: c.baulkY - 100000, on: true });
    expect(p).toMatchObject({ inHand: true, turn: 'player', shots: 0 });
    for (const [x, y] of [[mid, c.baulkY + 1], [mid, c.baulkY - c.dR - 1], [mid, c.baulkY - R]] as const) {
      expect(() => r.apply(s, { by: 'player', op: 'place', x, y })).toThrow();
    }
    expect(() => r.apply({ ...s, inHand: false }, { by: 'player', op: 'place', x: mid, y: 342000 })).toThrow();
  });

  it('ends on the black, or earlier when the colours cannot catch up; level scores respot the black', () => {
    const { r, s } = game();
    const black = { 0: behind, [col(7)]: near } as Record<number, [number, number]>;
    const won = r.apply(only(s, black, { on: 7, scores: { player: 20, ai: 22 } }), shot(0, H, 35));
    expect(won).toMatchObject({ over: true, winner: 'player', scores: { player: 27 } });
    expect(r.result(won)).toMatchObject({ winner: 'player', stars: 1, score: 27, aiPts: 22 });
    const tie = r.apply(only(s, black, { on: 7, scores: { player: 15, ai: 22 } }), shot(0, H, 35));
    expect(tie).toMatchObject({ over: false, on: 7, turn: 'ai', inHand: true });
    expect(tie.balls.filter((b) => b.on).length).toBe(2);
    const early = r.apply(
      only(s, { 0: behind, [col(6)]: near, [col(7)]: [mid, 900000] }, { on: 6, scores: { player: 30, ai: 20 } }), shot(0, H, 35));
    expect(early).toMatchObject({ over: true, winner: 'player' });
  });

  it('rejects illegal shots', () => {
    const { r, s } = game();
    const q = s.balls[0]!;
    expect(() => r.apply(s, shot(mid, H, 50, 'ai'))).toThrow();
    expect(() => r.apply(s, shot(mid, H, 0))).toThrow();
    expect(() => r.apply(s, shot(q.x, q.y, 50))).toThrow();
    expect(() => r.apply(r.apply(s, { by: 'timeout' }), shot(mid, H, 50))).toThrow();
  });

  it('whole frames end, the score adds up and the balls stay on the table', () => {
    for (let seed = 1; seed <= 6; seed++) {
      const { r, s: s0 } = game();
      const rng = aiPrng(seed);
      let s = s0;
      while (!s.over) {
        const before = s;
        // Both sides by the AI: the position has no sides, only the scores do.
        const a = r.aiAction(s, seed % 5 + 1, rng) as SnookerShot;
        s = r.apply(s, { ...a, by: s.turn });
        expect(s.scores.player + s.scores.ai).toBe(before.scores.player + before.scores.ai + s.last.pts + s.last.foul);
        if (s.last.foul) expect(s.last.foul >= 4 && s.last.foul <= 7).toBe(true);
        s.balls.forEach((b, i) => {
          if (b.on) expect(b.x > 0 && b.y > 0 && b.x < W && b.y < H).toBe(true);
          if (valueOf(c, i) >= 2 && redsLeft(c, s.balls) > 0) expect(b.on).toBe(true);
        });
        expect(s.shots).toBeLessThanOrEqual(c.maxShots);
      }
      expect(r.result(s)).not.toBeNull();
    }
  }, 60000);
});
