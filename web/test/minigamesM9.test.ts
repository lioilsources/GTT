import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { BalikRules, balikConfig, castPoint, type BalikConfig, type BalikState } from '../src/minigames/balik/rules';
import { catchable, DondurmaRules, dondurmaConfig, type DondurmaState } from '../src/minigames/dondurma/rules';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames;

const tick = { by: 'player', op: 'tick', n: 1 } as const;

/** Cast aimed at the shoal centre (the best a player can do by eye). */
function aimAtShoal(c: BalikConfig, s: BalikState): { aim: number; power: number } {
  return {
    aim: Math.round((s.shoalX * 100) / c.halfW),
    power: Math.round(((s.shoalD - c.castMin) * 100) / (c.castMax - c.castMin)),
  };
}

/** A steady angler: casts at the shoal, strikes on the bite, reels below `hi`, eases off above it. */
function angler(level: number, seed: number, hi = 700): { r: BalikRules; s: BalikState } {
  const r = new BalikRules();
  const c = balikConfig(tm.balik, level);
  let s = r.init(c, seed);
  while (!s.over) {
    if (s.phase === 'aim') s = r.apply(s, { by: 'player', op: 'cast', ...aimAtShoal(c, s) });
    else if (s.phase === 'bite') s = r.apply(s, { by: 'player', op: 'strike' });
    else if (s.phase === 'fight') {
      const want = s.tension < hi;
      if (want !== s.hold) s = r.apply(s, { by: 'player', op: 'hold', on: want });
    }
    if (!s.over) s = r.apply(s, tick);
  }
  return { r, s };
}

describe('balik rules (specs/minigames/balik.md)', () => {
  const c = balikConfig(tm.balik, 3);

  it('starts aiming with the shoal inside the water', () => {
    const r = new BalikRules();
    for (let seed = 1; seed < 40; seed++) {
      const s = r.init(c, seed);
      const R = c.shoalR[2]!;
      expect(s.phase).toBe('aim');
      expect(Math.abs(s.shoalX)).toBeLessThanOrEqual(c.halfW - R);
      expect(s.shoalD - R).toBeGreaterThanOrEqual(c.castMin);
      expect(s.shoalD + R).toBeLessThanOrEqual(c.castMax);
      expect(s.caught).toEqual([0, 0, 0, 0]);
    }
  });

  it('maps a cast to the water and waits longer outside the shoal', () => {
    expect(castPoint(c, -100, 0)).toEqual({ x: -c.halfW, d: c.castMin });
    expect(castPoint(c, 100, 100)).toEqual({ x: c.halfW, d: c.castMax });
    expect(castPoint(c, -33, 50).x).toBe(-330);
    const r = new BalikRules();
    const s = r.init(c, 5);
    const near = r.apply(s, { by: 'player', op: 'cast', ...aimAtShoal(c, s) });
    expect(near.phase).toBe('wait');
    expect(near.timer).toBeGreaterThanOrEqual(c.waitMin);
    expect(near.timer).toBeLessThan(c.waitMin + c.waitSpan);
    const farAim = s.shoalX > 0 ? -100 : 100;
    const far = r.apply(s, { by: 'player', op: 'cast', aim: farAim, power: 0 });
    expect(far.timer).toBeGreaterThanOrEqual(c.waitMin + c.farWait);
    for (const at of [...near.nibbles, ...far.nibbles]) expect(at).toBeGreaterThanOrEqual(c.nibbleTicks);
  });

  it('an early strike scares the fish; a late one lets it go', () => {
    const r = new BalikRules();
    let s = r.init(c, 9);
    s = r.apply(s, { by: 'player', op: 'cast', aim: 0, power: 50 });
    const early = r.apply(s, { by: 'player', op: 'strike' });
    expect(early).toMatchObject({ phase: 'aim', scared: 1, fish: -1, nibbles: [] });
    s = r.apply(s, { by: 'player', op: 'tick', n: s.timer });
    expect(s.phase).toBe('bite');
    const late = r.apply(s, { by: 'player', op: 'tick', n: s.timer });
    expect(late).toMatchObject({ phase: 'aim', escaped: 1 });
    const hooked = r.apply(s, { by: 'player', op: 'strike' });
    expect(hooked).toMatchObject({ phase: 'fight', tension: c.hookTension, dist: c.fishDist[s.fish], hold: true });
  });

  it('holding all the time snaps the line, a loose line loses the fish', () => {
    const r = new BalikRules();
    let s = r.init(c, 11);
    s = r.apply(s, { by: 'player', op: 'cast', aim: 0, power: 50 });
    s = r.apply(s, { by: 'player', op: 'tick', n: s.timer });
    const f = r.apply(s, { by: 'player', op: 'strike' });
    let held = f;
    while (held.phase === 'fight' && held.dist > 0) held = r.apply(held, tick);
    // Either the fish was close enough to land or the line went.
    expect(held.snaps + held.caught.reduce((a, b) => a + b, 0)).toBe(1);
    let loose = r.apply(f, { by: 'player', op: 'hold', on: false });
    while (loose.phase === 'fight') loose = r.apply(loose, tick);
    expect(loose.escaped).toBe(1);
    expect(loose.snaps).toBe(0);
  });

  it('rejects actions out of phase or range and anything after the end', () => {
    const r = new BalikRules();
    const s = r.init(c, 2);
    expect(() => r.apply(s, { by: 'player', op: 'strike' })).toThrow();
    expect(() => r.apply(s, { by: 'player', op: 'hold', on: true })).toThrow();
    expect(() => r.apply(s, { by: 'player', op: 'cast', aim: 101, power: 50 })).toThrow();
    expect(() => r.apply(s, { by: 'player', op: 'cast', aim: 0, power: -1 })).toThrow();
    expect(() => r.apply(s, { by: 'player', op: 'tick', n: 0 })).toThrow();
    const w = r.apply(s, { by: 'player', op: 'cast', aim: 0, power: 50 });
    expect(() => r.apply(w, { by: 'player', op: 'cast', aim: 0, power: 50 })).toThrow();
    const end = r.apply(s, { by: 'timeout' });
    expect(r.result(end)).toMatchObject({ winner: 'ai', stars: 0, score: 0 });
    expect(() => r.apply(end, tick)).toThrow();
  });

  it('a steady angler earns stars at every level within the two minutes', () => {
    for (let level = 1; level <= 5; level++) {
      for (const seed of [1, 2, 3]) {
        const { r, s } = angler(level, seed);
        const res = r.result(s)!;
        expect(s.tick).toBe(tm.balik.gameTicks);
        expect(res.stars).toBeGreaterThanOrEqual(1);
        expect(res.caught).toBeGreaterThan(3);
      }
    }
  });
});

/** Plays a round script tick by tick; `tapWhen` decides when to tap. */
function playDondurma(level: number, seed: number, tapWhen: (s: DondurmaState) => boolean): { r: DondurmaRules; s: DondurmaState } {
  const r = new DondurmaRules();
  let s = r.init(dondurmaConfig(tm.dondurma, level), seed);
  for (let guard = 0; !s.over && guard < 100000; guard++) {
    if (tapWhen(s)) s = r.apply(s, { by: 'player', op: 'tap' });
    if (!s.over) s = r.apply(s, tick);
  }
  return { r, s };
}

describe('dondurma rules (specs/minigames/dondurma.md)', () => {
  it('scripts each round: a pause, the feints, then the real offer at the hand', () => {
    for (let level = 1; level <= 5; level++) {
      const c = dondurmaConfig(tm.dondurma, level);
      const r = new DondurmaRules();
      const s = r.init(c, level * 7);
      const n = s.segs.length;
      const feints = (n - 4) / 3;
      expect(Number.isInteger(feints)).toBe(true);
      expect(feints).toBeGreaterThanOrEqual(c.feintMin[level - 1]!);
      expect(feints).toBeLessThanOrEqual(c.feintMin[level - 1]! + c.feintSpan[level - 1]!);
      expect(s.segs[0]).toMatchObject({ from: 0, to: 0, real: false });
      expect(s.segs[n - 3]).toMatchObject({ from: 0, to: 100, flip: false });
      expect(s.segs[n - 2]).toMatchObject({ from: 100, to: 100, ticks: c.windowTicks[level - 1], real: true });
      expect(s.segs[n - 1]).toMatchObject({ from: 100, to: 0, ticks: c.moveTicks[level - 1] });
      expect(s.segs.filter((u) => u.real)).toHaveLength(1);
    }
  });

  it('a feint is never catchable; the real offer is', () => {
    for (let level = 1; level <= 5; level++) {
      const c = dondurmaConfig(tm.dondurma, level);
      const r = new DondurmaRules();
      let s = r.init(c, 100 + level);
      const round = s.round;
      let real = 0;
      while (s.round === round && !s.over) {
        const u = s.segs[s.seg]!;
        const feint = s.seg < s.segs.length - 3;
        if (catchable(c, s)) {
          expect(feint).toBe(false);
          real += 1;
        }
        if (u.flip && s.p >= c.catchAt) expect(s.flip).toBe(true);
        s = r.apply(s, tick);
      }
      expect(real).toBeGreaterThan(c.windowTicks[level - 1]!);
      expect(s.lost).toBe(1);
    }
  });

  it('a perfect hand catches every cone for three stars', () => {
    for (let level = 1; level <= 5; level++) {
      const c = dondurmaConfig(tm.dondurma, level);
      const { r, s } = playDondurma(level, level, (x) => catchable(c, x));
      expect(r.result(s)).toEqual({
        winner: 'player',
        stars: 3,
        score: c.rounds * (c.catchPoints + c.perfectBonus),
        caught: c.rounds,
        misses: 0,
        lost: 0,
      });
    }
  });

  it('wrong taps cost points and lock the hand; a locked tap does nothing', () => {
    const c = dondurmaConfig(tm.dondurma, 3);
    const r = new DondurmaRules();
    const s = r.init(c, 4);
    const miss = r.apply(s, { by: 'player', op: 'tap' });
    expect(miss).toMatchObject({ misses: 1, roundMiss: 1, score: 0, lock: c.lockTicks });
    expect(r.apply(miss, { by: 'player', op: 'tap' })).toEqual(miss);
    const later = r.apply(miss, { by: 'player', op: 'tick', n: c.lockTicks });
    expect(later.lock).toBe(0);
  });

  it('a spammer catches less than a careful player; an idle player loses every round', () => {
    const c = dondurmaConfig(tm.dondurma, 4);
    const spam = playDondurma(4, 3, () => true);
    expect(spam.s.misses).toBeGreaterThan(0);
    expect(spam.r.result(spam.s)!.score).toBeLessThan(c.rounds * (c.catchPoints + c.perfectBonus));
    const idle = playDondurma(4, 3, () => false);
    expect(idle.r.result(idle.s)).toMatchObject({ winner: 'ai', stars: 0, score: 0, caught: 0, lost: c.rounds });
  });

  it('rejects other moves and anything after the end', () => {
    const r = new DondurmaRules();
    const s = r.init(dondurmaConfig(tm.dondurma, 1), 1);
    expect(() => r.apply(s, { by: 'ai', op: 'tap' } as never)).toThrow();
    expect(() => r.apply(s, { by: 'player', op: 'tick', n: 1.5 })).toThrow();
    const end = r.apply(s, { by: 'timeout' });
    expect(() => r.apply(end, { by: 'player', op: 'tap' })).toThrow();
  });
});
