import { VertexBuffer } from '@babylonjs/core/Buffers/buffer';
import { Material } from '@babylonjs/core/Materials/material';
import { StandardMaterial } from '@babylonjs/core/Materials/standardMaterial';
import { Color3 } from '@babylonjs/core/Maths/math.color';
import { Mesh } from '@babylonjs/core/Meshes/mesh';
import { VertexData } from '@babylonjs/core/Meshes/mesh.vertexData';
import type { Scene } from '@babylonjs/core/scene';

import { tokens } from '../gen/tokens';
import type { Tuning, TuningModelsCableway, TuningModelsSilhouette } from '../gen/tuning';
import { cablePoint, cablewaySpans, cabinPoses, distanceScale, hazeAt, pullScale, silhouetteReach, type CablePoint, type CableSpan } from '../world/cableway';
import type { CablewayData, SilhouetteData } from '../world/models';
import { Tris } from './geometry';
import { rgba, type Palette, type Rgba } from './palette';
import { WORLD_LAYER } from './risograph';

/**
 * Far scenery of the 3D views (specs/models.md v10): the Corcovado statue with its massif
 * ("Vzdálená silueta") and the Sugarloaf cable car ("Lanovka"). Both are pulled in towards the eye
 * (a homothety centred in the eye: same picture, shorter depth) so they stand before the sky past
 * the end of the scene fog, and take a capped haze instead of that fog. Drawn only in the chase
 * and cockpit views outside tunnels. One mesh per silhouette and one for all cableways; nothing is
 * allocated per frame.
 */

/** Colour change below which the haze is not rewritten (a fraction of one 8-bit step). */
const HAZE_EPS = 1 / 512;
/** Statue scale change below which its vertices are not rewritten. */
const SCALE_EPS = 1e-3;

/** Flat per-face light as landmark models (modelGeometry.ts): walls by the sun, tops by roofLight. */
export function faceLight(pal: Palette, nx: number, ny: number, nz: number): number {
  const nl = Math.hypot(nx, ny, nz);
  if (nl < 1e-9) return pal.ambient;
  const nh = Math.hypot(nx, ny);
  const wall = pal.ambient + (1 - pal.ambient) * (nh > 1e-9 ? Math.max(0, (nx * pal.sunX + ny * pal.sunY) / nh) : 0);
  const t = Math.abs(nz) / nl;
  return (1 - t) * wall + t * pal.roofLight;
}

/** The chase view's horizon (fog) colour of the palette (farRing.ts fogColor, from the tokens). */
export function horizonColor(pal: Palette): Rgba {
  return rgba(pal.night ? tokens.colorWorldSkyNightHorizon : tokens.colorWorldSkyHorizon);
}

function material(name: string, scene: Scene, cull: boolean): StandardMaterial {
  const m = new StandardMaterial(name, scene);
  m.disableLighting = true;
  m.emissiveColor = Color3.White();
  m.diffuseColor = Color3.Black();
  m.specularColor = Color3.Black();
  m.backFaceCulling = cull;
  m.sideOrientation = Material.ClockWiseSideOrientation;
  // The scene fog would cover everything past FOG_END_M: the haze is mixed into the colours instead.
  m.fogEnabled = false;
  return m;
}

function newMesh(name: string, scene: Scene, mat: Material): Mesh {
  const mesh = new Mesh(name, scene);
  mesh.material = mat;
  mesh.isPickable = false;
  mesh.alwaysSelectAsActiveMesh = true;
  mesh.applyFog = false;
  mesh.layerMask = WORLD_LAYER;
  mesh.setEnabled(false);
  return mesh;
}

/**
 * Silhouette triangles in world metres, flat-shaded with the palette: the statue first, then the
 * massif (two triangles per cell, diagonal south-west → north-east). Returns the statue's vertex
 * count; the rest is massif.
 */
export function silhouetteTris(s: SilhouetteData, pal: Palette, out: Tris): number {
  const statue = rgba(pal.night ? tokens.colorSilhouetteNightStatue : tokens.colorSilhouetteDayStatue);
  const massif = rgba(pal.night ? tokens.colorSilhouetteNightMassif : tokens.colorSilhouetteDayMassif);
  const P = s.pos;
  const tri = (ax: number, ay: number, az: number, bx: number, by: number, bz: number, cx: number, cy: number, cz: number, c: Rgba): void => {
    const ux = bx - ax, uy = by - ay, uz = bz - az, vx = cx - ax, vy = cy - ay, vz = cz - az;
    const nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
    if (Math.hypot(nx, ny, nz) < 1e-9) return;
    const k = faceLight(pal, nx, ny, nz);
    const col: Rgba = [Math.min(1, c[0] * k), Math.min(1, c[1] * k), Math.min(1, c[2] * k), 1];
    out.tri(out.vertex(ax, ay, az, col), out.vertex(bx, by, bz, col), out.vertex(cx, cy, cz, col));
  };
  for (let k = 0; k + 2 < s.tris.length; k += 3) {
    const a = 3 * s.tris[k]!, b = 3 * s.tris[k + 1]!, c = 3 * s.tris[k + 2]!;
    if (Math.max(a, b, c) + 2 >= P.length) continue;
    tri(P[a]!, P[a + 1]!, P[a + 2]!, P[b]!, P[b + 1]!, P[b + 2]!, P[c]!, P[c + 1]!, P[c + 2]!, statue);
  }
  const statueVerts = out.vertexCount;
  const n = s.massifN, st = s.massifStep, h = s.massif, half = (n - 1) / 2;
  const x = (c: number): number => s.ax + (c - half) * st;
  const y = (r: number): number => s.ay + (r - half) * st;
  for (let r = 0; r + 1 < n; r++) {
    for (let c = 0; c + 1 < n; c++) {
      const sw = h[r * n + c]!, se = h[r * n + c + 1]!, ne = h[(r + 1) * n + c + 1]!, nw = h[(r + 1) * n + c]!;
      tri(x(c), y(r), sw, x(c + 1), y(r), se, x(c + 1), y(r + 1), ne, massif);
      tri(x(c), y(r), sw, x(c + 1), y(r + 1), ne, x(c), y(r + 1), nw, massif);
    }
  }
  return statueVerts;
}

/** One silhouette: static world positions, the pull-in as the mesh transform, haze in the colours. */
class SilhouetteMesh {
  private readonly mesh: Mesh;
  private pal: Palette | null = null;
  private base = new Float32Array(0);
  private col = new Float32Array(0);
  /** Unscaled positions (Babylon order) and the buffer the statue's far scale-up is written to. */
  private pos0 = new Float32Array(0);
  private pos = new Float32Array(0);
  private scale = -1;
  private statueVerts = 0;
  private statueIdx = 0;
  private allIdx = 0;
  private hs = -1;
  private hm = -1;
  private fog: Rgba = [0, 0, 0, 1];

  constructor(scene: Scene, mat: Material, readonly s: SilhouetteData) {
    this.mesh = newMesh(`silhouette-${s.landmarkId}`, scene, mat);
  }

  private build(pal: Palette): void {
    const t = new Tris();
    this.statueVerts = silhouetteTris(this.s, pal, t);
    const vd = new VertexData();
    this.pos0 = new Float32Array(t.pos);
    this.pos = new Float32Array(t.pos);
    vd.positions = this.pos;
    this.base = new Float32Array(t.col);
    this.col = new Float32Array(t.col);
    vd.colors = this.col;
    const n = t.vertexCount;
    vd.indices = n < 65536 ? new Uint16Array(t.idx) : new Uint32Array(t.idx);
    vd.applyToMesh(this.mesh, true);
    this.fog = horizonColor(pal);
    this.allIdx = t.idx.length;
    this.statueIdx = this.statueVerts;
    this.pal = pal;
    this.hs = this.hm = -1;
    this.scale = 1;
  }

  update(ex: number, ey: number, ez: number, carX: number, carY: number, pal: Palette, c: TuningModelsSilhouette): void {
    if (pal !== this.pal) this.build(pal);
    const s = this.s, m = this.mesh;
    if (this.allIdx === 0) {
      m.setEnabled(false);
      return;
    }
    // The massif only when the car is far: the nearer mountain is in the chunk terrain and far ring.
    const massif = s.massifN > 0 && Math.hypot(carX - s.ax, carY - s.ay) > c.massifMinM;
    // While the massif is drawn its far corner (r beyond the anchor) must stay within draw_m.
    const r = silhouetteReach(s, massif);
    const k = pullScale(s.ax, s.ay, s.baseZ, ex, ey, ez, c.drawM, r);
    // P' = E + (P − E) k = k P + (1 − k) E (Babylon: x, height, y).
    m.scaling.set(k, k, k);
    m.position.set((1 - k) * ex, (1 - k) * ez, (1 - k) * ey);
    const d = Math.hypot(s.ax - ex, s.ay - ey, s.baseZ - ez);
    // Far scale-up of the statue about its anchor (x, y and z), before the pull-in; the massif stays.
    const sc = distanceScale(d, c.statueScaleRefM, c.statueScaleMax);
    if (Math.abs(sc - this.scale) > SCALE_EPS) {
      this.scale = sc;
      const p0 = this.pos0, p = this.pos, ax = s.ax, az = s.baseZ, ay = s.ay;
      for (let i = 0; i < 3 * this.statueVerts; i += 3) {
        p[i] = ax + (p0[i]! - ax) * sc;
        p[i + 1] = az + (p0[i + 1]! - az) * sc;
        p[i + 2] = ay + (p0[i + 2]! - ay) * sc;
      }
      m.updateVerticesData(VertexBuffer.PositionKind, p, false, false);
    }
    const hs = hazeAt(d, c.hazeMax), hm = hazeAt(d, c.massifHazeMax);
    if (Math.abs(hs - this.hs) > HAZE_EPS || Math.abs(hm - this.hm) > HAZE_EPS) {
      this.hs = hs;
      this.hm = hm;
      const f = this.fog, b = this.base, o = this.col, sv = this.statueVerts;
      for (let v = 0; 4 * v < o.length; v++) {
        const h = v < sv ? hs : hm, i = 4 * v;
        o[i] = b[i]! * (1 - h) + f[0] * h;
        o[i + 1] = b[i + 1]! * (1 - h) + f[1] * h;
        o[i + 2] = b[i + 2]! * (1 - h) + f[2] * h;
      }
      m.updateVerticesData(VertexBuffer.ColorKind, o, false, false);
    }
    const sub = m.subMeshes?.[0];
    if (sub) sub.indexCount = massif ? this.allIdx : this.statueIdx;
    m.setEnabled(true);
  }

  hide(): void {
    this.mesh.setEnabled(false);
  }

  dispose(): void {
    this.mesh.dispose();
  }
}

/** Boxes per span (2 cables × segments, 2 cabins, 2 hangers) and per station. */
function boxCount(spans: number, stations: number, segments: number): number {
  return spans * (2 * Math.max(1, segments) + 4) + stations;
}

/** Vertices of one box: 6 faces × 2 triangles × 3 (flat shading, no shared vertices). */
const BOX_VERTS = 36;

/** Station of a cableway with the span whose pull-in it shares (the span it starts, or the last). */
interface StationRef { x: number; y: number; z: number; span: CableSpan }

/**
 * All cableways in one mesh, rewritten each frame while drawn: stations, cables, cabins and
 * hangers as boxes in preallocated buffers; each span pulled in about its first station.
 */
class CablewayMesh {
  private readonly mesh: Mesh;
  private readonly pos: Float32Array;
  private readonly col: Float32Array;
  private readonly spans: CableSpan[];
  private readonly stations: StationRef[] = [];
  private readonly k: Float64Array;
  private readonly h: Float64Array;
  private readonly sz: Float64Array;
  private readonly c: TuningModelsCableway;
  private readonly pa: CablePoint = { x: 0, y: 0, z: 0 };
  private readonly pb: CablePoint = { x: 0, y: 0, z: 0 };
  private readonly ca: CablePoint = { x: 0, y: 0, z: 0 };
  private readonly cb: CablePoint = { x: 0, y: 0, z: 0 };
  private cableC: Rgba = [0, 0, 0, 1];
  private cabinC: Rgba = [0, 0, 0, 1];
  private stationC: Rgba = [0, 0, 0, 1];
  private fog: Rgba = [0, 0, 0, 1];
  private pal: Palette | null = null;
  private v = 0;
  private ex = 0; private ey = 0; private ez = 0;
  private kk = 1; private hh = 0; private sc = 1;

  constructor(scene: Scene, mat: Material, ways: readonly CablewayData[], tuning: Tuning, private readonly ground: (x: number, y: number) => number | null) {
    this.c = tuning.models.cableway;
    this.spans = cablewaySpans(ways);
    let si = 0;
    for (const w of ways) {
      const n = Math.floor(w.stations.length / 3);
      const first = si;
      for (let j = 0; j < n; j++) {
        const span = this.spans[first + Math.min(j, n - 2)]!;
        this.stations.push({ x: w.stations[3 * j]!, y: w.stations[3 * j + 1]!, z: w.stations[3 * j + 2]!, span });
      }
      si += Math.max(0, n - 1);
    }
    this.k = new Float64Array(this.spans.length);
    this.h = new Float64Array(this.spans.length);
    this.sz = new Float64Array(this.spans.length);
    const verts = boxCount(this.spans.length, this.stations.length, this.c.segments) * BOX_VERTS;
    this.pos = new Float32Array(verts * 3);
    this.col = new Float32Array(verts * 4);
    const idx = verts < 65536 ? new Uint16Array(verts) : new Uint32Array(verts);
    for (let i = 0; i < verts; i++) idx[i] = i;
    const mesh = (this.mesh = newMesh('cableways', scene, mat));
    const vd = new VertexData();
    vd.positions = this.pos;
    vd.colors = this.col;
    vd.indices = idx;
    vd.applyToMesh(mesh, true);
  }

  /** Horizontal distance (m) from (x, y) to the nearest station. */
  nearest(x: number, y: number): number {
    let best = Infinity;
    for (const s of this.stations) best = Math.min(best, Math.hypot(s.x - x, s.y - y));
    return best;
  }

  update(t: number, ex: number, ey: number, ez: number, carX: number, carY: number, pal: Palette, hazeMax: number, drawM: number): void {
    const c = this.c, m = this.mesh;
    if (this.spans.length === 0 || this.nearest(carX, carY) > c.viewM) {
      m.setEnabled(false);
      return;
    }
    if (pal !== this.pal) {
      this.pal = pal;
      this.cableC = rgba(tokens.colorCablewayCable);
      this.cabinC = rgba(tokens.colorCablewayCabin);
      this.stationC = rgba(tokens.colorCablewayStation);
      this.fog = horizonColor(pal);
    }
    this.ex = ex; this.ey = ey; this.ez = ez;
    for (const s of this.spans) {
      // r = the span length: the far station stays within draw_m too.
      this.k[s.index] = pullScale(s.ax, s.ay, s.az, ex, ey, ez, drawM, s.length);
      const d = Math.hypot(s.ax - ex, s.ay - ey, s.az - ez);
      this.h[s.index] = hazeAt(d, hazeMax);
      // Far scale-up: cable and hanger section and the cabin × s; positions and gauge unchanged.
      this.sz[s.index] = distanceScale(d, c.scaleRefM, c.scaleMax);
    }
    this.v = 0;
    const seg = Math.max(1, c.segments), pa = this.pa, pb = this.pb;
    for (const s of this.spans) {
      this.kk = this.k[s.index]!;
      this.hh = this.h[s.index]!;
      this.sc = this.sz[s.index]!;
      const w = (c.cableM / 2) * this.sc;
      for (let side = 1; side >= -1; side -= 2) {
        for (let j = 0; j < seg; j++) {
          cablePoint(s, j / seg, side, c, pa);
          cablePoint(s, (j + 1) / seg, side, c, pb);
          const hx = (pb.x - pa.x) / 2, hy = (pb.y - pa.y) / 2, hz = (pb.z - pa.z) / 2;
          // Cross-section: across the span (left normal) and up, perpendicular to the segment.
          const hl = Math.hypot(hx, hy, hz) || 1;
          const dx = hx / hl, dy = hy / hl, dz = hz / hl;
          let ux = -dz * s.ly, uy = dz * s.lx, uz = dx * s.ly - dy * s.lx;
          const ul = Math.hypot(ux, uy, uz) || 1;
          ux /= ul; uy /= ul; uz /= ul;
          this.box(pa.x + hx, pa.y + hy, pa.z + hz, hx, hy, hz, s.lx * w, s.ly * w, 0, ux * w, uy * w, uz * w, this.cableC);
        }
      }
      cabinPoses(s, t, c, this.ca, this.cb);
      this.cabin(s, this.ca);
      this.cabin(s, this.cb);
    }
    const hs = c.stationM / 2;
    for (const st of this.stations) {
      this.kk = this.k[st.span.index]!;
      this.hh = this.h[st.span.index]!;
      // Fallback before the chunk under a far station is loaded: a block station_m deep.
      const g = Math.min(this.ground(st.x, st.y) ?? st.z - c.stationM, st.z);
      const hz = (st.z - g) / 2;
      this.box(st.x, st.y, g + hz, hs, 0, 0, 0, hs, 0, 0, 0, hz, this.stationC);
    }
    m.updateVerticesData(VertexBuffer.PositionKind, this.pos, false, false);
    m.updateVerticesData(VertexBuffer.ColorKind, this.col, false, false);
    m.setEnabled(true);
  }

  /** A cabin hanging hanger_m under cable point q, its long side along the span, and its hanger. */
  private cabin(s: CableSpan, q: CablePoint): void {
    const c = this.c, sc = this.sc, w = (c.cableM / 2) * sc;
    const hl = (c.cabinLengthM / 2) * sc, hw = (c.cabinWidthM / 2) * sc, hh = (c.cabinHeightM / 2) * sc;
    this.box(q.x, q.y, q.z - c.hangerM - hh, s.dx * hl, s.dy * hl, 0, s.lx * hw, s.ly * hw, 0, 0, 0, hh, this.cabinC);
    this.box(q.x, q.y, q.z - c.hangerM / 2, s.dx * w, s.dy * w, 0, s.lx * w, s.ly * w, 0, 0, 0, c.hangerM / 2, this.cableC);
  }

  /**
   * A box around centre (cx, cy, cz) with half-axes e1, e2, e3 (world metres): 12 triangles, each
   * face lit by its normal, hazed by this.hh and pulled in by this.kk about the eye.
   */
  private box(
    cx: number, cy: number, cz: number,
    ax: number, ay: number, az: number,
    bx: number, by: number, bz: number,
    qx: number, qy: number, qz: number,
    c: Rgba,
  ): void {
    // Each face: ±(one axis), spanned by the other two.
    this.face(cx + ax, cy + ay, cz + az, bx, by, bz, qx, qy, qz, ax, ay, az, c);
    this.face(cx - ax, cy - ay, cz - az, bx, by, bz, qx, qy, qz, -ax, -ay, -az, c);
    this.face(cx + bx, cy + by, cz + bz, ax, ay, az, qx, qy, qz, bx, by, bz, c);
    this.face(cx - bx, cy - by, cz - bz, ax, ay, az, qx, qy, qz, -bx, -by, -bz, c);
    this.face(cx + qx, cy + qy, cz + qz, ax, ay, az, bx, by, bz, qx, qy, qz, c);
    this.face(cx - qx, cy - qy, cz - qz, ax, ay, az, bx, by, bz, -qx, -qy, -qz, c);
  }

  private face(
    fx: number, fy: number, fz: number,
    ux: number, uy: number, uz: number,
    vx: number, vy: number, vz: number,
    nx: number, ny: number, nz: number,
    c: Rgba,
  ): void {
    const pal = this.pal!, l = faceLight(pal, nx, ny, nz), h = this.hh, f = this.fog;
    const r = Math.min(1, c[0] * l) * (1 - h) + f[0] * h;
    const g = Math.min(1, c[1] * l) * (1 - h) + f[1] * h;
    const b = Math.min(1, c[2] * l) * (1 - h) + f[2] * h;
    // Corners (−u −v), (+u −v), (+u +v), (−u +v); triangles 0 1 2 and 0 2 3 (both sides drawn).
    this.vert(fx - ux - vx, fy - uy - vy, fz - uz - vz, r, g, b);
    this.vert(fx + ux - vx, fy + uy - vy, fz + uz - vz, r, g, b);
    this.vert(fx + ux + vx, fy + uy + vy, fz + uz + vz, r, g, b);
    this.vert(fx - ux - vx, fy - uy - vy, fz - uz - vz, r, g, b);
    this.vert(fx + ux + vx, fy + uy + vy, fz + uz + vz, r, g, b);
    this.vert(fx - ux + vx, fy - uy + vy, fz - uz + vz, r, g, b);
  }

  private vert(x: number, y: number, z: number, r: number, g: number, b: number): void {
    const k = this.kk, i = this.v++, p = this.pos, o = this.col;
    // Pulled in about the eye; Babylon axes: x, height, y.
    p[3 * i] = this.ex + (x - this.ex) * k;
    p[3 * i + 1] = this.ez + (z - this.ez) * k;
    p[3 * i + 2] = this.ey + (y - this.ey) * k;
    o[4 * i] = r;
    o[4 * i + 1] = g;
    o[4 * i + 2] = b;
    o[4 * i + 3] = 1;
  }

  hide(): void {
    this.mesh.setEnabled(false);
  }

  dispose(): void {
    this.mesh.dispose();
  }
}

/** The far scenery of a city: its silhouettes and cableways (none = nothing created). */
export class FarSceneryView {
  private readonly silMat: StandardMaterial;
  private readonly cableMat: StandardMaterial;
  private readonly silhouettes: SilhouetteMesh[];
  private readonly cableway: CablewayMesh | null;
  private readonly s: TuningModelsSilhouette;
  private readonly cw: TuningModelsCableway;
  /** Drawn last frame (debug overlay): silhouettes + cableway mesh. */
  count = 0;

  constructor(
    scene: Scene,
    silhouettes: readonly SilhouetteData[],
    cableways: readonly CablewayData[],
    tuning: Tuning,
    ground: (x: number, y: number) => number | null,
  ) {
    this.s = tuning.models.silhouette;
    this.cw = tuning.models.cableway;
    this.silMat = material('silhouette', scene, true);
    this.cableMat = material('cableway', scene, false);
    this.silhouettes = silhouettes.map((s) => new SilhouetteMesh(scene, this.silMat, s));
    this.cableway = cableways.length > 0 ? new CablewayMesh(scene, this.cableMat, cableways, tuning, ground) : null;
  }

  /**
   * Call once per frame after the camera moved, before the scene draws. `t` = world time (s),
   * (ex, ey, ez) = the eye (world metres, z up), (carX, carY) = the car, `chase` = a 3D view,
   * `playerLayer` < 0 = in a tunnel (nothing drawn).
   */
  update(t: number, ex: number, ey: number, ez: number, carX: number, carY: number, chase: boolean, playerLayer: number, pal: Palette): void {
    if (!chase || playerLayer < 0) {
      for (const s of this.silhouettes) s.hide();
      this.cableway?.hide();
      this.count = 0;
      return;
    }
    for (const s of this.silhouettes) s.update(ex, ey, ez, carX, carY, pal, this.s);
    this.cableway?.update(t, ex, ey, ez, carX, carY, pal, this.cw.hazeMax, this.s.drawM);
    this.count = this.silhouettes.length + (this.cableway ? 1 : 0);
  }

  dispose(): void {
    for (const s of this.silhouettes) s.dispose();
    this.cableway?.dispose();
    this.silMat.dispose();
    this.cableMat.dispose();
  }
}
