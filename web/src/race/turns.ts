// Junctions of a race track (specs/raceworld.md "Odbočky"): where the track meets other roads, which
// way it goes on and which exits are wrong. Pure: no DOM, no Babylon.
import type { TuningRace } from '../gen/tuning';
import type { RoadEdge, RoadGraph } from '../world/model';
import { layerGroup, type TrackGeom } from './track';

export type TurnDir = 'left' | 'right' | 'slightLeft' | 'slightRight' | 'straight' | 'uturn';

/** A wrong exit of a junction: the middle of its barrier, the unit direction away, half the road width. */
export interface WrongExit {
  x: number;
  y: number;
  dirX: number;
  dirY: number;
  halfWidth: number;
  layer: number;
}

export interface RaceTurn {
  /** Lap distance of the junction (its first node), m. */
  s: number;
  /** Lap distance of its last node (a junction of several nodes), m. */
  end: number;
  /** Signed change of direction, rad (left positive). */
  angle: number;
  dir: TurnDir;
  exits: WrongExit[];
}

/** The keys of `race` in content/tuning.yaml used here. */
export type TurnTuning = Pick<TuningRace, 'turnProbeM' | 'turnSpanM' | 'turnMergeM' | 'turnSlightRad' | 'turnSharpRad' | 'turnUturnRad' | 'turnSameRad' | 'barrierGapM' | 'barrierWalkM'>;

const wrapPi = (a: number): number => Math.atan2(Math.sin(a), Math.cos(a));

/** Point of an edge `d` metres from its node (`fromNode` = the node is `from`). */
function edgePoint(e: RoadEdge, fromNode: boolean, d: number): { x: number; y: number } {
  const want = Math.min(d, e.length), at = fromNode ? want : e.length - want;
  let i = 0;
  while (i < e.pointCount - 2 && e.cum[i + 1]! < at) i++;
  const l = e.cum[i + 1]! - e.cum[i]!, f = l > 0 ? (at - e.cum[i]!) / l : 0;
  return { x: e.pts[2 * i]! + (e.pts[2 * i + 2]! - e.pts[2 * i]!) * f, y: e.pts[2 * i + 1]! + (e.pts[2 * i + 3]! - e.pts[2 * i + 1]!) * f };
}

export function turnDir(angle: number, t: TurnTuning): TurnDir {
  const a = Math.abs(angle);
  if (a >= t.turnUturnRad) return 'uturn';
  if (a < t.turnSlightRad) return 'straight';
  if (a < t.turnSharpRad) return angle > 0 ? 'slightLeft' : 'slightRight';
  return angle > 0 ? 'left' : 'right';
}

/**
 * Where an exit leaves the track: walks from node `n` along edge `ei` (and on over the straightest
 * next edge) until the point is `gap` metres clear of the track's road; null when it comes back to
 * the track or stays beside it (links inside a junction, parallel carriageways).
 */
function leave(g: TrackGeom, graph: RoadGraph, onTrack: ReadonlySet<number>, n0: number, e0: number, s: number, trackHalf: number, layer: number, t: TurnTuning): WrongExit | null {
  let n = n0, ei = e0, walked = 0;
  for (let guard = 0; guard < 12; guard++) {
    const e = graph.edges[ei]!, from = e.from === n;
    for (let d = 2; d < e.length + 2; d += 2) {
      const at = Math.min(d, e.length), q = edgePoint(e, from, at);
      if (g.project(q.x, q.y, layer, s, 4 * t.turnSpanM).dist >= trackHalf + t.barrierGapM) {
        const b = edgePoint(e, from, Math.max(0, at - 3));
        const l = Math.hypot(q.x - b.x, q.y - b.y) || 1;
        const dx = (q.x - b.x) / l, dy = (q.y - b.y) / l, hw = e.width / 2;
        // Both ends stop at the edge of the track's road, so an oblique barrier never reaches into it.
        const reach = (sign: number): number => {
          let r = 0;
          while (r < hw && g.project(q.x - dy * sign * Math.min(r + 1, hw), q.y + dx * sign * Math.min(r + 1, hw), layer, s, 4 * t.turnSpanM).dist >= trackHalf) r = Math.min(r + 1, hw);
          return r;
        };
        const lo = reach(-1), hi = reach(1), mid = (hi - lo) / 2;
        return { x: q.x - dy * mid, y: q.y + dx * mid, dirX: dx, dirY: dy, halfWidth: (hi + lo) / 2, layer };
      }
      if (walked + at > t.barrierWalkM) return null;
    }
    walked += e.length;
    const m = from ? e.to : e.from;
    if (onTrack.has(m)) return null;
    const a = edgePoint(e, from, Math.max(0, e.length - 6)), b = edgePoint(e, from, e.length);
    const h = Math.atan2(b.y - a.y, b.x - a.x);
    let best = -1, bd = 1.2;
    for (const k of graph.nodeEdges[m]!) {
      if (k === ei) continue;
      const q = edgePoint(graph.edges[k]!, graph.edges[k]!.from === m, 6), dd = Math.abs(wrapPi(Math.atan2(q.y - b.y, q.x - b.x) - h));
      if (dd < bd) [best, bd] = [k, dd];
    }
    if (best < 0) return null;
    n = m;
    ei = best;
  }
  return null;
}

/** Junctions of one lap with at least one wrong exit, by s. */
export function raceTurns(g: TrackGeom, graph: RoadGraph, t: TurnTuning): RaceTurn[] {
  // Nodes on the track: a vertex of the line is a node of the graph (both in dm).
  const key = (x: number, y: number): string => `${Math.round(x * 10)},${Math.round(y * 10)}`;
  const at = new Map<string, number[]>();
  for (let i = 0; i < g.n; i++) {
    const k = key(g.x[i]!, g.y[i]!), l = at.get(k);
    if (l) l.push(i);
    else at.set(k, [i]);
  }
  const nodes: Array<{ n: number; on: number[] }> = [];
  for (let n = 0; n < graph.nodeEdges.length; n++) {
    const on = at.get(key(graph.nodeXY[2 * n]!, graph.nodeXY[2 * n + 1]!));
    if (on) nodes.push({ n, on });
  }
  const onTrack = new Set(nodes.map((v) => v.n));
  const hits: Array<{ s: number; exits: WrongExit[] }> = [];
  for (const { n, on } of nodes) {
    if (graph.nodeEdges[n]!.length < 3) continue;
    for (const i of on) {
      const s = g.cum[i]!, p = g.at(s);
      const back = g.at(s - t.turnProbeM), fwd = g.at(s + t.turnProbeM);
      const hIn = Math.atan2(back.y - p.y, back.x - p.x), hOut = Math.atan2(fwd.y - p.y, fwd.x - p.x);
      const road = graph.nearest(fwd.x, fwd.y, 5, (e) => e.kept);
      const half = (road?.edge.width ?? 8) / 2;
      const exits: WrongExit[] = [];
      for (const ei of graph.nodeEdges[n]!) {
        const e = graph.edges[ei]!, from = e.from === n;
        const layer = from ? e.layerFrom : e.layerTo;
        if (e.stairs || layerGroup(layer) !== layerGroup(p.layer)) continue;
        const q = edgePoint(e, from, t.turnProbeM), h = Math.atan2(q.y - p.y, q.x - p.x);
        if (Math.abs(wrapPi(h - hIn)) < t.turnSameRad || Math.abs(wrapPi(h - hOut)) < t.turnSameRad) continue;
        const x = leave(g, graph, onTrack, n, ei, s, half, layer, t);
        if (x) exits.push(x);
      }
      if (exits.length) hits.push({ s, exits });
    }
  }
  hits.sort((a, b) => a.s - b.s);
  // Nodes close together are one junction (a dual carriageway): one direction from before to after.
  const groups: Array<{ s: number; end: number; exits: WrongExit[] }> = [];
  for (const h of hits) {
    const last = groups[groups.length - 1];
    if (last && h.s - last.end <= t.turnMergeM) {
      last.end = h.s;
      for (const x of h.exits) if (!last.exits.some((o) => Math.hypot(o.x - x.x, o.y - x.y) < 4)) last.exits.push(x);
    } else groups.push({ s: h.s, end: h.s, exits: [...h.exits] });
  }
  const dirAt = (a: number, b: number): number => {
    const p = g.at(a), q = g.at(b);
    return Math.atan2(q.y - p.y, q.x - p.x);
  };
  return groups.map((j) => {
    const angle = wrapPi(dirAt(j.end + t.turnSpanM, j.end + t.turnSpanM + 8) - dirAt(j.s - t.turnSpanM - 8, j.s - t.turnSpanM));
    return { ...j, angle, dir: turnDir(angle, t) };
  });
}

/** Metres along the lap from `s` to a junction; a junction the car is still on counts as 0. */
export function turnAhead(u: RaceTurn, length: number, s: number): number {
  const d = (((u.s - s) % length) + length) % length;
  return d > length - (u.end - u.s) - 5 ? 0 : d;
}

/**
 * The arrow of the HUD: the nearest junction that is not straight on within `show` metres and before
 * the finish (`left` = metres to it); straight without a distance when there is none.
 */
export function nextTurn(turns: readonly RaceTurn[], length: number, s: number, show: number, left: number): { dir: TurnDir; dist: number | null } {
  let best: RaceTurn | null = null, bd = Math.min(show, left);
  for (const u of turns) {
    if (u.dir === 'straight') continue;
    const d = turnAhead(u, length, s);
    if (d < bd) [best, bd] = [u, d];
  }
  return best ? { dir: best.dir, dist: Math.round(bd / 10) * 10 } : { dir: 'straight', dist: null };
}

/**
 * Metres to the finish: `lap` finished laps, the expected checkpoint `next`. Around the start line the
 * checkpoint counts a little before or after the line, so the projection may still be on the other side.
 */
export function trackLeft(laps: number, lap: number, next: number, s: number, length: number): number {
  if (next === 0 && s < length / 2) return Math.max(0, (laps - 1 - lap) * length - s);
  if (next === 1 && s > length / 2) return (laps - lap) * length + length - s;
  return (laps - lap) * length - s;
}

/** Degrees clockwise from straight on, the way the arrow points. */
export const TURN_DEG: Record<TurnDir, number> = { straight: 0, slightRight: 45, right: 90, uturn: 180, left: -90, slightLeft: -45 };
