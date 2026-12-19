import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';

import { Race, RaceDriver, RaceLine, raceAward, type RaceConfig } from '../src/race/rules';

// The vectors themselves replay in vectors.test.ts (parity.yaml F-225); these check properties.
const root = join(__dirname, '..', '..');
const v = JSON.parse(readFileSync(join(root, 'vectors', 'race.json'), 'utf8')) as {
  cases: Array<{ name: string; config: Record<string, unknown> }>;
};
const eight = v.cases.find((c) => c.name.startsWith('levels'))!.config as unknown as RaceConfig;

describe('races (specs/race.md v1)', () => {
  it('a faster level finishes sooner and positions never go back', () => {
    const line = new RaceLine(eight.track!, 1);
    const drv = (level: number) => new RaceDriver(line, eight.ai, eight.derby, eight.gridRowDm, level, 3, 0, 2, []);
    const slow = drv(1), fast = drv(5);
    expect(fast.finish()).toBeLessThan(slow.finish());
    let prev = -1;
    for (let ms = 0; ms < slow.finish() + 1000; ms += 250) {
      const d = slow.at(ms).d;
      expect(d).toBeGreaterThanOrEqual(prev);
      prev = d;
    }
  });

  it('one race at a time: a second announce is busy, the place frees after the cap', () => {
    const r = new Race(eight);
    r.apply({ op: 'announce', id: 'a', track: 0, laps: 1, collisions: false, fp: 1, tier: 0, seed: 9, now: 0, alone: true });
    expect(r.s.phase).toBe('gather');
    expect(r.s.entries.filter((e) => e.ai >= 0)).toHaveLength(7);
    r.apply({ op: 'announce', id: 'b', track: 1, laps: 1, collisions: false, fp: 1, tier: 0, seed: 9, now: 1000, alone: true });
    expect(r.s.last).toBe('busy');
    r.apply({ op: 'tick', now: 30_000 + (600 + 45) * 1000 });
    expect(r.s.phase).toBe('none');
  });

  it('licence classes and stars', () => {
    expect(raceAward(eight, 1, true, 30)).toMatchObject({ points: 10, stars: 3, pts: 40, tier: 1, up: true, level: 2 });
    expect(raceAward(eight, 9, false, 0)).toMatchObject({ points: 0, stars: 0, tier: 0 });
  });
});
