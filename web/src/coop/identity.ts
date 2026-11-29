import type { KeyStore } from './config';

/**
 * Device identity of Spolu (specs/coop.md "Totožnost", C3): a 16-byte id and a 32-byte secret key
 * drawn once, and the name as three indices. localStorage `metropole:coop`, every access in
 * try/catch; without storage the identity lives in memory for this page load.
 */

export const IDENTITY_KEY = 'metropole:coop';

export interface Name {
  adj: number;
  noun: number;
  num: number;
}

export interface Identity {
  id: Uint8Array;
  key: Uint8Array;
  name: Name;
}

export interface NameWords {
  adjectives: number;
  nouns: number;
  numMax: number;
}

export type RandomBytes = (n: number) => Uint8Array;

export const cryptoBytes: RandomBytes = (n) => crypto.getRandomValues(new Uint8Array(n));

/** Uniform integer in [0, n) from random bytes (rejection on 32 bits). */
export function uniform(rnd: RandomBytes, n: number): number {
  const limit = Math.floor(2 ** 32 / n) * n;
  for (;;) {
    const b = rnd(4);
    const v = ((b[0]! << 24) | (b[1]! << 16) | (b[2]! << 8) | b[3]!) >>> 0;
    if (v < limit) return v % n;
  }
}

export function drawName(rnd: RandomBytes, w: NameWords): Name {
  return { adj: uniform(rnd, w.adjectives), noun: uniform(rnd, w.nouns), num: 1 + uniform(rnd, w.numMax) };
}

const b64 = (b: Uint8Array): string => btoa(String.fromCharCode(...b));
const unb64 = (s: string): Uint8Array => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));

function validName(n: unknown, w: NameWords): n is [number, number, number] {
  return Array.isArray(n) && n.length === 3 && n.every((x) => Number.isInteger(x)) &&
    n[0] >= 0 && n[0] < w.adjectives && n[1] >= 0 && n[1] < w.nouns && n[2] >= 1 && n[2] <= w.numMax;
}

export class IdentityStore {
  private cur: Identity | null = null;

  constructor(private readonly store: KeyStore | null, private readonly rnd: RandomBytes, private readonly words: NameWords) {}

  /** The stored identity, or a new one (stored when storage works). */
  get(): Identity {
    if (this.cur) return this.cur;
    try {
      const raw = this.store?.getItem(IDENTITY_KEY);
      if (raw) {
        const o = JSON.parse(raw) as { id?: string; key?: string; name?: unknown };
        const id = unb64(o.id ?? ''), key = unb64(o.key ?? '');
        if (id.length === 16 && key.length === 32 && validName(o.name, this.words)) {
          this.cur = { id, key, name: { adj: o.name[0], noun: o.name[1], num: o.name[2] } };
          return this.cur;
        }
      }
    } catch {
      // unreadable or blocked storage: a fresh identity below
    }
    return this.fresh();
  }

  /** A new identity (REFUSE_BAD_KEY or a broken record). */
  fresh(): Identity {
    this.cur = { id: this.rnd(16), key: this.rnd(32), name: drawName(this.rnd, this.words) };
    this.save();
    return this.cur;
  }

  setName(n: Name): void {
    const c = this.get();
    if (!validName([n.adj, n.noun, n.num], this.words)) return;
    c.name = { adj: n.adj, noun: n.noun, num: n.num };
    this.save();
  }

  /** A name to ask the server for (Rename). */
  drawName(): Name {
    return drawName(this.rnd, this.words);
  }

  private save(): void {
    const c = this.cur;
    if (!c) return;
    try {
      this.store?.setItem(IDENTITY_KEY, JSON.stringify({ id: b64(c.id), key: b64(c.key), name: [c.name.adj, c.name.noun, c.name.num] }));
    } catch {
      // blocked storage: the identity holds for this page load
    }
  }
}
