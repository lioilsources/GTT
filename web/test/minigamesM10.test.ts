import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { Prng } from '../src/rules/prng';
import { IllegalAction, aiPrng } from '../src/minigames/rules';
import {
  FutevoleiRules,
  futevoleiConfig,
  futevoleiCorner,
  futevoleiReach,
  futevoleiRecover,
  type FutevoleiState,
} from '../src/minigames/futevolei/rules';
import { PipaRules, pipaConfig, pipaCrossed, type PipaState } from '../src/minigames/pipa/rules';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames;

describe('futevolei rules (specs/minigames/futevolei.md)', () => {
  const c = futevoleiConfig(tm.futevolei);
  const home = Math.trunc(c.depth / 2);

  it('starts with both players in the middle of their halves', () => {
    const s = new FutevoleiRules().init(c, 5);
    expect([s.px, s.py, s.ax, s.ay]).toEqual([0, home, 0, home]);
    expect(s.turn).toBe('player');
    expect(s.rally).toBe(0);
  });

  it('a serve scatters more than a rally hit', () => {
    const r = new FutevoleiRules();
    let maxServe = 0, maxRally = 0;
    for (let seed = 1; seed < 300; seed++) {
      const s0 = r.init(c, seed);
      const a = r.apply(s0, { by: 'player', x: 0, y: home, level: 1 });
      maxServe = Math.max(maxServe, Math.abs(a.lastShot.x), Math.abs(a.lastShot.y - home));
      const s1: FutevoleiState = { ...s0, rally: 3 };
      const b = r.apply(s1, { by: 'player', x: 0, y: home, level: 1 });
      maxRally = Math.max(maxRally, Math.abs(b.lastShot.x), Math.abs(b.lastShot.y - home));
    }
    expect(maxRally).toBeLessThanOrEqual(c.scatter[0]!);
    expect(maxServe).toBeGreaterThan(c.scatter[0]!);
    expect(maxServe).toBeLessThanOrEqual(c.scatter[0]! + c.serveExtra);
  });

  it('the receiver stands where it played the ball and walks only part of the way back', () => {
    const r = new FutevoleiRules();
    const s = r.apply(r.init(c, 2), { by: 'player', x: 60, y: home - 40, level: 1 });
    expect(s.lastShot.reached).toBe(true);
    expect([s.ax, s.ay]).toEqual([s.lastShot.x, s.lastShot.y]);
    expect(s.turn).toBe('ai');
    expect(futevoleiRecover(c, 400, 100, 50)).toEqual({ x: 200, y: 100 + Math.trunc((home - 100) / 2) });
    expect(futevoleiRecover(c, -401, 899, 30)).toEqual({ x: -401 + 120, y: 899 + Math.trunc(((home - 899) * 30) / 100) });
  });

  it('a long rally tires both down to reach_min', () => {
    expect(futevoleiReach(c, 'player', 1, 0)).toBe(c.playerReach);
    expect(futevoleiReach(c, 'player', 1, 3)).toBe(c.playerReach - 3 * c.sandDrag);
    expect(futevoleiReach(c, 'ai', 5, 2)).toBe(c.aiReach[4]! - 2 * c.sandDrag);
    expect(futevoleiReach(c, 'ai', 1, 100)).toBe(c.reachMin);
  });

  it('a point sends both back to the middle and the winner serves', () => {
    const r = new FutevoleiRules();
    // Far out of the court: a point for the rival.
    const s = r.apply(r.init(c, 4), { by: 'player', x: 3000, y: 3000, level: 2 });
    expect(s.lastShot.in).toBe(false);
    expect(s.aiPts).toBe(1);
    expect([s.turn, s.server, s.rally]).toEqual(['ai', 'ai', 0]);
    expect([s.px, s.py, s.ax, s.ay]).toEqual([0, home, 0, home]);
  });

  it('the smart rival aims at the corner farthest from the player', () => {
    const r = new FutevoleiRules();
    const s: FutevoleiState = { ...r.init(c, 1), turn: 'ai', px: -300, py: 100 };
    const far = futevoleiCorner(c, 3, c.aiMargin[4]!);
    // With ai_smart 100 % every hit goes to the far corner (x right, deep).
    const r2 = new FutevoleiRules();
    r2.init({ ...c, aiSmart: [100, 100, 100, 100, 100] }, 1);
    const ai = aiPrng(9);
    for (let i = 0; i < 20; i++) expect(r2.aiAction(s, 5, ai)).toEqual({ by: 'ai', x: far.x, y: far.y, level: 5 });
    // Always draws two numbers from the rival's stream.
    const a = new Prng(77), b = new Prng(77);
    r.aiAction(s, 1, a);
    b.nextInt(4);
    b.nextInt(100);
    expect(a.state).toBe(b.state);
  });

  it('rejects moves out of turn, non-integers and play after the end', () => {
    const r = new FutevoleiRules();
    const s = r.init(c, 1);
    expect(() => r.apply(s, { by: 'ai', x: 0, y: 0, level: 1 })).toThrow(IllegalAction);
    expect(() => r.apply(s, { by: 'player', x: 0.5, y: 0, level: 1 })).toThrow(IllegalAction);
    expect(() => r.apply(s, { by: 'player', x: 0, y: 0, level: 6 })).toThrow(IllegalAction);
    const over = r.apply(s, { by: 'timeout' });
    expect(r.result(over)).toEqual({ winner: 'draw', stars: 0, score: 0, playerPts: 0, aiPts: 0 });
    expect(() => r.apply(over, { by: 'player', x: 0, y: 0, level: 1 })).toThrow(IllegalAction);
  });

  it('a whole game against each level ends with a winner', () => {
    for (let level = 1; level <= 5; level++) {
      const r = new FutevoleiRules();
      const ai = aiPrng(level);
      let s = r.init(c, level);
      let n = 0;
      while (!s.over && n++ < 2000) {
        s = s.turn === 'player'
          ? r.apply(s, { by: 'player', x: s.ax > 0 ? -300 : 300, y: s.ay > home ? 150 : 750, level })
          : r.apply(s, r.aiAction(s, level, ai));
      }
      expect(s.over).toBe(true);
      expect(r.result(s)!.winner).not.toBe('draw');
    }
  });
});

describe('pipa rules (specs/minigames/pipa.md)', () => {
  const c = pipaConfig(tm.pipa, 3);
  const tick = (n = 1) => ({ by: 'player', op: 'tick', n }) as const;

  it('starts each kite beside its flyer with full arm and line', () => {
    const s = new PipaRules().init(c, 1);
    expect([s.px, s.py, s.ax, s.ay]).toEqual([c.baseP - 50, c.startY, c.baseA + 50, c.startY]);
    expect([s.stam, s.astam, s.pLine, s.aLine]).toEqual([c.stamMax, c.stamMax, c.lineHp, c.lineHp]);
    expect([s.round, s.rt, s.cross, s.last]).toEqual([1, 0, false, '']);
  });

  it('steer clamps to the sky; pulling climbs and tires the arm, letting go sinks and rests it', () => {
    const r = new PipaRules();
    let s = r.init({ ...c, windMax: 0 }, 1);
    s = r.apply(s, { by: 'player', op: 'steer', x: -50 });
    expect(s.tx).toBe(c.margin);
    s = r.apply(s, { by: 'player', op: 'pull', on: true });
    s = r.apply(s, tick(10));
    expect(s.py).toBe(c.startY + 10 * c.climb);
    expect(s.stam).toBe(c.stamMax - 10 * c.drain);
    expect(s.px).toBe(Math.max(c.margin, c.baseP - 50 - 10 * c.speed));
    s = r.apply(s, { by: 'player', op: 'pull', on: false });
    s = r.apply(s, tick(5));
    expect(s.py).toBe(c.startY + 10 * c.climb - 5 * c.sink);
    expect(s.stam).toBe(c.stamMax - 10 * c.drain + 5 * c.regen);
  });

  it('a pull without strength is not a pull', () => {
    const r = new PipaRules();
    let s: PipaState = { ...r.init({ ...c, windMax: 0 }, 1), stam: 0, pull: true };
    s = r.apply(s, tick());
    expect(s.py).toBe(c.startY - c.sink);
    expect(s.stam).toBe(c.regen);
  });

  it('crossing is a strict intersection of the two lines', () => {
    expect(pipaCrossed(c, 250, 500, 750, 500)).toBe(false);
    expect(pipaCrossed(c, 600, 500, 400, 500)).toBe(true);
    // Touching at the kite does not count.
    expect(pipaCrossed(c, 500, 500, 500, 500)).toBe(false);
  });

  it('the stronger pull on crossed lines wears the other line through and wins the round', () => {
    const r = new PipaRules();
    // Crossed, the rival resting (aiRest above its strength) and lower.
    const cfg = { ...c, windMax: 0, aiRest: [999, 999, 999, 999, 999], lineHp: 30 };
    let s = r.init(cfg, 1);
    s = { ...s, px: 600, tx: 600, py: 700, ax: 400, ay: 500, atx: 400 };
    s = r.apply(s, { by: 'player', op: 'pull', on: true });
    s = r.apply(s, { by: 'player', op: 'steer', x: 600 });
    let n = 0;
    while (s.round === 1 && n++ < 200) s = r.apply(s, tick());
    expect(s.last).toBe('cut');
    expect(s.pWins).toBe(1);
    expect(s.score).toBe(cfg.cutPoints + cfg.lineHp);
    expect(s.round).toBe(2);
    expect([s.pLine, s.aLine, s.pull]).toEqual([cfg.lineHp, cfg.lineHp, false]);
  });

  it('an idle player loses, rounds without a cut are draws, and the game stops at max_rounds', () => {
    const r = new PipaRules();
    let s = r.init(pipaConfig(tm.pipa, 4), 31);
    while (!s.over) s = r.apply(s, tick(60));
    expect(r.result(s)).toEqual({ winner: 'ai', stars: 0, score: 0, pWins: 0, aWins: c.winsNeeded });
    const r2 = new PipaRules();
    let d = r2.init({ ...c, roundTicks: 50, maxRounds: 3 }, 2);
    while (!d.over) d = r2.apply(d, tick(7));
    expect([d.round, d.last, d.pWins, d.aWins]).toEqual([3, 'draw', 0, 0]);
    expect(r2.result(d)!.winner).toBe('draw');
    expect(() => r2.apply(d, tick())).toThrow(IllegalAction);
  });

  it('rejects other sides and malformed actions', () => {
    const r = new PipaRules();
    const s = r.init(c, 1);
    expect(() => r.apply(s, { by: 'ai' } as never)).toThrow(IllegalAction);
    expect(() => r.apply(s, { by: 'player', op: 'steer', x: 1.5 })).toThrow(IllegalAction);
    expect(() => r.apply(s, { by: 'player', op: 'tick', n: 0 })).toThrow(IllegalAction);
    expect(() => r.apply(s, { by: 'player', op: 'pull', on: 1 } as never)).toThrow(IllegalAction);
    expect(r.aiAction()).toEqual({ by: 'player', op: 'tick', n: 1 });
  });
});
