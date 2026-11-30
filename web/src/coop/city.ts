import { NoteKind, SignalKind, type Board, type Best, type Note, type Trace } from '../gen/pb/coop_pb';
import type { TuningCoop } from '../gen/tuning';
import type { MessageKey } from '../gen/i18n';
import { decodeTrace, headingRad, headingUnits, type TraceSample } from './rules';
import { pickThing, type Thing, type ThingWorld } from './social';

/**
 * Spolu S3, pure parts (specs/coop.md v5 "Město žije i o samotě"): the age text, the trace recorder
 * and player, the challenge cards and the sign helpers. No DOM, no network, no clock of its own.
 */

/** Age in seconds → coopAgo* key and its argument (minutes, hours or days, down). */
export function ago(ageS: number): { key: MessageKey; args: Record<string, number> } {
  const s = Math.max(0, Math.floor(ageS));
  if (s < 60) return { key: 'coopAgoNow', args: {} };
  if (s < 3600) return { key: 'coopAgoMin', args: { minutes: Math.floor(s / 60) } };
  if (s < 86400) return { key: 'coopAgoH', args: { hours: Math.floor(s / 3600) } };
  return { key: 'coopAgoD', args: { days: Math.floor(s / 86400) } };
}

// ---------- traces: recording

/** The own car for the recorder (game units). */
export interface TraceCar {
  x: number;
  y: number;
  /** World heading, radians CCW from east. */
  heading: number;
  layer: number;
  speed: number;
}

export interface TracePartOut {
  gapDs: number;
  xDm: number;
  yDm: number;
  heading: number;
  layer: number;
  d: number[];
}

/**
 * Samples the own drive trace_hz times a second while moving and cuts TraceParts every
 * trace_part_s (or trace_part_max samples). Standing or a pause longer than trace_gap_s, or a jump
 * faster than max_speed_mps (metro, respawn), ends the trace: the next part starts a new one.
 */
export class TraceRecorder {
  private part: Array<TraceSample & { ms: number }> = [];
  /** ms of the last sample of the current trace (−∞ = no trace). */
  private lastMs = -Infinity;
  private last: TraceSample | null = null;
  /** gap_ds of the part being filled. */
  private gap = 0;

  constructor(private readonly ct: TuningCoop) {}

  /** null car = paused, playing or recording off. Returns a part to send, or null. */
  update(nowMs: number, car: TraceCar | null): TracePartOut | null {
    const ct = this.ct;
    const gapMs = ct.traceGapS * 1000;
    const moving = !!car && Math.abs(car.speed) >= ct.movingMps;
    if (!moving || !car) {
      if (nowMs - this.lastMs > gapMs) return this.end();
      return null;
    }
    // A little slack so a 60 fps loop keeps trace_hz (500 ms is 30 frames).
    if (nowMs - this.lastMs < 1000 / ct.traceHz - 4) return null;
    const s: TraceSample = { t: 0, x: Math.round(car.x * 10), y: Math.round(car.y * 10), heading: headingUnits(car.heading), layer: Math.max(-8, Math.min(8, car.layer)) };
    let out: TracePartOut | null = null;
    const dtDs = Math.round((nowMs - this.lastMs) / 100);
    const jump = this.last ? Math.hypot(s.x - this.last.x, s.y - this.last.y) / 10 > ct.maxSpeedMps * Math.max(dtDs, 1) / 10 : false;
    if (!this.last || dtDs > ct.traceGapS * 10 || jump) {
      out = this.end();
      this.gap = 0;
    } else if (this.part.length === 0) {
      this.gap = Math.max(1, dtDs);
    }
    const first = this.part[0];
    if (first) {
      const prev = this.part[this.part.length - 1]!;
      s.t = Math.max(prev.t + 1, Math.round((nowMs - first.ms) / 100));
    }
    this.part.push({ ...s, ms: nowMs });
    this.last = s;
    this.lastMs = nowMs;
    if (!out && (nowMs - this.part[0]!.ms >= ct.tracePartS * 1000 - 4 || this.part.length >= ct.tracePartMax)) out = this.flush();
    return out;
  }

  /** Ends the current trace: the samples not sent yet go as a part (or null). */
  end(): TracePartOut | null {
    const out = this.flush();
    this.last = null;
    this.lastMs = -Infinity;
    return out;
  }

  private flush(): TracePartOut | null {
    const p = this.part;
    if (p.length === 0) return null;
    this.part = [];
    const f = p[0]!;
    const d: number[] = [];
    for (let i = 1; i < p.length; i++) {
      const a = p[i - 1]!, b = p[i]!;
      d.push(b.t - a.t, b.x - a.x, b.y - a.y, ((b.heading - a.heading + 512) % 1024 + 1024) % 1024 - 512, b.layer);
    }
    return { gapDs: this.gap, xDm: f.x, yDm: f.y, heading: f.heading, layer: f.layer, d };
  }
}

// ---------- traces: playback

export interface TracePose {
  x: number;
  y: number;
  heading: number;
  layer: number;
  speed: number;
}

/** A received trace replayed in a loop: drive the samples, wait trace_pause_s at the end, again. */
export class TracePlayer {
  readonly samples: Array<{ ms: number; x: number; y: number; heading: number; layer: number }>;
  readonly durationMs: number;

  constructor(readonly trace: Trace, private readonly startMs: number, private readonly pauseS: number) {
    const ss = decodeTrace(trace.xDm, trace.yDm, trace.heading, trace.layer, trace.d) ?? [];
    this.samples = ss.map((s) => ({ ms: s.t * 100, x: s.x / 10, y: s.y / 10, heading: headingRad(s.heading), layer: s.layer }));
    this.durationMs = this.samples.length ? this.samples[this.samples.length - 1]!.ms : 0;
  }

  /** Where the trace car is at nowMs, or null without samples. */
  at(nowMs: number): TracePose | null {
    const ss = this.samples;
    const first = ss[0];
    if (!first) return null;
    const cycle = this.durationMs + this.pauseS * 1000;
    const t = cycle > 0 ? (((nowMs - this.startMs) % cycle) + cycle) % cycle : 0;
    if (t >= this.durationMs) {
      const l = ss[ss.length - 1]!;
      return { x: l.x, y: l.y, heading: l.heading, layer: l.layer, speed: 0 };
    }
    let i = 1;
    while (i < ss.length - 1 && ss[i]!.ms < t) i++;
    const a = ss[i - 1]!, b = ss[i] ?? a;
    const span = b.ms - a.ms;
    const k = span > 0 ? Math.min(1, Math.max(0, (t - a.ms) / span)) : 0;
    let dh = b.heading - a.heading;
    while (dh > Math.PI) dh -= 2 * Math.PI;
    while (dh < -Math.PI) dh += 2 * Math.PI;
    const speed = span > 0 ? Math.hypot(b.x - a.x, b.y - a.y) / (span / 1000) : 0;
    return { x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k, heading: a.heading + dh * k, layer: k < 0.5 ? a.layer : b.layer, speed };
  }
}

// ---------- challenges

export interface ChallengeCard {
  spot: number;
  best: Best;
  seed: number;
  ageS: number;
  contact: boolean;
  /** Metres from the own car to the spot. */
  dist: number;
}

/**
 * The challenge cards over the feed (specs/coop.md v5): the best challenge of someone else per
 * spot (not own, not blocked), contacts first, then the nearest spot; at most n.
 */
export function pickChallenges(
  board: Board | null, me: string, isBlocked: (id: string) => boolean, isContact: (id: string) => boolean,
  spotPos: (spot: number) => { x: number; y: number } | null, x: number, y: number, n: number, hexOf: (b: Uint8Array) => string,
): ChallengeCard[] {
  if (!board) return [];
  const per = new Map<number, ChallengeCard>();
  for (const c of board.challenges) {
    const b = c.best;
    if (!b || per.has(c.spot)) continue;
    const id = hexOf(b.id);
    if (id === me || isBlocked(id)) continue;
    const p = spotPos(c.spot);
    if (!p) continue;
    per.set(c.spot, { spot: c.spot, best: b, seed: c.seed, ageS: c.ageS, contact: isContact(id), dist: Math.hypot(p.x - x, p.y - y) });
  }
  return [...per.values()].sort((a, b) => Number(b.contact) - Number(a.contact) || a.dist - b.dist || a.spot - b.spot).slice(0, n);
}

// ---------- signs

/** Templates of the sign group of the wheel, in order. */
export const NOTE_KINDS: readonly NoteKind[] = [
  NoteKind.NOTE_VIEW, NoteKind.NOTE_BUMPY, NoteKind.NOTE_TRAM, NoteKind.NOTE_MEET, NoteKind.NOTE_SLOW, NoteKind.NOTE_SHORTCUT,
  NoteKind.NOTE_GAME, NoteKind.NOTE_LANDMARK, NoteKind.NOTE_PHOTO,
];

const NOTE_KEYS: Partial<Record<NoteKind, string>> = {
  [NoteKind.NOTE_VIEW]: 'view', [NoteKind.NOTE_BUMPY]: 'bumpy', [NoteKind.NOTE_TRAM]: 'tram', [NoteKind.NOTE_MEET]: 'meet',
  [NoteKind.NOTE_SLOW]: 'slow', [NoteKind.NOTE_SHORTCUT]: 'shortcut', [NoteKind.NOTE_GAME]: 'game', [NoteKind.NOTE_LANDMARK]: 'landmark',
  [NoteKind.NOTE_PHOTO]: 'photo',
};

/** i18n key of a sign template (coopNote_<kind>), or null for an unknown kind. */
export function noteKey(k: NoteKind): MessageKey | null {
  const n = NOTE_KEYS[k];
  return n ? (`coopNote_${n}` as MessageKey) : null;
}

/** Does the template need a thing of the game? */
export const noteNeedsThing = (k: NoteKind): boolean => k === NoteKind.NOTE_GAME || k === NoteKind.NOTE_LANDMARK || k === NoteKind.NOTE_PHOTO;

/** The thing of a template: the nearest of its kind within range (like the invitations). */
export function noteThing(k: NoteKind, w: ThingWorld, x: number, y: number, range: number): Thing | null {
  switch (k) {
    case NoteKind.NOTE_GAME:
      return pickThing(SignalKind.SIGNAL_INVITE_GAME, w, x, y, range);
    case NoteKind.NOTE_PHOTO:
      return pickThing(SignalKind.SIGNAL_INVITE_PHOTO, w, x, y, range);
    case NoteKind.NOTE_LANDMARK:
      return pickThing(SignalKind.SIGNAL_INVITE_RACE, w, x, y, range);
    default:
      return null;
  }
}

/** The sign a honk thanks for: the nearest of someone else, not thanked yet, within range (metres). */
export function thankTarget(notes: readonly Note[] | null, me: string, x: number, y: number, range: number, hexOf: (b: Uint8Array) => string, done: ReadonlySet<number>): Note | null {
  let best: Note | null = null, bd = range;
  for (const n of notes ?? []) {
    if (n.thanked || done.has(n.note) || hexOf(n.id) === me) continue;
    const d = Math.hypot(n.xDm / 10 - x, n.yDm / 10 - y);
    if (d <= bd) {
      bd = d;
      best = n;
    }
  }
  return best;
}
