import { fromBinary, fromJson, toBinary, type JsonValue } from '@bufbuild/protobuf';

import { ClientMsgSchema, ServerMsgSchema } from '../gen/pb/coop_pb';
import { Prng } from '../rules/prng';
import type { Replayer } from '../rules/vectors';
import { badges, hex as hexOf, partyBytes, partyCode, unhex } from './social';

/**
 * P0 parts of Spolu (specs/coop.md v4): the 16-bit sender clock, city of the day, meetup,
 * duo result, state fingerprint, message encoding, crew link code and People badges. Integers only; replayed by vectors/coop.json
 * (reference: server/coop/internal/rules). No DOM, no network.
 */

export const COOP_SPEC_VERSION = 4;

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
      default:
        throw new Error(`coop: unknown op ${String(a['op'])}`);
    }
  });
