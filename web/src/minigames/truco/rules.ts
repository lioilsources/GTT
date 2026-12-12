import { Prng } from '../../rules/prng';
import type { TuningMinigamesTruco } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/truco.md, version 1. */
export interface TrucoConfig {
  target: number;
  aiErrorPct: number[];
  aiSamples: number[];
  aiBluffPct: number[];
  callPct: number;
  acceptPct: number;
  raisePct: number;
  envidoCall: number[];
  envidoAccept: number[];
  starMargins: number[];
}

/** The truco stake: `value` in play, `owner` who may raise (−1 both), `ask` an unanswered raise (0 none). */
export interface TrucoBet {
  value: number;
  owner: number;
  ask: number;
  by: number;
}

/** The envido of the hand: the calls so far, who called last, and how it ended. */
export interface TrucoEnvido {
  calls: string[];
  by: number;
  ask: boolean;
  winner: number;
  points: number;
  /** Both envido counts once they were compared, else [−1, −1]. */
  counts: number[];
}

export interface TrucoLast {
  how: string;
  winner: number;
  points: number;
}

export interface TrucoState {
  hands: number[][];
  table: number[][];
  mano: number;
  lead: number;
  turn: number;
  /** Winner of each finished trick: 0, 1, or −1 for a tie (parda). */
  tricks: number[];
  truco: TrucoBet;
  envido: TrucoEnvido;
  /** Last words of each side (UI bubbles): a call, "quiero", "no", or "". */
  said: string[];
  phase: string;
  scores: number[];
  deal: number;
  last: TrucoLast;
  over: boolean;
  rng: number;
}

export type TrucoAction =
  | { by: 'player' | 'ai'; op: 'play'; card: number }
  | { by: 'player' | 'ai'; op: 'truco' | 'envido' | 'real' | 'falta' | 'accept' | 'decline' }
  | { by: 'player'; op: 'next' }
  | { by: 'timeout' };

export interface TrucoResult extends RulesResult {
  scores: number[];
}

export function trucoConfig(t: TuningMinigamesTruco): TrucoConfig {
  return {
    target: t.target, aiErrorPct: [...t.aiErrorPct], aiSamples: [...t.aiSamples], aiBluffPct: [...t.aiBluffPct],
    callPct: t.callPct, acceptPct: t.acceptPct, raisePct: t.raisePct,
    envidoCall: [...t.envidoCall], envidoAccept: [...t.envidoAccept], starMargins: [...t.starMargins],
  };
}

/** Card 0–39: suit = c div 10 (swords, clubs, coins, cups), number = 1–7, 10, 11, 12. */
export const suitOf = (c: number): number => Math.floor(c / 10);
export const numberOf = (c: number): number => (c % 10 < 7 ? (c % 10) + 1 : (c % 10) + 3);
export const SWORDS = 0;
export const CLUBS = 1;
export const COINS = 2;
export const CUPS = 3;
const PLAIN: Record<number, number> = { 3: 10, 2: 9, 1: 8, 12: 7, 11: 6, 10: 5, 7: 4, 6: 3, 5: 2, 4: 1 };
/** Truco strength 1–14: the ace of swords, the ace of clubs, the 7 of swords, the 7 of coins, then 3, 2, 1, 12 … 4. */
export function strengthOf(c: number): number {
  const n = numberOf(c);
  const s = suitOf(c);
  if (n === 1 && s === SWORDS) return 14;
  if (n === 1 && s === CLUBS) return 13;
  if (n === 7 && s === SWORDS) return 12;
  if (n === 7 && s === COINS) return 11;
  return PLAIN[n]!;
}
const envidoValue = (c: number): number => (numberOf(c) >= 10 ? 0 : numberOf(c));
/** Envido count of three cards: 20 + the two best of one suit, else the best single card. */
export function envidoOf(cards: readonly number[]): number {
  let v = 0;
  for (let i = 0; i < cards.length; i++) {
    v = Math.max(v, envidoValue(cards[i]!));
    for (let j = i + 1; j < cards.length; j++) {
      if (suitOf(cards[i]!) === suitOf(cards[j]!)) v = Math.max(v, 20 + envidoValue(cards[i]!) + envidoValue(cards[j]!));
    }
  }
  return v;
}

const CALLS = ['envido', 'real', 'falta'] as const;
const CALL_POINTS: Record<string, number> = { envido: 2, real: 3 };
const byOf = (side: number): 'player' | 'ai' => (side === 0 ? 'player' : 'ai');
const asc = (a: number, b: number): number => a - b;

/** Winner of the hand from its tricks (−1 = tie), or −2 while it goes on. */
export function handWinner(tricks: readonly number[], mano: number): number {
  const [a, b, c] = tricks;
  if (a === undefined || b === undefined) return -2;
  if (a === -1) {
    if (b !== -1) return b;
    return c === undefined ? -2 : c === -1 ? mano : c;
  }
  if (b === a || b === -1) return a;
  return c === undefined ? -2 : c === -1 ? a : c;
}

export class TrucoRules implements Rules<TrucoState, TrucoAction, TrucoResult, TrucoConfig> {
  readonly id = 'truco';
  readonly specVersion = 1;
  private cfg: TrucoConfig | null = null;

  private get c(): TrucoConfig {
    if (!this.cfg) throw new Error('truco: init first');
    return this.cfg;
  }

  init(config: TrucoConfig, seed: number): TrucoState {
    this.cfg = config;
    const r = new Prng(seed);
    const mano = r.nextInt(2);
    return this.newDeal({
      hands: [], table: [], mano, lead: mano, turn: mano, tricks: [], truco: { value: 1, owner: -1, ask: 0, by: -1 },
      envido: { calls: [], by: -1, ask: false, winner: -1, points: 0, counts: [-1, -1] }, said: ['', ''], phase: 'play',
      scores: [0, 0], deal: 1, last: { how: '', winner: -1, points: 0 }, over: false, rng: r.state,
    });
  }

  private newDeal(s: TrucoState): TrucoState {
    const r = new Prng(s.rng);
    const deck = r.shuffle(Array.from({ length: 40 }, (_, i) => i));
    return {
      ...s, hands: [deck.slice(0, 3).sort(asc), deck.slice(3, 6).sort(asc)], table: [[], []], lead: s.mano, turn: s.mano,
      tricks: [], truco: { value: 1, owner: -1, ask: 0, by: -1 },
      envido: { calls: [], by: -1, ask: false, winner: -1, points: 0, counts: [-1, -1] }, said: ['', ''], phase: 'play', rng: r.state,
    };
  }

  actor(s: TrucoState): number {
    return s.phase === 'score' ? 0 : s.turn;
  }

  /** Whose card comes next (bets aside). */
  private cardTurn(s: TrucoState): number {
    const a = s.table[0]!.length;
    const b = s.table[1]!.length;
    return a === b ? s.lead : a < b ? 0 : 1;
  }

  private envidoOpen(s: TrucoState, side: number): boolean {
    return !s.envido.calls.length && !s.tricks.length && !s.table[side]!.length && s.truco.value === 1;
  }

  legalActions(s: TrucoState): TrucoAction[] {
    if (s.over) return [];
    if (s.phase === 'score') return [{ by: 'player', op: 'next' }];
    const me = s.turn;
    const by = byOf(me);
    if (s.envido.ask) {
      const top = CALLS.indexOf(s.envido.calls[s.envido.calls.length - 1] as 'envido');
      return [{ by, op: 'accept' }, { by, op: 'decline' }, ...CALLS.slice(top + 1).map((op) => ({ by, op }))];
    }
    const calls: TrucoAction[] = this.envidoOpen(s, me) ? CALLS.map((op) => ({ by, op })) : [];
    if (s.truco.ask) {
      return [{ by, op: 'accept' }, { by, op: 'decline' }, ...(s.truco.ask < 4 ? [{ by, op: 'truco' as const }] : []), ...calls];
    }
    const raise = s.truco.value < 4 && (s.truco.owner === -1 || s.truco.owner === me);
    return [...s.hands[me]!.map((card) => ({ by, op: 'play' as const, card })), ...(raise ? [{ by, op: 'truco' as const }] : []), ...calls];
  }

  /** Points of the envido calls when accepted; `falta` is what the leader still needs. */
  envidoPoints(s: TrucoState, calls: readonly string[]): number {
    if (calls.includes('falta')) return this.c.target - Math.max(s.scores[0]!, s.scores[1]!);
    return calls.reduce((a, c) => a + CALL_POINTS[c]!, 0);
  }

  /** What the last caller takes when the envido is refused: the calls before the last one, at least 1. */
  refusedPoints(s: TrucoState): number {
    const { calls } = s.envido;
    return calls.length > 1 ? this.envidoPoints(s, calls.slice(0, -1)) : 1;
  }

  apply(s: TrucoState, a: TrucoAction): TrucoState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true };
    if (a.by !== byOf(this.actor(s)) || !this.legalActions(s).some((l) => same(l, a))) throw new IllegalAction(this.id, a);
    if (a.op === 'next') {
      if (Math.max(s.scores[0]!, s.scores[1]!) >= this.c.target) return { ...s, over: true };
      const mano = 1 - s.mano;
      return this.newDeal({ ...s, deal: s.deal + 1, mano });
    }
    const me = s.turn;
    const foe = 1 - me;
    const say = (w: string): string[] => s.said.map((x, i) => (i === me ? w : x));
    switch (a.op) {
      case 'envido':
      case 'real':
      case 'falta':
        return { ...s, envido: { ...s.envido, calls: [...s.envido.calls, a.op], by: me, ask: true }, said: say(a.op), turn: foe };
      case 'truco': {
        const value = s.truco.ask || s.truco.value;
        return { ...s, truco: { value, owner: me, ask: value + 1, by: me }, said: say(`truco${value + 1}`), turn: foe };
      }
      case 'accept':
      case 'decline': {
        const yes = a.op === 'accept';
        const said = say(yes ? 'quiero' : 'no');
        if (s.envido.ask) {
          const calls = s.envido.calls;
          const counts = yes ? [0, 1].map((i) => envidoOf([...s.hands[i]!, ...s.table[i]!])) : [-1, -1];
          const winner = !yes ? foe : counts[0] === counts[1] ? s.mano : counts[0]! > counts[1]! ? 0 : 1;
          const points = yes ? this.envidoPoints(s, calls) : this.refusedPoints(s);
          const n: TrucoState = {
            ...s, said, envido: { ...s.envido, ask: false, winner, points, counts },
            scores: s.scores.map((v, i) => v + (i === winner ? points : 0)),
          };
          if (n.scores[winner]! >= this.c.target) return { ...n, phase: 'score', last: { how: 'envido', winner, points } };
          return { ...n, turn: s.truco.ask ? 1 - s.truco.by : this.cardTurn(n) };
        }
        if (!yes) return this.endHand({ ...s, said, truco: { ...s.truco, ask: 0 } }, foe, 'declined');
        const n: TrucoState = { ...s, said, truco: { value: s.truco.ask, owner: me, ask: 0, by: s.truco.by } };
        return { ...n, turn: this.cardTurn(n) };
      }
      case 'play': return this.play(s, a.card);
    }
  }

  private play(s: TrucoState, card: number): TrucoState {
    const me = s.turn;
    const n: TrucoState = {
      ...s, hands: s.hands.map((h, i) => (i === me ? h.filter((c) => c !== card) : h)),
      table: s.table.map((t, i) => (i === me ? [...t, card] : t)), said: s.said.map((x, i) => (i === me ? '' : x)),
    };
    const k = n.tricks.length;
    if (n.table[0]!.length === k || n.table[1]!.length === k) return { ...n, turn: 1 - me };
    const d = strengthOf(n.table[0]![k]!) - strengthOf(n.table[1]![k]!);
    const w = d > 0 ? 0 : d < 0 ? 1 : -1;
    const lead = w < 0 ? s.mano : w;
    const t: TrucoState = { ...n, tricks: [...s.tricks, w], lead, turn: lead };
    const winner = handWinner(t.tricks, t.mano);
    return winner === -2 ? t : this.endHand(t, winner, 'tricks');
  }

  private endHand(s: TrucoState, winner: number, how: string): TrucoState {
    const points = s.truco.value;
    return {
      ...s, phase: 'score', scores: s.scores.map((v, i) => v + (i === winner ? points : 0)), last: { how, winner, points },
    };
  }

  /** Plays the hand out with open cards: answer with the cheapest winning card, else the lowest; lead the highest. */
  private playout(hands: number[][], table: number[][], tricks: number[], lead: number, mano: number, turn: number, first: number): number {
    const h = [[...hands[0]!], [...hands[1]!]];
    const t = [[...table[0]!], [...table[1]!]];
    const tr = [...tricks];
    let side = turn;
    let card = first;
    for (;;) {
      if (card < 0) {
        const foe = t[1 - side]!;
        const own = h[side]!;
        card = own[0]!;
        if (foe.length > tr.length) {
          const x = strengthOf(foe[foe.length - 1]!);
          const key = (c: number): number => (strengthOf(c) > x ? 0 : strengthOf(c) === x ? 20 : 40) + strengthOf(c);
          for (const c of own) if (key(c) < key(card)) card = c;
        } else for (const c of own) if (strengthOf(c) > strengthOf(card)) card = c;
      }
      h[side]!.splice(h[side]!.indexOf(card), 1);
      t[side]!.push(card);
      card = -1;
      const k = tr.length;
      if (t[0]!.length === k || t[1]!.length === k) {
        side = 1 - side;
        continue;
      }
      const d = strengthOf(t[0]![k]!) - strengthOf(t[1]![k]!);
      const w = d > 0 ? 0 : d < 0 ? 1 : -1;
      tr.push(w);
      const won = handWinner(tr, mano);
      if (won !== -2) return won;
      lead = w < 0 ? mano : w;
      side = lead;
    }
  }

  /** Win chance of the hand in % and the best card, from sampled opponent hands (it never looks at the real one). */
  chance(s: TrucoState, me: number, level: number, ai: Prng): { pct: number; card: number } {
    const foe = 1 - me;
    const known = new Set([...s.hands[me]!, ...s.table[0]!, ...s.table[1]!]);
    const unseen = Array.from({ length: 40 }, (_, i) => i).filter((c) => !known.has(c));
    const k = s.hands[foe]!.length;
    const samples = k === 0 ? 1 : this.c.aiSamples[level - 1]!;
    const turn = this.cardTurn(s);
    const cards = turn === me ? s.hands[me]! : [-1];
    const wins = cards.map(() => 0);
    for (let n = 0; n < samples; n++) {
      for (let i = 0; i < k; i++) {
        const j = i + ai.nextInt(unseen.length - i);
        const x = unseen[i]!;
        unseen[i] = unseen[j]!;
        unseen[j] = x;
      }
      const hands = [0, 1].map((i) => (i === me ? s.hands[me]! : unseen.slice(0, k)));
      cards.forEach((c, i) => {
        if (this.playout(hands, s.table, s.tricks, s.lead, s.mano, turn, c) === me) wins[i]! += 1;
      });
    }
    let b = 0;
    for (let i = 1; i < cards.length; i++) {
      if (wins[i]! > wins[b]! || (wins[i] === wins[b] && strengthOf(cards[i]!) < strengthOf(cards[b]!))) b = i;
    }
    return { pct: Math.floor((wins[b]! * 100) / samples), card: cards[b]! };
  }

  /** The decision of the side on turn. */
  choose(s: TrucoState, level: number, ai: Prng): TrucoAction {
    const me = s.turn;
    const by = byOf(me);
    const foe = 1 - me;
    const err = ai.nextInt(100) < this.c.aiErrorPct[level - 1]!;
    const bluff = ai.nextInt(100) < this.c.aiBluffPct[level - 1]!;
    const count = envidoOf([...s.hands[me]!, ...s.table[me]!]) + (me === s.mano ? 1 : 0);
    const { target, envidoCall, envidoAccept } = this.c;
    if (s.envido.ask) {
      if (err) return { by, op: ai.nextInt(2) === 0 ? 'accept' : 'decline' };
      const top = CALLS.indexOf(s.envido.calls[s.envido.calls.length - 1] as 'envido');
      if (top < 1 && count >= envidoCall[1]!) return { by, op: 'real' };
      if (top < 2 && count >= envidoCall[2]!) return { by, op: 'falta' };
      return { by, op: count >= envidoAccept[top]! || s.scores[foe]! + this.refusedPoints(s) >= target ? 'accept' : 'decline' };
    }
    if (!err && this.envidoOpen(s, me)) {
      if (count >= envidoCall[1]!) return { by, op: 'real' };
      if (count >= envidoCall[0]! || bluff) return { by, op: 'envido' };
    }
    const { pct, card } = this.chance(s, me, level, ai);
    if (s.truco.ask) {
      if (err) return { by, op: ai.nextInt(2) === 0 ? 'accept' : 'decline' };
      if (s.truco.ask < 4 && pct >= this.c.raisePct && s.scores[me]! + s.truco.ask < target) return { by, op: 'truco' };
      return { by, op: pct >= this.c.acceptPct || s.scores[foe]! + s.truco.value >= target ? 'accept' : 'decline' };
    }
    if (err) return { by, op: 'play', card: s.hands[me]![ai.nextInt(s.hands[me]!.length)]! };
    const raise = s.truco.value < 4 && (s.truco.owner === -1 || s.truco.owner === me) && s.scores[me]! + s.truco.value < target;
    if (raise && (pct >= (s.truco.value === 1 ? this.c.callPct : this.c.raisePct) || (bluff && s.truco.value === 1 && s.tricks.length > 0))) {
      return { by, op: 'truco' };
    }
    return { by, op: 'play', card };
  }

  aiAction(s: TrucoState, level: number, ai: Prng): TrucoAction {
    if (s.over || this.actor(s) === 0) throw new IllegalAction(this.id, { by: 'ai' });
    return this.choose(s, level, ai);
  }

  result(s: TrucoState): TrucoResult | null {
    if (!s.over) return null;
    const d = s.scores[0]! - s.scores[1]!;
    const m = this.c.starMargins;
    return {
      winner: d > 0 ? 'player' : d === 0 ? 'draw' : 'ai',
      stars: d <= 0 ? 0 : d >= m[0]! ? 3 : d >= m[1]! ? 2 : 1,
      score: s.scores[0]!, scores: [...s.scores],
    };
  }
}

function same(x: TrucoAction, y: TrucoAction): boolean {
  if (x.by !== y.by || !('op' in x) || !('op' in y) || x.op !== y.op) return false;
  return x.op !== 'play' || y.op !== 'play' || x.card === y.card;
}
