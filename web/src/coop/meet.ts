import type { KeyStore } from './config';

/**
 * Spolu S5 in client W, the pure part (specs/coop.md v7 "Srazy"): the view of the group photo,
 * the cars in the shot, the once-per-hour notice, the postcards kept in the device and the text
 * helpers. No DOM, no network.
 */

/** A postcard of Spolu in the device (W localStorage `metropole:coopCards`). */
export type CoopCard =
  | { kind: 'meet'; t: number; city: string; landmark: string; cars: number; img: string | null }
  | { kind: 'week'; t: number; week: number; km: number };

export const CARDS_KEY = 'metropole:coopCards';
/** What else the device remembers for S5: paid meetup hours, crew weeks done (crew hex + week). */
export const MEET_KEY = 'metropole:coopMeet';

export interface Pt {
  x: number;
  y: number;
}

/**
 * The group photo view: centre of the box around the landmark and the cars, width so that a circle
 * around everything plus the margin fits the screen width (and height on a wide screen), clamped.
 */
export function meetView(points: readonly Pt[], margin: number, minW: number, maxW: number, aspect: number): { x: number; y: number; viewWidth: number } {
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
  for (const p of points) {
    x0 = Math.min(x0, p.x);
    y0 = Math.min(y0, p.y);
    x1 = Math.max(x1, p.x);
    y1 = Math.max(y1, p.y);
  }
  if (!Number.isFinite(x0)) return { x: 0, y: 0, viewWidth: minW };
  const cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
  let r = 0;
  for (const p of points) r = Math.max(r, Math.hypot(p.x - cx, p.y - cy));
  // aspect = width / height of the screen: on a wide screen the height is the short side.
  const w = 2 * (r + margin) * Math.max(1, aspect);
  return { x: cx, y: cy, viewWidth: Math.min(maxW, Math.max(minW, w)) };
}

/** Cars in the shot: screen points inside the w × h screen. */
export function carsInShot(screen: readonly Pt[], w: number, h: number): number {
  let n = 0;
  for (const q of screen) if (Number.isFinite(q.x) && q.x >= 0 && q.y >= 0 && q.x <= w && q.y <= h) n++;
  return n;
}

/** Once per meetup hour: 'soon' in the notice minutes, 'now' when the meetup is on and nothing came yet. */
export class MeetNotice {
  private hour = -1;
  next(phase: 'on' | 'soon' | 'off', hour: number): 'soon' | 'now' | null {
    if (phase === 'off' || hour === this.hour) return null;
    this.hour = hour;
    return phase === 'soon' ? 'soon' : 'now';
  }
}

/** Local time HH:MM of unix seconds. */
export function clock(s: number): string {
  const d = new Date(s * 1000);
  return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
}

/** km with one decimal (the decimal sign of the locale). */
export function km(dm: number, locale: string): string {
  const v = Math.floor(dm / 1000) / 10;
  try {
    return v.toLocaleString(locale, { minimumFractionDigits: 1, maximumFractionDigits: 1 });
  } catch {
    return v.toFixed(1);
  }
}

/** Whole days left until endS (at least 1 while the week runs). */
export const daysLeft = (nowS: number, endS: number): number => Math.max(1, Math.ceil((endS - nowS) / 86400));

/** A landmark id as a name when no title exists: `old_town_square` → `old town square`. */
export const idName = (id: string): string => id.replace(/_/g, ' ');

/** The S5 data of the device: postcards (images stay here, C1 / plan 4.7) and what was paid or done. */
export class MeetStore {
  cards: CoopCard[] = [];
  private paid: number[] = [];
  private weeks: string[] = [];

  constructor(private readonly store: KeyStore | null, private readonly maxPhotos: number) {
    this.cards = this.read<CoopCard[]>(CARDS_KEY, []).filter(validCard);
    const m = this.read<{ paid?: unknown; weeks?: unknown }>(MEET_KEY, {});
    this.paid = Array.isArray(m.paid) ? m.paid.filter((x): x is number => Number.isInteger(x)) : [];
    this.weeks = Array.isArray(m.weeks) ? m.weeks.filter((x): x is string => typeof x === 'string') : [];
  }

  private read<T>(key: string, d: T): T {
    try {
      const v = this.store?.getItem(key);
      return v ? (JSON.parse(v) as T) : d;
    } catch {
      return d;
    }
  }

  private write(key: string, v: unknown): boolean {
    try {
      this.store?.setItem(key, JSON.stringify(v));
      return true;
    } catch {
      return false;
    }
  }

  /** A new postcard on top; the oldest meetup photos over maxPhotos go. No room: kept without the image. */
  add(c: CoopCard): void {
    this.cards.unshift(c);
    let photos = 0;
    this.cards = this.cards.filter((x) => x.kind !== 'meet' || ++photos <= this.maxPhotos);
    if (!this.write(CARDS_KEY, this.cards) && c.kind === 'meet' && c.img) {
      c.img = null;
      this.write(CARDS_KEY, this.cards);
    }
  }

  /** The first photo of a meetup hour pays (true once per hour). */
  payOnce(hour: number): boolean {
    if (this.paid.includes(hour)) return false;
    this.paid = [...this.paid.slice(-23), hour];
    this.write(MEET_KEY, { paid: this.paid, weeks: this.weeks });
    return true;
  }

  /** The crew week reached its goal for the first time here (true once per crew and week). */
  weekOnce(crew: string, week: number): boolean {
    const k = `${crew}:${week}`;
    if (this.weeks.includes(k)) return false;
    this.weeks = [...this.weeks.slice(-51), k];
    this.write(MEET_KEY, { paid: this.paid, weeks: this.weeks });
    return true;
  }
}

function validCard(c: unknown): c is CoopCard {
  if (!c || typeof c !== 'object') return false;
  const o = c as Record<string, unknown>;
  if (!Number.isFinite(o['t'])) return false;
  if (o['kind'] === 'meet') return typeof o['landmark'] === 'string' && typeof o['city'] === 'string' && Number.isInteger(o['cars']) && (o['img'] === null || typeof o['img'] === 'string');
  if (o['kind'] === 'week') return Number.isInteger(o['week']) && Number.isFinite(o['km']);
  return false;
}
