import { Material } from '@babylonjs/core/Materials/material';
import { StandardMaterial } from '@babylonjs/core/Materials/standardMaterial';
import { Color3 } from '@babylonjs/core/Maths/math.color';
import { Matrix } from '@babylonjs/core/Maths/math.vector';
import { Mesh } from '@babylonjs/core/Meshes/mesh';
import { VertexData } from '@babylonjs/core/Meshes/mesh.vertexData';
import type { Scene } from '@babylonjs/core/scene';
import '@babylonjs/core/Meshes/thinInstanceMesh';

import { TRAFFIC_SPRITE, stretchedSize } from '../cars/sprites';
import { paintHex } from '../cars/shape';
import { carIdValues } from '../gen/ids';
import type { CarSpec } from '../gen/schema';
import { tokens } from '../gen/tokens';
import type { Tuning } from '../gen/tuning';
import { lookPaint, lookRim } from '../garage/looks';
import type { Terrain } from '../world/terrain';
import { LIGHTS_BRAKE, LIGHTS_FULL, LIGHTS_OFF, type CarSpriteView } from './carSprites';
import { baseHeight, Tris, Z } from './geometry';
import { rgba, type Rgba } from './palette';
import { setCount } from './shadow';

/** What the view needs of a peer car this frame (specs/coop.md v2 "Kreslení"). */
export interface GhostCar {
  x: number;
  y: number;
  heading: number;
  layer: number;
  alpha: number;
  car: number;
  paint: number;
  wheels: number;
  decal: number;
  color: number;
  party: boolean;
  braking: boolean;
  /** false = no ground ring (a trace, specs/coop.md v5). */
  ring?: boolean;
}

/**
 * Cars of other people (Spolu): the ground ring in the peer colour and the car as a sprite of the
 * same atlas as traffic (section `peers`), or the traffic shape when the sprites are not up.
 * Thin instances with preallocated buffers; no collision bodies (ghosts, C5).
 */
export class CoopView {
  private readonly mat: StandardMaterial;
  private readonly ring: Mesh;
  private readonly body: Mesh;
  private readonly ringM: Float32Array;
  private readonly ringC: Float32Array;
  private readonly bodyM: Float32Array;
  private readonly bodyC: Float32Array;
  private readonly rings: Rgba[];
  private readonly party: Rgba;
  private readonly m = Matrix.Identity();
  sprites: CarSpriteView | null = null;
  terrain: Terrain | null = null;
  night = false;
  /** The 3D views draw the cars as shapes (specs/cars3d.md): only the rings here. */
  ringsOnly = false;

  constructor(scene: Scene, private readonly tuning: Tuning, private readonly specs: ReadonlyMap<string, CarSpec>) {
    const m = (this.mat = new StandardMaterial('coop', scene));
    m.disableLighting = true;
    m.emissiveColor = Color3.White();
    m.diffuseColor = Color3.Black();
    m.specularColor = Color3.Black();
    m.sideOrientation = Material.ClockWiseSideOrientation;
    const c = tuning.coop, white: Rgba = [1, 1, 1, 1];
    const ro = c.ringRadiusM, ri = Math.max(0, ro - c.ringWidthM), segs = 32;
    const ring = new Tris();
    for (let i = 0; i < segs; i++) {
      const a0 = (2 * Math.PI * i) / segs, a1 = (2 * Math.PI * (i + 1)) / segs;
      const b = ring.vertex(Math.cos(a0) * ri, Math.sin(a0) * ri, 0, white);
      ring.vertex(Math.cos(a0) * ro, Math.sin(a0) * ro, 0, white);
      ring.vertex(Math.cos(a1) * ro, Math.sin(a1) * ro, 0, white);
      ring.vertex(Math.cos(a1) * ri, Math.sin(a1) * ri, 0, white);
      ring.tri(b, b + 1, b + 2);
      ring.tri(b, b + 2, b + 3);
    }
    const t = tuning.traffic, hl = (t.carLengthM * tuning.carScale) / 2, hw = (t.carWidthM * tuning.carScale) / 2;
    const body = new Tris();
    body.rect(0, 0, 0, -hl, -hw, hl, hw, 0.02, white);
    body.rect(0, 0, 0, -hl * 0.42, -hw * 0.78, hl * 0.3, hw * 0.78, 0.03, rgba(tokens.colorCarCabin));
    const n = c.roomMax + c.tracesMax;
    this.ring = this.mesh(scene, 'coop-rings', ring);
    this.body = this.mesh(scene, 'coop-bodies', body);
    this.ringM = new Float32Array(n * 16);
    this.ringC = new Float32Array(n * 4).fill(1);
    this.bodyM = new Float32Array(n * 16);
    this.bodyC = new Float32Array(n * 4).fill(1);
    this.ring.thinInstanceSetBuffer('matrix', this.ringM, 16, false);
    this.ring.thinInstanceSetBuffer('color', this.ringC, 4, false);
    this.body.thinInstanceSetBuffer('matrix', this.bodyM, 16, false);
    this.body.thinInstanceSetBuffer('color', this.bodyC, 4, false);
    setCount(this.ring, 0);
    setCount(this.body, 0);
    this.rings = tokens.colorCoopRings.map((x) => rgba(x));
    this.party = rgba(tokens.colorCoopParty);
  }

  private mesh(scene: Scene, name: string, t: Tris): Mesh {
    const mesh = new Mesh(name, scene);
    const vd = new VertexData();
    vd.positions = new Float32Array(t.pos);
    vd.colors = new Float32Array(t.col);
    vd.indices = new Uint16Array(t.idx);
    vd.applyToMesh(mesh, false);
    mesh.material = this.mat;
    mesh.hasVertexAlpha = true;
    mesh.isPickable = false;
    mesh.alwaysSelectAsActiveMesh = true;
    return mesh;
  }

  /** Writes this frame's rings and cars; call before scene.render (and before the sprite flush). */
  update(cars: readonly GhostCar[], playerLayer: number): void {
    const tu = this.tuning, lift = tu.layers.deckLiftM, inTunnel = playerLayer < 0;
    const sp = this.sprites;
    sp?.begin('peers');
    let n = 0, nb = 0;
    const cap = tu.coop.roomMax + tu.coop.tracesMax;
    for (const g of cars) {
      if (g.alpha <= 0 || g.layer < 0 !== inTunnel || n >= cap || nb >= cap) continue;
      const base = baseHeight(this.terrain, g.x, g.y, g.layer, lift, this.terrain?.vehicleZ(g.x, g.y, g.heading, g.layer));
      if (g.ring !== false) {
        // Ring on the road under the car.
        Matrix.RotationYToRef(0, this.m);
        this.m.setTranslationFromFloats(g.x, base + Z.props + 0.01, g.y);
        this.m.copyToArray(this.ringM, 16 * n);
        const rc = g.party ? this.party : (this.rings[g.color % this.rings.length] ?? this.rings[0]!);
        this.ringC.set([rc[0], rc[1], rc[2], rc[3] * g.alpha], 4 * n);
        n++;
      }
      if (this.ringsOnly) continue;
      Matrix.RotationYToRef(-g.heading, this.m);
      this.m.setTranslationFromFloats(g.x, base + Z.car, g.y);
      const id = carIdValues[g.car] ?? '';
      const spec = this.specs.get(id);
      const look = { paint: g.paint, wheels: g.wheels, decal: g.decal };
      const paint = rgba(spec ? lookPaint(spec, look) : paintHex('#9A9AA0'));
      const lights = this.night ? LIGHTS_FULL : g.braking ? LIGHTS_BRAKE : LIGHTS_OFF;
      if (sp && spec && sp.has(id, g.decal)) {
        const px = sp.size(id)!, s = tu.carScale;
        const hl = (spec.length_m * s) / 2, hw = (spec.width_m * s) / 2;
        sp.add('peers', {
          id, decal: g.decal, world: this.m, len: (px.h / 32) * s, wid: (px.w / 32) * s, hl, hw, axle: hl * tu.drive.axleOffset,
          paint, steer: 0, wheelTint: g.wheels > 0 ? rgba(lookRim(look)) : null, wheel: g.wheels, lights: sp.hasLights(id) ? lights : LIGHTS_OFF, alpha: g.alpha,
        });
      } else if (sp && sp.has(TRAFFIC_SPRITE)) {
        const size = stretchedSize(tu.traffic.carLengthM, tu.traffic.carWidthM, tu.carScale);
        const hl = (tu.traffic.carLengthM * tu.carScale) / 2, hw = (tu.traffic.carWidthM * tu.carScale) / 2;
        sp.add('peers', {
          id: TRAFFIC_SPRITE, decal: 0, world: this.m, len: size.len, wid: size.wid, hl, hw, axle: hl * tu.drive.axleOffset,
          paint, steer: 0, wheelTint: null, lights: sp.hasLights(TRAFFIC_SPRITE) ? lights : LIGHTS_OFF, alpha: g.alpha,
        });
      } else {
        this.m.copyToArray(this.bodyM, 16 * nb);
        this.bodyC.set([paint[0], paint[1], paint[2], g.alpha], 4 * nb);
        nb++;
      }
    }
    setCount(this.ring, n);
    setCount(this.body, nb);
    this.ring.thinInstanceBufferUpdated('matrix');
    this.ring.thinInstanceBufferUpdated('color');
    this.body.thinInstanceBufferUpdated('matrix');
    this.body.thinInstanceBufferUpdated('color');
  }
}
