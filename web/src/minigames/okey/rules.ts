import { Prng } from '../../rules/prng';
import type { TuningMinigamesOkey } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/okey.md, version 1: Okey, 106 tiles, the player against three NPCs. */
export interface OkeyConfig {
  aiErrorPct: number[];
  aiPlan: number[];
  takeGain: number;
  level: number;
}

export interface OkeyState {
  racks: number[][];
  stock: number[];
  piles: number[][];
  indicator: number;
  okey: number;
  turn: number;
  phase: 'draw' | 'discard';
  over: boolean;
  winner: number;
  how: string;
  rng: number;
}

type By = 'player' | 'ai';
export type OkeyAction =
  | { by: By; op: 'draw' | 'take' }
  | { by: By; op: 'discard' | 'finish'; tile: number }
  | { by: 'timeout' };

export interface OkeyResult extends RulesResult {
  seat: number;
  how: string;
  cover: number;
}

export function okeyConfig(t: TuningMinigamesOkey, level: number): OkeyConfig {
  return { aiErrorPct: [...t.aiErrorPct], aiPlan: [...t.aiPlan], takeGain: t.takeGain, level };
}

export const SEATS = 4;
/** Tiles 0–103 are kind t mod 52 (two copies each), 104 and 105 the false jokers (kind 52). */
export const FAKE = 52;
export const kindOf = (t: number): number => (t < 104 ? t % 52 : FAKE);
/** Colour 0–3 (red, blue, black, yellow) and number 1–13 of a kind 0–51. */
export const colorOf = (k: number): number => Math.floor(k / 13);
export const numberOf = (k: number): number => (k % 13) + 1;
/** The okey kind for an indicator tile: the same colour, number + 1, 13 → 1. */
export const okeyOf = (indicator: number): number => {
  const k = kindOf(indicator);
  return colorOf(k) * 13 + (k % 13 + 1) % 13;
};
export const isWild = (t: number, okey: number): boolean => kindOf(t) === okey;
/** The kind a tile counts as: a false joker is the okey kind, an okey tile is wild (−1). */
export const effKind = (t: number, okey: number): number => {
  const k = kindOf(t);
  if (k === FAKE) return okey;
  return k === okey ? -1 : k;
};

/** Kind counts (52) and the number of wild tiles of a set of tiles. */
export function counts(tiles: readonly number[], okey: number): { cnt: number[]; w: number } {
  const cnt = new Array<number>(52).fill(0);
  let w = 0;
  for (const t of tiles) {
    const e = effKind(t, okey);
    if (e < 0) w++;
    else cnt[e]!++;
  }
  return { cnt, w };
}

/** Most tiles that fit into runs and groups at once (exact search, see the spec). */
export function cover(tiles: readonly number[], okey: number): number {
  const { cnt, w } = counts(tiles, okey);
  return search(cnt, w, tiles.length);
}

function search(cnt: number[], w: number, left: number): number {
  let k = 0;
  while (k < 52 && cnt[k] === 0) k++;
  if (k === 52) return 0;
  let best = 0;
  const take = (size: number, used: number): boolean => {
    const v = size + search(cnt, w - used, left - size);
    if (v > best) best = v;
    return best === left;
  };
  const c = colorOf(k), n = k % 13;
  cnt[k]!--;
  let done = false;
  // Groups: k with other colours of the same number (each colour once) and wilds, 3–4 tiles.
  const others: number[] = [];
  for (let o = c + 1; o < 4; o++) if (cnt[o * 13 + n]! > 0) others.push(o * 13 + n);
  for (let mask = 0; mask < 1 << others.length && !done; mask++) {
    const used = others.filter((_, i) => mask & (1 << i));
    for (let u = 0; u <= Math.min(w, 3 - used.length) && !done; u++) {
      const size = 1 + used.length + u;
      if (size < 3) continue;
      for (const x of used) cnt[x]!--;
      done = take(size, u);
      for (const x of used) cnt[x]!++;
    }
  }
  // Runs of colour c through k: p wilds below k, then upwards real tiles or wilds, no 13 → 1.
  const ext = (pos: number, len: number, used: number): void => {
    if (done) return;
    if (len >= 3 && take(len, used)) {
      done = true;
      return;
    }
    if (pos > 12) return;
    const kk = c * 13 + pos;
    if (cnt[kk]! > 0) {
      cnt[kk]!--;
      ext(pos + 1, len + 1, used);
      cnt[kk]!++;
    }
    if (used < w) ext(pos + 1, len + 1, used + 1);
  };
  for (let p = 0; p <= Math.min(w, n) && !done; p++) ext(n + 1, p + 1, p);
  cnt[k]!++;
  if (done) return best;
  // Or k stays outside every meld.
  cnt[k]!--;
  const v = search(cnt, w, left - 1);
  cnt[k]!++;
  return Math.max(best, v);
}

/** Seven pairs: equal kinds, a wild pairs with anything. */
export function pairs(tiles: readonly number[], okey: number): boolean {
  if (tiles.length !== 14) return false;
  const { cnt, w } = counts(tiles, okey);
  const singles = cnt.filter((x) => x === 1).length;
  return singles <= w && (w - singles) % 2 === 0;
}

/** How 14 tiles win: "set" (all in melds), "pairs", or "" (they do not). */
export function wins(tiles: readonly number[], okey: number): string {
  if (tiles.length !== 14) return '';
  if (cover(tiles, okey) === 14) return 'set';
  return pairs(tiles, okey) ? 'pairs' : '';
}

/** Neighbour links: for each kind held, the held kinds of its colour at ±1, ±2 and of its number. */
export function links(tiles: readonly number[], okey: number): number {
  const { cnt } = counts(tiles, okey);
  let sum = 0;
  for (let k = 0; k < 52; k++) {
    if (!cnt[k]) continue;
    const c = colorOf(k), n = k % 13;
    for (const d of [-2, -1, 1, 2]) if (n + d >= 0 && n + d <= 12 && cnt[c * 13 + n + d]) sum++;
    for (let o = 0; o < 4; o++) if (o !== c && cnt[o * 13 + n]) sum++;
  }
  return sum;
}

/** The NPC's value of a rack: 64 per wild, links, and with `plan` 16 per tile in melds. */
export function rackValue(tiles: readonly number[], okey: number, plan: boolean): number {
  const w = tiles.filter((t) => isWild(t, okey)).length;
  return 64 * w + links(tiles, okey) + (plan ? 16 * cover(tiles, okey) : 0);
}

const byOf = (seat: number): By => (seat === 0 ? 'player' : 'ai');
const without = (tiles: readonly number[], t: number): number[] => tiles.filter((x) => x !== t);

export class OkeyRules implements Rules<OkeyState, OkeyAction, OkeyResult, OkeyConfig> {
  readonly id = 'okey';
  readonly specVersion = 1;
  private cfg: OkeyConfig | null = null;

  private get c(): OkeyConfig {
    if (!this.cfg) throw new Error('okey: init first');
    return this.cfg;
  }

  init(config: OkeyConfig, seed: number): OkeyState {
    this.cfg = config;
    const r = new Prng(seed);
    const deck = r.shuffle(Array.from({ length: 106 }, (_, i) => i));
    const starter = r.nextInt(SEATS);
    let at = deck.length - 1;
    while (kindOf(deck[at]!) === FAKE) at--;
    const indicator = deck[at]!;
    deck.splice(at, 1);
    const racks: number[][] = Array.from({ length: SEATS }, () => []);
    for (let k = 0; k < 57; k++) racks[(starter + k) % SEATS]!.push(deck[k]!);
    racks.forEach((rk) => rk.sort((a, b) => a - b));
    return {
      racks, stock: deck.slice(57), piles: Array.from({ length: SEATS }, () => []), indicator,
      okey: okeyOf(indicator), turn: starter, phase: 'discard', over: false, winner: -1, how: '', rng: r.state,
    };
  }

  /** The seat whose discards the seat to move may take: the previous one. */
  left(s: OkeyState): number {
    return (s.turn + SEATS - 1) % SEATS;
  }

  legalActions(s: OkeyState): OkeyAction[] {
    if (s.over) return [];
    const by = byOf(s.turn);
    if (s.phase === 'draw') {
      return s.piles[this.left(s)]!.length ? [{ by, op: 'draw' }, { by, op: 'take' }] : [{ by, op: 'draw' }];
    }
    const rack = s.racks[s.turn]!;
    return [
      ...rack.filter((t) => wins(without(rack, t), s.okey) !== '').map((tile) => ({ by, op: 'finish' as const, tile })),
      ...rack.map((tile) => ({ by, op: 'discard' as const, tile })),
    ];
  }

  apply(s: OkeyState, a: OkeyAction): OkeyState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true, how: 'timeout' };
    if (a.by !== byOf(s.turn)) throw new IllegalAction(this.id, a);
    const racks = s.racks.map((rk) => [...rk]);
    const piles = s.piles.map((p) => [...p]);
    const rack = racks[s.turn]!;
    if (!('tile' in a)) {
      if (s.phase !== 'draw') throw new IllegalAction(this.id, a);
      let stock = s.stock;
      if (a.op === 'draw') {
        rack.push(stock[0]!);
        stock = stock.slice(1);
      } else {
        const pile = piles[this.left(s)]!;
        if (!pile.length) throw new IllegalAction(this.id, a);
        rack.push(pile.pop()!);
      }
      rack.sort((x, y) => x - y);
      return { ...s, racks, piles, stock, phase: 'discard' };
    }
    if (s.phase !== 'discard' || !rack.includes(a.tile)) throw new IllegalAction(this.id, a);
    const rest = without(rack, a.tile);
    racks[s.turn] = rest;
    piles[s.turn]!.push(a.tile);
    if (a.op === 'finish') {
      const how = wins(rest, s.okey);
      if (!how) throw new IllegalAction(this.id, a);
      return { ...s, racks, piles, over: true, winner: s.turn, how };
    }
    if (!s.stock.length) return { ...s, racks, piles, over: true, how: 'stock' };
    return { ...s, racks, piles, turn: (s.turn + 1) % SEATS, phase: 'draw' };
  }

  aiAction(s: OkeyState, level: number, ai: Prng): OkeyAction {
    if (s.over) throw new IllegalAction(this.id, { by: 'ai' });
    const c = this.c;
    const legal = this.legalActions(s);
    const lv = Math.min(Math.max(level, 1), 5);
    if (ai.nextInt(100) < (c.aiErrorPct[lv - 1] ?? 0)) return legal[ai.nextInt(legal.length)]!;
    const plan = (c.aiPlan[lv - 1] ?? 0) === 1;
    const by = byOf(s.turn);
    const rack = s.racks[s.turn]!;
    if (s.phase === 'draw') {
      const pile = s.piles[this.left(s)]!;
      if (!pile.length) return { by, op: 'draw' };
      const d = pile[pile.length - 1]!;
      const more = [...rack, d];
      if (more.some((x) => wins(without(more, x), s.okey) !== '')) return { by, op: 'take' };
      const base = rackValue(rack, s.okey, plan);
      let best = -1;
      for (const x of rack) best = Math.max(best, rackValue(without(more, x), s.okey, plan));
      return best - base >= c.takeGain ? { by, op: 'take' } : { by, op: 'draw' };
    }
    const fin = legal.find((l) => 'op' in l && l.op === 'finish');
    if (fin) return fin;
    let pick = rack[0]!, best = -1;
    for (const x of rack) {
      const v = rackValue(without(rack, x), s.okey, plan);
      if (v > best) {
        best = v;
        pick = x;
      }
    }
    return { by, op: 'discard', tile: pick };
  }

  result(s: OkeyState): OkeyResult | null {
    if (!s.over) return null;
    const covers = s.racks.map((rk) => cover(rk, s.okey));
    const mine = covers[0]!;
    const npc = Math.max(covers[1]!, covers[2]!, covers[3]!);
    let winner: 'player' | 'ai' | 'draw';
    let stars: number;
    if (s.how === 'timeout') {
      winner = mine > npc ? 'player' : 'ai';
      stars = mine > npc ? 1 : 0;
    } else if (s.how === 'stock') {
      winner = 'draw';
      stars = mine >= npc ? 2 : 1;
    } else if (s.winner === 0) {
      winner = 'player';
      stars = 3;
    } else {
      winner = 'ai';
      stars = 0;
    }
    return { winner, stars, score: stars * 100, seat: s.winner, how: s.how, cover: mine };
  }
}
