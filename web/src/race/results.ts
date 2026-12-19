// Results of a race for the save, licence and money (specs/raceworld.md "Výsledky a odměny").
// Pure: the race module applies them to the loop and the save.
import type { SaveRace } from '../gen/schema';
import type { RaceRow } from './rules';

/** The player's outcome of one finished race session. */
export interface RaceOutcome {
  trackId: string;
  place: number;
  finished: boolean;
  /** Race ms of the finish (−1 not finished). */
  ms: number;
  /** Best lap of the player (−1 none). */
  best: number;
  /** The fastest lap of the race was the player's. */
  fastest: boolean;
  takedowns: number;
  collisions: boolean;
  /** Damage at the end. */
  hp: number;
}

/** The player's outcome from the final rows. */
export function raceOutcome(rows: readonly RaceRow[], me: string, trackId: string, collisions: boolean): RaceOutcome {
  const r = rows.find((x) => x.id === me);
  let fastestMs = -1, fastestId = '';
  for (const x of rows) if (x.best >= 0 && (fastestMs < 0 || x.best < fastestMs)) {
    fastestMs = x.best;
    fastestId = x.id;
  }
  return {
    trackId, place: r?.place ?? rows.length, finished: !!r && r.ms >= 0, ms: r?.ms ?? -1, best: r?.best ?? -1,
    fastest: fastestId === me && fastestMs >= 0, takedowns: r?.td ?? 0, collisions, hp: r?.hp ?? 0,
  };
}

/** The licence: the sum of race.pts over the saves of all cities (specs/save.md v5). */
export function licencePts(saves: ReadonlyArray<SaveRace | null | undefined>): number {
  return saves.reduce((a, r) => a + Math.max(0, r?.pts ?? 0), 0);
}

/**
 * The city's race part after a race (spec "Uložení"): counters, records and cups; `points` = the
 * licence points of `award`. Returns the new part and whether a personal record fell.
 */
export function applyOutcome(r: SaveRace, o: RaceOutcome, points: number, cleanMax: number): { race: SaveRace; record: boolean } {
  const n: SaveRace = { ...r, records: { ...r.records }, cups: { ...r.cups } };
  n.pts += points;
  n.starts += 1;
  if (o.finished) n.finishes += 1;
  if (o.finished && o.place === 1) n.wins += 1;
  if (o.finished && o.place <= 3) n.podiums += 1;
  if (o.fastest) n.fastest += 1;
  n.takedowns += o.takedowns;
  if (o.collisions && o.finished && o.place === 1 && o.hp < cleanMax) n.clean += 1;
  let record = false;
  if (o.finished) {
    const old = n.records[o.trackId];
    if (!old || o.ms < old.ms) record = true;
    n.records[o.trackId] = {
      ms: old ? Math.min(old.ms, o.ms) : o.ms,
      lap: old ? (o.best > 0 ? Math.min(old.lap, o.best) : old.lap) : (o.best > 0 ? o.best : o.ms),
    };
  }
  if (o.finished && o.place <= 3) {
    const c = n.cups[o.trackId];
    n.cups[o.trackId] = c ? Math.min(c, o.place) : o.place;
  }
  return { race: n, record };
}

/** The UTC day number of a wall-clock time (economy day caps). */
export const utcDay = (ms: number): number => Math.floor(ms / 86_400_000);

/** Race time as m:ss.t (or h:mm:ss.t). */
export function raceTime(ms: number): string {
  const t = Math.max(0, Math.floor(ms / 100));
  const tenths = t % 10, s = Math.floor(t / 10) % 60, m = Math.floor(t / 600);
  return `${m}:${String(s).padStart(2, '0')}.${tenths}`;
}

/** A signed gap "+1.2 s" / "−0.8 s". */
export function gapText(ms: number): string {
  const s = Math.abs(ms) / 1000;
  return `${ms > 0 ? '+' : ms < 0 ? '−' : '±'}${s.toFixed(1)} s`;
}
