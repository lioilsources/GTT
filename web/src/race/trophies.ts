// Race trophies (specs/racecups.md v1): the pure summary over the race parts of every city save
// (P0, vectors/racecups.json), the new-trophy lines of the results and the podium photo cards.
import type { SaveRace } from '../gen/schema';

/** One city of the summary input: its track ids (races.yaml order) and its save part. */
export interface CupsCity {
  city: string;
  tracks: readonly string[];
  race?: Partial<SaveRace> | null;
}

export interface CupsCityRow {
  city: string;
  /** Cup per track in order: 0 none, 1 gold, 2 silver, 3 bronze. */
  cups: number[];
  master: boolean;
  finishes: number;
}

export interface CupsSummary {
  starts: number;
  finishes: number;
  wins: number;
  podiums: number;
  fastest: number;
  held: number;
  takedowns: number;
  clean: number;
  pts: number;
  gold: number;
  silver: number;
  bronze: number;
  tracks: number;
  masters: number;
  tour: { done: number; of: number; got: boolean };
  cities: CupsCityRow[];
  got: string[];
}

const COUNTERS = ['starts', 'finishes', 'wins', 'podiums', 'fastest', 'held', 'takedowns', 'clean', 'pts'] as const;

const count = (v: unknown): number => (typeof v === 'number' && Number.isInteger(v) && v > 0 ? v : 0);

/** The summary query (spec "summary"). */
export function cupsSummary(owned: readonly string[], cities: readonly CupsCity[]): CupsSummary {
  const sum = { starts: 0, finishes: 0, wins: 0, podiums: 0, fastest: 0, held: 0, takedowns: 0, clean: 0, pts: 0 };
  let gold = 0, silver = 0, bronze = 0, tracks = 0, masters = 0;
  const rows: CupsCityRow[] = [];
  const seen = new Set<string>();
  const cupKeys: string[] = [], masterKeys: string[] = [];
  const ownedSet = new Set(owned);
  let tourOf = 0, tourDone = 0;
  for (const c of cities) {
    if (seen.has(c.city)) continue;
    seen.add(c.city);
    const r = c.race ?? {};
    for (const k of COUNTERS) sum[k] += count(r[k]);
    if (c.tracks.length === 0) continue;
    const cupMap = (r.cups && typeof r.cups === 'object' ? r.cups : {}) as Record<string, unknown>;
    const cups = c.tracks.map((t) => {
      const v = Object.prototype.hasOwnProperty.call(cupMap, t) ? cupMap[t] : 0;
      return typeof v === 'number' && Number.isInteger(v) && v >= 1 && v <= 3 ? v : 0;
    });
    c.tracks.forEach((t, i) => {
      const v = cups[i]!;
      if (v === 1) gold++;
      else if (v === 2) silver++;
      else if (v === 3) bronze++;
      if (v > 0) cupKeys.push(`cup:${t}:${v}`);
    });
    tracks += c.tracks.length;
    const master = cups.every((v) => v === 1);
    if (master) {
      masters++;
      masterKeys.push(`master:${c.city}`);
    }
    const finishes = count(r.finishes);
    if (ownedSet.has(c.city)) {
      tourOf++;
      if (finishes > 0) tourDone++;
    }
    rows.push({ city: c.city, cups, master, finishes });
  }
  const tourGot = tourOf > 0 && tourDone === tourOf;
  const got = [...cupKeys, ...masterKeys];
  if (tourGot) got.push('tour');
  if (sum.fastest > 0) got.push('fastest');
  if (sum.held > 0) got.push('holder');
  if (sum.takedowns > 0) got.push('demolition');
  if (sum.clean > 0) got.push('clean');
  return { ...sum, gold, silver, bronze, tracks, masters, tour: { done: tourDone, of: tourOf, got: tourGot }, cities: rows, got };
}

/** vectors/racecups.json replay: one answer per step. */
export function racecupsReplay(c: { steps: Array<{ action: Record<string, unknown> }> }): Array<Record<string, unknown>> {
  return c.steps.map(({ action }) => {
    if (action['op'] !== 'summary') throw new Error(`racecups: unknown op ${String(action['op'])}`);
    return cupsSummary(action['owned'] as string[], action['cities'] as CupsCity[]) as unknown as Record<string, unknown>;
  });
}

/** Keys of `after.got` that `before.got` lacks, in order (spec "Nové trofeje ve výsledcích"). */
export function newTrophies(before: CupsSummary, after: CupsSummary): string[] {
  const had = new Set(before.got);
  return after.got.filter((k) => !had.has(k));
}

/** A podium photo (spec "Fotka z pódia"). */
export interface PodiumCard {
  t: number;
  city: string;
  track: string;
  place: number;
  cars: string[];
}

export const RACE_CARDS_KEY = 'metropole:raceCards';
export const RACE_HELD_KEY = 'metropole:raceHeld';

/** Cards from storage JSON: unreadable = []; bad entries dropped. */
export function readCards(v: unknown): PodiumCard[] {
  if (!Array.isArray(v)) return [];
  const out: PodiumCard[] = [];
  for (const x of v) {
    if (!x || typeof x !== 'object') continue;
    const c = x as Record<string, unknown>;
    if (typeof c['t'] !== 'number' || typeof c['city'] !== 'string' || typeof c['track'] !== 'string' || typeof c['place'] !== 'number') continue;
    const cars = Array.isArray(c['cars']) ? (c['cars'] as unknown[]).filter((s): s is string => typeof s === 'string') : [];
    out.push({ t: c['t'], city: c['city'], track: c['track'], place: c['place'], cars });
  }
  return out;
}

/** The new card first, at most `max` kept. */
export function addCard(cards: readonly PodiumCard[], card: PodiumCard, max: number): PodiumCard[] {
  return [card, ...cards].slice(0, Math.max(0, max));
}

/** The record-of-the-day hook: a later UTC day than the last counted one counts once. */
export function heldDay(last: number, day: number): { count: boolean; last: number } {
  return day > last ? { count: true, last: day } : { count: false, last };
}
