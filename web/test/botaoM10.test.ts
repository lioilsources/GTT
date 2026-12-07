import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { BotaoRules, botaoConfig, home, playFlick, teamSize, type BotaoState } from '../src/minigames/botao/rules';
import { aiPrng } from '../src/minigames/rules';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames;

describe('botao rules (specs/minigames/botao.md)', () => {
  const c = botaoConfig(tm.botao);
  const fresh = (): { r: BotaoRules; s: BotaoState } => {
    const r = new BotaoRules();
    return { r, s: r.init(c, 1) };
  };

  it('lines up mirrored teams with the ball on the centre spot', () => {
    const { s } = fresh();
    const n = teamSize(c);
    expect(s.ball).toEqual({ x: c.w / 2, y: c.h / 2 });
    expect(s.player).toHaveLength(n);
    for (let i = 0; i < n; i++) expect(s.ai[i]).toEqual({ x: c.w - s.player[i]!.x, y: c.h - s.player[i]!.y });
    expect(s.turn).toBe('player');
    expect(s.last).toEqual({ by: '', b: -1, goal: '' });
  });

  it('rejects flicks out of turn, out of range or at the button centre', () => {
    const { r, s } = fresh();
    const p = s.player[3]!;
    expect(() => r.apply(s, { by: 'ai', op: 'flick', b: 0, x: 0, y: 0, power: 50 })).toThrow();
    expect(() => r.apply(s, { by: 'player', op: 'flick', b: 5, x: 0, y: 0, power: 50 })).toThrow();
    expect(() => r.apply(s, { by: 'player', op: 'flick', b: 3, x: p.x, y: p.y + 1, power: 0 })).toThrow();
    expect(() => r.apply(s, { by: 'player', op: 'flick', b: 3, x: p.x, y: p.y, power: 50 })).toThrow();
    expect(() => r.apply(s, { by: 'player', op: 'flick', b: 3, x: p.x, y: p.y + 0.5, power: 50 })).toThrow();
  });

  it('a flick moves the ball and passes the turn', () => {
    const { r, s } = fresh();
    const n = r.apply(s, { by: 'player', op: 'flick', b: 3, x: s.ball.x, y: s.ball.y, power: 60 });
    expect(n.turn).toBe('ai');
    expect(n.flicks).toBe(1);
    expect(n.last).toEqual({ by: 'player', b: 3, goal: '' });
    expect(n.ball.y).toBeGreaterThan(s.ball.y);
  });

  it('a button driven into its own goal mouth goes back home', () => {
    const { r, s } = fresh();
    const n = r.apply(s, { by: 'player', op: 'flick', b: 0, x: c.formation[0]!, y: -1000, power: 30 });
    expect(n.player[0]).toEqual(home(c, 'player', 0));
  });

  it('a goal scores, lines everyone up again and the conceding side kicks off', () => {
    const { s } = fresh();
    // Ball right in front of the top goal, the player's forward behind it.
    const set: BotaoState = { ...s, ball: { x: c.w / 2, y: c.h - 3000 }, player: s.player.map((p, i) => (i === 3 ? { x: c.w / 2, y: c.h - 8000 } : p)), ai: s.ai.map((p) => ({ x: p.x, y: p.y - 20000 })) };
    const n = playFlick(c, set, 'player', 3, c.w / 2, c.h, 60);
    expect(n.playerGoals).toBe(1);
    expect(n.last.goal).toBe('player');
    expect(n.turn).toBe('ai');
    expect(n.ball).toEqual(s.ball);
    expect(n.player).toEqual(s.player);
  });

  it('an own goal counts for the other side', () => {
    const { s } = fresh();
    const set: BotaoState = { ...s, ball: { x: c.w / 2, y: 2500 }, player: s.player.map((p, i) => (i === 0 ? { x: c.w / 2, y: 8000 } : p)) };
    const n = playFlick(c, set, 'player', 0, c.w / 2, 0, 50);
    expect(n.aiGoals).toBe(1);
    expect(n.last.goal).toBe('ai');
    expect(n.turn).toBe('player');
  });

  it('ends at the flick cap and scores stars by the goal margin', () => {
    const r = new BotaoRules();
    let s = r.init({ ...c, maxFlicks: 2 }, 1);
    s = r.apply(s, { by: 'player', op: 'flick', b: 1, x: 0, y: 18000, power: 5 });
    s = r.apply(s, { by: 'ai', op: 'flick', b: 1, x: 0, y: 72000, power: 5 });
    expect(s.over).toBe(true);
    expect(r.result(s)).toEqual({ winner: 'draw', stars: 0, score: 0, playerGoals: 0, aiGoals: 0 });
    expect(r.result({ ...s, playerGoals: 3 })!.stars).toBe(3);
    expect(r.result({ ...s, playerGoals: 2 })!.stars).toBe(2);
    expect(r.result({ ...s, playerGoals: 2, aiGoals: 1 })!.stars).toBe(1);
    expect(r.result({ ...s, aiGoals: 1 })!.winner).toBe('ai');
  });

  it('the AI flicks one of its own buttons and scores against a passive player', () => {
    const { r, s } = fresh();
    const after = r.apply(s, { by: 'player', op: 'flick', b: 1, x: 0, y: 18000, power: 5 });
    const a = r.aiAction(after, 3, aiPrng(1));
    expect(a).toMatchObject({ by: 'ai', op: 'flick' });
    let goals5 = 0;
    for (let seed = 1; seed <= 3; seed++) {
      const rr = new BotaoRules();
      let st = rr.init({ ...c, maxFlicks: 20 }, seed);
      const ai = aiPrng(seed);
      st = rr.apply(st, { by: 'player', op: 'flick', b: 3, x: st.ball.x, y: st.ball.y, power: 40 });
      while (!st.over) {
        if (st.turn === 'ai') st = rr.apply(st, rr.aiAction(st, 5, ai));
        else st = rr.apply(st, { by: 'player', op: 'flick', b: 1, x: st.player[1]!.x + 1, y: st.player[1]!.y + 1000, power: 3 });
      }
      goals5 += st.aiGoals;
    }
    expect(goals5).toBeGreaterThan(0);
  });
});
