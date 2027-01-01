import type { TuningRouteShortcut } from '../gen/tuning';
import type { City } from '../world/model';
import type { NavTarget } from './nav';

/** The daily Shortcut (specs/artery.md v3): from a landmark to an island against the clock. Pure, no DOM. */
export interface ShortcutPair {
  from: NavTarget;
  to: NavTarget;
  /** Key of its record. */
  key: string;
}

/** Days since 1970-01-01 of the local date. */
export const localDay = (d: Date): number => Math.floor(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 86_400_000);

/** The pair of a day; null in a city without islands. */
export function pickShortcut(city: City, t: TuningRouteShortcut, day: number): ShortcutPair | null {
  const islands = city.spots.items.filter((s) => s.kind === 'island');
  if (islands.length === 0) return null;
  const starts: NavTarget[] = [];
  for (const l of city.landmarks.items) {
    if (!l.hero) continue;
    const h = city.graph.nearest(l.x / 10, l.y / 10, t.startSearchM, (e) => e.kept && e.isGround && !e.artery && !e.stairs);
    if (h) starts.push({ id: `shortcut_${l.id}`, name: l.name, edge: h.edge.index, parkX: Math.round(h.x * 10), parkY: Math.round(h.y * 10) });
  }
  if (starts.length === 0) return null;
  const h = Math.imul(day, 2654435761 | 0) >>> 0;
  const from = starts[h % starts.length]!, i = islands[(h >>> 8) % islands.length]!;
  return { from, to: { id: i.id, name: i.name, edge: i.edge, parkX: i.parkX, parkY: i.parkY }, key: `${from.id}>${i.id}` };
}

export type ShortcutPhase = 'idle' | 'toStart' | 'atStart' | 'run';

export class Shortcut {
  phase: ShortcutPhase = 'idle';
  /** Game seconds since the car left the start. */
  time = 0;
  private x = NaN;
  private y = NaN;

  constructor(
    readonly pair: ShortcutPair,
    private readonly t: TuningRouteShortcut,
    private readonly teleportM: number,
  ) {}

  /** What the navigation leads to now. */
  get target(): NavTarget {
    return this.phase === 'toStart' ? this.pair.from : this.pair.to;
  }

  begin(): void {
    this.phase = 'toStart';
    this.time = 0;
    this.x = this.y = NaN;
  }

  stop(): void {
    this.phase = 'idle';
  }

  /** One frame of game time: `start` = at the start, `done` = at the goal, `lost` = the car was carried away. */
  step(dt: number, x: number, y: number): 'start' | 'done' | 'lost' | null {
    if (this.phase === 'idle') return null;
    const jump = Math.hypot(x - this.x, y - this.y);
    this.x = x;
    this.y = y;
    if (this.phase !== 'toStart' && jump > this.teleportM) {
      this.stop();
      return 'lost';
    }
    const at = (p: NavTarget, m: number): boolean => Math.hypot(p.parkX / 10 - x, p.parkY / 10 - y) <= m;
    if (this.phase === 'toStart') {
      if (!at(this.pair.from, this.t.startM)) return null;
      this.phase = 'atStart';
      return 'start';
    }
    if (this.phase === 'atStart') {
      if (!at(this.pair.from, this.t.startM)) this.phase = 'run';
      return null;
    }
    this.time += dt;
    if (!at(this.pair.to, this.t.finishM)) return null;
    this.stop();
    return 'done';
  }
}

/** m:ss.t */
export function shortcutTime(s: number): string {
  const d = Math.floor(s * 10);
  return `${Math.floor(d / 600)}:${String(Math.floor((d % 600) / 10)).padStart(2, '0')}.${d % 10}`;
}

interface Store {
  getItem(k: string): string | null;
  setItem(k: string, v: string): void;
}
const KEY = (city: string): string => `metropole:shortcut:${city}`;

/** Record of a pair in ms; null without one or without storage. */
export function readShortcut(store: Store | null, city: string, pair: string): number | null {
  try {
    const v = (JSON.parse(store?.getItem(KEY(city)) ?? '{}') as Record<string, unknown>)[pair];
    return typeof v === 'number' && v > 0 ? v : null;
  } catch {
    return null;
  }
}

/** Keeps the time when it is the best of the pair; true = a new record. */
export function keepShortcut(store: Store | null, city: string, pair: string, ms: number): boolean {
  const best = readShortcut(store, city, pair);
  if (best !== null && best <= ms) return false;
  try {
    const all = JSON.parse(store?.getItem(KEY(city)) ?? '{}') as Record<string, unknown>;
    store?.setItem(KEY(city), JSON.stringify({ ...all, [pair]: ms }));
  } catch {
    // Storage blocked: the record holds no longer than this run.
  }
  return true;
}
