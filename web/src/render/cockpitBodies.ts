import { Color3 } from '@babylonjs/core/Maths/math.color';
import { StandardMaterial } from '@babylonjs/core/Materials/standardMaterial';
import { Mesh } from '@babylonjs/core/Meshes/mesh';
import { VertexData } from '@babylonjs/core/Meshes/mesh.vertexData';
import type { Scene } from '@babylonjs/core/scene';
import '@babylonjs/core/Meshes/thinInstanceMesh';

import { paintHex } from '../cars/shape';
import type { CarSpec } from '../gen/schema';
import { tokens } from '../gen/tokens';
import type { Tuning } from '../gen/tuning';
import { CHASE_BODY_M } from './chase';
import { rgba, type Rgba } from './palette';
import { setCount } from './shadow';
import { tramColours } from './tramView';

/**
 * Cockpit bodies (specs/camera.md "Z kokpitu", plan 09 D4): traffic cars, patrols, trams and parked
 * cars are drawn flat (sprites and rects at Z.car), which reads from above and from the chase camera.
 * The cockpit eye sits only `eye_height_m` over the road, so a flat car ahead is seen edge-on: a
 * sliver of a few pixels or less that looks like road paint, and the player hits cars it cannot
 * see. In the cockpit every collision body is therefore also drawn as a box CHASE_BODY_M tall (the
 * driven car's chase body), from its ride surface up, with the same footprint as its physics box.
 */

/** One collision body to draw as a box: centre, heading, half extents, base height, colour. */
export interface BodyBox {
  x: number;
  y: number;
  heading: number;
  hl: number;
  hw: number;
  /** Ride surface under the body (world height, without Z.car). */
  base: number;
  col: Rgba;
}

/** What the boxes need of a traffic car (TrafficCar). */
export interface TrafficBody {
  readonly x: number; readonly y: number; readonly heading: number; readonly layer: number; readonly z: number;
  readonly halfLength: number; readonly halfWidth: number; readonly colour: number; readonly police: boolean;
}

/** What the boxes need of a tram car (TramCar). */
export interface TramBody {
  readonly x: number; readonly y: number; readonly heading: number; readonly layer: number;
  readonly halfLength: number; readonly halfWidth: number;
}

/** What the boxes need of a parked car (ParkedCar; hl, hw filled by the fleet). */
export interface ParkedBody {
  readonly carId: string; readonly x: number; readonly y: number; readonly heading: number;
  readonly hl?: number; readonly hw?: number;
}

export interface BodySources {
  traffic: readonly TrafficBody[];
  trams: readonly TramBody[];
  parked: readonly ParkedBody[];
  specs: ReadonlyMap<string, CarSpec> | null;
}

/** Colours of the box tops (the sides are drawn darker). */
export interface BodyColours {
  traffic: readonly Rgba[];
  police: Rgba;
  tram: Rgba;
}

export function bodyColours(tramDecker: boolean, cityId = ''): BodyColours {
  return {
    traffic: tokens.colorTrafficBodies.map((c) => rgba(c)),
    police: rgba(tokens.colorPoliceBody),
    tram: rgba(tramDecker ? tokens.colorTramsDeckerBody : tramColours(cityId).body),
  };
}

/**
 * Collision bodies to draw in the cockpit, written into [out] (its objects are reused, so a frame
 * allocates nothing once warm); returns how many. Same layer filter as the flat views (tunnel cars
 * only in a tunnel, the rest only outside); parked cars stand on the ground layer. Only bodies whose
 * footprint may reach within [reach] of (cx, cy) are taken: the near world's reach.
 */
export function collectBodyBoxes(
  src: BodySources, playerLayer: number, cx: number, cy: number, reach: number,
  heightOf: (x: number, y: number, layer: number, z: number | null, heading?: number) => number, colours: BodyColours, out: BodyBox[],
): number {
  const inTunnel = playerLayer < 0;
  let n = 0;
  // hl + hw bounds the half diagonal: any part of the footprint within reach keeps the body.
  const near = (x: number, y: number, hl: number, hw: number): boolean => Math.hypot(x - cx, y - cy) <= reach + hl + hw;
  const put = (x: number, y: number, heading: number, hl: number, hw: number, base: number, col: Rgba): void => {
    let b = out[n];
    if (!b) out.push((b = { x: 0, y: 0, heading: 0, hl: 0, hw: 0, base: 0, col }));
    b.x = x;
    b.y = y;
    b.heading = heading;
    b.hl = hl;
    b.hw = hw;
    b.base = base;
    b.col = col;
    n++;
  };
  for (const c of src.traffic) {
    if (c.layer < 0 !== inTunnel || !near(c.x, c.y, c.halfLength, c.halfWidth)) continue;
    const col = c.police ? colours.police : colours.traffic[c.colour % colours.traffic.length]!;
    put(c.x, c.y, c.heading, c.halfLength, c.halfWidth, heightOf(c.x, c.y, c.layer, c.z), col);
  }
  for (const c of src.trams) {
    if (c.layer < 0 !== inTunnel || !near(c.x, c.y, c.halfLength, c.halfWidth)) continue;
    put(c.x, c.y, c.heading, c.halfLength, c.halfWidth, heightOf(c.x, c.y, c.layer, null, c.heading), colours.tram);
  }
  if (!inTunnel) {
    for (const p of src.parked) {
      if (p.hl === undefined || p.hw === undefined || !near(p.x, p.y, p.hl, p.hw)) continue;
      const s = src.specs?.get(p.carId);
      const col = rgba(paintHex(s?.paint ?? ''));
      put(p.x, p.y, p.heading, p.hl, p.hw, heightOf(p.x, p.y, 0, null), col);
    }
  }
  return n;
}

/** Shade of the box sides relative to the top (as the driven car's chase sides). */
const SIDE_SHADE = 0.55;

/**
 * Unit box x ∈ [−1, 1] (along the heading), y ∈ [0, 1] (up), z ∈ [−1, 1] (across): four sides in
 * grey SIDE_SHADE and a white top; the instance colour tints both.
 */
function unitBox(): VertexData {
  const pos: number[] = [], col: number[] = [], idx: number[] = [];
  const quad = (pts: number[][], shade: number): void => {
    const b = pos.length / 3;
    for (const p of pts) {
      pos.push(p[0]!, p[1]!, p[2]!);
      col.push(shade, shade, shade, 1);
    }
    idx.push(b, b + 1, b + 2, b, b + 2, b + 3);
  };
  const c = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
  for (let i = 0; i < 4; i++) {
    const a = c[i]!, b = c[(i + 1) % 4]!;
    quad([[a[0]!, 0, a[1]!], [b[0]!, 0, b[1]!], [b[0]!, 1, b[1]!], [a[0]!, 1, a[1]!]], SIDE_SHADE);
  }
  quad(c.map(([x, z]) => [x!, 1, z!]), 1);
  const vd = new VertexData();
  vd.positions = new Float32Array(pos);
  vd.colors = new Float32Array(col);
  vd.indices = new Uint16Array(idx);
  return vd;
}

/**
 * Writes the instance matrix of [b] (Babylon y-up, column layout of Matrix.copyToArray): scale
 * (hl, CHASE_BODY_M, hw), rotation about +Y by −heading (world headings are CCW), translation to
 * (x, base, y).
 */
export function writeBoxMatrix(buf: Float32Array, o: number, b: BodyBox): void {
  const c = Math.cos(b.heading), s = Math.sin(b.heading);
  // Row-vector convention: v' = v · S · R(−heading) · T; Babylon RotationY(a) = [[cos a, 0, −sin a], [0, 1, 0], [sin a, 0, cos a]].
  buf[o] = b.hl * c; buf[o + 1] = 0; buf[o + 2] = b.hl * s; buf[o + 3] = 0;
  buf[o + 4] = 0; buf[o + 5] = CHASE_BODY_M; buf[o + 6] = 0; buf[o + 7] = 0;
  buf[o + 8] = -b.hw * s; buf[o + 9] = 0; buf[o + 10] = b.hw * c; buf[o + 11] = 0;
  buf[o + 12] = b.x; buf[o + 13] = b.base; buf[o + 14] = b.y; buf[o + 15] = 1;
}

/** Thin-instance boxes of the collision bodies, drawn in the cockpit only (one draw call). */
export class CockpitBodyView {
  private readonly mat: StandardMaterial;
  private readonly mesh: Mesh;
  private cap: number;
  private m: Float32Array;
  private c: Float32Array;
  private readonly boxes: BodyBox[] = [];
  private readonly colours: BodyColours;

  constructor(scene: Scene, readonly tuning: Tuning, tramDecker: boolean, cityId = '') {
    const m = (this.mat = new StandardMaterial('cockpit-bodies', scene));
    m.disableLighting = true;
    m.emissiveColor = Color3.White();
    m.diffuseColor = Color3.Black();
    m.specularColor = Color3.Black();
    // Seen from inside (a car touching the eye) as well as from outside.
    m.backFaceCulling = false;
    const mesh = (this.mesh = new Mesh('cockpit-bodies', scene));
    unitBox().applyToMesh(mesh, false);
    mesh.material = m;
    mesh.isPickable = false;
    mesh.alwaysSelectAsActiveMesh = true;
    this.cap = 64;
    this.m = new Float32Array(this.cap * 16);
    this.c = new Float32Array(this.cap * 4);
    this.bind();
    setCount(mesh, 0);
    this.colours = bodyColours(tramDecker, cityId);
  }

  private bind(): void {
    this.mesh.thinInstanceSetBuffer('matrix', this.m, 16, false);
    this.mesh.thinInstanceSetBuffer('color', this.c, 4, false);
  }

  /**
   * Writes the instances; call once per frame before scene.render. [on] = the cockpit is drawn;
   * otherwise nothing is drawn.
   */
  update(on: boolean, src: BodySources, playerLayer: number, cx: number, cy: number, reach: number,
    heightOf: (x: number, y: number, layer: number, z: number | null, heading?: number) => number): void {
    const n = on ? collectBodyBoxes(src, playerLayer, cx, cy, reach, heightOf, this.colours, this.boxes) : 0;
    if (n > this.cap) {
      while (this.cap < n) this.cap *= 2;
      this.m = new Float32Array(this.cap * 16);
      this.c = new Float32Array(this.cap * 4);
      this.bind();
    }
    for (let i = 0; i < n; i++) {
      const b = this.boxes[i]!;
      writeBoxMatrix(this.m, 16 * i, b);
      this.c.set(b.col, 4 * i);
    }
    setCount(this.mesh, n);
    if (n > 0) {
      this.mesh.thinInstanceBufferUpdated('matrix');
      this.mesh.thinInstanceBufferUpdated('color');
    }
  }

  dispose(): void {
    this.mesh.dispose();
    this.mat.dispose();
  }
}
