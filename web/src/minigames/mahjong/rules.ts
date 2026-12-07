import { Prng } from '../../rules/prng';
import type { TuningMinigamesMahjong } from '../../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../rules';

/** specs/minigames/mahjong.md, version 1: simplified Hong Kong mahjong, 136 tiles, the player against three NPCs. */
export interface MahjongConfig {
  aiErrorPct: number[];
  claimGain: number;
  bigFan: number;
}

export type MeldType = 'chow' | 'pung' | 'kong' | 'ckong';
export interface Meld {
  type: MeldType;
  tiles: number[];
}

export interface MahjongState {
  hands: number[][];
  melds: Meld[][];
  wall: number[];
  discards: number[][];
  dealer: number;
  turn: number;
  phase: 'discard' | 'claim';
  fresh: boolean;
  last: number;
  from: number;
  asked: number[];
  over: boolean;
  winner: number;
  how: string;
  fan: number;
  rng: number;
}

type By = 'player' | 'ai';
export type MahjongAction =
  | { by: By; op: 'win' | 'pung' | 'pass' }
  | { by: By; op: 'kong'; tile?: number }
  | { by: By; op: 'discard'; tile: number }
  | { by: By; op: 'chow'; low: number }
  | { by: 'timeout' };

export interface MahjongResult extends RulesResult {
  seat: number;
  how: string;
  fan: number;
  shape: number;
}

export function mahjongConfig(t: TuningMinigamesMahjong): MahjongConfig {
  return { aiErrorPct: [...t.aiErrorPct], claimGain: t.claimGain, bigFan: t.bigFan };
}

export const SEATS = 4;
export const KINDS = 34;
export const kindOf = (t: number): number => Math.floor(t / 4);
/** Suit 0–2 (dots, bamboo, characters) of a kind below 27, −1 for honours. */
export const suitOf = (k: number): number => (k < 27 ? Math.floor(k / 9) : -1);
/** Number 1–9 of a suited kind. */
export const numberOf = (k: number): number => (k % 9) + 1;
export const EAST = 27;
export const DRAGONS = [31, 32, 33] as const;

export function counts(tiles: readonly number[]): number[] {
  const cnt = new Array<number>(KINDS).fill(0);
  for (const t of tiles) cnt[kindOf(t)]!++;
  return cnt;
}

/** Most tiles that fit into pungs, chows and at most one pair at once (exact search). */
export function shape(tiles: readonly number[]): number {
  return shapeSearch(counts(tiles), false);
}

function shapeSearch(cnt: number[], pair: boolean): number {
  let k = 0;
  while (k < KINDS && cnt[k] === 0) k++;
  if (k === KINDS) return 0;
  let best = 0;
  if (cnt[k]! >= 3) {
    cnt[k]! -= 3;
    best = Math.max(best, 3 + shapeSearch(cnt, pair));
    cnt[k]! += 3;
  }
  if (k < 27 && k % 9 <= 6 && cnt[k + 1]! > 0 && cnt[k + 2]! > 0) {
    cnt[k]!--;
    cnt[k + 1]!--;
    cnt[k + 2]!--;
    best = Math.max(best, 3 + shapeSearch(cnt, pair));
    cnt[k]!++;
    cnt[k + 1]!++;
    cnt[k + 2]!++;
  }
  if (!pair && cnt[k]! >= 2) {
    cnt[k]! -= 2;
    best = Math.max(best, 2 + shapeSearch(cnt, true));
    cnt[k]! += 2;
  }
  cnt[k]!--;
  best = Math.max(best, shapeSearch(cnt, pair));
  cnt[k]!++;
  return best;
}

function sevenPairs(h: readonly number[], m: number): boolean {
  if (m !== 0 || h.length !== 14) return false;
  const cnt = counts(h);
  return cnt.filter((x) => x === 2).length === 7;
}

/** True when concealed tiles h with m melds make four sets and a pair, or seven pairs. */
export function wins(h: readonly number[], m: number): boolean {
  if (h.length !== 3 * (4 - m) + 2) return false;
  return shape(h) === h.length || sevenPairs(h, m);
}

/** Fan of a winning hand (see the spec table). */
export function fanOf(h: readonly number[], melds: readonly Meld[], seat: number, dealer: number, self: boolean): number {
  const all = [...h, ...melds.flatMap((x) => x.tiles)];
  const cnt = counts(all);
  let fan = 1;
  if (self) fan++;
  if (melds.every((x) => x.type === 'ckong')) fan++;
  const seven = sevenPairs(h, melds.length);
  if (seven) {
    fan += 4;
  } else {
    const hc = counts(h);
    const allPungs = melds.every((x) => x.type !== 'chow') &&
      hc.every((x) => x === 0 || x === 2 || x === 3) && hc.filter((x) => x === 2).length === 1;
    if (allPungs) fan += 3;
  }
  const suits = new Set<number>();
  let honours = false;
  for (let k = 0; k < KINDS; k++) {
    if (!cnt[k]) continue;
    if (k >= 27) honours = true;
    else suits.add(suitOf(k));
  }
  if (suits.size === 1) fan += honours ? 3 : 6;
  if (!seven) {
    const seatWind = EAST + ((seat - dealer + SEATS) % SEATS);
    for (const k of DRAGONS) if (cnt[k]! >= 3) fan++;
    if (cnt[seatWind]! >= 3) fan++;
    if (cnt[EAST]! >= 3) fan++;
  }
  return fan;
}

/** Neighbour links: suited kinds at ±1, ±2 of the same suit, +2 for each kind held twice or more. */
export function links(h: readonly number[]): number {
  const cnt = counts(h);
  let sum = 0;
  for (let k = 0; k < KINDS; k++) {
    if (!cnt[k]) continue;
    if (k < 27) {
      const n = k % 9;
      for (const d of [-2, -1, 1, 2]) if (n + d >= 0 && n + d <= 8 && cnt[k + d]) sum++;
    }
    if (cnt[k]! >= 2) sum += 2;
  }
  return sum;
}

/** The NPC's value of a hand: 16 per tile in sets (melds count 3) plus links. */
export function handValue(h: readonly number[], m: number): number {
  return 16 * (shape(h) + 3 * m) + links(h);
}

const byOf = (seat: number): By => (seat === 0 ? 'player' : 'ai');
const without = (tiles: readonly number[], t: number): number[] => {
  const i = tiles.indexOf(t);
  return i < 0 ? [...tiles] : [...tiles.slice(0, i), ...tiles.slice(i + 1)];
};
const sorted = (tiles: number[]): number[] => tiles.sort((a, b) => a - b);
/** The n lowest tiles of kind k in hand h (h sorted ascending). */
const lowestOf = (h: readonly number[], k: number, n: number): number[] => h.filter((t) => kindOf(t) === k).slice(0, n);

/** Claim options of seat s on discard d (kind k) from seat `from`, in legal order. */
interface Options {
  win: boolean;
  kong: boolean;
  pung: boolean;
  chows: number[];
}

export class MahjongRules implements Rules<MahjongState, MahjongAction, MahjongResult, MahjongConfig> {
  readonly id = 'mahjong';
  readonly specVersion = 1;
  private cfg: MahjongConfig | null = null;

  private get c(): MahjongConfig {
    if (!this.cfg) throw new Error('mahjong: init first');
    return this.cfg;
  }

  init(config: MahjongConfig, seed: number): MahjongState {
    this.cfg = config;
    const r = new Prng(seed);
    const deck = r.shuffle(Array.from({ length: 136 }, (_, i) => i));
    const dealer = r.nextInt(SEATS);
    const hands: number[][] = Array.from({ length: SEATS }, () => []);
    for (let j = 0; j < 53; j++) hands[(dealer + j) % SEATS]!.push(deck[j]!);
    hands.forEach(sorted);
    return {
      hands, melds: Array.from({ length: SEATS }, () => []), wall: deck.slice(53),
      discards: Array.from({ length: SEATS }, () => []), dealer, turn: dealer, phase: 'discard', fresh: true,
      last: -1, from: -1, asked: [], over: false, winner: -1, how: '', fan: 0, rng: r.state,
    };
  }

  /** The seat that decides now: `turn` while discarding, `asked[0]` while claiming. */
  actor(s: MahjongState): number {
    return s.phase === 'claim' ? s.asked[0]! : s.turn;
  }

  /** Seat wind of seat s (0 east … 3 north). */
  wind(s: MahjongState, seat: number): number {
    return (seat - s.dealer + SEATS) % SEATS;
  }

  options(s: MahjongState, seat: number, d: number, from: number): Options {
    const h = s.hands[seat]!;
    const k = kindOf(d);
    const n = h.filter((t) => kindOf(t) === k).length;
    const wallLeft = s.wall.length > 0;
    const o: Options = { win: wins(sorted([...h, d]), s.melds[seat]!.length), kong: false, pung: false, chows: [] };
    if (!wallLeft) return o;
    o.kong = n >= 3;
    o.pung = n >= 2;
    if (seat === (from + 1) % SEATS && k < 27) {
      const cnt = counts(h);
      for (let low = k - 2; low <= k; low++) {
        if (low < 0 || suitOf(low) !== suitOf(k) || low % 9 > 6) continue;
        let ok = true;
        for (let x = low; x < low + 3; x++) if (x !== k && !cnt[x]) ok = false;
        if (ok) o.chows.push(low);
      }
    }
    return o;
  }

  private tier(o: Options): number {
    return o.win ? 3 : o.kong || o.pung ? 2 : o.chows.length ? 1 : 0;
  }

  /** Kong tiles of the seat to move: the lowest tile of a kind held four times, or of a kind with an exposed pung. */
  private kongTiles(s: MahjongState): number[] {
    if (!s.wall.length) return [];
    const h = s.hands[s.turn]!;
    const cnt = counts(h);
    const out: number[] = [];
    for (let k = 0; k < KINDS; k++) {
      const pung = s.melds[s.turn]!.some((m) => m.type === 'pung' && kindOf(m.tiles[0]!) === k);
      if (cnt[k] === 4 || (pung && cnt[k]! >= 1)) out.push(lowestOf(h, k, 1)[0]!);
    }
    return out.sort((a, b) => a - b);
  }

  legalActions(s: MahjongState): MahjongAction[] {
    if (s.over) return [];
    if (s.phase === 'discard') {
      const by = byOf(s.turn);
      const h = s.hands[s.turn]!;
      const out: MahjongAction[] = [];
      if (s.fresh && wins(h, s.melds[s.turn]!.length)) out.push({ by, op: 'win' });
      for (const tile of this.kongTiles(s)) out.push({ by, op: 'kong', tile });
      for (const tile of h) out.push({ by, op: 'discard', tile });
      return out;
    }
    const seat = s.asked[0]!;
    const by = byOf(seat);
    const o = this.options(s, seat, s.last, s.from);
    const out: MahjongAction[] = [];
    if (o.win) out.push({ by, op: 'win' });
    if (o.kong) out.push({ by, op: 'kong' });
    if (o.pung) out.push({ by, op: 'pung' });
    for (const low of o.chows) out.push({ by, op: 'chow', low });
    out.push({ by, op: 'pass' });
    return out;
  }

  /** Draw for the seat after `from`, or end the game when the wall is empty. */
  private drawNext(s: MahjongState): MahjongState {
    if (!s.wall.length) return { ...s, over: true, how: 'wall', asked: [] };
    const turn = (s.from + 1) % SEATS;
    const hands = s.hands.map((h) => [...h]);
    hands[turn] = sorted([...hands[turn]!, s.wall[0]!]);
    return { ...s, hands, wall: s.wall.slice(1), turn, phase: 'discard', fresh: true, last: -1, from: -1, asked: [] };
  }

  private same(a: MahjongAction, b: MahjongAction): boolean {
    const f = (x: MahjongAction): string => {
      const o = x as { by: string; op?: string; tile?: number; low?: number };
      return `${o.by}/${o.op}/${o.tile ?? ''}/${o.low ?? ''}`;
    };
    return f(a) === f(b);
  }

  apply(s: MahjongState, a: MahjongAction): MahjongState {
    if (s.over) throw new IllegalAction(this.id, a);
    if (a.by === 'timeout') return { ...s, over: true, how: 'timeout' };
    if (!this.legalActions(s).some((l) => this.same(l, a))) throw new IllegalAction(this.id, a);
    const op = (a as { op: string }).op;
    const hands = s.hands.map((h) => [...h]);
    const melds = s.melds.map((m) => m.map((x) => ({ type: x.type, tiles: [...x.tiles] })));
    const discards = s.discards.map((p) => [...p]);
    if (s.phase === 'discard') {
      const seat = s.turn;
      const h = hands[seat]!;
      if (op === 'win') {
        return { ...s, over: true, winner: seat, how: 'self', fan: fanOf(h, melds[seat]!, seat, s.dealer, true) };
      }
      const tile = (a as { tile: number }).tile;
      if (op === 'kong') {
        const k = kindOf(tile);
        const pung = melds[seat]!.find((m) => m.type === 'pung' && kindOf(m.tiles[0]!) === k);
        if (pung) {
          pung.type = 'kong';
          pung.tiles = sorted([...pung.tiles, tile]);
          hands[seat] = without(h, tile);
        } else {
          const four = h.filter((t) => kindOf(t) === k);
          melds[seat]!.push({ type: 'ckong', tiles: four });
          hands[seat] = h.filter((t) => kindOf(t) !== k);
        }
        hands[seat] = sorted([...hands[seat]!, s.wall[0]!]);
        return { ...s, hands, melds, wall: s.wall.slice(1), fresh: true };
      }
      hands[seat] = without(h, tile);
      discards[seat]!.push(tile);
      const n: MahjongState = { ...s, hands, discards, last: tile, from: seat, fresh: false, phase: 'claim', asked: [] };
      const ask: Array<[number, number, number]> = [];
      for (let dist = 1; dist < SEATS; dist++) {
        const p = (seat + dist) % SEATS;
        const tier = this.tier(this.options(n, p, tile, seat));
        if (tier > 0) ask.push([tier, dist, p]);
      }
      ask.sort((x, y) => y[0] - x[0] || x[1] - y[1]);
      n.asked = ask.map((x) => x[2]);
      return n.asked.length ? n : this.drawNext(n);
    }
    // Claim phase.
    const seat = s.asked[0]!;
    const d = s.last;
    const k = kindOf(d);
    const h = hands[seat]!;
    if (op === 'pass') {
      const n = { ...s, asked: s.asked.slice(1) };
      return n.asked.length ? n : this.drawNext(n);
    }
    if (op === 'win') {
      const full = sorted([...h, d]);
      hands[seat] = full;
      return { ...s, hands, asked: [], over: true, winner: seat, how: 'discard', fan: fanOf(full, melds[seat]!, seat, s.dealer, false) };
    }
    discards[s.from]!.pop();
    let used: number[];
    let type: MeldType;
    if (op === 'kong') {
      used = lowestOf(h, k, 3);
      type = 'kong';
    } else if (op === 'pung') {
      used = lowestOf(h, k, 2);
      type = 'pung';
    } else {
      const low = (a as { low: number }).low;
      used = [];
      for (let x = low; x < low + 3; x++) if (x !== k) used.push(lowestOf(h, x, 1)[0]!);
      type = 'chow';
    }
    let rest = h;
    for (const t of used) rest = without(rest, t);
    melds[seat]!.push({ type, tiles: sorted([...used, d]) });
    let wall = s.wall;
    let fresh = false;
    if (type === 'kong') {
      rest = sorted([...rest, wall[0]!]);
      wall = wall.slice(1);
      fresh = true;
    }
    hands[seat] = rest;
    return { ...s, hands, melds, discards, wall, turn: seat, phase: 'discard', fresh, last: -1, from: -1, asked: [] };
  }

  aiAction(s: MahjongState, level: number, ai: Prng): MahjongAction {
    if (s.over) throw new IllegalAction(this.id, { by: 'ai' });
    const c = this.c;
    const legal = this.legalActions(s);
    const lv = Math.min(Math.max(level, 1), 5);
    if (ai.nextInt(100) < (c.aiErrorPct[lv - 1] ?? 0)) return legal[ai.nextInt(legal.length)]!;
    const op = (x: MahjongAction): string => (x as { op: string }).op;
    const win = legal.find((x) => op(x) === 'win');
    if (win) return win;
    const seat = this.actor(s);
    const h = s.hands[seat]!;
    const m = s.melds[seat]!.length;
    const bestDiscard = (hand: number[], mm: number): number => {
      let best = -1;
      for (const x of hand) best = Math.max(best, handValue(without(hand, x), mm));
      return best;
    };
    if (s.phase === 'discard') {
      const kong = legal.find((x) => op(x) === 'kong');
      if (kong) return kong;
      let pick = h[0]!, best = -1;
      for (const x of h) {
        const v = handValue(without(h, x), m);
        if (v > best) {
          best = v;
          pick = x;
        }
      }
      return { by: byOf(seat), op: 'discard', tile: pick };
    }
    const k = kindOf(s.last);
    const base = handValue(h, m);
    let choice: MahjongAction | null = null, gain = -1;
    for (const x of legal) {
      let v: number;
      if (op(x) === 'pass') continue;
      if (op(x) === 'kong') {
        v = handValue(h.filter((t) => kindOf(t) !== k), m + 1);
      } else if (op(x) === 'pung') {
        let rest = h;
        for (const t of lowestOf(h, k, 2)) rest = without(rest, t);
        v = bestDiscard(rest, m + 1);
      } else {
        const low = (x as { low: number }).low;
        let rest = h;
        for (let y = low; y < low + 3; y++) if (y !== k) rest = without(rest, lowestOf(h, y, 1)[0]!);
        v = bestDiscard(rest, m + 1);
      }
      if (v > gain) {
        gain = v;
        choice = x;
      }
    }
    if (choice && gain - base >= c.claimGain) return choice;
    return { by: byOf(seat), op: 'pass' };
  }

  result(s: MahjongState): MahjongResult | null {
    if (!s.over) return null;
    const shapes = s.hands.map((h, i) => shape(h) + 3 * s.melds[i]!.length);
    const mine = shapes[0]!;
    const npc = Math.max(shapes[1]!, shapes[2]!, shapes[3]!);
    let winner: 'player' | 'ai' | 'draw';
    let stars: number;
    if (s.how === 'timeout') {
      winner = mine > npc ? 'player' : 'ai';
      stars = mine > npc ? 1 : 0;
    } else if (s.how === 'wall') {
      winner = 'draw';
      stars = mine >= npc ? 1 : 0;
    } else if (s.winner === 0) {
      winner = 'player';
      stars = s.fan >= this.c.bigFan ? 3 : 2;
    } else {
      winner = 'ai';
      stars = 0;
    }
    const score = stars * 100 + (s.winner === 0 && (s.how === 'self' || s.how === 'discard') ? s.fan * 10 : 0);
    return { winner, stars, score, seat: s.winner, how: s.how, fan: s.fan, shape: mine };
  }
}
