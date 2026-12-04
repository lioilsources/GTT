import { Material } from '@babylonjs/core/Materials/material';
import { StandardMaterial } from '@babylonjs/core/Materials/standardMaterial';
import { Color3 } from '@babylonjs/core/Maths/math.color';
import { Mesh } from '@babylonjs/core/Meshes/mesh';
import { VertexData } from '@babylonjs/core/Meshes/mesh.vertexData';
import type { Scene } from '@babylonjs/core/scene';
import '@babylonjs/core/Meshes/thinInstanceMesh';

import { tokens } from '../gen/tokens';
import type { Tuning, TuningNatureShips } from '../gen/tuning';
import { nearestShips, newShipPose, type FerryRoute, type ShipPose } from '../world/ferries';
import { FOG_END_M } from './chase';
import { Tris } from './geometry';
import { NZ } from './natureGeometry';
import { dayPalette, rgba, type Rgba } from './palette';
import { setCount } from './shadow';

/**
 * Ships as scenery on the ferry routes (specs/nature.md v2 "Lodě"): no collisions, no minimap, no
 * night variant. One mesh (hull, deck, superstructure) drawn as thin instances over preallocated
 * buffers: one draw call, nothing allocated per frame.
 *
 * From above the model is flattened between the shore band and the pedestrian paving, so ships
 * lie over the water and the bank, under bridges and buildings. In the chase views it stands at
 * full height on the water level z_dm (hull_height_m, cabin_height_m on top).
 */

/** Flat stack from above: bottom just over the bank line (NZ.bank), top below the paving (0.05). */
const FLAT_BASE = NZ.bank + 0.001;
const FLAT_SPAN = 0.006;
/** Deck = hull shrunk inwards by this (m). */
const DECK_INSET_M = 1;

export class ShipView {
  private readonly mat: StandardMaterial;
  private readonly mesh: Mesh;
  private readonly mats: Float32Array;
  private readonly poses: ShipPose[];
  private readonly tmp = newShipPose();
  private readonly s: TuningNatureShips;
  /** Ships drawn last frame (debug overlay). */
  count = 0;

  constructor(
    scene: Scene,
    readonly routes: readonly FerryRoute[],
    tuning: Tuning,
  ) {
    this.s = tuning.nature.ships;
    const m = (this.mat = new StandardMaterial('ships', scene));
    m.disableLighting = true;
    m.emissiveColor = Color3.White();
    m.diffuseColor = Color3.Black();
    m.specularColor = Color3.Black();
    m.backFaceCulling = true;
    m.sideOrientation = Material.ClockWiseSideOrientation;

    const t = new Tris();
    shipTris(this.s, t);
    const mesh = (this.mesh = new Mesh('ships', scene));
    const vd = new VertexData();
    vd.positions = new Float32Array(t.pos);
    vd.colors = new Float32Array(t.col);
    vd.indices = new Uint16Array(t.idx);
    vd.applyToMesh(mesh, false);
    mesh.material = m;
    mesh.isPickable = false;
    mesh.alwaysSelectAsActiveMesh = true;

    const n = Math.max(0, this.s.maxVisible);
    this.poses = Array.from({ length: n }, newShipPose);
    this.mats = new Float32Array(Math.max(1, n) * 16);
    mesh.thinInstanceSetBuffer('matrix', this.mats, 16, false);
    setCount(mesh, 0);
  }

  /**
   * Writes the instance buffer; call once per frame before scene.render. `t` = world time (s),
   * (px, py) = the car, `chase` = a perspective view, `relief` = the pack has heights (water at
   * z_dm), `playerLayer` < 0 = in a tunnel (no ships).
   */
  update(t: number, px: number, py: number, chase: boolean, relief: boolean, playerLayer: number): void {
    let k = 0;
    if (playerLayer >= 0) {
      const n = nearestShips(this.routes, t, px, py, this.s, this.poses, this.tmp);
      const hTotal = this.s.hullHeightM + this.s.cabinHeightM;
      const sy = chase ? 1 : FLAT_SPAN / hTotal;
      const fog2 = FOG_END_M * FOG_END_M;
      for (let i = 0; i < n; i++) {
        const p = this.poses[i]!;
        // The chase view fogs the water beyond FOG_END_M; a ship there would stand out unfogged.
        if (chase && p.d2 > fog2) continue;
        const level = relief ? p.z : 0;
        // Babylon's RotationY (row vectors) by −heading: world headings are CCW seen from above;
        // the local height row is scaled by sy.
        const c = Math.cos(-p.heading), sn = Math.sin(-p.heading), a = this.mats, o = 16 * k;
        a[o] = c; a[o + 1] = 0; a[o + 2] = -sn; a[o + 3] = 0;
        a[o + 4] = 0; a[o + 5] = sy; a[o + 6] = 0; a[o + 7] = 0;
        a[o + 8] = sn; a[o + 9] = 0; a[o + 10] = c; a[o + 11] = 0;
        a[o + 12] = p.x; a[o + 13] = level + (chase ? NZ.water : FLAT_BASE); a[o + 14] = p.y; a[o + 15] = 1;
        k++;
      }
    }
    this.count = k;
    setCount(this.mesh, k);
    if (k > 0) this.mesh.thinInstanceBufferUpdated('matrix');
  }

  dispose(): void {
    this.mesh.dispose();
    this.mat.dispose();
  }
}

/**
 * The ship model in its local frame (length along +x, height along +y, metres): hull = an
 * elongated hexagon (pointed bow and stern, straight sides over the middle half) length_m ×
 * beam_m with walls hull_height_m high; on top a hull-coloured rim and the deck (hull inset by
 * 1 m); the superstructure cabin_length_m × cabin_beam_m × cabin_height_m centred on the deck.
 */
export function shipTris(s: TuningNatureShips, out: Tris): void {
  const hl = s.lengthM / 2, hw = s.beamM / 2;
  const hull = [hl, 0, hl / 2, hw, -hl / 2, hw, -hl, 0, -hl / 2, -hw, hl / 2, -hw];
  const deck = insetConvex(hull, DECK_INSET_M);
  const hullC = rgba(tokens.colorShipHull), deckC = rgba(tokens.colorShipDeck), cabC = rgba(tokens.colorShipCabin);
  const h0 = 0, h1 = s.hullHeightM, h2 = h1 + s.cabinHeightM;
  walls(hull, h0, h1, hullC, out);
  // Rim between the hull outline and the deck (same plane, no overlap).
  for (let i = 0; i < 6; i++) {
    const j = (i + 1) % 6;
    const a = out.vertex(hull[2 * i]!, hull[2 * i + 1]!, h1, hullC);
    const b = out.vertex(hull[2 * j]!, hull[2 * j + 1]!, h1, hullC);
    const c = out.vertex(deck[2 * j]!, deck[2 * j + 1]!, h1, hullC);
    const d = out.vertex(deck[2 * i]!, deck[2 * i + 1]!, h1, hullC);
    out.tri(a, b, c);
    out.tri(a, c, d);
  }
  fan(deck, h1, deckC, out);
  const cl = s.cabinLengthM / 2, cb = s.cabinBeamM / 2;
  const cabin = [cl, -cb, cl, cb, -cl, cb, -cl, -cb];
  walls(cabin, h1, h2, cabC, out);
  fan(cabin, h2, cabC, out);
}

/** Walls of a CCW ring from h0 to h1, lit by the day sun like building walls (geometry.ts). */
function walls(ring: number[], h0: number, h1: number, c: Rgba, out: Tris): void {
  const n = ring.length / 2, p = dayPalette;
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n;
    const ax = ring[2 * i]!, ay = ring[2 * i + 1]!, bx = ring[2 * j]!, by = ring[2 * j + 1]!;
    const len = Math.hypot(bx - ax, by - ay);
    const nx = (by - ay) / len, ny = -(bx - ax) / len;
    const k = p.ambient + (1 - p.ambient) * Math.max(0, nx * p.sunX + ny * p.sunY);
    const col: Rgba = [c[0] * k, c[1] * k, c[2] * k, 1];
    const v0 = out.vertex(ax, ay, h0, col), v1 = out.vertex(bx, by, h0, col);
    const v2 = out.vertex(bx, by, h1, col), v3 = out.vertex(ax, ay, h1, col);
    // Clockwise seen from outside = front face (ClockWiseSideOrientation), as building walls.
    out.idx.push(v0, v2, v1, v0, v3, v2);
  }
}

/** Convex CCW polygon as a triangle fan at height h. */
function fan(ring: number[], h: number, c: Rgba, out: Tris): void {
  const n = ring.length / 2, b = out.vertexCount;
  for (let i = 0; i < n; i++) out.vertex(ring[2 * i]!, ring[2 * i + 1]!, h, c);
  for (let i = 1; i + 1 < n; i++) out.tri(b, b + i, b + i + 1);
}

/** A convex CCW polygon shrunk inwards by d: every edge moved by d, corners at the new intersections. */
export function insetConvex(ring: number[], d: number): number[] {
  const n = ring.length / 2, out: number[] = [];
  for (let i = 0; i < n; i++) {
    const p = (i + n - 1) % n, q = (i + 1) % n;
    const x = ring[2 * i]!, y = ring[2 * i + 1]!;
    // Inward (left) normals of the edges into and out of vertex i.
    const ax = x - ring[2 * p]!, ay = y - ring[2 * p + 1]!, la = Math.hypot(ax, ay);
    const bx = ring[2 * q]! - x, by = ring[2 * q + 1]! - y, lb = Math.hypot(bx, by);
    const n1x = -ay / la, n1y = ax / la, n2x = -by / lb, n2y = bx / lb;
    // Miter: the bisector scaled so both edges move by d.
    const mx = n1x + n2x, my = n1y + n2y;
    const k = d / (1 + n1x * n2x + n1y * n2y);
    out.push(x + mx * k, y + my * k);
  }
  return out;
}
