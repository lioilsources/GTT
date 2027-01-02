import { RoadClass } from '../gen/pb/citypack_pb';
import { tokens } from '../gen/tokens';
import type { Tuning } from '../gen/tuning';
import type { BuildingData } from '../world/chunk';
import type { RoadEdge } from '../world/model';
import { Tris } from './geometry';
import { cityTokenPrefix, rgba, type Rgba } from './palette';

/**
 * Street details of a city (specs/citylook.md v7): wires, bunting, boards without text, awnings,
 * parasols, kerb lines, channels, manholes and the wave promenade. Pure and deterministic, one mesh
 * per chunk; drawing only, nothing collides.
 */
export interface DetailRules {
  wires: number; bundle: number; flags: number; signs: number; signOut: number; signH: number;
  awnings: number; umbrellas: number; kerb: number; canal: number; promenade: number; steam: number;
}

const NARROW = new Set([RoadClass.TERTIARY, RoadClass.RESIDENTIAL, RoadClass.SERVICE]);
const BUSY = new Set([RoadClass.PRIMARY, RoadClass.SECONDARY, RoadClass.TERTIARY]);
const MAIN = new Set([RoadClass.TRUNK, RoadClass.PRIMARY, RoadClass.SECONDARY]);
/** Shape of the small things (presentation, P2), metres. */
const KERB_W = 0.3, KERB_IN = 0.5, POLE_IN = 0.7, STALL_IN = 2.2, SHORE_M = 6, FLAT_STEP = 4;

const perCity = (m: { toJson(): unknown }, id: string): number => (m.toJson() as Record<string, number>)[id] ?? 0;

/** What the city has; null = nothing (off, or no map names it). */
export function detailRules(t: Tuning, id: string): DetailRules | null {
  const d = t.look.details;
  if (!t.look.enabled) return null;
  const on = (m: { toJson(): unknown }): number => (d.enabled ? perCity(m, id) : 0);
  const r: DetailRules = {
    wires: on(d.wires), bundle: perCity(d.wireBundle, id) || 1, flags: on(d.flags), signs: on(d.signs), signOut: perCity(d.signOutM, id), signH: perCity(d.signHM, id),
    awnings: on(d.awnings), umbrellas: on(d.umbrellas), kerb: on(d.kerbLine), canal: on(d.canal), promenade: on(d.promenade),
    steam: d.enabled && t.look.life.enabled ? perCity(t.look.life.steam, id) : 0,
  };
  return r.wires + r.flags + r.signs + r.awnings + r.umbrellas + r.kerb + r.canal + r.promenade + r.steam > 0 ? r : null;
}

/** The generator of the roofs (specs/citylook.md v5), numbers in [0, 1). */
export function unitRng(seed: number): () => number {
  let s = seed >>> 0;
  return () => (s = (Math.imul(s, 1664525) + 1013904223) >>> 0) / 4294967296;
}

export function streetSeed(e: RoadEdge): number {
  return (Math.imul(Math.round(e.pts[0]! * 10), 73856093) ^ Math.imul(Math.round(e.pts[1]! * 10), 19349663)) >>> 0;
}

export function detailStreet(e: RoadEdge): boolean {
  return e.kept && e.layerFrom === 0 && e.layerTo === 0 && !e.tunnel && !e.bridge && !e.stairs && !e.artery;
}

/** Point of a polyline at [s] metres and the unit direction there. */
export function alongEdge(e: RoadEdge, s: number): { x: number; y: number; dx: number; dy: number } {
  const p = e.pts, n = p.length / 2;
  let left = s;
  for (let i = 0; i + 1 < n; i++) {
    const ax = p[2 * i]!, ay = p[2 * i + 1]!, ex = p[2 * i + 2]! - ax, ey = p[2 * i + 3]! - ay, l = Math.hypot(ex, ey);
    if (l < 1e-6) continue;
    if (left <= l || i + 2 === n) {
      const f = Math.min(1, left / l);
      return { x: ax + ex * f, y: ay + ey * f, dx: ex / l, dy: ey / l };
    }
    left -= l;
  }
  return { x: p[0]!, y: p[1]!, dx: 1, dy: 0 };
}

/** Distance from a point to an edge's axis and the nearest point on it. */
function toAxis(e: RoadEdge, x: number, y: number): { d: number; x: number; y: number } {
  const p = e.pts;
  let d = Infinity, bx = 0, by = 0;
  for (let i = 0; i + 3 < p.length; i += 2) {
    const ax = p[i]!, ay = p[i + 1]!, ex = p[i + 2]! - ax, ey = p[i + 3]! - ay;
    const f = Math.min(1, Math.max(0, ((x - ax) * ex + (y - ay) * ey) / (ex * ex + ey * ey || 1)));
    const qx = ax + ex * f, qy = ay + ey * f, q = Math.hypot(x - qx, y - qy);
    if (q < d) { d = q; bx = qx; by = qy; }
  }
  return { d, x: bx, y: by };
}

/** The steaming manhole of a street (shared by the details and the steam), null without one. */
export function manhole(e: RoadEdge, share: number, sidewalkM: number): { x: number; y: number } | null {
  if (share <= 0 || !detailStreet(e)) return null;
  const u = unitRng(streetSeed(e));
  u(); u(); u();
  if (u() >= share || e.length < 30) return null;
  const q = alongEdge(e, e.length / 2), off = Math.max(1, e.width / 2 - sidewalkM) / 4;
  return { x: q.x - q.dy * off, y: q.y + q.dx * off };
}

export interface DetailEnv {
  cityId: string;
  tuning: Tuning;
  night: boolean;
  chunkM: number;
  /** Height of the ground (road surface) at a point. */
  ground(x: number, y: number): number;
  /** Sea or sand there (promenade). */
  shore(x: number, y: number): boolean;
}

export interface DetailCounts { poles: number; flags: number; parasols: number; signs: number; awnings: number; manholes: number }

/** Details of chunk (cx, cy) from its [edges] (RoadGraph.edgesIn) and [buildings]. */
export function streetDetails(cx: number, cy: number, edges: readonly RoadEdge[], buildings: readonly BuildingData[], rules: DetailRules, env: DetailEnv, out: Tris): DetailCounts {
  const d = env.tuning.look.details, side = env.tuning.sidewalkWidthM, n: DetailCounts = { poles: 0, flags: 0, parasols: 0, signs: 0, awnings: 0, manholes: 0 };
  const k = env.night ? d.nightK : 1;
  const col = (hex: string, f = 1): Rgba => { const c = rgba(hex); return [c[0] * k * f, c[1] * k * f, c[2] * k * f, 1]; };
  const x0 = cx * env.chunkM, y0 = cy * env.chunkM;
  const mine = (x: number, y: number): boolean => x >= x0 && x < x0 + env.chunkM && y >= y0 && y < y0 + env.chunkM;
  const streets = edges.filter(detailStreet), roads = edges.filter((e) => e.kept && e.layerFrom === 0 && e.layerTo === 0);
  const carr = (e: RoadEdge): number => Math.max(1, e.width / 2 - side);
  const free = (x: number, y: number, own: RoadEdge): boolean => !roads.some((e) => e !== own && toAxis(e, x, y).d < carr(e));
  const V = (x: number, y: number, z: number, c: Rgba): number => out.vertex(x, y, z, c);
  const face = (p: readonly (readonly [number, number, number])[], c: Rgba): void => {
    const v = p.map((q) => V(q[0], q[1], q[2], c));
    for (let i = 1; i + 1 < v.length; i++) out.tri(v[0]!, v[i]!, v[i + 1]!);
  };
  /** Upright box: centre, half sizes along (dx, dy) and across it. */
  const box = (x: number, y: number, z: number, dx: number, dy: number, hl: number, hw: number, h: number, hex: string, top = 1): void => {
    const c = ([[-hl, -hw], [hl, -hw], [hl, hw], [-hl, hw]] as const).map(([a, b]) => [x + a * dx - b * dy, y + a * dy + b * dx] as const);
    for (let i = 0; i < 4; i++) {
      const a = c[i]!, b = c[(i + 1) % 4]!;
      face([[a[0], a[1], z], [b[0], b[1], z], [b[0], b[1], z + h], [a[0], a[1], z + h]], col(hex, i % 2 === 0 ? 0.86 : 0.72));
    }
    face(c.map((a) => [a[0], a[1], z + h] as const), col(hex, top));
  };
  /** A wire: a flat and an upright ribbon, so it shows from above and from the street. */
  const wire = (ax: number, ay: number, az: number, bx: number, by: number, bz: number, sag: number, w: number): void => {
    const c = col(tokens.colorDetailsWire), l = Math.hypot(bx - ax, by - ay) || 1, nx = (-(by - ay) / l) * (w / 2), ny = ((bx - ax) / l) * (w / 2), N = 4;
    const at = (i: number): [number, number, number] => {
      const f = i / N;
      return [ax + (bx - ax) * f, ay + (by - ay) * f, az + (bz - az) * f - sag * 4 * f * (1 - f)];
    };
    for (let i = 0; i < N; i++) {
      const p = at(i), q = at(i + 1);
      face([[p[0] - nx, p[1] - ny, p[2]], [q[0] - nx, q[1] - ny, q[2]], [q[0] + nx, q[1] + ny, q[2]], [p[0] + nx, p[1] + ny, p[2]]], c);
      face([[p[0], p[1], p[2] - w / 2], [q[0], q[1], q[2] - w / 2], [q[0], q[1], q[2] + w / 2], [p[0], p[1], p[2] + w / 2]], c);
    }
  };
  /** A strip on the ground between two offsets left of the axis, cut where another street crosses. */
  const strip = (e: RoadEdge, from: number, to: number, o0: number, o1: number, hex: string, lift = 0): void => {
    const c = col(hex), N = Math.max(1, Math.ceil((to - from) / FLAT_STEP));
    for (let i = 0; i < N; i++) {
      const a = alongEdge(e, from + ((to - from) * i) / N), b = alongEdge(e, from + ((to - from) * (i + 1)) / N), o = (o0 + o1) / 2;
      const mx = (a.x + b.x) / 2 - a.dy * o, my = (a.y + b.y) / 2 + a.dx * o;
      if (!mine(mx, my) || !free(mx, my, e)) continue;
      const P = (q: typeof a, off: number): [number, number, number] => {
        const x = q.x - q.dy * off, y = q.y + q.dx * off;
        return [x, y, env.ground(x, y) + lift];
      };
      face([P(a, o0), P(b, o0), P(b, o1), P(a, o1)], c);
    }
  };

  for (const e of streets) {
    const u = unitRng(streetSeed(e)), uWires = u(), uFlags = u(), uKerb = u();
    u();
    const left = u() < 0.5 ? 1 : -1;
    const half = e.width / 2, c0 = carr(e), from = d.clearM, to = e.length - d.clearM, run = to - from;
    if (run > 4) {
      if (rules.canal > 0 && MAIN.has(e.roadClass)) {
        for (const s of [1, -1]) {
          strip(e, from, to, s * c0, s * (c0 + d.canalWM + 0.3), tokens.colorDetailsCanalEdge);
          strip(e, from, to, s * (c0 + 0.15), s * (c0 + 0.15 + d.canalWM), tokens.colorDetailsCanal, 0.01);
        }
      }
      if (uKerb < rules.kerb && (NARROW.has(e.roadClass) || BUSY.has(e.roadClass))) {
        for (const s of [1, -1]) strip(e, from, to, s * (c0 - KERB_IN - KERB_W), s * (c0 - KERB_IN), tokens.colorDetailsKerbLine);
      }
      if (rules.promenade > 0) {
        for (const s of [1, -1]) {
          const m = Math.max(1, Math.floor(run / 1.5));
          for (let i = 0; i < m; i++) {
            const a = alongEdge(e, from + (run * i) / m), b = alongEdge(e, from + (run * (i + 1)) / m), sh = s * (half + SHORE_M);
            const mx = a.x - a.dy * s * (half - side / 2), my = a.y + a.dx * s * (half - side / 2);
            if (!mine(mx, my) || !env.shore(a.x - a.dy * sh, a.y + a.dx * sh) || !free(mx, my, e)) continue;
            const P = (q: typeof a, off: number, lift: number): [number, number, number] => {
              const x = q.x - q.dy * s * off, y = q.y + q.dx * s * off;
              return [x, y, env.ground(x, y) + lift];
            };
            const lo = c0 + 0.2, hi = half - 0.1, w = (hi - lo) / 5;
            face([P(a, lo, 0), P(b, lo, 0), P(b, hi, 0), P(a, hi, 0)], col(tokens.colorDetailsWaveLight));
            const wave = (j: number): number => 0.8 * w * Math.sin((2 * Math.PI * (from + (run * j) / m)) / 9);
            for (const o of [lo + w, lo + 3 * w]) {
              const p = o + wave(i), q = o + wave(i + 1);
              face([P(a, p, 0.01), P(b, q, 0.01), P(b, q + w, 0.01), P(a, p + w, 0.01)], col(tokens.colorDetailsWaveDark));
            }
          }
        }
      }
    }
    const hole = manhole(e, rules.steam, side);
    if (hole && mine(hole.x, hole.y)) {
      out.disc(hole.x, hole.y, 0.5, env.ground(hole.x, hole.y) + 0.01, col(tokens.colorLifeManhole), 8);
      n.manholes++;
    }
    if (run < 10) continue;
    if (uWires < rules.wires && NARROW.has(e.roadClass)) {
      const m = Math.max(1, Math.round(run / d.poleStepM)), w = 0.1 * rules.bundle, h = d.poleHM;
      const pole = (i: number): { x: number; y: number; z: number; ok: boolean; dx: number; dy: number } => {
        const q = alongEdge(e, from + (run * i) / m), o = left * (half - POLE_IN), x = q.x - q.dy * o, y = q.y + q.dx * o;
        return { x, y, z: env.ground(x, y), ok: free(x, y, e), dx: q.dx, dy: q.dy };
      };
      let a = pole(0);
      for (let i = 0; i <= m; i++) {
        const b = i < m ? pole(i + 1) : null;
        if (a.ok && mine(a.x, a.y)) {
          box(a.x, a.y, a.z, a.dx, a.dy, 0.13, 0.13, h, tokens.colorDetailsPole);
          box(a.x, a.y, a.z + h - 0.9, a.dx, a.dy, 0.08, 1, 0.14, tokens.colorDetailsPole);
          n.poles++;
          if (b?.ok) {
            for (const s of [-0.9, 0.9]) wire(a.x - a.dy * s, a.y + a.dx * s, a.z + h - 0.7, b.x - b.dy * s, b.y + b.dx * s, b.z + h - 0.7, 0.9, w);
            if (rules.bundle > 2) wire(a.x, a.y, a.z + h - 1.8, b.x, b.y, b.z + h - 1.8, 1.1, w * 1.4);
          }
          if (i % 2 === 0) {
            const x = a.x + a.dy * left * 2 * (half - POLE_IN), y = a.y - a.dx * left * 2 * (half - POLE_IN);
            wire(a.x, a.y, a.z + h - 0.3, x, y, env.ground(x, y) + h - 1.5, 0.7, w);
          }
        }
        if (b) a = b;
      }
    }
    if (uFlags < rules.flags && NARROW.has(e.roadClass)) {
      const colors = tokens.colorDetailsFlags, m = Math.max(1, Math.floor(run / d.flagStepM));
      for (let i = 0; i <= m; i++) {
        const q = alongEdge(e, from + (run * i) / m);
        if (!mine(q.x, q.y) || !free(q.x, q.y, e)) continue;
        const z = env.ground(q.x, q.y) + d.flagHM, N = Math.max(2, Math.floor((2 * half) / 1.5)), sag = 1.3;
        const at = (f: number): [number, number, number] => [q.x - q.dy * half * (1 - 2 * f), q.y + q.dx * half * (1 - 2 * f), z - sag * 4 * f * (1 - f)];
        const a = at(0), b = at(1);
        wire(a[0], a[1], z, b[0], b[1], z, sag, 0.07);
        for (let j = 0; j < N; j++) {
          const p = at((j + 0.12) / N), r = at((j + 0.88) / N), t = at((j + 0.5) / N);
          face([p, r, [t[0] + q.dx * 0.8, t[1] + q.dy * 0.8, t[2] - 1]], col(colors[(j + i) % colors.length]!));
        }
        n.flags++;
      }
    }
    if (rules.umbrellas > 0 && BUSY.has(e.roadClass)) {
      const colors = tokens.colorDetailsUmbrellas, m = Math.max(1, Math.floor(run / d.umbrellaStepM)), r = d.umbrellaRM;
      for (let i = 0; i <= m; i++) {
        for (const s of [1, -1]) {
          const take = u() < rules.umbrellas, c = Math.floor(u() * colors.length);
          if (!take) continue;
          const q = alongEdge(e, from + (run * i) / m), o = s * (half - STALL_IN), x = q.x - q.dy * o, y = q.y + q.dx * o;
          if (!mine(x, y) || !free(x, y, e)) continue;
          const z = env.ground(x, y), a = col(colors[c]!), b = col(colors[(c + 5) % colors.length]!, 0.96), rim: [number, number, number][] = [];
          for (let j = 0; j < 8; j++) rim.push([x + r * Math.cos((j * Math.PI) / 4), y + r * Math.sin((j * Math.PI) / 4), z + 2.3]);
          for (let j = 0; j < 8; j++) face([[x, y, z + 2.95], rim[j]!, rim[(j + 1) % 8]!], j % 2 === 0 ? a : b);
          box(x, y, z, q.dx, q.dy, 0.05, 0.05, 2.9, tokens.colorDetailsPole);
          box(x, y, z, q.dx, q.dy, 0.9, 0.45, 0.95, tokens.colorDetailsStall);
          n.parasols++;
        }
      }
    }
  }

  if (rules.signs > 0 || rules.awnings > 0) {
    const tk = tokens as unknown as Record<string, unknown>, neon = (tk[cityTokenPrefix(env.cityId) + 'Neon'] as string[] | undefined) ?? [...tokens.colorDetailsFlags];
    for (const b of buildings) {
      if (b.landmark > 0 || b.minHeight > 0.5 || b.height < 6) continue;
      const u = unitRng(b.seed), sign = u() < rules.signs, awning = u() < rules.awnings, uc = u(), up = u();
      if (!sign && !awning) continue;
      const w = streetWall(b, streets, d.wallReachM);
      if (!w) continue;
      const z = b.baseZ ?? 0;
      if (awning) {
        const len = Math.min(w.len - 1, 12), stripes = Math.max(2, Math.round(len / 0.9)), zt = z + d.awningZM, zb = zt - 0.6, o = d.awningOutM;
        const main = tokens.colorDetailsAwnings[Math.floor(uc * tokens.colorDetailsAwnings.length)]!;
        const at = (f: number, off: number): [number, number] => {
          const s = (w.len - len) / 2 + len * f;
          return [w.ax + w.dx * s + w.nx * off, w.ay + w.dy * s + w.ny * off];
        };
        for (let i = 0; i < stripes; i++) {
          const hex = i % 2 === 0 ? main : tokens.colorDetailsAwningStripe;
          const a = at(i / stripes, 0.05), c = at((i + 1) / stripes, 0.05), e = at((i + 1) / stripes, o), f = at(i / stripes, o);
          face([[a[0], a[1], zt], [c[0], c[1], zt], [e[0], e[1], zb], [f[0], f[1], zb]], col(hex));
          face([[f[0], f[1], zb], [e[0], e[1], zb], [e[0], e[1], zb - 0.35], [f[0], f[1], zb - 0.35]], col(hex, 0.85));
        }
        n.awnings++;
      }
      const z0 = rules.signH > 3 ? 4 : 6.5;
      if (sign && b.height >= z0 + 1) {
        const h = Math.min(rules.signH, b.height + 1 - z0), s = w.len * (0.2 + 0.6 * up), hl = rules.signOut / 2;
        const x = w.ax + w.dx * s + w.nx * (0.3 + hl), y = w.ay + w.dy * s + w.ny * (0.3 + hl), hex = neon[Math.floor(uc * neon.length)]!;
        box(x, y, z + z0, w.nx, w.ny, hl, 0.22, h, tokens.colorDetailsSignFrame);
        // The board itself shines at night; its edge from above too.
        const shine = (f: number): Rgba => { const c = rgba(hex); return [c[0] * f, c[1] * f, c[2] * f, 1]; };
        const m = 0.15, L = hl - m;
        for (const o of [0.24, -0.24]) {
          const px = x + w.dx * o, py = y + w.dy * o;
          face([[px - w.nx * L, py - w.ny * L, z + z0 + m], [px + w.nx * L, py + w.ny * L, z + z0 + m], [px + w.nx * L, py + w.ny * L, z + z0 + h - m], [px - w.nx * L, py - w.ny * L, z + z0 + h - m]], shine(0.95));
        }
        const c = ([[-L, -0.2], [L, -0.2], [L, 0.2], [-L, 0.2]] as const).map(([p, q]) => [x + w.nx * p + w.dx * q, y + w.ny * p + w.dy * q, z + z0 + h + 0.02] as const);
        face(c, shine(1));
        n.signs++;
      }
    }
  }
  return n;
}

export interface StreetWall { ax: number; ay: number; dx: number; dy: number; nx: number; ny: number; len: number; gap: number }

/** The wall of [b] facing the nearest street within [reach] of its corridor (at least 4 m long). */
export function streetWall(b: BuildingData, streets: readonly RoadEdge[], reach: number): StreetWall | null {
  const n = b.ringEnds[0]!, xy = b.xy;
  let best: StreetWall | null = null;
  const near = streets.filter((e) => toAxis(e, b.cx, b.cy).d - e.width / 2 <= reach + b.radius);
  if (near.length === 0) return null;
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n, ax = xy[2 * i]!, ay = xy[2 * i + 1]!, ex = xy[2 * j]! - ax, ey = xy[2 * j + 1]! - ay, len = Math.hypot(ex, ey);
    if (len < 4) continue;
    const dx = ex / len, dy = ey / len, nx = dy, ny = -dx, mx = ax + ex / 2, my = ay + ey / 2;
    for (const e of near) {
      const q = toAxis(e, mx, my), gap = q.d - e.width / 2;
      if (gap > reach || (best && gap >= best.gap - 1e-6) || (q.x - mx) * nx + (q.y - my) * ny < 0.7 * q.d) continue;
      best = { ax, ay, dx, dy, nx, ny, len, gap };
    }
  }
  return best;
}
