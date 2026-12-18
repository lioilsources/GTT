import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng, replay } from '../src/minigames/rules';
import {
  LOTERIA_CARDS, LOTERIA_SHAPES, loteriaConfig, LoteriaRules, shapeOf, type LoteriaState,
} from '../src/minigames/loteria/rules';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.loteria;
const i18n = (lang: string): Record<string, string> => JSON.parse(readFileSync(join(root, 'i18n', `${lang}.json`), 'utf8'));

describe('loteria rules (specs/minigames/loteria.md)', () => {
  const r = new LoteriaRules();
  const s0 = r.init(loteriaConfig(tm), 7);
  const cell = (s: LoteriaState, seat: number, card: number): number => s.boards[seat]!.indexOf(card);

  it('54 cards of our own, each with a name in both languages', () => {
    expect(tm.cards).toHaveLength(LOTERIA_CARDS);
    expect(new Set(tm.cards).size).toBe(LOTERIA_CARDS);
    for (const lang of ['en', 'cs']) for (const id of tm.cards) expect(i18n(lang)[`loteriaCard_${id}`]).toBeTruthy();
  });

  it('deals 16 different cards to every seat and calls the first card', () => {
    expect(s0.boards).toHaveLength(tm.rivals + 1);
    for (const b of s0.boards) expect(new Set(b).size).toBe(16);
    expect([...s0.deck].sort((a, b) => a - b)).toEqual(Array.from({ length: 54 }, (_, i) => i));
    expect([s0.called, s0.round, s0.phase, s0.winner]).toEqual([1, 1, 'play', -1]);
  });

  it('shapes: rows, columns, diagonals, corners, middle and corner squares', () => {
    expect(LOTERIA_SHAPES).toHaveLength(16);
    expect(shapeOf(0b1111)).toBe(0);
    expect(shapeOf((1 << 0) | (1 << 4) | (1 << 8) | (1 << 12))).toBe(4);
    expect(shapeOf((1 << 3) | (1 << 6) | (1 << 9) | (1 << 12))).toBe(9);
    expect(shapeOf((1 << 0) | (1 << 3) | (1 << 12) | (1 << 15))).toBe(10);
    expect(shapeOf((1 << 5) | (1 << 6) | (1 << 9) | (1 << 10))).toBe(11);
    expect(shapeOf((1 << 10) | (1 << 11) | (1 << 14) | (1 << 15))).toBe(15);
    expect(shapeOf((1 << 0) | (1 << 1) | (1 << 2) | (1 << 7))).toBe(-1);
  });

  it('a bean goes only on the card with the caller; a wrong cell is a mistake, an old card nothing', () => {
    const card = r.current(s0);
    const mine = s0.boards[0]!.map((c, i) => [c, i] as const);
    const wrong = mine.find(([c]) => c !== card)![1];
    const f = r.apply(s0, { by: 'player', op: 'mark', cell: wrong });
    expect([f.fouls, f.marks[0]]).toEqual([1, 0]);
    const at = cell(s0, 0, card);
    if (at >= 0) {
      const b = r.apply(s0, { by: 'player', op: 'mark', cell: at });
      expect([b.marks[0], b.beans]).toEqual([1 << at, 1]);
    }
    // An old card: put the first board card at the front of the deck and call the next one.
    const old = { ...s0, deck: [s0.boards[0]![0]!, ...s0.deck.filter((c) => c !== s0.boards[0]![0])], called: 2 };
    expect(r.apply(old, { by: 'player', op: 'mark', cell: 0 })).toEqual(old);
  });

  it('the caller: NPCs mark, a card the player let go counts as missed, the next card comes', () => {
    const card = s0.boards[0]![3]!;
    const s = { ...s0, deck: [card, ...s0.deck.filter((c) => c !== card)] };
    const n = r.apply(s, { by: 'ai', op: 'call', marks: [true, true, true] });
    expect([n.misses, n.called]).toEqual([1, 2]);
    for (let seat = 1; seat <= tm.rivals; seat++) {
      const at = cell(s, seat, card);
      expect(n.marks[seat]).toBe(at >= 0 ? 1 << at : 0);
    }
  });

  it('¡Lotería! wins the round only with a full shape, else it is a mistake; the lowest NPC wins ties', () => {
    expect(r.apply(s0, { by: 'player', op: 'loteria' }).fouls).toBe(1);
    const full = { ...s0, marks: [0b1111, 0, 0, 0] };
    const w = r.apply(full, { by: 'player', op: 'loteria' });
    expect([w.phase, w.winner, w.shape, w.wins]).toEqual(['score', 0, 0, [1, 0, 0, 0]]);
    const card = r.current(s0);
    const boards = s0.boards.map((b, i) => (i === 0 ? b : [card, ...b.filter((c) => c !== card)].slice(0, 16)));
    const near = { ...s0, boards, marks: [0, 0b1110, 0b1110, 0] };
    const n = r.apply(near, { by: 'ai', op: 'call', marks: [true, true, true] });
    expect([n.winner, n.wins]).toEqual([1, [0, 1, 0, 0]]);
    const next = r.apply(n, { by: 'player', op: 'next' });
    expect([next.round, next.phase, next.marks, next.called]).toEqual([2, 'play', [0, 0, 0, 0], 1]);
  });

  it('a round without a winner ends after the 54th card; the last round ends the game', () => {
    const s = { ...s0, called: 54 };
    const e = r.apply(s, { by: 'ai', op: 'call', marks: [false, false, false] });
    expect([e.phase, e.winner]).toEqual(['score', -1]);
    const end = r.apply({ ...e, round: tm.rounds }, { by: 'player', op: 'next' });
    expect(end.over).toBe(true);
    expect(r.result(end)).toEqual({ winner: 'draw', stars: 0, score: 0, wins: [0, 0, 0, 0] });
    expect(r.result({ ...end, wins: [3, 0, 0, 0], beans: 9 })).toEqual({ winner: 'player', stars: 3, score: 39, wins: [3, 0, 0, 0] });
    expect(r.result({ ...end, wins: [2, 1, 0, 0] })!.stars).toBe(2);
    expect(r.result({ ...end, wins: [1, 1, 1, 0] })!.stars).toBe(1);
    expect(r.result({ ...end, wins: [0, 2, 1, 0] })!.winner).toBe('ai');
  });

  it('the AI does not look at the board of the player', () => {
    const other = { ...s0, boards: [[...s0.boards[0]!].reverse(), ...s0.boards.slice(1)], marks: [5, 0, 0, 0] };
    for (let i = 1; i < 40; i++) expect(r.aiAction(other, 3, aiPrng(i))).toEqual(r.aiAction(s0, 3, aiPrng(i)));
  });

  it('whole games end; a sharp player wins more often on level 1 than on level 5', () => {
    const play = (level: number, seed: number): number => {
      let s = r.init(loteriaConfig(tm), seed);
      const ai = aiPrng(seed);
      for (let i = 0; !s.over; i++) {
        expect(i).toBeLessThan(2000);
        if (s.phase === 'score') s = r.apply(s, { by: 'player', op: 'next' });
        else {
          const at = cell(s, 0, r.current(s));
          if (at >= 0) s = r.apply(s, { by: 'player', op: 'mark', cell: at });
          if (shapeOf(s.marks[0]!) >= 0) s = r.apply(s, { by: 'player', op: 'loteria' });
          else s = r.apply(s, r.aiAction(s, level, ai));
        }
      }
      return r.result(s)!.stars;
    };
    let easy = 0;
    let hard = 0;
    for (let seed = 1; seed <= 60; seed++) {
      easy += play(1, seed) > 0 ? 1 : 0;
      hard += play(5, seed) > 0 ? 1 : 0;
    }
    expect(easy).toBeGreaterThan(hard);
  });

  const file = join(root, 'vectors', 'loteria.json');
  it.runIf(existsSync(file))('replays vectors/loteria.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new LoteriaRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  });
});
