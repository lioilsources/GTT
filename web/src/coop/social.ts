import type { MessageKey } from '../gen/i18n';
import { SignalKind, ThingKind } from '../gen/pb/coop_pb';
import type { TuningCoop } from '../gen/tuning';
import type { KeyStore } from './config';

/**
 * Spolu S2 without DOM (specs/coop.md v4 "Signály, parta a kontakty"): the signal groups and
 * their texts, the thing an invitation points at, the crew link code (P0), People badges (P0),
 * the high five and convoy detector and the lists the device keeps (muted, blocked, people,
 * crew, Spolu money caps).
 */

export const STANDING: readonly SignalKind[] = [
  SignalKind.SIGNAL_HELLO, SignalKind.SIGNAL_THANKS, SignalKind.SIGNAL_SORRY, SignalKind.SIGNAL_NICE,
  SignalKind.SIGNAL_FOLLOW_ME, SignalKind.SIGNAL_WAIT, SignalKind.SIGNAL_COMING, SignalKind.SIGNAL_MUST_GO,
];
export const INVITES: readonly SignalKind[] = [
  SignalKind.SIGNAL_INVITE_GAME, SignalKind.SIGNAL_INVITE_RACE, SignalKind.SIGNAL_INVITE_MEET,
  SignalKind.SIGNAL_INVITE_PHOTO, SignalKind.SIGNAL_INVITE_CONVOY,
];
export const AFTER_GAME: readonly SignalKind[] = [SignalKind.SIGNAL_GOOD_GAME, SignalKind.SIGNAL_REMATCH, SignalKind.SIGNAL_ONE_MORE];

export const isInvite = (k: SignalKind): boolean => INVITES.includes(k);

/** `coopSig_<druh>`: SIGNAL_FOLLOW_ME → coopSig_followMe. */
export function signalKey(k: SignalKind): MessageKey {
  const name = SignalKind[k]?.replace(/^SIGNAL_/, '') ?? 'HELLO';
  const camel = name.toLowerCase().replace(/_([a-z])/g, (_m, c: string) => c.toUpperCase());
  return `coopSig_${camel}` as MessageKey;
}

export interface Thing {
  kind: ThingKind;
  index: number;
}

/** The game data an invitation can point at (indices in the coop lists = pack order). */
export interface ThingWorld {
  spots: ReadonlyArray<{ minigame: string; kind: string; x: number; y: number }>;
  landmarks: ReadonlyArray<{ x: number; y: number }>;
  /** District centres (metres), districts.yaml order. */
  districts: ReadonlyArray<{ x: number; y: number }>;
  /** The landmark index of the meetup when it runs or is near, else null. */
  meet: number | null;
  /** The district index the car is in, or null. */
  ownDistrict: number | null;
}

/** Nearest within range (metres) of the points that pass the filter; -1 when none. */
function nearest(pts: ReadonlyArray<{ x: number; y: number }>, x: number, y: number, range: number, ok: (i: number) => boolean): number {
  let best = -1, bd = range * range;
  pts.forEach((p, i) => {
    if (!ok(i)) return;
    const d = (p.x - x) ** 2 + (p.y - y) ** 2;
    if (d <= bd) {
      bd = d;
      best = i;
    }
  });
  return best;
}

/**
 * The thing of an invitation around (x, y) (specs/coop.md v4 "Věc pozvánky"); spots and landmarks
 * are in metres here. null = none in range (the wheel shows the invitation greyed).
 */
export function pickThing(k: SignalKind, w: ThingWorld, x: number, y: number, range: number): Thing | null {
  const all = (): boolean => true;
  let i = -1;
  switch (k) {
    case SignalKind.SIGNAL_INVITE_GAME:
      i = nearest(w.spots, x, y, range, (j) => w.spots[j]!.minigame !== '');
      return i < 0 ? null : { kind: ThingKind.THING_SPOT, index: i };
    case SignalKind.SIGNAL_INVITE_PHOTO:
      i = nearest(w.spots, x, y, range, (j) => w.spots[j]!.kind === 'photo');
      return i < 0 ? null : { kind: ThingKind.THING_SPOT, index: i };
    case SignalKind.SIGNAL_INVITE_MEET:
      if (w.meet !== null && w.meet < w.landmarks.length) return { kind: ThingKind.THING_LANDMARK, index: w.meet };
      i = nearest(w.landmarks, x, y, range, all);
      return i < 0 ? null : { kind: ThingKind.THING_LANDMARK, index: i };
    case SignalKind.SIGNAL_INVITE_RACE:
      i = nearest(w.landmarks, x, y, range, all);
      return i < 0 ? null : { kind: ThingKind.THING_LANDMARK, index: i };
    case SignalKind.SIGNAL_INVITE_CONVOY:
      i = nearest(w.districts, x, y, range, (j) => j !== w.ownDistrict);
      if (i < 0 && w.ownDistrict !== null) i = w.ownDistrict;
      return i < 0 ? null : { kind: ThingKind.THING_DISTRICT, index: i };
    default:
      return null;
  }
}

// ---------- P0: crew link code and badges (vectors/coop.json ops partyCode, partyBytes, badges)

const B32 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

/** base32 RFC 4648, upper case, no padding. */
export function partyCode(b: Uint8Array): string {
  let out = '', acc = 0, bits = 0;
  for (const x of b) {
    acc = (acc << 8) | x;
    bits += 8;
    while (bits >= 5) {
      out += B32[(acc >>> (bits - 5)) & 31];
      bits -= 5;
    }
    acc &= (1 << bits) - 1;
  }
  if (bits > 0) out += B32[(acc << (5 - bits)) & 31];
  return out;
}

/** A link code back to n bytes; lower case and trailing '=' tolerated; null when not canonical. */
export function partyBytes(code: string, n: number): Uint8Array | null {
  const c = code.trim().toUpperCase().replace(/=+$/, '');
  const out: number[] = [];
  let acc = 0, bits = 0;
  for (const ch of c) {
    const v = B32.indexOf(ch);
    if (v < 0) return null;
    acc = (acc << 5) | v;
    bits += 5;
    if (bits >= 8) {
      out.push((acc >>> (bits - 8)) & 255);
      bits -= 8;
      acc &= (1 << bits) - 1;
    }
  }
  const b = Uint8Array.from(out);
  return b.length === n && partyCode(b) === c ? b : null;
}

/** People badges: thresholds reached and the next one (0 = all). */
export function badges(met: number, thresholds: readonly number[]): { badges: number; next: number } {
  let k = 0, next = 0;
  for (const t of thresholds) {
    if (met >= t) k++;
    else if (next === 0) next = t;
  }
  return { badges: k, next };
}

export const hex = (b: Uint8Array): string => Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
export function unhex(s: string): Uint8Array | null {
  if (!/^([0-9a-f]{2})*$/.test(s)) return null;
  return Uint8Array.from(s.match(/../g) ?? [], (x) => Number.parseInt(x, 16));
}

// ---------- high five and convoy (specs/coop.md v4 "Plácnutí a konvoj")

export interface Mover {
  x: number;
  y: number;
  /** velocity, m/s */
  vx: number;
  vy: number;
  layer: number;
}

export interface Encounter {
  kind: 'highfive' | 'convoy';
  key: string;
}

/** Pure detector: call every frame with the own car and the drawn peers (key = id hex). */
export class Encounters {
  private readonly lastFive = new Map<string, number>();
  private readonly together = new Map<string, number>();

  constructor(private readonly t: Pick<TuningCoop, 'highfiveM' | 'highfiveMinMps' | 'highfiveCooldownS' | 'convoyM' | 'convoyMinMps' | 'convoyTickS'>) {}

  update(nowS: number, dt: number, own: Mover, peers: ReadonlyArray<Mover & { key: string }>): Encounter[] {
    const out: Encounter[] = [];
    const t = this.t;
    const ownSpeed = Math.hypot(own.vx, own.vy);
    const seen = new Set<string>();
    for (const p of peers) {
      seen.add(p.key);
      if (p.layer !== own.layer) {
        this.together.delete(p.key);
        continue;
      }
      const d = Math.hypot(p.x - own.x, p.y - own.y);
      const rel = Math.hypot(p.vx - own.vx, p.vy - own.vy);
      const last = this.lastFive.get(p.key);
      if (d < t.highfiveM && rel >= t.highfiveMinMps && (last === undefined || nowS - last >= t.highfiveCooldownS)) {
        this.lastFive.set(p.key, nowS);
        out.push({ kind: 'highfive', key: p.key });
      }
      if (d <= t.convoyM && ownSpeed >= t.convoyMinMps && Math.hypot(p.vx, p.vy) >= t.convoyMinMps) {
        let s = (this.together.get(p.key) ?? 0) + dt;
        if (s >= t.convoyTickS) {
          s -= t.convoyTickS;
          out.push({ kind: 'convoy', key: p.key });
        }
        this.together.set(p.key, s);
      } else this.together.delete(p.key);
    }
    for (const k of [...this.together.keys()]) if (!seen.has(k)) this.together.delete(k);
    return out;
  }
}

// ---------- lists on the device (W localStorage, every access in try/catch)

export const MUTED_KEY = 'metropole:coopMuted';
export const BLOCKED_KEY = 'metropole:coopBlocked';
export const PEOPLE_KEY = 'metropole:coopPeople';
export const PARTY_KEY = 'metropole:coopParty';
export const ECO_KEY = 'metropole:coopEco';

export interface Person {
  /** id hex */
  id: string;
  /** name indices [adj, noun, num] */
  name: [number, number, number];
  /** UTC day of the first meeting */
  day: number;
}

export function readJson<T>(store: KeyStore | null, key: string, ok: (v: unknown) => v is T, fallback: T): T {
  try {
    const raw = store?.getItem(key);
    if (!raw) return fallback;
    const v: unknown = JSON.parse(raw);
    return ok(v) ? v : fallback;
  } catch {
    return fallback;
  }
}

export function writeJson(store: KeyStore | null, key: string, v: unknown): void {
  try {
    store?.setItem(key, JSON.stringify(v));
  } catch {
    // blocked storage: kept until reload
  }
}

const isName = (v: unknown): v is [number, number, number] =>
  Array.isArray(v) && v.length === 3 && v.every((x) => Number.isInteger(x) && x >= 0);

export const isPeople = (v: unknown): v is Person[] =>
  Array.isArray(v) && v.every((p) => p && typeof p === 'object' && typeof (p as Person).id === 'string' && isName((p as Person).name) && Number.isInteger((p as Person).day));

/** muted / blocked: [{id, name}] */
export const isPeers = (v: unknown): v is Array<{ id: string; name: [number, number, number] }> =>
  Array.isArray(v) && v.every((p) => p && typeof p === 'object' && typeof (p as { id: unknown }).id === 'string' && isName((p as { name: unknown }).name));

/** `?party=<code>` of the page: the code bytes, or null. */
export function partyFromUrl(params: URLSearchParams, n: number): Uint8Array | null {
  const c = params.get('party');
  return c ? partyBytes(c, n) : null;
}

/** The crew link: this page (from location, no query) with ?party=<code>. */
export function partyLink(loc: { origin: string; pathname: string }, code: Uint8Array): string {
  return `${loc.origin}${loc.pathname}?party=${partyCode(code)}`;
}

/** Centre of a ring (metres, x y pairs): the mean of its points. */
export function ringCentre(ring: ArrayLike<number>): { x: number; y: number } {
  let x = 0, y = 0;
  const n = Math.floor(ring.length / 2);
  for (let i = 0; i < n; i++) {
    x += ring[2 * i]!;
    y += ring[2 * i + 1]!;
  }
  return n ? { x: x / n, y: y / n } : { x: 0, y: 0 };
}

/** What the device keeps for Spolu S2 (specs/coop.md v4): muted, blocked, people met, crew, money caps. */
export class DeviceLists {
  muted: Array<{ id: string; name: [number, number, number] }>;
  blocked: Array<{ id: string; name: [number, number, number] }>;
  people: Person[];

  constructor(private readonly store: KeyStore | null, private readonly codeBytes: number) {
    this.muted = readJson(store, MUTED_KEY, isPeers, []);
    this.blocked = readJson(store, BLOCKED_KEY, isPeers, []);
    this.people = readJson(store, PEOPLE_KEY, isPeople, []);
  }

  isMuted = (id: string): boolean => this.muted.some((p) => p.id === id);
  isBlocked = (id: string): boolean => this.blocked.some((p) => p.id === id);

  setMuted(id: string, name: [number, number, number], on: boolean): void {
    this.muted = this.muted.filter((p) => p.id !== id);
    if (on) this.muted.push({ id, name });
    writeJson(this.store, MUTED_KEY, this.muted);
  }

  setBlocked(id: string, name: [number, number, number], on: boolean): void {
    this.blocked = this.blocked.filter((p) => p.id !== id);
    if (on) this.blocked.push({ id, name });
    writeJson(this.store, BLOCKED_KEY, this.blocked);
  }

  blockedIds(): Uint8Array[] {
    return this.blocked.map((p) => unhex(p.id)).filter((b): b is Uint8Array => !!b && b.length === 16);
  }

  /** A first meeting stamps the People page; true when the person is new. */
  meet(id: string, name: [number, number, number], day: number): boolean {
    if (this.people.some((p) => p.id === id)) return false;
    this.people.push({ id, name, day });
    writeJson(this.store, PEOPLE_KEY, this.people);
    return true;
  }

  party(): Uint8Array | null {
    try {
      const raw = this.store?.getItem(PARTY_KEY) ?? '';
      const b = unhex(raw);
      return b && b.length === this.codeBytes ? b : null;
    } catch {
      return null;
    }
  }

  setParty(code: Uint8Array | null): void {
    try {
      if (code) this.store?.setItem(PARTY_KEY, hex(code));
      else this.store?.setItem(PARTY_KEY, '');
    } catch {
      // blocked storage
    }
  }

  readEco(): unknown {
    return readJson(this.store, ECO_KEY, (v): v is unknown => true, null);
  }

  writeEco(v: unknown): void {
    writeJson(this.store, ECO_KEY, v);
  }
}
