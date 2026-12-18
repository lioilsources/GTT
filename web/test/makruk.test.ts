import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng, replay } from '../src/minigames/rules';
import { MakrukRules, START_BOARD, makrukConfig, material, type MakrukState } from '../src/minigames/makruk/rules';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.makruk;

/** A board from "r,c=piece" placements on an empty 8 × 8 board. */
function board(pieces: Record<string, string>): string {
  const b = new Array<string>(64).fill('.');
  for (const [at, ch] of Object.entries(pieces)) {
    const [r, c] = at.split(',').map(Number) as [number, number];
    b[r * 8 + c] = ch;
  }
  return b.join('');
}
const sq = (r: number, c: number): number => r * 8 + c;

describe('makruk rules (specs/minigames/makruk.md)', () => {
  const r = new MakrukRules();
  const s0 = r.init(makrukConfig(tm), 1);
  const at = (pieces: Record<string, string>, turn: MakrukState['turn'] = 'player', extra: Partial<MakrukState> = {}): MakrukState =>
    ({ ...s0, board: board(pieces), turn, ...extra });
  const targets = (s: MakrukState, from: number): number[] =>
    r.legalActions(s).filter((a) => 'from' in a && a.from === from).map((a) => (a as { to: number }).to).sort((a, b) => a - b);

  it('start: 23 legal moves, ascending by from; material 32 each', () => {
    expect(s0.board).toBe(START_BOARD);
    const ms = r.legalActions(s0) as Array<{ from: number; to: number }>;
    // 8 bia steps, 2 ma × 1, 2 khon × 3 (forward, two diagonals), met 2, khun 3, rua 2 × 1.
    const froms = ms.map((m) => m.from);
    expect([...froms].sort((a, b) => a - b)).toEqual(froms);
    expect(ms.length).toBe(23);
    expect(material(s0, 'player')).toBe(32);
    expect(material(s0, 'ai')).toBe(32);
  });

  it('khon, met, khun and ma move as in makruk', () => {
    const s = at({ '7,4': 'K', '0,3': 'k', '4,4': 'S', '4,1': 'M', '5,6': 'N' });
    expect(targets(s, sq(4, 4))).toEqual([sq(3, 3), sq(3, 4), sq(3, 5), sq(5, 3), sq(5, 5)]);
    expect(targets(s, sq(4, 1))).toEqual([sq(3, 0), sq(3, 2), sq(5, 0), sq(5, 2)]);
    // The own khon on (4,4) blocks one ma target.
    expect(targets(s, sq(5, 6))).toEqual([sq(3, 5), sq(3, 7), sq(6, 4), sq(7, 5), sq(7, 7)]);
    // The AI's khon steps forward downwards.
    expect(targets(at({ '7,4': 'K', '0,3': 'k', '3,3': 's' }, 'ai'), sq(3, 3))).toEqual([sq(2, 2), sq(2, 4), sq(4, 2), sq(4, 3), sq(4, 4)]);
  });

  it('bia captures diagonally, promotes to met on the third row, quiet resets', () => {
    const s = at({ '7,7': 'K', '0,0': 'k', '3,3': 'P', '2,4': 'r' }, 'player', { quiet: 9 });
    expect(targets(s, sq(3, 3))).toEqual([sq(2, 3), sq(2, 4)]);
    const n = r.apply(s, { by: 'player', from: sq(3, 3), to: sq(2, 4) });
    expect(n.board[sq(2, 4)]).toBe('M');
    expect(n.quiet).toBe(0);
    const a = r.apply(at({ '7,7': 'K', '0,0': 'k', '4,2': 'p' }, 'ai'), { by: 'ai', from: sq(4, 2), to: sq(5, 2) });
    expect(a.board[sq(5, 2)]).toBe('m');
  });

  it('mate wins, stalemate is a draw, two khuns draw', () => {
    // Rua mates on row 0: the player's khun on (2,1) covers the escape squares.
    const m = r.apply(at({ '2,1': 'K', '0,0': 'k', '5,7': 'R' }), { by: 'player', from: sq(5, 7), to: sq(0, 7) });
    expect([m.over, m.winner, r.result(m)!.stars]).toEqual([true, 'player', 3]);
    // The met steps to (2,1): the khun on (0,0) is not in check and has no move.
    const st = r.apply(at({ '1,2': 'K', '0,0': 'k', '3,0': 'M' }), { by: 'player', from: sq(3, 0), to: sq(2, 1) });
    expect([st.over, st.winner]).toEqual([true, 'draw']);
    const kk = r.apply(at({ '7,4': 'K', '6,4': 'r', '0,0': 'k' }), { by: 'player', from: sq(7, 4), to: sq(6, 4) });
    expect([kk.over, kk.winner]).toEqual([true, 'draw']);
  });

  it('a bare khun counts plies and survives bare_plies', () => {
    const s = at({ '7,4': 'K', '7,0': 'R', '0,0': 'k' }, 'player', { bare: tm.barePlies - 2 });
    const a = r.apply(s, { by: 'player', from: sq(7, 0), to: sq(6, 0) });
    expect([a.bare, a.over]).toEqual([tm.barePlies - 1, false]);
    const b = r.apply(a, { by: 'ai', from: sq(0, 0), to: sq(0, 1) });
    expect([b.bare, b.over, b.winner]).toEqual([tm.barePlies, true, 'draw']);
  });

  it('timeout counts material; the AI takes a free rua and illegal moves throw', () => {
    const t = r.apply(s0, { by: 'timeout' });
    expect(r.result(t)).toEqual({ winner: 'draw', stars: 0, score: 320, byCount: true, player: 32, ai: 32, plies: 0 });
    const s = at({ '7,4': 'K', '0,3': 'k', '4,0': 'R', '0,0': 'r' }, 'ai');
    expect(r.aiAction(s, 5, aiPrng(1))).toEqual({ by: 'ai', from: 0, to: sq(4, 0) });
    expect(() => r.apply(s0, { by: 'player', from: sq(5, 0), to: sq(3, 0) })).toThrow();
    expect(() => r.apply(s0, { by: 'ai', from: sq(2, 0), to: sq(3, 0) })).toThrow();
  });

  const file = join(root, 'vectors', 'makruk.json');
  it.runIf(existsSync(file))('replays vectors/makruk.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new MakrukRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  }, 120000);
});
