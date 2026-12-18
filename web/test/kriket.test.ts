import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { ballAt, dirAt, YARD } from '../src/minigames/kriket/game';
import { KriketRules, kriketConfig, shotGrade, type KriketConfig, type KriketState } from '../src/minigames/kriket/rules';
import { aiPrng } from '../src/minigames/rules';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.kriket;

describe('kriket rules (specs/minigames/kriket.md)', () => {
  const cfg = kriketConfig(tm, 3);
  const bowl = (r: KriketRules, s: KriketState, line: number): KriketState =>
    r.apply(s, { by: 'ai', op: 'bowl', line, flightMs: 700 });
  const shot = (r: KriketRules, s: KriketState, dir: number, errMs: number): KriketState =>
    r.apply(s, { by: 'player', op: 'shot', dir, errMs });
  /** A batter past the first ball, so outs count. */
  const set = (r: KriketRules, c: KriketConfig = cfg, seed = 1): KriketState => ({ ...r.init(c, seed), fresh: false });

  it('starts bowling with a new batter', () => {
    const r = new KriketRules();
    const s = r.init(cfg, 42);
    expect([s.phase, s.balls, s.wickets, s.runs, s.fresh, s.ball, s.last]).toEqual(['bowl', 0, 0, 0, true, { line: 0, flightMs: 0 }, '']);
    expect(r.legalActions(s)).toEqual([]);
    expect(r.legalActions(bowl(r, s, 1)).map((a) => ('op' in a ? a.op : a.by))).toEqual(['leave', 'shot', 'shot', 'shot']);
  });

  it('grades shots by timing and direction', () => {
    expect([0, cfg.perfectMs, cfg.goodMs, cfg.okMs, cfg.edgeMs, cfg.edgeMs + 1].map((e) => shotGrade(cfg, -e))).toEqual([3, 3, 2, 1, 0, -1]);
    const r = new KriketRules();
    const s = set(r);
    const four = shot(r, bowl(r, s, 0), 0, 0);
    expect([four.last, four.runs, four.fours, four.balls, four.phase]).toEqual(['four', 4, 1, 1, 'bowl']);
    expect(shot(r, bowl(r, s, 2), 1, 0).last).toBe('two');
    expect(shot(r, bowl(r, s, 1), 1, cfg.goodMs).last).toBe('two');
    expect(['one', 'caught']).toContain(shot(r, bowl(r, s, 2), 0, 0).last);
    expect(shot(r, bowl(r, s, 0), 0, cfg.edgeMs + 1).last).toBe('miss');
    expect(shot(r, bowl(r, s, 1), 1, cfg.edgeMs + 1).last).toBe('bowled');
    // Two thirds off: good timing is only an edge, ok timing a miss.
    expect(['tip', 'runout']).toContain(shot(r, bowl(r, s, 2), 0, cfg.goodMs).last);
    expect(shot(r, bowl(r, s, 2), 0, cfg.okMs).last).toBe('miss');
  });

  it('leaving: wide balls are safe, the bin is out', () => {
    const r = new KriketRules();
    const s = set(r);
    const left = r.apply(bowl(r, s, 2), { by: 'player', op: 'leave' });
    expect([left.last, left.wickets, left.balls, left.fresh]).toEqual(['leave', 0, 1, false]);
    const out = r.apply(bowl(r, s, 1), { by: 'player', op: 'leave' });
    expect([out.last, out.wickets, out.fresh]).toEqual(['bowled', 1, true]);
  });

  it('first ball of a batter is a reprieve only when first_ball_safe', () => {
    const r = new KriketRules();
    const s = r.init(cfg, 1);
    const rep = r.apply(bowl(r, s, 1), { by: 'player', op: 'leave' });
    expect([rep.last, rep.wickets, rep.balls, rep.fresh, rep.runs]).toEqual(['reprieve', 0, 1, false, 0]);
    const out = r.apply(bowl(r, rep, 1), { by: 'player', op: 'leave' });
    expect([out.last, out.wickets, out.fresh]).toEqual(['bowled', 1, true]);
    const strict = new KriketRules();
    const s2 = strict.init({ ...cfg, firstBallSafe: false }, 1);
    expect(strict.apply(bowl(strict, s2, 1), { by: 'player', op: 'leave' }).last).toBe('bowled');
  });

  it('weak hits roll the catch, edges roll the run out; without tip and run an edge is nothing', () => {
    const r = new KriketRules();
    const weak = new Set<string>(), edge = new Set<string>();
    for (let seed = 1; seed < 80; seed++) {
      const s = set(r, cfg, seed);
      const w = shot(r, bowl(r, s, 1), 1, cfg.okMs);
      weak.add(w.last);
      expect(w.rng).not.toBe(s.rng);
      edge.add(shot(r, bowl(r, s, 1), 1, cfg.edgeMs).last);
    }
    expect([...weak].sort()).toEqual(['caught', 'one']);
    expect([...edge].sort()).toEqual(['runout', 'tip']);
    const nt = new KriketRules();
    const s = set(nt, { ...cfg, tipRun: false });
    const e = shot(nt, bowl(nt, s, 1), 1, cfg.edgeMs);
    expect([e.last, e.runs, e.rng]).toEqual(['edge', 0, s.rng]);
  });

  it('the innings ends on the last ball or the last wicket', () => {
    const r = new KriketRules();
    const s = set(r);
    const last = shot(r, bowl(r, { ...s, balls: cfg.maxBalls - 1 }, 0), 0, 0);
    expect([last.phase, r.result(last)]).toEqual(['over', { winner: 'ai', stars: 0, score: 4, fours: 1, wickets: 0 }]);
    const allOut = r.apply(bowl(r, { ...s, wickets: cfg.maxWickets - 1, runs: cfg.starRuns[1]! }, 1), { by: 'player', op: 'leave' });
    expect([allOut.phase, r.result(allOut)?.stars, r.result(allOut)?.winner]).toEqual(['over', 2, 'player']);
    expect(r.apply(s, { by: 'timeout' }).phase).toBe('over');
    expect(() => r.apply(s, { by: 'player', op: 'leave' })).toThrow();
    expect(() => r.apply(bowl(r, s, 1), { by: 'player', op: 'shot', dir: 3, errMs: 0 })).toThrow();
    expect(() => r.apply(s, { by: 'ai', op: 'bowl', line: 1, flightMs: 0 })).toThrow();
  });

  it('the bowler draws bin, side and flight from the ai stream', () => {
    const r = new KriketRules();
    const s = r.init(cfg, 1);
    const lines = new Set<number>();
    const ai = aiPrng(7);
    for (let i = 0; i < 40; i++) {
      const a = r.aiAction(s, 2, ai);
      if (a.by !== 'ai') throw new Error('not a bowl');
      lines.add(a.line);
      expect(a.flightMs).toBeGreaterThanOrEqual(cfg.flightMin[1]!);
      expect(a.flightMs).toBeLessThanOrEqual(cfg.flightMin[1]! + cfg.flightVar[1]!);
    }
    expect([...lines].sort()).toEqual([0, 1, 2]);
    expect(() => r.aiAction(bowl(r, s, 1), 2, ai)).toThrow();
  });

  it('UI: thirds by tap x, the ball lands on its line after one bounce', () => {
    expect([dirAt(0, 300), dirAt(99, 300), dirAt(100, 300), dirAt(299, 300), dirAt(400, 300)]).toEqual([0, 0, 1, 2, 2]);
    const end = ballAt(2, 1, 100, 200);
    expect([end.x, end.y, Math.round(end.lift)]).toEqual([100 * YARD.lineX[2], 200 * YARD.arriveY, 7]); // rises to the bat
    expect(Math.round(ballAt(1, YARD.bounce, 100, 200).lift)).toBe(0);
    expect(ballAt(1, YARD.bounce / 2, 100, 200).lift).toBeGreaterThan(0);
  });
});
