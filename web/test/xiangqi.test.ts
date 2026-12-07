import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng, replay } from '../src/minigames/rules';
import { START_BOARD, XiangqiRules, xiangqiConfig, material, type XiangqiState } from '../src/minigames/xiangqi/rules';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.xiangqi;

/** A board from rows "r,c=piece" placements on an empty 10 × 9 board. */
function board(pieces: Record<string, string>): string {
  const b = new Array<string>(90).fill('.');
  for (const [at, ch] of Object.entries(pieces)) {
    const [r, c] = at.split(',').map(Number) as [number, number];
    b[r * 9 + c] = ch;
  }
  return b.join('');
}
const sq = (r: number, c: number): number => r * 9 + c;

describe('xiangqi rules (specs/minigames/xiangqi.md)', () => {
  const r = new XiangqiRules();
  const s0 = r.init(xiangqiConfig(tm), 1);
  const at = (pieces: Record<string, string>, turn: XiangqiState['turn'] = 'player'): XiangqiState => ({ ...s0, board: board(pieces), turn });
  const targets = (s: XiangqiState, from: number): number[] =>
    r.legalActions(s).filter((a) => 'from' in a && a.from === from).map((a) => (a as { to: number }).to);

  it('start: 44 legal moves for red, ascending by from', () => {
    expect(s0.board).toBe(START_BOARD);
    const ms = r.legalActions(s0) as Array<{ from: number; to: number }>;
    expect(ms.length).toBe(44);
    const froms = ms.map((m) => m.from);
    expect([...froms].sort((a, b) => a - b)).toEqual(froms);
    expect(material(s0, 'player')).toBe(47);
  });

  it('horse leg, elephant eye and river, advisor and general stay in the palace', () => {
    const s = at({ '9,4': 'K', '0,3': 'k', '7,4': 'H', '6,4': 'P', '9,2': 'E', '8,3': 'P', '9,3': 'A' });
    // The soldier on (6,4) blocks the leg upwards, the own advisor sits on (9,3).
    expect(targets(s, sq(7, 4)).sort((a, b) => a - b)).toEqual([sq(6, 2), sq(6, 6), sq(8, 2), sq(8, 6), sq(9, 5)]);
    // The elephant's eye at (8,3) is blocked, only the other diagonal remains.
    expect(targets(s, sq(9, 2))).toEqual([sq(7, 0)]);
    expect(targets(at({ '9,4': 'K', '0,3': 'k', '5,2': 'E' }), sq(5, 2)).every((x) => Math.floor(x / 9) >= 5)).toBe(true);
    expect(targets(s, sq(9, 3))).toEqual([sq(8, 4)]);
    expect(targets(at({ '7,3': 'K', '0,5': 'k' }), sq(7, 3)).sort((a, b) => a - b)).toEqual([sq(7, 4), sq(8, 3)]);
  });

  it('cannon slides without capturing and captures over exactly one screen', () => {
    const s = at({ '9,4': 'K', '0,3': 'k', '7,1': 'C', '4,1': 'P', '2,1': 'h', '0,1': 'r' });
    const t = targets(s, sq(7, 1));
    expect(t).toContain(sq(5, 1));
    expect(t).not.toContain(sq(4, 1));
    expect(t).toContain(sq(2, 1));
    expect(t).not.toContain(sq(0, 1));
  });

  it('soldier moves sideways only across the river; generals may not face each other', () => {
    expect(targets(at({ '9,4': 'K', '0,3': 'k', '6,0': 'P' }), sq(6, 0))).toEqual([sq(5, 0)]);
    expect(targets(at({ '9,4': 'K', '0,3': 'k', '4,1': 'P' }), sq(4, 1)).sort((a, b) => a - b)).toEqual([sq(3, 1), sq(4, 0), sq(4, 2)]);
    // The red general may not step onto the open file of the black general.
    expect(targets(at({ '9,4': 'K', '0,3': 'k' }), sq(9, 4))).toEqual([sq(8, 4), sq(9, 5)]);
    // A piece between the generals is pinned on that file.
    expect(targets(at({ '9,4': 'K', '0,4': 'k', '5,4': 'R' }), sq(5, 4)).every((x) => x % 9 === 4)).toBe(true);
  });

  it('mate ends the game, stalemate loses too; timeout counts material', () => {
    const m = r.apply(at({ '9,4': 'K', '0,3': 'k', '1,0': 'R', '2,8': 'R' }), { by: 'player', from: sq(2, 8), to: sq(0, 8) });
    expect([m.over, m.winner, r.result(m)!.stars]).toEqual([true, 'player', 3]);
    const t = r.apply(s0, { by: 'timeout' });
    expect(r.result(t)).toEqual({ winner: 'draw', stars: 0, score: 470, byCount: true, player: 47, ai: 47, plies: 0 });
  });

  it('AI takes a free chariot and rejects illegal moves', () => {
    const s = at({ '9,4': 'K', '0,3': 'k', '5,0': 'R', '0,0': 'r' }, 'ai');
    expect(r.aiAction(s, 5, aiPrng(1))).toEqual({ by: 'ai', from: 0, to: sq(5, 0) });
    expect(() => r.apply(s0, { by: 'player', from: sq(9, 0), to: sq(5, 0) })).toThrow();
    expect(() => r.apply(s0, { by: 'ai', from: 0, to: 9 })).toThrow();
  });

  const file = join(root, 'vectors', 'xiangqi.json');
  it.runIf(existsSync(file))('replays vectors/xiangqi.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new XiangqiRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  }, 120000);
});
