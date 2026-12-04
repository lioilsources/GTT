import type { FerryRoutes } from '../gen/pb/citypack_pb';

/**
 * Ships as scenery on the ferry routes (specs/nature.md v2 "Lodě"). Pure: no Babylon, no
 * allocations per frame (poses go into preallocated slots).
 */

/** Golden-ratio phase step between routes (specs/nature.md "Pohyb"). */
export const SHIP_PHASE = 0.618034;

/** Motion parameters (Tuning.nature.ships). */
export interface ShipMotion {
  speedMps: number;
  dwellS: number;
}

/** One ferry route of ferries.pb in world metres. */
export class FerryRoute {
  /** Cumulative length at each point (m); cum[0] = 0, cum[n − 1] = length. */
  readonly cum: Float64Array;

  constructor(
    readonly name: string,
    /** Open polyline, interleaved x, y in metres (at least two points). */
    readonly xy: Float64Array,
    /** Water level under the route (m). */
    readonly z: number,
  ) {
    const n = xy.length / 2;
    this.cum = new Float64Array(n);
    for (let i = 1; i < n; i++) {
      this.cum[i] = this.cum[i - 1]! + Math.hypot(xy[2 * i]! - xy[2 * i - 2]!, xy[2 * i + 1]! - xy[2 * i - 1]!);
    }
  }

  get length(): number {
    return this.cum[this.cum.length - 1]!;
  }
}

/** ferries.pb (dm) to routes in metres; a route with fewer than two points or no length has no ship. */
export function ferryRoutesFromPb(pb: FerryRoutes): FerryRoute[] {
  const out: FerryRoute[] = [];
  for (const r of pb.routes) {
    if (r.points.length < 4) continue;
    const xy = new Float64Array(r.points.length);
    for (let i = 0; i < xy.length; i++) xy[i] = r.points[i]! / 10;
    const route = new FerryRoute(r.name, xy, r.zDm / 10);
    if (route.length > 0) out.push(route);
  }
  return out;
}

/** A ship's pose: position (m), bow heading (rad, CCW from east), water level (m). */
export interface ShipPose {
  /** Route index (order in ferries.pb). */
  i: number;
  x: number;
  y: number;
  heading: number;
  z: number;
  /** Squared distance to the car (selection). */
  d2: number;
}

export const newShipPose = (): ShipPose => ({ i: -1, x: 0, y: 0, heading: 0, z: 0, d2: 0 });

const frac = (v: number): number => v - Math.floor(v);

/**
 * Position along route i at world time t (s), specs/nature.md "Pohyb": period T = 2·(L/v + w),
 * phase φ = frac(i·0.618034)·T, τ = (t + φ) mod T; moored at the start (bow against the route),
 * out along the route, moored at the end (bow along), back against it. Writes into `out`.
 */
export function shipPose(route: FerryRoute, i: number, t: number, m: ShipMotion, out: ShipPose): ShipPose {
  const L = route.length, v = m.speedMps, w = m.dwellS;
  const run = L / v;
  const T = 2 * (run + w);
  const phi = frac(i * SHIP_PHASE) * T;
  let tau = (t + phi) % T;
  if (tau < 0) tau += T;
  let s: number, along: boolean;
  if (tau < w) {
    s = 0;
    along = false;
  } else if (tau < w + run) {
    s = v * (tau - w);
    along = true;
  } else if (tau < 2 * w + run) {
    s = L;
    along = true;
  } else {
    s = L - v * (tau - 2 * w - run);
    along = false;
  }
  pointAt(route, s, out);
  if (!along) out.heading = out.heading > 0 ? out.heading - Math.PI : out.heading + Math.PI;
  out.i = i;
  out.z = route.z;
  return out;
}

/** Point at arc length s (clamped) and the direction of its segment along the route. */
function pointAt(route: FerryRoute, s: number, out: ShipPose): void {
  const cum = route.cum, xy = route.xy, n = cum.length;
  const L = cum[n - 1]!;
  const sc = s <= 0 ? 0 : s >= L ? L : s;
  // Segment k with cum[k] ≤ sc ≤ cum[k + 1], skipping zero-length ones.
  let lo = 0, hi = n - 1;
  while (hi - lo > 1) {
    const mid = (lo + hi) >> 1;
    if (cum[mid]! <= sc) lo = mid;
    else hi = mid;
  }
  let k = lo;
  while (k < n - 2 && cum[k + 1]! - cum[k]! <= 0) k++;
  while (k > 0 && cum[k + 1]! - cum[k]! <= 0) k--;
  const seg = cum[k + 1]! - cum[k]!;
  const ax = xy[2 * k]!, ay = xy[2 * k + 1]!, bx = xy[2 * k + 2]!, by = xy[2 * k + 3]!;
  const f = seg > 0 ? Math.min(1, Math.max(0, (sc - cum[k]!) / seg)) : 0;
  out.x = ax + (bx - ax) * f;
  out.y = ay + (by - ay) * f;
  out.heading = Math.atan2(by - ay, bx - ax);
}

/** Selection parameters (Tuning.nature.ships). */
export interface ShipSelect extends ShipMotion {
  maxVisible: number;
  viewM: number;
}

/**
 * The drawn ships (specs/nature.md "Výběr"): at most max_visible nearest the car (px, py) within
 * view_m, ties to the lower route index. Fills `out` (length ≥ maxVisible) nearest first and
 * returns the count; `tmp` is a scratch pose.
 */
export function nearestShips(routes: readonly FerryRoute[], t: number, px: number, py: number, p: ShipSelect, out: ShipPose[], tmp: ShipPose): number {
  const max = Math.min(p.maxVisible, out.length);
  if (max <= 0) return 0;
  const r2 = p.viewM * p.viewM;
  let n = 0;
  for (let i = 0; i < routes.length; i++) {
    shipPose(routes[i]!, i, t, p, tmp);
    const d2 = (tmp.x - px) ** 2 + (tmp.y - py) ** 2;
    if (d2 > r2) continue;
    // Routes come in index order, so an equal distance keeps the earlier (lower i) ship first.
    if (n === max && d2 >= out[n - 1]!.d2) continue;
    let k = n < max ? n++ : n - 1;
    // Shift farther ships down; the slot dropped off the end is reused.
    const slot = out[k]!;
    while (k > 0 && out[k - 1]!.d2 > d2) {
      out[k] = out[k - 1]!;
      k--;
    }
    out[k] = slot;
    slot.i = tmp.i;
    slot.x = tmp.x;
    slot.y = tmp.y;
    slot.heading = tmp.heading;
    slot.z = tmp.z;
    slot.d2 = d2;
  }
  return n;
}
