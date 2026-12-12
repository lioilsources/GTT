import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng } from '../src/minigames/rules';
import {
  PetanqueRules, circle, petanqueConfig, simulateThrow, standing,
  type Boule, type PetanqueAction, type PetanqueState, type Side,
} from '../src/minigames/petanque/rules';

const tm = Tuning.fromJson(parse(readFileSync(join(__dirname, '..', '..', 'content', 'tuning.yaml'), 'utf8'))).minigames;

describe('petanque rules (specs/minigames/petanque.md)', () => {
  const c = petanqueConfig(tm.petanque);
  const jack = { x: 1200000, y: 3000000 };
  const b = (by: Side, dx: number, dy: number, on = true): Boule => ({ by, x: jack.x + dx, y: jack.y + dy, on });
  const game = (seed = 1): { r: PetanqueRules; s: PetanqueState } => {
    const r = new PetanqueRules();
    return { r, s: r.init(c, seed) };
  };
  const ai = (x: number, y: number, kind: 'roll' | 'lob' = 'roll'): PetanqueAction => ({ by: 'ai', op: 'throw', kind, x, y });

  it('places the jack in its zone, the same for the same seed', () => {
    for (let seed = 1; seed <= 50; seed++) {
      const { s } = game(seed);
      expect(Math.abs(s.jack.x - c.laneW / 2)).toBeLessThanOrEqual(c.jackDx);
      expect(s.jack.y).toBeGreaterThanOrEqual(c.jackY0);
      expect(s.jack.y).toBeLessThanOrEqual(c.jackY1);
      expect(game(seed).s).toEqual(s);
    }
  });

  it('a roll on an empty lane stops near its target, a lob lands there and runs on', () => {
    const far = { x: 0, y: 0 };
    for (const [x, y] of [[1200000, 3000000], [600000, 2600000], [1850000, 3400000]] as const) {
      const roll = simulateThrow(c, far, [], 'player', 'roll', x, y).boules[0]!;
      expect(Math.hypot(roll.x - x, roll.y - y)).toBeLessThan(c.bouleR);
      const lob = simulateThrow(c, far, [], 'player', 'lob', x, y).boules[0]!;
      expect(lob.y - y).toBeGreaterThan(4 * c.bouleR);
    }
  });

  it('a roll is stopped by a boule in the way, a lob flies over it and knocks the far one off', () => {
    const boules = [b('ai', 0, -900000), b('ai', 0, -150000)];
    const roll = simulateThrow(c, jack, boules, 'player', 'roll', jack.x, jack.y - 100000);
    expect(roll.boules[0]!.y).toBeGreaterThan(boules[0]!.y);
    const aimY = boules[1]!.y - c.bouleR;
    const lob = simulateThrow(c, jack, [boules[0]!, b('ai', 0, -150000)], 'player', 'lob', jack.x, aimY);
    expect(lob.boules[0]).toEqual(boules[0]);
    expect(lob.boules[1]!.y).toBeGreaterThan(boules[1]!.y + c.bouleR);
  });

  it('counts the boules closer than the rival best; dead boules and ties do not count', () => {
    expect(standing(jack, [])).toEqual({ winner: '', pts: 0 });
    expect(standing(jack, [b('player', 100000, 0), b('player', 0, 200000), b('ai', 300000, 0), b('player', 0, 400000)])).toEqual({ winner: 'player', pts: 2 });
    expect(standing(jack, [b('player', 100000, 0, false), b('ai', 300000, 0)])).toEqual({ winner: 'ai', pts: 1 });
    expect(standing(jack, [b('player', 100000, 0), b('ai', -100000, 0)])).toEqual({ winner: '', pts: 0 });
  });

  it('the side farther from the jack throws next, until it runs out of boules', () => {
    const { r, s } = game();
    const at: PetanqueState = { ...s, jack, boules: [b('player', 0, -100000)], left: { player: 2, ai: 3 }, turn: 'ai' };
    const miss = r.apply(at, ai(400000, 2000000));
    expect(miss.turn).toBe('ai');
    const good = r.apply({ ...at, boules: [b('player', 0, -900000)] }, ai(jack.x + 200000, jack.y));
    expect(good.turn).toBe('player');
    const out = r.apply({ ...at, left: { player: 2, ai: 1 } }, ai(400000, 2000000));
    expect(out.turn).toBe('player');
    expect(out.left).toEqual({ player: 2, ai: 0 });
  });

  it('scores an end, the winner starts the next one; the target ends the game', () => {
    const { r, s } = game();
    const last: PetanqueState = {
      ...s, jack, turn: 'ai', left: { player: 0, ai: 1 },
      boules: [b('player', 0, -150000), b('player', 200000, 0), b('player', -800000, 0), b('ai', 0, 700000), b('ai', 700000, 0)],
    };
    const n = r.apply(last, ai(300000, 1500000));
    expect(n.scores).toEqual({ player: 2, ai: 0 });
    expect(n.lastEnd).toEqual({ winner: 'player', pts: 2, void: false });
    expect([n.end, n.turn, n.starter, n.boules.length]).toEqual([2, 'player', 'player', 0]);
    const won = r.apply({ ...last, scores: { player: c.target - 1, ai: 3 } }, ai(300000, 1500000));
    expect(won.over).toBe(true);
    expect(r.result(won)).toEqual({ winner: 'player', stars: 3, score: c.target + 1, playerPts: c.target + 1, aiPts: 3 });
  });

  it('a jack off the lane voids the end unless only one side still has boules', () => {
    const { r, s } = game();
    const edge = { x: 60000, y: 3000000 };
    const at: PetanqueState = { ...s, jack: edge, boules: [], turn: 'ai', left: { player: 1, ai: 3 } };
    // A fast boule along the edge pushes the light jack over the line.
    const hit = ai(0, 3300000);
    const none = r.apply(at, hit);
    expect(none.lastEnd).toEqual({ winner: '', pts: 0, void: true });
    expect([none.end, none.turn]).toEqual([2, 'player']);
    const all = r.apply({ ...at, left: { player: 0, ai: 3 } }, hit);
    expect(all.lastEnd).toEqual({ winner: 'ai', pts: 2, void: true });
  });

  it('rejects illegal throws', () => {
    const { r, s } = game();
    const ok = { by: 'player', op: 'throw', kind: 'roll', x: 1200000, y: 3000000, level: 3 } as const;
    expect(() => r.apply(s, ok)).not.toThrow();
    for (const bad of [{ by: 'ai' }, { level: 0 }, { level: 6 }, { y: circle(c).y }, { x: 1.5 }, { kind: 'spin' }]) {
      expect(() => r.apply(s, { ...ok, ...bad } as never)).toThrow();
    }
    expect(() => r.apply(r.apply(s, { by: 'timeout' }), ok)).toThrow();
  });

  it('the AI always draws two scatter numbers', () => {
    const { r, s } = game();
    const a = aiPrng(5), copy = aiPrng(5);
    r.aiAction({ ...s, turn: 'ai' }, 5, a);
    copy.nextInt(2 * c.aiScatterRoll[4]! + 1);
    copy.nextInt(2 * c.aiScatterRoll[4]! + 1);
    expect(a.state).toBe(copy.state);
  });

  it('whole games end, scores add up and live boules stay on the lane', () => {
    for (let seed = 1; seed <= 12; seed++) {
      const { r, s: s0 } = game(seed);
      const rng = aiPrng(seed);
      let s = s0, n = 0;
      while (!s.over) {
        const before = s;
        s = r.apply(s, s.turn === 'ai' ? r.aiAction(s, 1 + (seed % 5), rng)
          : { by: 'player', op: 'throw', kind: n % 5 === 4 ? 'lob' : 'roll', x: s.jack.x, y: s.jack.y - 80000, level: 1 + (seed % 5) });
        const ended = s.over || s.end > before.end;
        expect(s.scores.player + s.scores.ai).toBe(before.scores.player + before.scores.ai + (ended ? s.lastEnd.pts : 0));
        for (const q of s.boules) if (q.on) expect(q.x >= 0 && q.x <= c.laneW && q.y >= 0 && q.y <= c.laneH).toBe(true);
        expect(++n).toBeLessThanOrEqual(c.maxEnds * 2 * c.boules);
      }
      expect(r.result(s)).not.toBeNull();
    }
  });
});
