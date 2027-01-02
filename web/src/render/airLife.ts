import { WaterClass } from '../gen/pb/citypack_pb';
import { tokens } from '../gen/tokens';
import type { Tuning } from '../gen/tuning';
import type { City, RoadEdge } from '../world/model';
import type { NatureMap, Tree } from '../world/nature';
import { Tris } from './geometry';
import { rgba, type Rgba } from './palette';
import { alongEdge, detailStreet, manhole, unitRng } from './streetDetails';
import { treeKind, TREE_SHAPES, type TreeLook } from './treeShapes';

/**
 * Life in the air (specs/citylook.md v6): birds, petals, steam, spray, glitter. Every position is a
 * function of the game time and the place; only the nearby places are remembered, found again after
 * the car moved.
 */
type Kind = 'gulls' | 'kites' | 'pigeons';
const KINDS: readonly Kind[] = ['gulls', 'kites', 'pigeons'];
interface Spot { x: number; y: number; z: number; nx: number; ny: number; seed: number }
/** Places are searched again after this many metres. */
const MOVE_M = 20;
const TAU = 2 * Math.PI;
const frac = (v: number): number => v - Math.floor(v);

export interface LifeView {
  /** Axes of a soft puff facing the eye: right (ground) and up. */
  rx: number; ry: number; ux: number; uy: number; uz: number;
}

/** 0–1: how much of the life shows in this weather. */
export function lifeStrength(rain: number, fog: number, clearMin: number): number {
  return Math.min(1, Math.max(0, 1 - (rain + fog) / Math.max(clearMin, 1e-3)));
}

export function cellSeed(cx: number, cy: number): number {
  return (Math.imul(cx, 73856093) ^ Math.imul(cy, 19349663)) >>> 0;
}

export class AirLife {
  private readonly birds: { kind: Kind; share: number } | null;
  private readonly petals: number;
  private readonly steam: number;
  private readonly spray: number;
  private readonly glitter: number;
  private at: { x: number; y: number; v: number } | null = null;
  private holes: Spot[] = [];
  private waves: Spot[] = [];
  private sparks: Spot[] = [];
  private blossoms: Spot[] = [];
  /** Things drawn in the last frame. */
  count = 0;

  constructor(readonly city: City, readonly nature: NatureMap, readonly t: Tuning, readonly look: TreeLook | null, readonly height: (x: number, y: number) => number) {
    const l = t.look.life, on = t.look.enabled && l.enabled;
    const of = (m: { toJson(): unknown }): number => (on ? ((m.toJson() as Record<string, number>)[city.id] ?? 0) : 0);
    const kind = KINDS.find((k) => of(l[k]) > 0);
    this.birds = kind ? { kind, share: of(l[kind]) } : null;
    this.petals = look?.blossom ? of(l.petals) : 0;
    this.steam = of(l.steam);
    this.spray = of(l.spray);
    this.glitter = of(l.glitter);
  }

  get idle(): boolean {
    return !this.birds && this.petals + this.steam + this.spray + this.glitter <= 0;
  }

  /** The places around the car; [version] changes with the loaded chunks. */
  private search(x: number, y: number, version: number): void {
    if (this.at && this.at.v === version && Math.hypot(x - this.at.x, y - this.at.y) < MOVE_M) return;
    this.at = { x, y, v: version };
    const l = this.t.look.life, r = l.radiusM, side = this.t.sidewalkWidthM, near = (p: { x: number; y: number }): number => Math.hypot(p.x - x, p.y - y);
    const byDist = (s: Spot[]): Spot[] => s.filter((p) => near(p) < r).sort((a, b) => near(a) - near(b));
    const spot = (px: number, py: number, seed: number, nx = 0, ny = 0): Spot => ({ x: px, y: py, z: this.height(px, py), nx, ny, seed });
    this.holes = [];
    this.waves = [];
    if (this.steam + this.spray > 0) {
      const g = this.city.graph, cm = this.city.chunkM, seen = new Set<number>();
      for (let cx = Math.floor((x - r) / cm); cx <= Math.floor((x + r) / cm); cx++) {
        for (let cy = Math.floor((y - r) / cm); cy <= Math.floor((y + r) / cm); cy++) for (const i of g.edgesIn(cx, cy, cm)) seen.add(i);
      }
      for (const i of seen) {
        const e = g.edges[i]!;
        const h = manhole(e, this.steam, side);
        if (h) this.holes.push(spot(h.x, h.y, i));
        if (this.spray > 0) this.seaFront(e, x, y, r, spot);
      }
      this.holes = byDist(this.holes);
      this.waves = byDist(this.waves);
    }
    this.sparks = [];
    if (this.glitter > 0) {
      const c = l.glitterCellM, R = Math.min(r, 110);
      for (let i = Math.floor((x - R) / c); i <= (x + R) / c; i++) {
        for (let j = Math.floor((y - R) / c); j <= (y + R) / c; j++) {
          const u = unitRng(cellSeed(i, j)), take = u() < this.glitter, px = (i + u()) * c, py = (j + u()) * c;
          const w = take ? this.nature.waterAt(px, py) : null;
          if (w && w.cls !== WaterClass.WATER_SMALL && w.cls !== WaterClass.WATER_CANAL) this.sparks.push({ x: px, y: py, z: w.z, nx: 0, ny: 0, seed: cellSeed(i, j) });
        }
      }
      this.sparks = byDist(this.sparks);
    }
    this.blossoms = [];
    if (this.petals > 0) {
      const trees: Tree[] = this.nature.treesNear(x, y, l.petalRadiusM, []);
      for (const tr of trees) if (treeKind(this.look, tr.jitter, tr.size) === 'blossom') this.blossoms.push(spot(tr.x, tr.y, cellSeed(Math.round(tr.x * 10), Math.round(tr.y * 10)), tr.size));
      this.blossoms = byDist(this.blossoms);
    }
  }

  private seaFront(e: RoadEdge, x: number, y: number, r: number, spot: (x: number, y: number, seed: number, nx: number, ny: number) => Spot): void {
    if (!detailStreet(e)) return;
    const step = this.t.look.life.sprayStepM, u = unitRng(cellSeed(Math.round(e.pts[0]! * 10), Math.round(e.pts[1]! * 10)));
    for (let s = step / 2; s < e.length; s += step) {
      const q = alongEdge(e, s), take = u() < this.spray, seed = Math.floor(u() * 4294967296);
      if (!take || Math.hypot(q.x - x, q.y - y) > r) continue;
      for (const d of [1, -1]) {
        const nx = -q.dy * d, ny = q.dx * d, o = e.width / 2;
        if (this.nature.waterAt(q.x + nx * (o + 6), q.y + ny * (o + 6))?.cls === WaterClass.WATER_SEA) this.waves.push(spot(q.x + nx * o, q.y + ny * o, seed, nx, ny));
      }
    }
  }

  /** Triangles of this frame at game time [time]; [k] = lifeStrength. */
  build(out: Tris, x: number, y: number, version: number, time: number, k: number, night: boolean, v: LifeView): void {
    this.count = 0;
    if (k <= 0 || this.idle) return;
    this.search(x, y, version);
    const l = this.t.look.life, max = l.max;
    const col = (hex: string, a = 1): Rgba => { const c = rgba(hex); return [c[0], c[1], c[2], c[3] * a * k]; };
    /** A soft disc facing the eye: full in the middle, nothing at the rim. */
    const puff = (px: number, py: number, pz: number, r: number, c: Rgba): void => {
      const m = out.vertex(px, py, pz, c), e: Rgba = [c[0], c[1], c[2], 0];
      for (let i = 0; i < 8; i++) {
        const a = r * Math.cos((i * TAU) / 8), b = r * Math.sin((i * TAU) / 8);
        out.vertex(px + v.rx * a + v.ux * b, py + v.ry * a + v.uy * b, pz + v.uz * b, e);
      }
      for (let i = 0; i < 8; i++) out.tri(m, m + 1 + i, m + 1 + ((i + 1) % 8));
    };
    if (this.birds && !night) this.flock(out, x, y, time, col);
    for (const s of this.holes) {
      if (this.count + l.steamPuffs > max) break;
      for (let i = 0; i < l.steamPuffs; i++) {
        const f = frac(time / 4 + i / l.steamPuffs + s.seed * 0.37), a = Math.sin(Math.PI * Math.min(1, f * 1.1));
        puff(s.x + f * 1.2 * Math.sin(s.seed + i), s.y + f * 1.2 * Math.cos(s.seed * 1.7), s.z + 0.3 + f * l.steamHM, 0.8 + 2.2 * f, col(tokens.colorLifeSteam, Math.max(0, a)));
        this.count++;
      }
    }
    for (const s of this.waves) {
      if (this.count + 6 > max) break;
      const f = (frac(time / l.sprayPeriodS + (s.seed % 997) / 997) * l.sprayPeriodS) / 1.8;
      if (f >= 1) continue;
      const u = unitRng(s.seed);
      for (let i = 0; i < 6; i++) {
        const side = (u() - 0.5) * 7, reach = 1 + u() * 5, top = l.sprayHM * (0.55 + 0.45 * u());
        puff(s.x - s.nx * reach * f - s.ny * side, s.y - s.ny * reach * f + s.nx * side, s.z + 0.4 + top * 4 * f * (1 - f), 0.7 + 1.1 * f, col(tokens.colorLifeSpray, 1 - f * f));
        this.count++;
      }
    }
    const blossom = this.look?.blossom;
    if (blossom) {
      const ts = this.t.nature.treeSizes, size = [ts.s, ts.m, ts.l], shape = TREE_SHAPES.blossom;
      for (const s of this.blossoms) {
        if (this.count + this.petals > max) break;
        const c = size[s.nx] ?? size[1]!;
        for (let i = 0; i < this.petals; i++) {
          const ph = time / l.petalFallS + i / this.petals + (s.seed % 101) / 101, f = frac(ph), u = unitRng(s.seed + i * 7919 + Math.floor(ph));
          const a = u() * TAU, r = c.crownR * (0.5 + 0.7 * u()), sway = 0.7 * Math.sin(f * 9 + a), px = s.x + r * Math.cos(a) + sway, py = s.y + r * Math.sin(a) + f * 1.5;
          const pz = s.z + c.height * shape.bot * (1 - f) + 0.1, t = f * 11 + a, w = 0.24, h = 0.16;
          const q: Rgba = [blossom[0], blossom[1], blossom[2], k * Math.min(1, 4 * (1 - f))];
          const ax = Math.cos(t) * w, ay = Math.sin(t) * w, bz = Math.sin(t * 1.3) * h, b0 = out.vertex(px - ax, py - ay, pz - bz, q);
          out.vertex(px + ay * 0.7, py - ax * 0.7, pz + bz, q);
          out.vertex(px + ax, py + ay, pz - bz, q);
          out.vertex(px - ay * 0.7, py + ax * 0.7, pz + bz, q);
          out.tri(b0, b0 + 1, b0 + 2);
          out.tri(b0, b0 + 2, b0 + 3);
          this.count++;
        }
      }
    }
    if (!night) {
      for (const s of this.sparks) {
        if (this.count >= max) break;
        const f = frac(time / 2.6 + (s.seed % 1009) / 1009);
        if (f > 0.35) continue;
        const a = Math.sin((f / 0.35) * Math.PI), r = 0.9 * a + 0.2, c = col(tokens.colorLifeGlitter, a), e: Rgba = [c[0], c[1], c[2], 0];
        // A four-pointed star: long thin arms to the sides and up.
        const m = out.vertex(s.x, s.y, s.z + 0.35, c);
        for (let i = 0; i < 8; i++) {
          const q = i % 2 === 0 ? r : r * 0.16, p = q * Math.cos((i * TAU) / 8), g = q * Math.sin((i * TAU) / 8);
          out.vertex(s.x + v.rx * p + v.ux * g, s.y + v.ry * p + v.uy * g, s.z + 0.35 + v.uz * g, i % 2 === 0 ? e : c);
        }
        for (let i = 0; i < 8; i++) out.tri(m, m + 1 + i, m + 1 + ((i + 1) % 8));
        this.count++;
      }
    }
  }

  private flock(out: Tris, x: number, y: number, time: number, col: (hex: string, a?: number) => Rgba): void {
    const l = this.t.look.life, { kind, share } = this.birds!, c = l.birdCellM, r = l.radiusM, span = l.birdSpanM[kind], z0 = l.birdZM[kind];
    const color = col(kind === 'gulls' ? tokens.colorLifeGull : kind === 'kites' ? tokens.colorLifeKite : tokens.colorLifePigeon);
    for (let i = Math.floor((x - r) / c); i <= (x + r) / c; i++) {
      for (let j = Math.floor((y - r) / c); j <= (y + r) / c; j++) {
        const u = unitRng(cellSeed(i, j));
        if (u() >= share) continue;
        const px = (i + 0.2 + 0.6 * u()) * c, py = (j + 0.2 + 0.6 * u()) * c, ph = u() * TAU, dir = u() < 0.5 ? 1 : -1, tilt = u() * TAU;
        const n = kind === 'pigeons' ? l.flock : kind === 'gulls' ? 2 : 1, ground = Math.max(this.height(px, py), this.height(x, y));
        for (let b = 0; b < n && this.count < l.max; b++) {
          const w = kind === 'pigeons' ? 0.42 : kind === 'gulls' ? 0.16 : 0.24, a0 = ph + dir * time * w + (kind === 'gulls' ? b * 2.4 : 0);
          // Position along the path and a moment later for the heading.
          const at = (a: number): [number, number] => {
            const [p, q] = kind === 'gulls' ? [46 * Math.sin(a), 20 * Math.sin(2 * a)] : kind === 'kites' ? [24 * Math.cos(a), 24 * Math.sin(a)] : [38 * Math.cos(a), 22 * Math.sin(a)];
            return [px + p * Math.cos(tilt) - q * Math.sin(tilt), py + p * Math.sin(tilt) + q * Math.cos(tilt)];
          };
          const [ax, ay] = at(a0), [bx, by] = at(a0 + dir * 0.02), h = Math.hypot(bx - ax, by - ay) || 1, fx = (bx - ax) / h, fy = (by - ay) / h;
          const ox = kind === 'pigeons' ? ((b * 37) % 7) - 3 : 0, oy = kind === 'pigeons' ? ((b * 23) % 5) - 2 : 0;
          const z = ground + z0 + (kind === 'pigeons' ? ((b * 11) % 4) * 0.7 : 0) + 1.5 * Math.sin(a0 * 1.7);
          const flap = kind === 'kites' ? 0.18 : kind === 'gulls' ? 0.14 + 0.14 * Math.max(0, Math.sin(time * 0.7 + b)) * Math.sin(time * 9 + b) : 0.45 * Math.sin(time * 16 + b * 1.9);
          bird(out, ax + fx * ox - fy * oy, ay + fy * ox + fx * oy, z, fx, fy, span, flap * span, color);
          this.count++;
        }
      }
    }
  }
}

/** A bird: body and two bent wings (tips at [lift] over the shoulders), heading (fx, fy). */
export function bird(out: Tris, x: number, y: number, z: number, fx: number, fy: number, span: number, lift: number, c: Rgba): void {
  const p = (f: number, s: number, h: number, k: number): number => out.vertex(x + fx * f - fy * s, y + fy * f + fx * s, z + h, [c[0] * k, c[1] * k, c[2] * k, c[3]]);
  const w = span / 2, b = span * 0.2;
  const nose = p(b * 1.3, 0, 0, 1), tail = p(-b * 1.5, 0, 0, 0.9), l = p(-b * 0.1, b * 0.42, 0, 0.95), r = p(-b * 0.1, -b * 0.42, 0, 0.95);
  out.tri(nose, l, tail);
  out.tri(nose, tail, r);
  for (const s of [1, -1]) {
    const a = p(b * 0.6, 0, 0, 0.95), m = p(b * 0.75, s * w * 0.5, lift * 0.75, 0.92), t = p(-b * 0.35, s * w, lift, 0.8), e = p(-b * 0.5, s * w * 0.45, lift * 0.6, 0.88), d = p(-b * 0.5, 0, 0, 0.9);
    out.tri(a, m, e);
    out.tri(a, e, d);
    out.tri(m, t, e);
  }
}
