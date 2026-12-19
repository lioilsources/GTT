import { VertexBuffer } from '@babylonjs/core/Buffers/buffer';
import { StandardMaterial } from '@babylonjs/core/Materials/standardMaterial';
import { Color3 } from '@babylonjs/core/Maths/math.color';
import { Matrix, Vector3 } from '@babylonjs/core/Maths/math.vector';
import { BoundingInfo } from '@babylonjs/core/Culling/boundingInfo';
import { Mesh } from '@babylonjs/core/Meshes/mesh';
import { VertexData } from '@babylonjs/core/Meshes/mesh.vertexData';
import type { Scene } from '@babylonjs/core/scene';

import type { RamArc } from '../drive/ramState';
import { tokens } from '../gen/tokens';
import { rgba, type Rgba } from './palette';

/**
 * 3D car shapes of the chase and cockpit views (specs/cars3d.md). The geometry comes ready from
 * `metro sync` (content/car_meshes.json, shared with client F); here it is only placed, coloured,
 * lit and written into one dynamic mesh, so all cars together cost one draw call.
 */

/** Integers per quad in the file: four corners x, y, z, the normal, the colour index. */
export const QUAD_STRIDE = 16;

export interface CarMesh {
  /** The first quads, drawn at any distance; the rest only within cars.shape.detail_m. */
  far: number;
  /** Height in 1/1000 game metres. */
  h: number;
  q: number[];
}

/** content/car_meshes.json. */
export interface CarMeshPack {
  colors: string[];
  cars: Record<string, CarMesh>;
  traffic: CarMesh[];
  police: CarMesh;
}

/** One car to draw: its shape, half extents of the collision box, paint and state. */
export interface ShapeCar {
  mesh: CarMesh;
  hl: number;
  hw: number;
  paint: Rgba;
  detail: boolean;
  braking: boolean;
  night: boolean;
  /** Light bar of a patrol: −1 off, 0 red, 1 blue (police/view.ts lightPhase). */
  lamp: number;
  alpha: number;
}

const TOP_LIGHT = 1.08;

/** Brightness of a face with the unit normal (nx, ny, nz up) under a sun from the unit (ux, uy). */
export function faceLight(nx: number, ny: number, nz: number, ux: number, uy: number): number {
  const h = Math.hypot(nx, ny);
  const wall = 0.74 + (h > 1e-6 ? (0.26 * (nx * ux + ny * uy)) / h : 0);
  const up = Math.max(0, nz);
  return wall + (TOP_LIGHT - wall) * up;
}

/**
 * World matrix (Babylon, x east, y up, z north) of a car on the surface [h]: the heading, and for a
 * car the tank flung its pitch and roll about the middle of the body [top] metres tall, lifted by the
 * arc and so that no corner sinks into the ground (specs/ram.md "3D pohledy").
 */
export function shapeWorld(out: Matrix, tmp: Matrix, x: number, h: number, y: number, heading: number, arc: RamArc | null, hl: number, hw: number, top: number): void {
  if (arc === null || (arc.z === 0 && arc.roll === 0 && arc.pitch === 0)) {
    Matrix.RotationYToRef(-heading, out);
    out.setTranslationFromFloats(x, h, y);
    return;
  }
  const hz = top / 2;
  Matrix.TranslationToRef(0, -hz, 0, out);
  Matrix.RotationXToRef(arc.roll, tmp);
  out.multiplyToRef(tmp, out);
  Matrix.RotationZToRef(arc.pitch, tmp);
  out.multiplyToRef(tmp, out);
  Matrix.RotationYToRef(-heading, tmp);
  out.multiplyToRef(tmp, out);
  const m = out.m;
  const low = Math.abs(m[1]!) * hl + Math.abs(m[5]!) * hz + Math.abs(m[9]!) * hw;
  Matrix.TranslationToRef(x, h + arc.z + Math.max(hz, low), y, tmp);
  out.multiplyToRef(tmp, out);
}

/** Growing vertex arrays of quads (4 vertices each). */
export class QuadBuffer {
  pos = new Float32Array(0);
  col = new Float32Array(0);
  quads = 0;
  private readonly rgb: Float32Array;

  constructor(private readonly colors: readonly string[]) {
    this.rgb = new Float32Array(colors.length * 3);
    colors.forEach((name, i) => {
      if (i > 0) this.rgb.set(shapeColour(name).slice(0, 3), 3 * i);
    });
    this.index = new Map(colors.map((c, i) => [c, i]));
  }

  private readonly index: Map<string, number>;

  get capacity(): number {
    return this.pos.length / 12;
  }

  clear(): void {
    this.quads = 0;
  }

  private set(name: string, c: Rgba): void {
    const i = this.index.get(name);
    if (i !== undefined) for (let k = 0; k < 3; k++) this.rgb[3 * i + k] = c[k]!;
  }

  /** Appends [c] under the world matrix [w] (column layout of Matrix.m), lit from the unit (ux, uy). */
  add(c: ShapeCar, w: ArrayLike<number>, ux: number, uy: number): void {
    const q = c.mesh.q, n = c.detail ? q.length / QUAD_STRIDE : c.mesh.far;
    if (this.quads + n > this.capacity) {
      const cap = Math.max(1024, 2 * this.capacity, this.quads + n);
      const pos = new Float32Array(cap * 12), col = new Float32Array(cap * 16);
      pos.set(this.pos);
      col.set(this.col);
      this.pos = pos;
      this.col = col;
    }
    this.rgb[0] = c.paint[0];
    this.rgb[1] = c.paint[1];
    this.rgb[2] = c.paint[2];
    this.set('head', c.night ? HEAD_NIGHT : HEAD);
    this.set('tail', c.braking || c.night ? BRAKE : TAIL);
    this.set('lampRed', c.lamp === 0 ? LAMP_RED : LAMP_OFF);
    this.set('lampBlue', c.lamp === 1 ? LAMP_BLUE : LAMP_OFF);
    const sx = c.hl / 1000, sy = c.hw / 1000;
    const m0 = w[0]!, m1 = w[1]!, m2 = w[2]!, m4 = w[4]!, m5 = w[5]!, m6 = w[6]!, m8 = w[8]!, m9 = w[9]!, m10 = w[10]!;
    const tx = w[12]!, ty = w[13]!, tz = w[14]!;
    let p = this.quads * 12, o = this.quads * 16;
    const { pos, col, rgb } = this;
    for (let i = 0, e = n * QUAD_STRIDE; i < e; i += QUAD_STRIDE) {
      for (let k = 0; k < 12; k += 3) {
        // Car space x forward, y left, z up = Babylon local x, z, y.
        const x = q[i + k]! * sx, z = q[i + k + 1]! * sy, y = q[i + k + 2]! / 1000;
        pos[p++] = x * m0 + y * m4 + z * m8 + tx;
        pos[p++] = x * m1 + y * m5 + z * m9 + ty;
        pos[p++] = x * m2 + y * m6 + z * m10 + tz;
      }
      const a = q[i + 12]! / 100, b = q[i + 13]! / 100, u = q[i + 14]! / 100;
      const l = faceLight(a * m0 + u * m4 + b * m8, a * m2 + u * m6 + b * m10, a * m1 + u * m5 + b * m9, ux, uy);
      const ci = 3 * q[i + 15]!;
      const r = rgb[ci]! * l, g = rgb[ci + 1]! * l, bl = rgb[ci + 2]! * l;
      for (let k = 0; k < 4; k++) {
        col[o++] = r;
        col[o++] = g;
        col[o++] = bl;
        col[o++] = c.alpha;
      }
    }
    this.quads += n;
  }
}

const HEAD = shapeColour('head'), HEAD_NIGHT = shapeColour('headNight'), TAIL = shapeColour('tail'), BRAKE = shapeColour('brake');
const LAMP_RED = shapeColour('lampRed'), LAMP_BLUE = shapeColour('lampBlue'), LAMP_OFF = shapeColour('lampOff');

function shapeColour(name: string): Rgba {
  return rgba((tokens.colorCarShape as Readonly<Record<string, string>>)[name] ?? '#FF00FF');
}

/** One dynamic mesh drawn from a QuadBuffer. */
class ShapeMesh {
  readonly buf: QuadBuffer;
  readonly mesh: Mesh;
  private readonly mat: StandardMaterial;
  private cap = 0;
  private bounds: BoundingInfo | null = null;
  private readonly lo = new Vector3();
  private readonly hi = new Vector3();

  constructor(scene: Scene, name: string, colors: readonly string[], faded: boolean) {
    this.buf = new QuadBuffer(colors);
    const m = (this.mat = new StandardMaterial(name, scene));
    m.disableLighting = true;
    m.emissiveColor = Color3.White();
    m.diffuseColor = Color3.Black();
    m.specularColor = Color3.Black();
    m.backFaceCulling = false;
    // A fading car shows its near side only, not everything inside it.
    m.needDepthPrePass = faded;
    const mesh = (this.mesh = new Mesh(name, scene));
    mesh.material = m;
    mesh.hasVertexAlpha = faded;
    mesh.isPickable = false;
    mesh.alwaysSelectAsActiveMesh = true;
    mesh.doNotSyncBoundingInfo = true;
    mesh.isVisible = false;
  }

  flush(): void {
    const b = this.buf, mesh = this.mesh;
    mesh.isVisible = b.quads > 0;
    if (b.quads === 0) return;
    if (b.capacity !== this.cap) {
      this.cap = b.capacity;
      const idx = new Uint32Array(this.cap * 6);
      for (let i = 0, v = 0; i < idx.length; i += 6, v += 4) {
        idx[i] = v;
        idx[i + 1] = v + 1;
        idx[i + 2] = v + 2;
        idx[i + 3] = v;
        idx[i + 4] = v + 2;
        idx[i + 5] = v + 3;
      }
      const vd = new VertexData();
      vd.positions = b.pos;
      vd.colors = b.col;
      vd.indices = idx;
      vd.applyToMesh(mesh, true);
    } else {
      mesh.getVertexBuffer(VertexBuffer.PositionKind)!.updateDirectly(b.pos.subarray(0, b.quads * 12), 0);
      mesh.getVertexBuffer(VertexBuffer.ColorKind)!.updateDirectly(b.col.subarray(0, b.quads * 16), 0);
    }
    const s = mesh.subMeshes[0]!;
    s.indexCount = b.quads * 6;
    s.verticesCount = b.quads * 4;
    // A partly used buffer is no longer a "global" submesh, so it has no bounding info of its own
    // (doNotSyncBoundingInfo); the transparent sort of the faded mesh reads its bounding sphere and
    // threw (M28-R6, race ghosts in Prague). Bounds of the quads drawn this frame.
    const p = b.pos, n = b.quads * 12;
    let x0 = Infinity, y0 = Infinity, z0 = Infinity, x1 = -Infinity, y1 = -Infinity, z1 = -Infinity;
    for (let i = 0; i < n; i += 3) {
      const x = p[i]!, y = p[i + 1]!, z = p[i + 2]!;
      if (x < x0) x0 = x;
      if (x > x1) x1 = x;
      if (y < y0) y0 = y;
      if (y > y1) y1 = y;
      if (z < z0) z0 = z;
      if (z > z1) z1 = z;
    }
    this.lo.set(x0, y0, z0);
    this.hi.set(x1, y1, z1);
    if (this.bounds) this.bounds.reConstruct(this.lo, this.hi);
    else this.bounds = new BoundingInfo(this.lo, this.hi);
    s.setBoundingInfo(this.bounds);
  }

  dispose(): void {
    this.mesh.dispose();
    this.mat.dispose();
  }
}

/** Draws this frame's cars: begin(), add() each, flush() before scene.render. */
export class CarShapeView {
  private readonly solid: ShapeMesh;
  private readonly faded: ShapeMesh;
  private ux = 0;
  private uy = 0;

  constructor(scene: Scene, readonly pack: CarMeshPack) {
    this.solid = new ShapeMesh(scene, 'car-shapes', pack.colors, false);
    this.faded = new ShapeMesh(scene, 'car-shapes-faded', pack.colors, true);
  }

  begin(sunX: number, sunY: number): void {
    const l = Math.hypot(sunX, sunY);
    this.ux = l > 1e-6 ? sunX / l : 0;
    this.uy = l > 1e-6 ? sunY / l : 0;
    this.solid.buf.clear();
    this.faded.buf.clear();
  }

  add(c: ShapeCar, world: Matrix): void {
    if (c.alpha <= 0) return;
    (c.alpha < 1 ? this.faded : this.solid).buf.add(c, world.m, this.ux, this.uy);
  }

  flush(): void {
    this.solid.flush();
    this.faded.flush();
  }

  /** Quads drawn this frame (?perf, tests). */
  get quads(): number {
    return this.solid.buf.quads + this.faded.buf.quads;
  }

  dispose(): void {
    this.solid.dispose();
    this.faded.dispose();
  }
}
