import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { aiPrng, replay } from '../src/minigames/rules';
import {
  CLUBS, COINS, CUPS, envidoOf, handWinner, strengthOf, SWORDS, trucoConfig, TrucoRules, type TrucoAction, type TrucoState,
} from '../src/minigames/truco/rules';
import { Prng } from '../src/rules/prng';
import { canonical } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tm = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).minigames.truco;
const K = (n: number, suit: number): number => suit * 10 + (n < 8 ? n - 1 : n - 3);

describe('truco rules (specs/minigames/truco.md)', () => {
  const r = new TrucoRules();
  const s0 = r.init(trucoConfig(tm), 1);
  const HANDS = [[K(1, SWORDS), K(7, SWORDS), K(4, CUPS)], [K(3, COINS), K(12, CUPS), K(5, CLUBS)]];
  const at = (p: Partial<TrucoState> = {}): TrucoState => ({ ...s0, hands: HANDS, table: [[], []], mano: 0, lead: 0, turn: 0, ...p });
  const go = (s: TrucoState, ...ops: string[]): TrucoState =>
    ops.reduce((x, op) => r.apply(x, { by: r.actor(x) === 0 ? 'player' : 'ai', op } as TrucoAction), s);

  it('card ranks: the four matadors, then 3, 2, the plain aces, 12 … 4', () => {
    const order = [K(1, SWORDS), K(1, CLUBS), K(7, SWORDS), K(7, COINS), K(3, CUPS), K(2, CUPS), K(1, CUPS), K(12, CUPS), K(11, CUPS),
      K(10, CUPS), K(7, CUPS), K(6, CUPS), K(5, CUPS), K(4, CUPS)];
    expect(order.map(strengthOf)).toEqual([14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1]);
  });

  it('envido count: two of a suit make 20 plus, faces count zero', () => {
    expect(envidoOf([K(7, CUPS), K(6, CUPS), K(1, SWORDS)])).toBe(33);
    expect(envidoOf([K(12, CUPS), K(11, CUPS), K(7, SWORDS)])).toBe(20);
    expect(envidoOf([K(12, CUPS), K(5, COINS), K(7, SWORDS)])).toBe(7);
    expect(envidoOf([K(2, CUPS), K(5, CUPS), K(7, CUPS)])).toBe(32);
  });

  it('best of three tricks with ties: the first trick decides, all tied goes to the leader', () => {
    expect(handWinner([0], 1)).toBe(-2);
    expect(handWinner([0, 0], 1)).toBe(0);
    expect(handWinner([0, 1], 1)).toBe(-2);
    expect(handWinner([0, 1, -1], 1)).toBe(0);
    expect(handWinner([0, -1], 1)).toBe(0);
    expect(handWinner([-1, 1], 0)).toBe(1);
    expect(handWinner([-1, -1, -1], 1)).toBe(1);
  });

  it('plays a hand out by tricks', () => {
    let s = r.apply(at(), { by: 'player', op: 'play', card: K(1, SWORDS) });
    s = r.apply(s, { by: 'ai', op: 'play', card: K(5, CLUBS) });
    expect([s.tricks, s.turn]).toEqual([[0], 0]);
    s = r.apply(s, { by: 'player', op: 'play', card: K(7, SWORDS) });
    s = r.apply(s, { by: 'ai', op: 'play', card: K(3, COINS) });
    expect([s.phase, s.last, s.scores]).toEqual(['score', { how: 'tricks', winner: 0, points: 1 }, [1, 0]]);
    const n = r.apply(s, { by: 'player', op: 'next' });
    expect([n.deal, n.mano, n.turn, n.scores]).toEqual([2, 1, 1, [1, 0]]);
  });

  it('truco, retruco, vale cuatro: only the side that accepted may raise; a refusal costs the stake before', () => {
    const a = go(at(), 'truco', 'accept');
    expect([a.truco, a.turn]).toEqual([{ value: 2, owner: 1, ask: 0, by: 0 }, 0]);
    expect(r.legalActions(a).every((x) => (x as { op: string }).op === 'play')).toBe(true);
    const q = go(at(), 'truco', 'truco', 'truco');
    expect([q.truco.ask, q.turn]).toEqual([4, 1]);
    expect(r.legalActions(q).map((x) => (x as { op: string }).op)).toEqual(['accept', 'decline']);
    expect(go(q, 'decline').scores).toEqual([3, 0]);
    expect(go(q, 'accept').truco.value).toBe(4);
    expect(go(at(), 'truco', 'decline').last).toEqual({ how: 'declined', winner: 0, points: 1 });
  });

  it('envido: raises add up, a refusal pays the calls before, falta pays what the leader lacks', () => {
    // 28 against 5.
    const e = go(at(), 'envido', 'real', 'accept');
    expect([e.envido.points, e.envido.winner, e.envido.counts, e.scores, e.turn]).toEqual([5, 0, [28, 5], [5, 0], 0]);
    expect(r.legalActions(e).some((x) => (x as { op: string }).op === 'envido')).toBe(false);
    expect(go(at(), 'envido', 'decline').scores).toEqual([1, 0]);
    expect(go(at(), 'envido', 'real', 'decline').scores).toEqual([0, 2]);
    const f = go(at({ scores: [4, 9] }), 'falta', 'accept');
    expect([f.envido.points, f.scores]).toEqual([tm.target - 9, [tm.target - 5, 9]]);
    const end = go(at({ scores: [13, 9] }), 'envido', 'accept');
    expect([end.phase, end.last.how, r.apply(end, { by: 'player', op: 'next' }).over]).toEqual(['score', 'envido', true]);
  });

  it('envido goes first: it may answer truco, then truco waits for its answer', () => {
    const s = go(at(), 'truco', 'envido', 'accept');
    expect([s.truco.ask, s.turn, s.envido.winner]).toEqual([2, 1, 0]);
    expect(r.legalActions(s).map((x) => (x as { op: string }).op)).toEqual(['accept', 'decline', 'truco']);
  });

  it('equal envido counts go to the side that leads the hand', () => {
    const hands = [[K(7, CUPS), K(6, CUPS), K(4, SWORDS)], [K(7, COINS), K(6, COINS), K(4, CLUBS)]];
    expect(go(at({ hands }), 'envido', 'accept').envido.winner).toBe(0);
    expect(go(at({ hands, mano: 1 }), 'envido', 'accept').envido.winner).toBe(1);
  });

  it('the AI does not look into the hand of the player', () => {
    const base = at({ turn: 1, lead: 1, mano: 1 });
    const other = { ...base, hands: [[K(4, CUPS), K(4, COINS), K(5, CUPS)], base.hands[1]!] };
    for (let i = 1; i < 40; i++) expect(r.aiAction(other, 5, aiPrng(i))).toEqual(r.aiAction(base, 5, aiPrng(i)));
  });

  it('whole games of the AI end at the target', () => {
    for (let seed = 1; seed <= 12; seed++) {
      let s = r.init(trucoConfig(tm), seed);
      const ai = aiPrng(seed);
      const me = new Prng(seed);
      for (let i = 0; !s.over; i++) {
        expect(i).toBeLessThan(600);
        const a = s.phase === 'score' ? { by: 'player' as const, op: 'next' as const }
          : r.actor(s) === 0 ? r.choose(s, 3, me) : r.aiAction(s, 3, ai);
        s = r.apply(s, a);
      }
      expect(Math.max(...s.scores)).toBeGreaterThanOrEqual(tm.target);
      expect(Math.min(...s.scores)).toBeLessThan(tm.target);
    }
  });

  const file = join(root, 'vectors', 'truco.json');
  it.runIf(existsSync(file))('replays vectors/truco.json', () => {
    const v = JSON.parse(readFileSync(file, 'utf8')) as {
      cases: Array<{ config: Record<string, unknown>; seed: number; steps: Array<{ action: Record<string, unknown>; state: unknown }>; result: unknown }>;
    };
    for (const c of v.cases) {
      const out = replay(new TrucoRules() as never, c);
      c.steps.forEach((st, i) => expect(canonical(out.states[i])).toBe(canonical(st.state)));
      expect(canonical(out.result)).toBe(canonical(c.result));
    }
  });
});
