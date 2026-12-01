import { fromBinary, fromJson, toBinary, type JsonValue } from '@bufbuild/protobuf';

import { ClientMsgSchema, ServerMsgSchema } from '../gen/pb/coop_pb';
import { Prng } from '../rules/prng';
import type { Replayer } from '../rules/vectors';
import { badges, hex as hexOf, partyBytes, partyCode, unhex } from './social';

/**
 * P0 parts of Spolu (specs/coop.md v7): the 16-bit sender clock, city of the day, meetup, crew week,
 * duo result, state fingerprint, message encoding, crew link code, People badges, record order,
 * trace samples, a table move as numbers and the outcome at one table. Integers only; replayed by vectors/coop.json
 * (reference: server/coop/internal/rules). No DOM, no network.
 */

export const COOP_SPEC_VERSION = 7;

/** Non-negative a mod m. */
const mod = (a: number, m: number): number => ((a % m) + m) % m;

/** Unwraps a 16-bit t_ms next to the previous unwrapped value (specs/coop.md "Hodiny odesílatele"). */
export function unwrap16(prev: number, t: number): number {
  return prev + mod(t - mod(prev, 65536) + 32768, 65536) - 32768;
}

export const day = (t: number): number => Math.floor(t / 86400);

/** Index of the city of the day in the CityId order. */
export function cityOfDay(t: number, n: number): number {
  return mod(day(t), n);
}

/** 32-bit FNV-1a over the UTF-8 bytes of s. */
export function fnv1a32(s: string | Uint8Array): number {
  const b = typeof s === 'string' ? new TextEncoder().encode(s) : s;
  let h = 2166136261;
  for (const c of b) h = Math.imul(h ^ c, 16777619) >>> 0;
  return h >>> 0;
}

function shuffled(city: string, b: number, n: number): number[] {
  const a = Array.from({ length: n }, (_, i) => i);
  return new Prng((mod(b, 2 ** 32) ^ fnv1a32(city)) >>> 0).shuffle(a);
}

/** Candidate order of block b; no landmark twice across a block edge (n ≥ 3). */
export function meetOrder(city: string, b: number, n: number): number[] {
  const o = shuffled(city, b, n);
  if (n >= 3 && o[0] === shuffled(city, b - 1, n)[n - 1]) [o[0], o[1]] = [o[1]!, o[0]!];
  return o;
}

export function meetPick(city: string, h: number, n: number): number {
  const b = Math.floor(h / n);
  return meetOrder(city, b, n)[h - b * n]!;
}

export interface Meet {
  phase: 'on' | 'soon' | 'off';
  hour: number;
  pick: number;
  startS: number;
}

export function meetAt(city: string, t: number, n: number, meetMin: number, noticeMin: number): Meet {
  const h = Math.floor(t / 3600);
  const m = Math.floor((t - h * 3600) / 60);
  const phase = m < meetMin ? 'on' : m >= 60 - noticeMin ? 'soon' : 'off';
  const hour = phase === 'on' ? h : h + 1;
  return { phase, hour, pick: meetPick(city, hour, n), startS: hour * 3600 };
}

/** The UTC week of the crew goal (v7): Monday 00:00 UTC on; bounds in unix seconds. */
export function weekOf(t: number): { week: number; startS: number; endS: number } {
  const week = Math.floor((day(t) + 3) / 7);
  const startS = (7 * week - 3) * 86400;
  return { week, startS, endS: startS + 7 * 86400 };
}

export interface DuoScore {
  stars: number;
  score: number;
  ms: number;
  aborted: boolean;
}

export function versus(a: DuoScore, b: DuoScore): 'a' | 'b' | 'draw' {
  if (a.aborted && b.aborted) return 'draw';
  if (a.aborted) return 'b';
  if (b.aborted) return 'a';
  for (const d of [a.stars - b.stars, a.score - b.score, b.ms - a.ms]) {
    if (d > 0) return 'a';
    if (d < 0) return 'b';
  }
  return 'draw';
}

/** A result beats a record (v5): more stars, higher score, shorter time; equal does not. */
export function beats(a: Omit<DuoScore, 'aborted'>, b: Omit<DuoScore, 'aborted'>): boolean {
  return versus({ ...a, aborted: false }, { ...b, aborted: false }) === 'a';
}

/** One trace sample in protocol units: t in tenths of a second from the first sample. */
export interface TraceSample {
  t: number;
  x: number;
  y: number;
  heading: number;
  layer: number;
}

export const TRACE_STRIDE = 5;

/**
 * TracePart / Trace samples (specs/coop.md v5 "Stopy"): the first in full, then dt_ds, dx_dm,
 * dy_dm, dheading, layer per sample; the heading wraps mod 1024. null when d is not whole samples.
 */
export function decodeTrace(x: number, y: number, heading: number, layer: number, d: readonly number[]): TraceSample[] | null {
  if (d.length % TRACE_STRIDE !== 0) return null;
  const out: TraceSample[] = [];
  let s: TraceSample = { t: 0, x, y, heading: mod(heading, 1024), layer };
  out.push(s);
  for (let i = 0; i < d.length; i += TRACE_STRIDE) {
    s = { t: s.t + d[i]!, x: s.x + d[i + 1]!, y: s.y + d[i + 2]!, heading: mod(s.heading + d[i + 3]!, 1024), layer: d[i + 4]! };
    out.push(s);
  }
  return out;
}

/** The inverse of decodeTrace: dheading the shortest way (-512..511). */
export function encodeTrace(s: readonly TraceSample[]): { xDm: number; yDm: number; heading: number; layer: number; d: number[] } {
  const f = s[0];
  if (!f) return { xDm: 0, yDm: 0, heading: 0, layer: 0, d: [] };
  const d: number[] = [];
  for (let i = 1; i < s.length; i++) {
    const p = s[i - 1]!, q = s[i]!;
    d.push(q.t - p.t, q.x - p.x, q.y - p.y, mod(q.heading - p.heading + 512, 1024) - 512, q.layer);
  }
  return { xDm: f.x, yDm: f.y, heading: f.heading, layer: f.layer, d };
}

export function team(a: DuoScore, b: DuoScore, goal: number): { stars: number; bonus: boolean } {
  const stars = (a.aborted ? 0 : a.stars) + (b.aborted ? 0 : b.stars);
  return { stars, bonus: stars >= goal && !a.aborted && !b.aborted };
}

/** Canonical JSON of specs/coop.md "Otisk stavu" (keys sorted by UTF-16 = byte order for BMP keys). */
export function canonicalState(v: unknown): string {
  if (v === null) return 'null';
  if (Array.isArray(v)) return `[${v.map(canonicalState).join(',')}]`;
  if (typeof v === 'object') {
    const o = v as Record<string, unknown>;
    const keys = Object.keys(o).sort((x, y) => (bytesOf(x) < bytesOf(y) ? -1 : bytesOf(x) > bytesOf(y) ? 1 : 0));
    return `{${keys.map((k) => `${JSON.stringify(k)}:${canonicalState(o[k])}`).join(',')}}`;
  }
  if (typeof v === 'number') {
    if (!Number.isInteger(v)) throw new Error(`canonical: not an integer: ${v}`);
    return String(v);
  }
  return JSON.stringify(v);
}

/** Latin-1 view of the UTF-8 bytes: string comparison then orders by bytes. */
const bytesOf = (s: string): string => String.fromCharCode(...new TextEncoder().encode(s));

export function fingerprint(state: unknown): { canonical: string; fp: number } {
  const canonical = canonicalState(state);
  return { canonical, fp: fnv1a32(canonical) };
}

/** World heading (radians, CCW from east) → Pose.heading (0..1023, 0 = north, clockwise). */
export function headingUnits(h: number): number {
  return mod(Math.round(((Math.PI / 2 - h) * 512) / Math.PI), 1024);
}

/** Pose.heading → world heading (radians, CCW from east). */
export function headingRad(u: number): number {
  return Math.PI / 2 - (u * Math.PI) / 512;
}

export const hex = (b: Uint8Array): string => Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');

export function encodeJson(dir: 'client' | 'server', msg: unknown): Uint8Array {
  const schema = dir === 'client' ? ClientMsgSchema : ServerMsgSchema;
  return toBinary(schema, fromJson(schema, msg as JsonValue));
}

// ---------- S4: one table (specs/coop.md v6 "Tah jako čísla", "Výsledek u stolu")

export type Side = 'player' | 'ai';

/** Integer fields of each table game's action in Move.a order ("path": the whole draughts path). */
export const MOVE_FIELDS: Readonly<Record<string, readonly string[]>> = {
  piskvorky: ['cell'],
  ctyri: ['col'],
  reversi: ['cell'],
  dama: ['path'],
  mlyn: ['from', 'to', 'remove'],
  sachy: ['from', 'to'],
};

/** Seat 1 (host) plays the rules side player, seat 2 (guest) ai. */
export const seatSide = (seat: number): Side => (seat === 2 ? 'ai' : 'player');

/** A table game's action as the numbers of Move.a; null when it is not a move. */
export function moveNumbers(game: string, action: Record<string, unknown>): number[] | null {
  const fs = MOVE_FIELDS[game];
  if (!fs) return null;
  const out: number[] = [];
  for (const f of fs) {
    const v = action[f];
    if (f === 'path') {
      if (!Array.isArray(v) || v.length < 2 || !v.every((x) => Number.isInteger(x))) return null;
      out.push(...(v as number[]));
    } else {
      if (!Number.isInteger(v)) return null;
      out.push(v as number);
    }
  }
  return out;
}

/** The action of Move.a played from a seat; null for a wrong count, seat or game. */
export function moveAction(game: string, a: readonly number[], seat: number): Record<string, unknown> | null {
  const fs = MOVE_FIELDS[game];
  if (!fs || (seat !== 1 && seat !== 2)) return null;
  const act: Record<string, unknown> = { by: seatSide(seat) };
  if (fs[0] === 'path') {
    if (a.length < 2) return null;
    act['path'] = [...a];
    return act;
  }
  if (a.length !== fs.length) return null;
  fs.forEach((f, i) => (act[f] = a[i]));
  return act;
}

export type TableEnd = 'done' | 'left' | 'timeout' | 'forfeit' | 'mismatch' | 'expired' | 'replaced';
export type TableOutcome = 'win' | 'lose' | 'draw' | 'void';

/** The end of a table game for one seat and its stars (win 3, draw 1, else 0). */
export function tableOutcome(seat: number, end: TableEnd, winner: string, loser: number): { outcome: TableOutcome; stars: number } {
  let outcome: TableOutcome = 'void';
  if (end === 'done') {
    if (winner === 'draw') outcome = 'draw';
    else if (winner === seatSide(seat)) outcome = 'win';
    else if (winner === 'player' || winner === 'ai') outcome = 'lose';
  } else if (end === 'left' || end === 'timeout' || end === 'forfeit') {
    if (loser === seat) outcome = 'lose';
    else if (loser === 3 - seat) outcome = 'win';
  }
  return { outcome, stars: outcome === 'win' ? 3 : outcome === 'draw' ? 1 : 0 };
}

/** vectors/coop.json replay (tests/vectors.test.ts): one answer per step. */
export const coopReplayer: Replayer = (c) =>
  c.steps.map(({ action: a }) => {
    const cfg = c.config;
    switch (a['op']) {
      case 'encode': {
        const dir = a['dir'] as 'client' | 'server';
        const bytes = encodeJson(dir, a['msg']);
        // Both ways: the bytes decode to a message that encodes to the same bytes.
        const again = dir === 'client' ? toBinary(ClientMsgSchema, fromBinary(ClientMsgSchema, bytes)) : toBinary(ServerMsgSchema, fromBinary(ServerMsgSchema, bytes));
        if (hex(again) !== hex(bytes)) throw new Error('encode: bytes do not round-trip');
        return { hex: hex(bytes) };
      }
      case 'cityOfDay': {
        const cities = cfg['cities'] as string[], t = a['t'] as number;
        return { day: day(t), city: cities[cityOfDay(t, cities.length)]! };
      }
      case 'meet': {
        const lms = cfg['landmarks'] as string[];
        const m = meetAt(cfg['city'] as string, a['t'] as number, lms.length, cfg['meetMin'] as number, cfg['noticeMin'] as number);
        return { phase: m.phase, hour: m.hour, landmark: lms[m.pick]!, startS: m.startS };
      }
      case 'week':
        return weekOf(a['t'] as number);
      case 'versus':
        return { winner: versus(a['a'] as DuoScore, a['b'] as DuoScore) };
      case 'team':
        return team(a['a'] as DuoScore, a['b'] as DuoScore, cfg['teamGoal'] as number);
      case 'unwrap':
        return { t: a['prev'] === null ? (a['t'] as number) : unwrap16(a['prev'] as number, a['t'] as number) };
      case 'fingerprint':
        return fingerprint(a['state']);
      case 'partyCode':
        return { code: partyCode(unhex(a['hex'] as string) ?? new Uint8Array()) };
      case 'partyBytes': {
        const b = partyBytes(a['code'] as string, cfg['bytes'] as number);
        return { hex: b ? hexOf(b) : '' };
      }
      case 'badges':
        return badges(a['met'] as number, cfg['badges'] as number[]);
      case 'beats':
        return { beats: beats(a['a'] as DuoScore, a['b'] as DuoScore) };
      case 'trace': {
        const ss = decodeTrace(a['x'] as number, a['y'] as number, a['heading'] as number, a['layer'] as number, a['d'] as number[]);
        return { samples: ss ? ss.map((q) => [q.t, q.x, q.y, q.heading, q.layer]) : null };
      }
      case 'move':
        return { a: moveNumbers(a['game'] as string, a['action'] as Record<string, unknown>) };
      case 'unmove':
        return { action: moveAction(a['game'] as string, a['a'] as number[], a['seat'] as number) };
      case 'table':
        return tableOutcome(a['seat'] as number, a['end'] as TableEnd, a['winner'] as string, a['loser'] as number);
      default:
        throw new Error(`coop: unknown op ${String(a['op'])}`);
    }
  });
