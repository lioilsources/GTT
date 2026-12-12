import { Prng } from '../../rules/prng';
import type { TuningMinigamesSkat } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/skat.md, version 1. */
export interface SkatConfig {
  deals: number;
  base: number[];
  bidSuit: number[];
  bidGrand: number[];
  aiErrorPct: number[];
  starMargins: number[];
}

export interface SkatTrick {
  cards: number[];
  leader: number;
  winner: number;
}

/** The last finished deal (score sheet): `value` = what the soloist got (negative when lost). */
export interface SkatLast {
  solo: number;
  trump: number;
  points: number;
  won: boolean;
  schneider: boolean;
  value: number;
}

export interface SkatState {
  hands: number[][];
  /** The two face-down cards; after the discard the soloist's two cards. */
  skat: number[];
  phase: string;
  forehand: number;
  turn: number;
  /** Bid of each seat: −1 not yet, 0 pass, 1 suit game, 2 grand. */
  bids: number[];
  solo: number;
  forced: boolean;
  /** 0 ♦, 1 ♥, 2 ♠, 3 ♣, 4 grand, −1 not chosen yet. */
  trump: number;
  trick: number[];
  leader: number;
  lastTrick: SkatTrick;
  /** Cards of the finished tricks of the deal, in play order. */
  played: number[];
  /** Card points [soloist, defenders]. */
  points: number[];
  tricks: number;
  deal: number;
  scores: number[];
  last: SkatLast;
  over: boolean;
  rng: number;
}

export type SkatAction =
  | { by: 'player' | 'ai'; op: 'bid'; bid: number }
  | { by: 'player' | 'ai'; op: 'trump'; trump: number }
  | { by: 'player' | 'ai'; op: 'discard'; cards: number[] }
  | { by: 'player' | 'ai'; op: 'play'; card: number }
  | { by: 'player'; op: 'next' }
  | { by: 'timeout' };

export interface SkatResult extends RulesResult {
  scores: number[];
}

export function skatConfig(t: TuningMinigamesSkat): SkatConfig {
  return {
    deals: t.deals, base: [...t.base], bidSuit: [...t.bidSuit], bidGrand: [...t.bidGrand],
    aiErrorPct: [...t.aiErrorPct], starMargins: [...t.starMargins],
  };
}

/** Card 0–31: suit = c div 8 (♦ ♥ ♠ ♣), rank = c mod 8 (7 8 9 Q K 10 A, jack last). */
export const rankOf = (c: number): number => c % 8;
export const suitOf = (c: number): number => Math.floor(c / 8);
export const JACK = 7;
export const ACE = 6;
export const TEN = 5;
export const GRAND = 4;
const POINTS = [0, 0, 0, 3, 4, 10, 11, 2];
export const pointsOf = (c: number): number => POINTS[rankOf(c)]!;
export const isTrump = (c: number, trump: number): boolean => rankOf(c) === JACK || suitOf(c) === trump;
/** The suit a card follows: its own, or 9 for every trump. */
const followOf = (c: number, trump: number): number => (isTrump(c, trump) ? 9 : suitOf(c));
export const powerOf = (c: number, trump: number): number =>
  rankOf(c) === JACK ? 100 + suitOf(c) : suitOf(c) === trump ? 50 + rankOf(c) : rankOf(c);
/** `b` played after `a` takes the trick from it. */
export const beats = (b: number, a: number, trump: number): boolean => {
  const fa = followOf(a, trump);
  const fb = followOf(b, trump);
  return fa === fb ? powerOf(b, trump) > powerOf(a, trump) : fb === 9;
};

const sum = (cs: readonly number[]): number => cs.reduce((a, c) => a + pointsOf(c), 0);
const byOf = (seat: number): 'player' | 'ai' => (seat === 0 ? 'player' : 'ai');
const asc = (a: number, b: number): number => a - b;

export class SkatRules implements Rules<SkatState, SkatAction, SkatResult, SkatConfig> {
  readonly id = 'skat';
  readonly specVersion = 1;
  private cfg: SkatConfig | null = null;

  private get c(): SkatConfig {
    if (!this.cfg) throw new Error('skat: init first');
    return this.cfg;
  }

  init(config: SkatConfig, seed: number): SkatState {
    this.cfg = config;
    return this.newDeal({
      hands: [], skat: [], phase: 'bid', forehand: 0, turn: 0, bids: [], solo: -1, forced: false, trump: -1,
      trick: [], leader: 0, lastTrick: { cards: [], leader: -1, winner: -1 }, played: [], points: [0, 0], tricks: 0,
      deal: 1, scores: [0, 0, 0], last: { solo: -1, trump: -1, points: 0, won: false, schneider: false, value: 0 },
      over: false, rng: new Prng(seed).state,
    });
  }

  private newDeal(s: SkatState): SkatState {
    const r = new Prng(s.rng);
    const deck = r.shuffle(Array.from({ length: 32 }, (_, i) => i));
    const forehand = (s.deal - 1) % 3;
    return {
      ...s, hands: [0, 1, 2].map((i) => deck.slice(i * 10, i * 10 + 10).sort(asc)), skat: deck.slice(30).sort(asc),
      phase: 'bid', forehand, turn: forehand, bids: [-1, -1, -1], solo: -1, forced: false, trump: -1,
      trick: [], leader: forehand, lastTrick: { cards: [], leader: -1, winner: -1 }, played: [], points: [0, 0], tricks: 0,
      rng: r.state,
    };
  }

  actor(s: SkatState): number {
    return s.phase === 'score' ? 0 : s.turn;
  }

  legalCards(s: SkatState): number[] {
    if (s.over || s.phase !== 'play') return [];
    const hand = s.hands[s.turn]!;
    if (!s.trick.length) return [...hand];
    const led = followOf(s.trick[0]!, s.trump);
    const follow = hand.filter((c) => followOf(c, s.trump) === led);
    return follow.length ? follow : [...hand];
  }

  legalActions(s: SkatState): SkatAction[] {
    if (s.over) return [];
    const by = byOf(s.turn);
    if (s.phase === 'bid') {
      const top = Math.max(0, ...s.bids);
      return [0, 1, 2].filter((b) => b === 0 || b > top).map((bid) => ({ by, op: 'bid', bid }));
    }
    if (s.phase === 'trump') return [0, 1, 2, 3, GRAND].map((trump) => ({ by, op: 'trump', trump }));
    if (s.phase === 'discard') {
      const hand = s.hands[s.turn]!;
      const out: SkatAction[] = [];
      for (let i = 0; i < hand.length; i++) for (let j = i + 1; j < hand.length; j++) out.push({ by, op: 'discard', cards: [hand[i]!, hand[j]!] });
      return out;
    }
    if (s.phase === 'score') return [{ by: 'player', op: 'next' }];
    return this.legalCards(s).map((card) => ({ by, op: 'play', card }));
  }

  apply(s: SkatState, a: SkatAction): SkatState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true };
    if (a.by !== byOf(this.actor(s)) || !this.legalActions(s).some((l) => same(l, a))) throw new IllegalAction(this.id, a);
    switch (a.op) {
      case 'bid': return this.bid(s, a.bid);
      case 'trump': return { ...s, trump: a.trump, phase: 'discard' };
      case 'discard':
        return {
          ...s, hands: s.hands.map((h, i) => (i === s.solo ? h.filter((c) => !a.cards.includes(c)) : h)), skat: [...a.cards],
          points: [sum(a.cards), 0], phase: 'play', turn: s.forehand, leader: s.forehand,
        };
      case 'next':
        return s.deal >= this.c.deals ? { ...s, over: true } : this.newDeal({ ...s, deal: s.deal + 1 });
      case 'play': return this.play(s, a.card);
    }
  }

  private bid(s: SkatState, bid: number): SkatState {
    const bids = s.bids.map((b, i) => (i === s.turn ? bid : b));
    const next = (s.turn + 1) % 3;
    if (bid < 2 && bids[next] === -1) return { ...s, bids, turn: next };
    const top = Math.max(...bids);
    const solo = top === 0 ? s.forehand : bids.indexOf(top);
    return {
      ...s, bids, solo, forced: top === 0, turn: solo, trump: top === 2 ? GRAND : -1, phase: top === 2 ? 'discard' : 'trump',
      hands: s.hands.map((h, i) => (i === solo ? [...h, ...s.skat].sort(asc) : h)), skat: [],
    };
  }

  private play(s: SkatState, card: number): SkatState {
    const trick = [...s.trick, card];
    const n: SkatState = { ...s, trick, hands: s.hands.map((h, i) => (i === s.turn ? h.filter((c) => c !== card) : h)) };
    if (trick.length < 3) return { ...n, turn: (s.turn + 1) % 3 };
    const winner = (s.leader + best(trick, s.trump)) % 3;
    const side = winner === s.solo ? 0 : 1;
    const d: SkatState = {
      ...n, trick: [], played: [...s.played, ...trick], tricks: s.tricks + 1, leader: winner, turn: winner,
      points: s.points.map((p, i) => (i === side ? p + sum(trick) : p)),
      lastTrick: { cards: trick, leader: s.leader, winner },
    };
    if (d.tricks < 10) return d;
    const points = d.points[0]!;
    const won = points >= 61;
    const schneider = won ? points >= 90 : points <= 30;
    const base = this.c.base[s.trump]! * (schneider ? 2 : 1);
    const value = won ? base : s.forced ? -base : -2 * base;
    return {
      ...d, phase: 'score', scores: s.scores.map((v, i) => v + (i === s.solo ? value : 0)),
      last: { solo: s.solo, trump: s.trump, points, won, schneider, value },
    };
  }

  /** Hand strength for a trump (bidding and the choice of trump). */
  strength(hand: readonly number[], trump: number): number {
    let v = 0;
    for (let suit = 0; suit < 4; suit++) {
      const side = hand.filter((c) => suitOf(c) === suit && rankOf(c) !== JACK);
      if (suit === trump) {
        for (const c of side) v += rankOf(c) === ACE ? 9 : rankOf(c) === TEN ? 8 : 6;
        continue;
      }
      const ace = side.some((c) => rankOf(c) === ACE);
      const ten = side.some((c) => rankOf(c) === TEN);
      if (ace) v += trump === GRAND ? 12 : 8;
      if (ten) v += ace ? (trump === GRAND ? 9 : 6) : side.length > 1 ? 2 : 0;
      if (trump !== GRAND) v += side.length === 0 ? 5 : side.length === 1 ? 2 : 0;
      else if (ace && side.length >= 4) v += 5;
    }
    for (const c of hand) if (rankOf(c) === JACK) v += (trump === GRAND ? 13 : 8) + suitOf(c);
    return v;
  }

  private bestSuit(hand: readonly number[]): number {
    let t = 0;
    for (let i = 1; i < 4; i++) if (this.strength(hand, i) > this.strength(hand, t)) t = i;
    return t;
  }

  /** The bid of a level 5 NPC with this hand, without its rivals' bids (UI hint). */
  advice(hand: readonly number[]): { bid: number; suit: number } {
    const suit = this.bestSuit(hand);
    const bid = this.strength(hand, GRAND) >= this.c.bidGrand[4]! ? 2 : this.strength(hand, suit) >= this.c.bidSuit[4]! ? 1 : 0;
    return { bid, suit };
  }

  /** Cards the seat on turn has not seen yet (other hands, and the discard for the defenders). */
  private unseen(s: SkatState): number[] {
    const known = new Set([...s.hands[s.turn]!, ...s.played, ...s.trick, ...(s.turn === s.solo ? s.skat : [])]);
    return Array.from({ length: 32 }, (_, i) => i).filter((c) => !known.has(c));
  }

  /** No unseen card takes a trick from `c` (side suits also need enough cards left to be followed). */
  private holds(c: number, trump: number, unseen: readonly number[]): boolean {
    if (isTrump(c, trump)) return !unseen.some((u) => beats(u, c, trump));
    const suit = unseen.filter((u) => followOf(u, trump) === suitOf(c));
    if (suit.some((u) => rankOf(u) > rankOf(c))) return false;
    return suit.length >= 3 || !unseen.some((u) => isTrump(u, trump));
  }

  private cardValue(s: SkatState, c: number, level: number): number {
    const trump = s.trump;
    const pts = pointsOf(c);
    const power = powerOf(c, trump);
    const tr = isTrump(c, trump);
    const smart = level >= 3;
    const solo = s.turn === s.solo;
    const unseen = this.unseen(s);
    const hand = s.hands[s.turn]!;
    if (!s.trick.length) {
      if (!smart) return solo ? power : -pts;
      const holds = this.holds(c, trump, unseen);
      if (solo) {
        if (tr) {
          const outside = unseen.filter((u) => isTrump(u, trump)).length;
          if (outside === 0) return -40;
          if (holds) return 200 + power;
          return hand.filter((x) => isTrump(x, trump)).length >= outside ? 60 - pts * 4 + rankOf(c) : -30 - pts * 4;
        }
        return holds ? 100 + pts * 4 : -pts * 4;
      }
      if (tr) return -60 - pts;
      return holds ? 100 + pts * 4 : -pts * 4 + hand.filter((x) => !isTrump(x, trump) && suitOf(x) === suitOf(c)).length;
    }
    const w = best(s.trick, trump);
    const top = s.trick[w]!;
    const win = beats(c, top, trump);
    const cost = tr ? (rankOf(c) === JACK ? 14 + 2 * suitOf(c) : 8) : 0;
    const tp = sum(s.trick);
    if (!smart) return win ? 100 + tp * 2 - power : -pts * 2 - cost;
    const friend = !solo && (s.leader + w) % 3 !== s.solo;
    const lastSeat = s.trick.length === 2;
    if (friend) {
      const safe = lastSeat || this.holds(top, trump, unseen);
      return (safe ? 4 : -4) * pts - cost - (win ? 6 : 0) - rankOf(c);
    }
    if (win) return (tp + pts) * (lastSeat || this.holds(c, trump, unseen) ? 4 : 1) - cost - rankOf(c);
    return -(tp + pts) * (lastSeat || solo ? 4 : 2) - cost - rankOf(c);
  }

  /** The decision of the seat on turn. */
  choose(s: SkatState, level: number, ai: Prng): SkatAction {
    const by = byOf(s.turn);
    const hand = s.hands[s.turn]!;
    const err = ai.nextInt(100) < (this.c.aiErrorPct[level - 1] ?? 0);
    if (s.phase === 'bid') {
      const top = Math.max(0, ...s.bids);
      let bid = 0;
      if (this.strength(hand, this.bestSuit(hand)) >= this.c.bidSuit[level - 1]!) bid = 1;
      if (this.strength(hand, GRAND) >= this.c.bidGrand[level - 1]!) bid = 2;
      return { by, op: 'bid', bid: bid > top ? bid : 0 };
    }
    if (s.phase === 'trump') {
      return { by, op: 'trump', trump: this.strength(hand, GRAND) >= this.c.bidGrand[level - 1]! + 12 ? GRAND : this.bestSuit(hand) };
    }
    if (s.phase === 'discard') return { by, op: 'discard', cards: this.discard(hand, s.trump) };
    const legal = this.legalCards(s);
    if (err) return { by, op: 'play', card: legal[ai.nextInt(legal.length)]! };
    let card = legal[0]!;
    let bv = -Infinity;
    for (const c of legal) {
      const v = this.cardValue(s, c, level);
      if (v > bv) {
        card = c;
        bv = v;
      }
    }
    return { by, op: 'play', card };
  }

  /** Two cards away, one after the other: points and short suits first, never trumps or aces if it can. */
  private discard(hand: readonly number[], trump: number): number[] {
    const out: number[] = [];
    let rest = [...hand];
    for (let k = 0; k < 2; k++) {
      let pick = rest[0]!;
      let bv = -Infinity;
      for (const c of rest) {
        const n = rest.filter((x) => !isTrump(x, trump) && suitOf(x) === suitOf(c)).length;
        const ace = rest.some((x) => suitOf(x) === suitOf(c) && rankOf(x) === ACE);
        const v = isTrump(c, trump) ? -200 - powerOf(c, trump)
          : rankOf(c) === ACE ? -100
            : pointsOf(c) * 2 + (n <= 2 - k && !ace ? 15 : 0) - n * 2 - (ace && rankOf(c) === TEN ? 30 : 0);
        if (v > bv) {
          pick = c;
          bv = v;
        }
      }
      out.push(pick);
      rest = rest.filter((c) => c !== pick);
    }
    return out.sort(asc);
  }

  aiAction(s: SkatState, level: number, ai: Prng): SkatAction {
    if (s.over || this.actor(s) === 0) throw new IllegalAction(this.id, { by: 'ai' });
    return this.choose(s, level, ai);
  }

  result(s: SkatState): SkatResult | null {
    if (!s.over) return null;
    const d = s.scores[0]! - Math.max(s.scores[1]!, s.scores[2]!);
    const m = this.c.starMargins;
    return {
      winner: d > 0 ? 'player' : d === 0 ? 'draw' : 'ai',
      stars: d <= 0 ? 0 : d >= m[0]! ? 3 : d >= m[1]! ? 2 : 1,
      score: Math.max(0, s.scores[0]!), scores: [...s.scores],
    };
  }
}

/** Index of the winning card of a (partial) trick. */
export function best(trick: readonly number[], trump: number): number {
  let w = 0;
  for (let i = 1; i < trick.length; i++) if (beats(trick[i]!, trick[w]!, trump)) w = i;
  return w;
}

function same(x: SkatAction, y: SkatAction): boolean {
  if (x.by !== y.by || !('op' in x) || !('op' in y) || x.op !== y.op) return false;
  if (x.op === 'bid' && y.op === 'bid') return x.bid === y.bid;
  if (x.op === 'trump' && y.op === 'trump') return x.trump === y.trump;
  if (x.op === 'discard' && y.op === 'discard') return y.cards.length === 2 && x.cards[0] === y.cards[0] && x.cards[1] === y.cards[1];
  if (x.op === 'play' && y.op === 'play') return x.card === y.card;
  return true;
}
