import type { TuningCoop } from '../gen/tuning';
import { unwrap16 } from './rules';

/**
 * Interpolation of a peer car (specs/coop.md v4 "Prokládání", P1): a short queue of poses by
 * the unwrapped sender clock, drawn interp_ms in the past, dead-reckoned over short gaps, faded
 * and hidden over long ones; corrections of the target are smoothed. Pure, no DOM.
 */

/** One received pose in game units (metres, radians CCW from east, m/s). */
export interface PoseIn {
  x: number;
  y: number;
  heading: number;
  speed: number;
  layer: number;
  /** Sender clock in ms mod 65536 (Pose.t_ms). */
  t: number;
}

interface Item {
  u: number;
  x: number;
  y: number;
  h: number;
  v: number;
  layer: number;
}

export type InterpTuning = Pick<TuningCoop, 'interpMs' | 'extrapolateMs' | 'fadeAfterMs' | 'driftMsPerS' | 'queueMax' | 'correctRate' | 'snapM' | 'fadedAlpha'>;

const wrapPi = (a: number): number => {
  a = (a + Math.PI) % (2 * Math.PI);
  if (a < 0) a += 2 * Math.PI;
  return a - Math.PI;
};

/** Half the range of Pose.t_ms (ms): a longer gap in arrivals resets the track (specs/coop.md v4). */
export const HALF_CLOCK_MS = 32767;

export class PeerTrack {
  private readonly q: Item[] = [];
  private lastU: number | null = null;
  /** Mean spacing of the peer's poses (ms, v3); 0 until two have come. */
  private iv = 0;
  private off = 0;
  private offAt = 0;
  /** Local ms of the last arrival (v4: a gap over half the 16-bit clock starts over). */
  private arrivedAt = 0;
  // smoothing state: last target, its velocity, the error added to it
  private tx = 0;
  private ty = 0;
  private tvx = 0;
  private tvy = 0;
  private ex = 0;
  private ey = 0;
  private fresh = true;
  /** Drawn pose of the last sample. */
  x = 0;
  y = 0;
  heading = 0;
  speed = 0;
  layer = 0;
  /** 0 = hidden, faded_alpha, or 1. */
  alpha = 0;
  get visible(): boolean {
    return this.alpha > 0;
  }
  /** Poses received (for tests and the debug line). */
  received = 0;
  /** v8 (derby between people): the last pose as it came and its local arrival time (ms). */
  latest: PoseIn | null = null;
  latestAt = -Infinity;

  constructor(private readonly t: InterpTuning) {}

  /** A pose arrived at local time nowMs. */
  push(p: PoseIn, nowMs: number): void {
    // After more than half the range of the 16-bit sender clock without a pose (the peer was out
    // of aoi_m), the difference no longer tells the direction: start over as with a first pose.
    if (this.lastU !== null && nowMs - this.arrivedAt > HALF_CLOCK_MS) {
      this.q.length = 0;
      this.lastU = null;
      this.iv = 0;
      this.fresh = true;
    }
    this.arrivedAt = nowMs;
    this.latest = p;
    this.latestAt = nowMs;
    const u = this.lastU === null ? p.t : unwrap16(this.lastU, p.t);
    const first = this.lastU === null;
    // Spacing in arrival order (v3): a far peer comes at far_hz, its gaps must not fade it.
    if (!first && u > this.lastU!) this.iv = this.iv === 0 ? u - this.lastU! : this.iv * 0.8 + (u - this.lastU!) * 0.2;
    this.lastU = u;
    this.received++;
    const d = nowMs - u;
    if (first) this.off = d;
    else this.off = Math.min(this.off + (this.t.driftMsPerS * (nowMs - this.offAt)) / 1000, d);
    this.offAt = nowMs;
    const q = this.q;
    let i = q.length;
    while (i > 0 && q[i - 1]!.u > u) i--;
    if (i > 0 && q[i - 1]!.u === u) return;
    q.splice(i, 0, { u, x: p.x, y: p.y, h: p.heading, v: p.speed, layer: p.layer });
    while (q.length > this.t.queueMax) q.shift();
  }

  /** Writes the drawn pose for local time nowMs (dt = seconds since the last sample). */
  sample(nowMs: number, dt: number): void {
    const q = this.q, t = this.t;
    if (q.length === 0) {
      this.alpha = 0;
      return;
    }
    const r = nowMs - this.off - t.interpMs;
    let x: number, y: number, h: number, v: number, layer: number, alpha = 1;
    const last = q[q.length - 1]!;
    const ext = Math.max(t.extrapolateMs, 1.25 * this.iv), fade = Math.max(t.fadeAfterMs, 2.5 * this.iv);
    if (r >= last.u) {
      const g = r - last.u;
      const e = Math.min(g, ext) / 1000;
      x = last.x + Math.cos(last.h) * last.v * e;
      y = last.y + Math.sin(last.h) * last.v * e;
      h = last.h;
      v = g > ext ? 0 : last.v;
      layer = last.layer;
      if (g >= fade) alpha = 0;
      else if (g > ext) alpha = t.fadedAlpha;
    } else if (r <= q[0]!.u) {
      ({ x, y, h, v, layer } = q[0]!);
    } else {
      let i = q.length - 2;
      while (i > 0 && q[i]!.u > r) i--;
      const a = q[i]!, b = q[i + 1]!;
      const f = (r - a.u) / (b.u - a.u);
      x = a.x + (b.x - a.x) * f;
      y = a.y + (b.y - a.y) * f;
      h = a.h + wrapPi(b.h - a.h) * f;
      v = a.v + (b.v - a.v) * f;
      layer = f < 0.5 ? a.layer : b.layer;
    }
    if (alpha === 0) {
      this.alpha = 0;
      this.fresh = true;
      return;
    }
    // Correction smoothing: a step of the target that its own motion does not explain.
    if (this.fresh || Math.hypot(x - this.tx, y - this.ty) > t.snapM) {
      this.ex = this.ey = 0;
      this.fresh = false;
    } else {
      const jx = x - (this.tx + this.tvx * dt), jy = y - (this.ty + this.tvy * dt);
      this.ex -= jx;
      this.ey -= jy;
      const k = Math.exp(-t.correctRate * dt);
      this.ex *= k;
      this.ey *= k;
    }
    this.tx = x;
    this.ty = y;
    this.tvx = Math.cos(h) * v;
    this.tvy = Math.sin(h) * v;
    this.x = x + this.ex;
    this.y = y + this.ey;
    this.heading = h;
    this.speed = v;
    this.layer = layer;
    this.alpha = alpha;
  }
}
