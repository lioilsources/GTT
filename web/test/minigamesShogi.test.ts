import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng, replay } from '../src/minigames/rules';
import { ShogiRules, shogiConfig, START_BOARD, type ShogiState } from '../src/minigames/shogi/rules';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames;

describe('shogi rules (specs/minigames/shogi.md)', () => {
  const r = new ShogiRules();
  const s0 = r.init(shogiConfig(tm.shogi), 1);
  const at = (board: string, turn: ShogiState['turn'] = 'player', hand = [0, 0, 0, 0, 0], aiHand = [0, 0, 0, 0, 0]): ShogiState =>
    ({ ...s0, board, turn, hand, aiHand });
  const keys = (s: ShogiState): string[] =>
    r.legalActions(s).map((a) => ('drop' in a ? `d${a.drop}-${a.to}` : 'from' in a ? `${a.from}-${a.to}` : ''));

  it('starts with the minishogi setup, player first, moves before drops', () => {
    expect(s0.board).toBe(START_BOARD);
    expect(s0.turn).toBe('player');
    const ks = keys(s0);
    expect(ks.length).toBeGreaterThan(0);
    expect(ks.every((k) => !k.startsWith('d'))).toBe(true);
    const froms = ks.map((k) => Number(k.split('-')[0]));
    expect([...froms].sort((a, b) => a - b)).toEqual(froms);
  });

  it('promotes on entering the last row and captures go to hand unpromoted', () => {
    const promo = r.apply(at('....k' + 'S....' + '.....' + '.....' + '....K'), { by: 'player', from: 5, to: 0 });
    expect(promo.board[0]).toBe('E');
    // The rook takes the AI dragon on 0: the dragon joins the hand as a rook, the rook promotes.
    const cap = r.apply(at('d...k' + '.....' + '.....' + 'R....' + '....K'), { by: 'player', from: 15, to: 0 });
    expect(cap.board[0]).toBe('D');
    expect(cap.hand).toEqual([0, 0, 0, 0, 1]);
  });

  it('drops: on empty squares only, no pawn on the last row or into a column with an own pawn', () => {
    const s = at('....k' + '.....' + '.....' + 'P....' + '....K', 'player', [1, 0, 0, 0, 0]);
    const drops = keys(s).filter((k) => k.startsWith('d0-')).map((k) => Number(k.split('-')[1]));
    expect(drops.length).toBeGreaterThan(0);
    for (const to of drops) {
      expect(Math.floor(to / 5)).not.toBe(0);
      expect(to % 5).not.toBe(0);
      expect(s.board[to]).toBe('.');
    }
    const n = r.apply(s, { by: 'player', drop: 0, to: 11 });
    expect(n.board[11]).toBe('P');
    expect(n.hand).toEqual([0, 0, 0, 0, 0]);
    expect(() => r.apply(s, { by: 'player', drop: 0, to: 10 })).toThrow();
    expect(() => r.apply(s, { by: 'player', drop: 0, to: 1 })).toThrow();
    // A tokin is no pawn: a pawn drop next to it in the same column is fine.
    const tk = at('....k' + '.....' + '.....' + 'T....' + '....K', 'player', [1, 0, 0, 0, 0]);
    expect(keys(tk)).toContain('d0-10');
  });

  it('a side with no legal action loses even without check; timeout counts material', () => {
    // The rook to 11 covers 1 and 6, the pawn on 10 covers 5; the AI king on 0 is not in check.
    const s = r.apply(at('k....' + '.....' + 'P..R.' + '.....' + '....K'), { by: 'player', from: 13, to: 11 });
    expect(s.over && s.winner).toBe('player');
    expect(r.result(s)!.stars).toBe(3);
    expect(r.result(s)!.byCount).toBe(false);
    const t = r.apply(s0, { by: 'timeout' });
    expect(r.result(t)).toMatchObject({ winner: 'draw', stars: 0, byCount: true });
    const t2 = r.apply(at(START_BOARD, 'player', [0, 0, 0, 0, 1]), { by: 'timeout' });
    expect(r.result(t2)).toMatchObject({ winner: 'player', stars: 1 });
  });

  it('draws at max plies; the AI takes a hanging rook; illegal actions throw', () => {
    const r2 = new ShogiRules();
    const c = r2.init({ ...shogiConfig(tm.shogi), maxPlies: 1 }, 1);
    const first = r2.legalActions(c)[0]!;
    const d = r2.apply(c, first);
    expect(d.over && d.winner).toBe('draw');
    const s = at('k....' + 'R....' + '.....' + '.....' + '....K', 'ai');
    expect(r.aiAction(s, 5, aiPrng(1))).toEqual({ by: 'ai', from: 0, to: 5 });
    expect(() => r.apply(s0, { by: 'player', from: 20, to: 15 })).toThrow();
    expect(() => r.apply(s0, { by: 'ai', from: 9, to: 14 })).toThrow();
  });

  const file = join(root, 'vectors', 'shogi.json');
  it.runIf(existsSync(file))('replays vectors/shogi.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new ShogiRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  });
});
