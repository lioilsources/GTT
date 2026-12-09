import type { TuningModelsCableway } from '../gen/tuning';
import { fogFactor } from '../render/chase';
import type { CablewayData, SilhouetteData } from './models';

/**
 * Pure part of the far scenery (specs/models.md v10 "Vzdálená silueta", "Lanovka"): cable car
 * spans, cabin timing and poses, the pull-in towards the eye and the haze. No Babylon here.
 */

/** One span between two consecutive stations (m); `index` counts over all cableways and spans. */
export interface CableSpan {
  index: number;
  ax: number; ay: number; az: number;
  bx: number; by: number; bz: number;
  /** Horizontal length (m). */
  length: number;
  /** Horizontal unit direction a → b and its left normal. */
  dx: number; dy: number;
  lx: number; ly: number;
}

/** Spans of all cableways in order (cableway by cableway, station by station). */
export function cablewaySpans(ways: readonly CablewayData[]): CableSpan[] {
  const out: CableSpan[] = [];
  for (const w of ways) {
    const s = w.stations;
    for (let i = 0; i + 5 < s.length; i += 3) {
      const ax = s[i]!, ay = s[i + 1]!, az = s[i + 2]!, bx = s[i + 3]!, by = s[i + 4]!, bz = s[i + 5]!;
      const length = Math.hypot(bx - ax, by - ay);
      const dx = length > 0 ? (bx - ax) / length : 1, dy = length > 0 ? (by - ay) / length : 0;
      out.push({ index: out.length, ax, ay, az, bx, by, bz, length, dx, dy, lx: -dy, ly: dx });
    }
  }
  return out;
}

/** The golden-ratio phase step between spans (spec: φ = frac(i · 0.618034) · T). */
const PHASE_STEP = 0.618034;

/**
 * Cabin position along span `i` at world time `t` (s): a shuttle with `dwell` s at each station
 * and `run` s between them, period T = 2 (run + dwell), phase frac(i · 0.618034) · T.
 * 0 = station a, 1 = station b (cabin A; cabin B is at 1 − u).
 */
export function cabinU(i: number, t: number, run: number, dwell: number): number {
  const T = 2 * (run + dwell);
  if (!(T > 0)) return 0;
  const f = i * PHASE_STEP;
  const phi = (f - Math.floor(f)) * T;
  let tau = (t + phi) % T;
  if (tau < 0) tau += T;
  if (tau < dwell) return 0;
  if (tau < dwell + run) return run > 0 ? (tau - dwell) / run : 1;
  if (tau < 2 * dwell + run) return 1;
  return run > 0 ? 1 - (tau - 2 * dwell - run) / run : 0;
}

/** Game height (m) of the cable at u ∈ [0, 1]: linear between the anchors minus the sag. */
export function cableZ(s: CableSpan, u: number, sagFrac: number): number {
  return s.az + (s.bz - s.az) * u - sagFrac * s.length * 4 * u * (1 - u);
}

/** A point on a cable (m). */
export interface CablePoint { x: number; y: number; z: number }

/**
 * Point of cable `side` (+1 left, −1 right of a → b, gauge_m apart) at u; written to `out`.
 */
export function cablePoint(s: CableSpan, u: number, side: number, c: TuningModelsCableway, out: CablePoint): CablePoint {
  const off = (side * c.gaugeM) / 2;
  out.x = s.ax + (s.bx - s.ax) * u + s.lx * off;
  out.y = s.ay + (s.by - s.ay) * u + s.ly * off;
  out.z = cableZ(s, u, c.sagFrac);
  return out;
}

/**
 * Where the two cabins of span `s` hang at world time `t`: cabin A on the left cable at u, cabin B
 * on the right cable at 1 − u (they pass in the middle). The points are on the cable (the hanger
 * top); the cabin roof is hanger_m below.
 */
export function cabinPoses(s: CableSpan, t: number, c: TuningModelsCableway, a: CablePoint, b: CablePoint): number {
  const run = c.speedMps > 0 ? s.length / c.speedMps : 0;
  const u = cabinU(s.index, t, run, c.dwellS);
  cablePoint(s, u, 1, c, a);
  cablePoint(s, 1 - u, -1, c, b);
  return u;
}

/**
 * Pull-in scale (spec "Vtažení"): k = min(1, draw_m / (|A − E| + r)) for the anchor A, the eye E
 * and the reach r of the drawn shape beyond its anchor (massif radius while the massif is drawn,
 * the span length for a cableway span, else 0), so even its far edge stays within draw_m.
 * Every vertex P is drawn at E + (P − E) · k: a homothety centred in the eye keeps the projection
 * and only shortens the depth.
 */
export function pullScale(ax: number, ay: number, az: number, ex: number, ey: number, ez: number, drawM: number, r = 0): number {
  const d = Math.hypot(ax - ex, ay - ey, az - ez) + r;
  return d > drawM && d > 0 ? drawM / d : 1;
}

/** Pull-in reach of a silhouette: the massif grid's corner (√2 · half side) while it is drawn, else 0. */
export function silhouetteReach(s: SilhouetteData, massifDrawn: boolean): number {
  return massifDrawn && s.massifN > 0 ? Math.SQRT2 * ((s.massifN - 1) / 2) * s.massifStep : 0;
}

/** E + (P − E) · k, written to `out`. */
export function pullIn(px: number, py: number, pz: number, ex: number, ey: number, ez: number, k: number, out: CablePoint): CablePoint {
  out.x = ex + (px - ex) * k;
  out.y = ey + (py - ey) * k;
  out.z = ez + (pz - ez) * k;
  return out;
}

/**
 * Far scale-up (spec "Zvětšení v dálce"): s = clamp(d / ref, 1, max); real size up to ref.
 */
export function distanceScale(d: number, refM: number, max: number): number {
  if (!(refM > 0)) return 1;
  return Math.min(Math.max(1, max), Math.max(1, d / refM));
}

/** Haze instead of the scene fog: h = min(hazeMax, fog(d)) with the chase view's fog curve. */
export function hazeAt(d: number, hazeMax: number): number {
  return Math.min(hazeMax, fogFactor(d));
}
