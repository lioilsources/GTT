// Race track in the client (specs/raceworld.md "Trať v klientu"): the P0 track of races.pb plus
// the geometry in metres the world needs (projection of the car, checkpoint points and widths,
// grid and staging). Pure: no DOM, no Babylon.
import type { Race as RacePb } from '../gen/pb/citypack_pb';
import type { Tuning, TuningRace } from '../gen/tuning';
import type { RaceConfig, RaceTrack } from './rules';

export interface Pose {
  x: number;
  y: number;
  heading: number;
}

/** A projection of a point on the track line. */
export interface Projection {
  /** Distance along the lap, metres (0 = start line). */
  s: number;
  /** Distance from the line, metres. */
  dist: number;
  /** Closest point on the line. */
  x: number;
  y: number;
  /** Unit direction of the segment (driving direction). */
  dirX: number;
  dirY: number;
  layer: number;
  seg: number;
}

/** One track of a city as the client drives it. */
export interface TrackDef {
  id: string;
  kind: string;
  /** Index in races.pb (= races.yaml order, part of the protocol). */
  index: number;
  fp: number;
  laps: number;
  lengthM: number;
  /** P0 input (specs/race.md "Trať"). */
  p0: RaceTrack;
  geom: TrackGeom;
  /** Checkpoint points (m), their direction and half road width, cps[0] = the start line. */
  cps: Array<{ s: number; x: number; y: number; dirX: number; dirY: number; layer: number; halfWidth: number }>;
  /** 8 grid slots: row = i ÷ 2 (0 at the front), column = i mod 2. */
  grid: Pose[];
  staging: Pose;
}

/** Group of a layer for drawing and projection: the tunnel (−1) or the rest (ground and bridges). */
export const layerGroup = (layer: number): number => (layer < 0 ? -1 : 0);

/** The closed lap polyline in metres with cumulative lengths. */
export class TrackGeom {
  readonly x: Float64Array;
  readonly y: Float64Array;
  readonly layer: Int8Array;
  /** cum[i] = distance of point i from the start; cum[n] = lap length. */
  readonly cum: Float64Array;
  readonly n: number;

  /** pts: x0, y0, … in metres (a closing duplicate point is dropped); layers per point. */
  constructor(pts: ArrayLike<number>, layers: ArrayLike<number>) {
    let n = pts.length / 2;
    if (n >= 2 && pts[0] === pts[2 * n - 2] && pts[1] === pts[2 * n - 1]) n--;
    this.n = n;
    this.x = new Float64Array(n);
    this.y = new Float64Array(n);
    this.layer = new Int8Array(n);
    for (let i = 0; i < n; i++) {
      this.x[i] = pts[2 * i]!;
      this.y[i] = pts[2 * i + 1]!;
      this.layer[i] = layers[i] ?? 0;
    }
    this.cum = new Float64Array(n + 1);
    for (let i = 0; i < n; i++) {
      const j = (i + 1) % n;
      this.cum[i + 1] = this.cum[i]! + Math.hypot(this.x[j]! - this.x[i]!, this.y[j]! - this.y[i]!);
    }
  }

  get length(): number {
    return this.cum[this.n]!;
  }

  /** s taken mod the lap length. */
  wrap(s: number): number {
    const L = this.length;
    return ((s % L) + L) % L;
  }

  segAt(s0: number): number {
    const s = this.wrap(s0);
    let lo = 0, hi = this.n - 1;
    while (lo < hi) {
      const mid = (lo + hi + 1) >> 1;
      if (this.cum[mid]! <= s) lo = mid;
      else hi = mid - 1;
    }
    return lo;
  }

  /** Point, direction and layer at lap distance s (m). */
  at(s0: number): { x: number; y: number; dirX: number; dirY: number; layer: number; seg: number } {
    const s = this.wrap(s0);
    const i = this.segAt(s), j = (i + 1) % this.n;
    const len = this.cum[i + 1]! - this.cum[i]!;
    const dx = this.x[j]! - this.x[i]!, dy = this.y[j]! - this.y[i]!;
    const t = len > 0 ? (s - this.cum[i]!) / len : 0;
    return { x: this.x[i]! + dx * t, y: this.y[i]! + dy * t, dirX: len > 0 ? dx / len : 1, dirY: len > 0 ? dy / len : 0, layer: this.layer[i]!, seg: i };
  }

  private projectSeg(i: number, px: number, py: number, out: Projection): void {
    const j = (i + 1) % this.n;
    const ax = this.x[i]!, ay = this.y[i]!;
    const dx = this.x[j]! - ax, dy = this.y[j]! - ay;
    const len2 = dx * dx + dy * dy;
    const t = len2 > 0 ? Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / len2)) : 0;
    const x = ax + dx * t, y = ay + dy * t;
    const len = Math.sqrt(len2);
    out.s = this.cum[i]! + len * t;
    out.dist = Math.hypot(px - x, py - y);
    out.x = x;
    out.y = y;
    out.dirX = len > 0 ? dx / len : 1;
    out.dirY = len > 0 ? dy / len : 0;
    out.layer = this.layer[i]!;
    out.seg = i;
  }

  /**
   * Closest point of the segments in the layer group of `layer` (spec "Průmět"); with `hint` only
   * the segments within `window` metres of it along the line (null hint = the whole lap). Falls
   * back to every segment when the group has none.
   */
  project(px: number, py: number, layer: number, hint0: number | null, window: number): Projection {
    const hint = hint0;
    const best: Projection = { s: 0, dist: Infinity, x: 0, y: 0, dirX: 1, dirY: 0, layer: 0, seg: 0 };
    const tmp: Projection = { s: 0, dist: 0, x: 0, y: 0, dirX: 1, dirY: 0, layer: 0, seg: 0 };
    const g = layerGroup(layer);
    const L = this.length;
    const scan = (sameGroup: boolean, hint: number | null): void => {
      for (let i = 0; i < this.n; i++) {
        if (sameGroup && layerGroup(this.layer[i]!) !== g) continue;
        if (hint !== null) {
          // Segment span [cum[i], cum[i+1]] against [hint − window, hint + window] on the loop.
          const a = this.cum[i]!, b = this.cum[i + 1]!;
          const d = (v: number): number => {
            const x = Math.abs(v - hint) % L;
            return Math.min(x, L - x);
          };
          const inside = (hint >= a && hint <= b) || d(a) <= window || d(b) <= window;
          if (!inside) continue;
        }
        this.projectSeg(i, px, py, tmp);
        if (tmp.dist < best.dist) Object.assign(best, tmp);
      }
    };
    scan(true, hint);
    if (best.dist === Infinity) scan(false, hint);
    if (best.dist === Infinity) scan(false, null);
    return best;
  }

  /** Signed distance along the loop from a to b in (−L/2, L/2]. */
  delta(a: number, b: number): number {
    const L = this.length;
    let d = (b - a) % L;
    if (d > L / 2) d -= L;
    if (d <= -L / 2) d += L;
    return d;
  }
}

/** Half width of the kept road nearest to a point, or null (the loader passes the city graph). */
export type HalfWidthAt = (x: number, y: number) => number | null;

/** A track of races.pb as the client drives it (spec "Trať v klientu"). */
export function trackDef(r: RacePb, index: number, rt: TuningRace, halfWidthAt: HalfWidthAt | null): TrackDef {
  // A point equal to the one before it is dropped with its layer (zero-length segments; lengths
  // and checkpoint distances do not change). The closing point stays (P0 drops it).
  const pts: number[] = [];
  const layers: number[] = [];
  for (let i = 0; i < r.points.length / 2; i++) {
    const x = r.points[2 * i]!, y = r.points[2 * i + 1]!;
    if (i > 0 && x === pts[pts.length - 2] && y === pts[pts.length - 1]) continue;
    pts.push(x, y);
    layers.push(r.layers[i] ?? 0);
  }
  const geom = new TrackGeom(pts.map((v) => v / 10), layers);
  const cps = r.checkpoints.map((c) => {
    const p = geom.at(c.sDm / 10);
    const hw = halfWidthAt?.(p.x, p.y) ?? null;
    return { s: c.sDm / 10, x: p.x, y: p.y, dirX: p.dirX, dirY: p.dirY, layer: p.layer, halfWidth: hw ?? rt.gridWidthM / 2 };
  });
  const pose = (s: { x: number; y: number; headingRad: number } | undefined, fb: Pose): Pose =>
    s ? { x: s.x / 10, y: s.y / 10, heading: s.headingRad } : fb;
  const start = geom.at(0);
  const startPose: Pose = { x: start.x, y: start.y, heading: Math.atan2(start.dirY, start.dirX) };
  const grid = r.grid.map((g) => pose(g, startPose));
  while (grid.length < 8) grid.push(startPose);
  return {
    id: r.id, kind: r.kind, index, fp: r.fp >>> 0, laps: Math.max(1, r.laps), lengthM: r.lengthDm / 10,
    p0: { pts, layers, cps: r.checkpoints.map((c) => c.sDm), laps: Math.max(1, r.laps) },
    geom, cps, grid, staging: pose(r.staging, grid[grid.length - 1]!),
  };
}

/** P0 config of specs/race.md "Config" from the tuning and a track (metres × 10, rounded). */
export function raceConfig(t: Tuning, track: RaceTrack | null): RaceConfig {
  const r = t.race, dm = (m: number): number => Math.round(m * 10);
  const c: RaceConfig = {
    field: r.field, offerS: r.offerS, gatherS: r.gatherS, lightsS: r.lightsS, finishWindowS: r.finishWindowS, finishWindowPm: r.finishWindowPm,
    timeCapS: r.timeCapS, clockTolMs: r.clockTolMs, maxDms: Math.round(t.coop.maxSpeedMps * 10), graceS: r.derby.graceS,
    points: [...r.points], license: [...r.license], gridRowDm: dm(r.gridRowM),
    ai: {
      sampleDm: dm(r.ai.sampleM), laneDm: dm(r.ai.laneM), topDms: [...r.ai.topDms], latDms2: [...r.ai.latDms2],
      accDms2: [...r.ai.accDms2], brakeDms2: [...r.ai.brakeDms2], paceSpreadPm: r.ai.paceSpreadPm,
      reactMs: [...r.ai.reactMs], slips: r.ai.slips, slipMs: [...r.ai.slipMs], slipDm: dm(r.ai.slipM),
    },
    derby: {
      hp: r.derby.hp, dvMin: r.derby.dvMin, dmgPerDms: r.derby.dmgPerDms, sidePm: r.derby.sidePm, wallPm: r.derby.wallPm,
      dmgRateS: r.derby.dmgRateS, aiHitsMax: r.derby.aiHitsMax, aiHitMsPerDms: r.derby.aiHitMsPerDms, aiHitMaxMs: r.derby.aiHitMaxMs,
    },
  };
  if (track) c.track = track;
  return c;
}

/**
 * A track from a plain polyline in metres (the synthetic track of scenarios/race, tests): ground
 * layer, checkpoints at the given lap distances, grid slots [x, y, heading] and the staging pose.
 */
export function trackFromLine(
  id: string, ptsM: readonly number[], cpsM: readonly number[], grid: ReadonlyArray<readonly number[]>,
  staging: readonly number[], halfWidth: number, laps: number,
): TrackDef {
  const pts = [...ptsM, ptsM[0]!, ptsM[1]!];
  const geom = new TrackGeom(pts, pts.map(() => 0).slice(0, pts.length / 2));
  const cps = cpsM.map((s) => {
    const p = geom.at(s);
    return { s, x: p.x, y: p.y, dirX: p.dirX, dirY: p.dirY, layer: 0, halfWidth };
  });
  return {
    id, kind: 'short', index: 0, fp: 0, laps, lengthM: geom.length,
    p0: { pts: pts.map((v) => Math.round(v * 10)), layers: pts.map(() => 0).slice(0, pts.length / 2), cps: cpsM.map((s) => Math.round(s * 10)), laps },
    geom, cps, grid: grid.map((g) => ({ x: g[0]!, y: g[1]!, heading: g[2] ?? 0 })),
    staging: { x: staging[0]!, y: staging[1]!, heading: staging[2] ?? 0 },
  };
}
