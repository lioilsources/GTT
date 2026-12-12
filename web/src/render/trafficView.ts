import { Material } from '@babylonjs/core/Materials/material';
import { StandardMaterial } from '@babylonjs/core/Materials/standardMaterial';
import { Color3 } from '@babylonjs/core/Maths/math.color';
import { Matrix } from '@babylonjs/core/Maths/math.vector';
import { Mesh } from '@babylonjs/core/Meshes/mesh';
import { VertexData } from '@babylonjs/core/Meshes/mesh.vertexData';
import type { Scene } from '@babylonjs/core/scene';
import '@babylonjs/core/Meshes/thinInstanceMesh';

import { tokens } from '../gen/tokens';
import type { Tuning } from '../gen/tuning';
import { LIGHT_AMBER, LIGHT_GREEN } from '../traffic/roadRules';
import type { Traffic } from '../traffic/traffic';
import { baseHeight, Tris, Z } from './geometry';
import { rgba, type Rgba } from './palette';
import { setCount, setShadowColour } from './shadow';
import { LIGHTS_BRAKE, LIGHTS_FULL, LIGHTS_OFF, type CarSpriteView } from './carSprites';
import { stretchedSize, TRAFFIC_SPRITE } from '../cars/sprites';
import { ramShadow, ramWorld } from './ramPose';

/**
 * Traffic cars and traffic-light indicators (specs/traffic.md "Kreslení"): thin instances with
 * preallocated buffers, so a frame allocates nothing; five draw calls in total.
 */
export class TrafficView {
  private readonly mat: StandardMaterial;
  private readonly paint: Mesh;
  private readonly details: Mesh;
  private readonly brake: Mesh;
  /** Underside of an upside-down flung car (specs/ram.md, color.traffic.underside), patrols too. */
  private readonly under: Mesh;
  private readonly underMat: StandardMaterial;
  private readonly underM: Float32Array;
  private readonly detailsM: Float32Array;
  private readonly tmp = Matrix.Identity();
  private readonly tmp2 = Matrix.Identity();
  private readonly housing: Mesh;
  private readonly lamp: Mesh;
  private readonly carM: Float32Array;
  private readonly carC: Float32Array;
  private readonly brakeM: Float32Array;
  private readonly housingM: Float32Array;
  private readonly lampM: Float32Array;
  private readonly lampC: Float32Array;
  private readonly bodies: Rgba[];
  private readonly lightCols: Rgba[];
  private readonly m = Matrix.Identity();
  /** Car sprites (specs/art.md v2): once `traffic_sedan` is in the atlas the cars draw through it. */
  private sprites: CarSpriteView | null = null;
  private spriteOn = false;
  private shadowCol: Rgba = rgba(tokens.colorCarShadow);
  private readonly shadowOnly: Tris;
  private readonly fullDetails: Tris;
  /** The 3D views draw the cars as shapes (specs/cars3d.md): only their ground shadows here. */
  shadowsOnly = false;
  private detailsShadow = false;

  constructor(
    scene: Scene,
    readonly traffic: Traffic,
    readonly tuning: Tuning,
  ) {
    const m = (this.mat = new StandardMaterial('traffic', scene));
    m.disableLighting = true;
    m.emissiveColor = Color3.White();
    m.diffuseColor = Color3.Black();
    m.specularColor = Color3.Black();
    m.sideOrientation = Material.ClockWiseSideOrientation;

    const t = tuning.traffic;
    const hl = (t.carLengthM * tuning.carScale) / 2, hw = (t.carWidthM * tuning.carScale) / 2;
    const white: Rgba = [1, 1, 1, 1];
    const paint = new Tris();
    paint.rect(0, 0, 0, -hl, -hw, hl, hw, 0.02, white);
    const det = new Tris();
    det.rect(0, 0, 0, -hl + 0.6, -hw - 0.6, hl + 0.6, hw - 0.6, -0.02, rgba(tokens.colorCarShadow));
    det.rect(0, 0, 0, -hl * 0.42, -hw * 0.78, hl * 0.3, hw * 0.78, 0.03, rgba(tokens.colorCarCabin));
    const head = rgba(tokens.colorCarHeadlightDay), tail = rgba(tokens.colorCarTail);
    det.rect(0, 0, 0, hl * 0.9, hw * 0.5, hl, hw * 0.85, 0.05, head);
    det.rect(0, 0, 0, hl * 0.9, -hw * 0.85, hl, -hw * 0.5, 0.05, head);
    det.rect(0, 0, 0, -hl, hw * 0.5, -hl * 0.92, hw * 0.85, 0.05, tail);
    det.rect(0, 0, 0, -hl, -hw * 0.85, -hl * 0.92, -hw * 0.5, 0.05, tail);
    this.fullDetails = det;
    // Sprite mode: the details mesh keeps only the procedural ground shadow (specs/art.md "Stín").
    this.shadowOnly = new Tris();
    this.shadowOnly.rect(0, 0, 0, -hl + 0.6, -hw - 0.6, hl + 0.6, hw - 0.6, -0.02, rgba(tokens.colorCarShadow));
    const br = new Tris();
    const brakeCol = rgba(tokens.colorCarBrake);
    br.rect(0, 0, 0, -hl, hw * 0.5, -hl * 0.92, hw * 0.85, 0.06, brakeCol);
    br.rect(0, 0, 0, -hl, -hw * 0.85, -hl * 0.92, -hw * 0.5, 0.06, brakeCol);
    const hous = new Tris();
    hous.disc(0, 0, 1.45, 0, rgba(tokens.colorTrafficLightHousing), 12);
    const lamp = new Tris();
    lamp.disc(0, 0, 1, 0.01, white, 12);

    const n = t.maxCars, nl = t.lightDrawMax;
    this.paint = this.mesh(scene, 'traffic-paint', paint, false);
    this.details = this.mesh(scene, 'traffic-details', det, true);
    this.brake = this.mesh(scene, 'traffic-brake', br, false);
    this.housing = this.mesh(scene, 'traffic-light-housing', hous, false);
    this.lamp = this.mesh(scene, 'traffic-light-lamp', lamp, false);
    const um = (this.underMat = new StandardMaterial('traffic-under', scene));
    um.disableLighting = true;
    um.emissiveColor = Color3.White();
    um.diffuseColor = Color3.Black();
    um.specularColor = Color3.Black();
    um.backFaceCulling = false;
    const ut = new Tris();
    ut.rect(0, 0, 0, -hl, -hw, hl, hw, 0.02, rgba(tokens.colorTrafficUnderside));
    this.under = this.mesh(scene, 'traffic-under', ut, false);
    this.under.material = um;
    this.carM = new Float32Array(n * 16);
    this.carC = new Float32Array(n * 4).fill(1);
    this.brakeM = new Float32Array(n * 16);
    this.underM = new Float32Array(n * 16);
    this.detailsM = new Float32Array(n * 16);
    this.housingM = new Float32Array(nl * 16);
    this.lampM = new Float32Array(nl * 16);
    this.lampC = new Float32Array(nl * 4).fill(1);
    this.paint.thinInstanceSetBuffer('matrix', this.carM, 16, false);
    this.paint.thinInstanceSetBuffer('color', this.carC, 4, false);
    this.details.thinInstanceSetBuffer('matrix', this.detailsM, 16, false);
    this.under.thinInstanceSetBuffer('matrix', this.underM, 16, false);
    this.brake.thinInstanceSetBuffer('matrix', this.brakeM, 16, false);
    this.housing.thinInstanceSetBuffer('matrix', this.housingM, 16, false);
    this.lamp.thinInstanceSetBuffer('matrix', this.lampM, 16, false);
    this.lamp.thinInstanceSetBuffer('color', this.lampC, 4, false);
    for (const mesh of [this.paint, this.details, this.brake, this.housing, this.lamp, this.under]) setCount(mesh, 0);
    this.bodies = tokens.colorTrafficBodies.map((c) => rgba(c));
    this.lightCols = [rgba(tokens.colorTrafficLightGreen), rgba(tokens.colorTrafficLightAmber), rgba(tokens.colorTrafficLightRed)];
  }

  private mesh(scene: Scene, name: string, t: Tris, alpha: boolean): Mesh {
    const mesh = new Mesh(name, scene);
    const vd = new VertexData();
    vd.positions = new Float32Array(t.pos);
    vd.colors = new Float32Array(t.col);
    vd.indices = new Uint16Array(t.idx);
    vd.applyToMesh(mesh, false);
    mesh.material = this.mat;
    mesh.hasVertexAlpha = alpha;
    mesh.isPickable = false;
    mesh.alwaysSelectAsActiveMesh = true;
    return mesh;
  }

  /** Ground shadow colour (the city skin's `shadow` by day, specs/style.md); the first rect of the details. */
  setShadow(c: Rgba): void {
    this.shadowCol = c;
    setShadowColour(this.details, 4, c);
  }

  setSprites(sp: CarSpriteView): void {
    this.sprites = sp;
  }

  /** The details mesh with the vector drawing or with the ground shadow alone. */
  private setDetails(shadow: boolean): void {
    this.detailsShadow = shadow;
    const t = shadow ? this.shadowOnly : this.fullDetails;
    const vd = new VertexData();
    vd.positions = new Float32Array(t.pos);
    vd.colors = new Float32Array(t.col);
    vd.indices = new Uint16Array(t.idx);
    vd.applyToMesh(this.details, false);
    setShadowColour(this.details, 4, this.shadowCol);
  }

  /** Writes the instance buffers; call once per frame before scene.render. */
  update(viewX: number, viewY: number, viewRadius: number, playerLayer: number): void {
    const tr = this.traffic, t = this.tuning;
    const lift = t.layers.deckLiftM;
    const inTunnel = playerLayer < 0;
    let n = 0, nb = 0, nu = 0;
    const r = t.ram;
    const sp = this.sprites;
    if (!this.spriteOn && sp?.has(TRAFFIC_SPRITE)) this.spriteOn = true;
    const sprite = this.spriteOn && sp !== null, shadow = sprite || this.shadowsOnly;
    if (shadow !== this.detailsShadow) this.setDetails(shadow);
    const spriteLights = sprite && sp.hasLights(TRAFFIC_SPRITE);
    const size = stretchedSize(t.traffic.carLengthM, t.traffic.carWidthM, t.carScale);
    const hl = (t.traffic.carLengthM * t.carScale) / 2, hw = (t.traffic.carWidthM * t.carScale) / 2;
    if (sprite) sp.begin('traffic');
    for (const c of tr.cars) {
      if (c.layer < 0 !== inTunnel) continue;
      const arc = c.ram.airborne ? c.ram.arc : null;
      // A stray car vanishing out of view (specs/ram.md "Mizení"): gone below half.
      if (c.ram.fade < 0.5) continue;
      const h = baseHeight(tr.city.terrain, c.x, c.y, c.layer, lift, c.z) + Z.car;
      // Babylon rotates about +Y clockwise seen from above; world headings are CCW.
      ramWorld(this.m, this.tmp, c.x, h, c.y, c.heading, arc, hl, hw, r);
      if (arc !== null && arc.upsideDown) {
        // Upside down: the underside instead of the body (patrols too).
        this.m.copyToArray(this.underM, 16 * nu++);
        if (!c.police) {
          ramShadow(this.m, this.tmp, c.x, h, c.y, c.heading, arc, r);
          this.m.copyToArray(this.detailsM, 16 * n);
          // No body: a degenerate instance (the shadow stays).
          this.carM.fill(0, 16 * n, 16 * n + 16);
          n++;
        }
        continue;
      }
      // Patrols are drawn by police/view.ts.
      if (c.police) continue;
      this.m.copyToArray(this.carM, 16 * n);
      if (shadow) {
        // Sprite mode: the details mesh is only the ground shadow, it stays on the ground.
        ramShadow(this.tmp, this.tmp2, c.x, h, c.y, c.heading, arc, r);
        this.tmp.copyToArray(this.detailsM, 16 * n);
      } else {
        this.m.copyToArray(this.detailsM, 16 * n);
      }
      this.carC.set(this.bodies[c.colour % this.bodies.length]!, 4 * n);
      const braking = c.braking || c.hitTimer > 0;
      if (sprite) {
        sp.add('traffic', {
          id: TRAFFIC_SPRITE, decal: 0, world: this.m, len: size.len, wid: size.wid, hl, hw, axle: hl * t.drive.axleOffset,
          paint: this.bodies[c.colour % this.bodies.length]!, steer: 0, wheelTint: null,
          lights: !spriteLights ? LIGHTS_OFF : tr.night ? LIGHTS_FULL : braking ? LIGHTS_BRAKE : LIGHTS_OFF,
        });
      }
      if (braking && !spriteLights) this.m.copyToArray(this.brakeM, 16 * nb++);
      n++;
    }
    setCount(this.paint, shadow ? 0 : n);
    setCount(this.details, n);
    setCount(this.brake, this.shadowsOnly ? 0 : nb);
    setCount(this.under, this.shadowsOnly ? 0 : nu);
    this.under.thinInstanceBufferUpdated('matrix');
    this.paint.thinInstanceBufferUpdated('matrix');
    this.paint.thinInstanceBufferUpdated('color');
    this.details.thinInstanceBufferUpdated('matrix');
    this.paint.thinInstanceBufferUpdated('color');
    this.brake.thinInstanceBufferUpdated('matrix');

    let nl = 0;
    if (!inTunnel) {
      const ap = tr.signals.approaches;
      const r2 = viewRadius * viewRadius, max = t.traffic.lightDrawMax, s = t.traffic.lightRadiusM;
      for (let a = 0; a < ap.length && nl < max; a++) {
        const p = ap[a]!;
        const dx = p.x - viewX, dy = p.y - viewY;
        if (dx * dx + dy * dy > r2) continue;
        writeScaled(this.housingM, 16 * nl, s, p.x, Z.props + 0.02, p.y);
        writeScaled(this.lampM, 16 * nl, s * 0.7, p.x, Z.props + 0.03, p.y);
        const state = tr.light(a);
        this.lampC.set(this.lightCols[state === LIGHT_GREEN ? 0 : state === LIGHT_AMBER ? 1 : 2]!, 4 * nl);
        nl++;
      }
    }
    setCount(this.housing, nl);
    setCount(this.lamp, nl);
    this.housing.thinInstanceBufferUpdated('matrix');
    this.lamp.thinInstanceBufferUpdated('matrix');
    this.lamp.thinInstanceBufferUpdated('color');
  }

  dispose(): void {
    for (const mesh of [this.paint, this.details, this.brake, this.housing, this.lamp, this.under]) mesh.dispose();
    this.mat.dispose();
    this.underMat.dispose();
  }
}

/** Uniform XZ scale and translation into a column of a matrix buffer. */
function writeScaled(buf: Float32Array, o: number, s: number, x: number, h: number, y: number): void {
  buf.fill(0, o, o + 16);
  buf[o] = s;
  buf[o + 5] = 1;
  buf[o + 10] = s;
  buf[o + 12] = x;
  buf[o + 13] = h;
  buf[o + 14] = y;
  buf[o + 15] = 1;
}
