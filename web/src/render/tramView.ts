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
import type { Terrain } from '../world/terrain';
import type { Trams } from '../trams/trams';
import { baseHeight, Tris, Z } from './geometry';
import { rgba, type Rgba } from './palette';
import { setCount, setShadowColour } from './shadow';
import { tramSway } from '../drive/ramState';

/** Whether [cityId] draws its trams as double-deckers (`trams.double_decker`, specs/trams.md v4). */
export function tramDecker(tuning: Tuning, cityId: string): boolean {
  const map = tuning.trams.doubleDecker as object;
  return Object.prototype.hasOwnProperty.call(map, cityId) && (map as Record<string, unknown>)[cityId] === true;
}

/** Body and stripe of a city's trams: its own livery (specs/trams.md v6, color.trams.cityBody) or the common one. */
export function tramColours(cityId: string): { body: string; stripe: string } {
  const own = (map: Readonly<Record<string, string>>, common: string): string => (Object.hasOwn(map, cityId) ? map[cityId]! : common);
  return {
    body: own(tokens.colorTramsCityBody, tokens.colorTramsBody),
    stripe: own(tokens.colorTramsCityStripe, tokens.colorTramsStripe),
  };
}

/**
 * Tram cars (specs/trams.md "Kreslení"): rounded rectangles in the city's livery (v6, else
 * color.trams.body) with a stripe and window bands (windowLit at night); in a double-decker city
 * (v4) a narrower green car with a cream band, a roof, two window rows per side, a windscreen at
 * both ends and a longer shadow. Thin instances over preallocated buffers, so a frame allocates nothing; three draw calls. Rails and
 * stops are part of the road meshes (geometry.ts).
 */
export class TramView {
  private readonly mat: StandardMaterial;
  private readonly body: Mesh;
  private readonly details: Mesh;
  private readonly windows: Mesh;
  private readonly carM: Float32Array;
  private readonly winC: Float32Array;
  private readonly winDay: Rgba;
  private readonly winNight: Rgba;
  private readonly m = Matrix.Identity();
  private readonly tmp = Matrix.Identity();
  private night = false;
  private nightDirty = true;

  constructor(
    scene: Scene,
    readonly trams: Trams,
    readonly tuning: Tuning,
    cityId = '',
  ) {
    const m = (this.mat = new StandardMaterial('trams', scene));
    m.disableLighting = true;
    m.emissiveColor = Color3.White();
    m.diffuseColor = Color3.Black();
    m.specularColor = Color3.Black();
    m.sideOrientation = Material.ClockWiseSideOrientation;

    const t = tuning.trams;
    const white: Rgba = [1, 1, 1, 1];
    const body = new Tris();
    const det = new Tris();
    const win = new Tris();
    if (tramDecker(tuning, cityId)) {
      // Double-decker (v4): drawn narrower than the body, twice the shadow offset of a low car.
      const hl = t.carLengthM / 2, hw = (t.carWidthM / 2) * t.deckerWidthFrac;
      const r = hw * 0.25, sh = 1.2;
      roundedRect(body, hl, hw, r, 0.02, rgba(tokens.colorTramsDeckerBody));
      det.rect(0, 0, 0, -hl + sh, -hw - sh, hl + sh, hw - sh, -0.02, rgba(tokens.colorCarShadow));
      const band = rgba(tokens.colorTramsDeckerStripe);
      det.rect(0, 0, 0, -hl + r, hw * 0.62, hl - r, hw * 0.74, 0.04, band);
      det.rect(0, 0, 0, -hl + r, -hw * 0.74, hl - r, -hw * 0.62, 0.04, band);
      det.rect(0, 0, 0, -hl * 0.86, -hw * 0.3, hl * 0.86, hw * 0.3, 0.04, rgba(tokens.colorTramsDeckerRoof));
      // Lower deck at the edge, upper deck inside the band, a windscreen at both ends.
      for (const [a, b] of [[0.8, 0.94], [0.38, 0.56]] as const) {
        win.rect(0, 0, 0, -hl + r, hw * a, hl - r, hw * b, 0.03, white);
        win.rect(0, 0, 0, -hl + r, -hw * b, hl - r, -hw * a, 0.03, white);
      }
      win.rect(0, 0, 0, hl * 0.9, -hw * 0.7, hl * 0.97, hw * 0.7, 0.03, white);
      win.rect(0, 0, 0, -hl * 0.97, -hw * 0.7, -hl * 0.9, hw * 0.7, 0.03, white);
    } else {
      const hl = t.carLengthM / 2, hw = t.carWidthM / 2;
      const r = hw * 0.4;
      const colours = tramColours(cityId);
      roundedRect(body, hl, hw, r, 0.02, rgba(colours.body));
      det.rect(0, 0, 0, -hl + 0.6, -hw - 0.6, hl + 0.6, hw - 0.6, -0.02, rgba(tokens.colorCarShadow));
      const stripe = rgba(colours.stripe);
      det.rect(0, 0, 0, -hl + r, -hw * 0.12, hl - r, hw * 0.12, 0.04, stripe);
      win.rect(0, 0, 0, -hl + r, hw * 0.55, hl - r, hw * 0.85, 0.03, white);
      win.rect(0, 0, 0, -hl + r, -hw * 0.85, hl - r, -hw * 0.55, 0.03, white);
    }

    const n = t.maxTrams * t.carsPerTram;
    this.body = this.mesh(scene, 'tram-body', body, false);
    this.details = this.mesh(scene, 'tram-details', det, true);
    this.windows = this.mesh(scene, 'tram-windows', win, false);
    this.carM = new Float32Array(n * 16);
    this.winC = new Float32Array(n * 4).fill(1);
    this.body.thinInstanceSetBuffer('matrix', this.carM, 16, false);
    this.details.thinInstanceSetBuffer('matrix', this.carM, 16, false);
    this.windows.thinInstanceSetBuffer('matrix', this.carM, 16, false);
    this.windows.thinInstanceSetBuffer('color', this.winC, 4, false);
    for (const mesh of [this.body, this.details, this.windows]) setCount(mesh, 0);
    this.winDay = rgba(tokens.colorTramsWindow);
    this.winNight = rgba(tokens.colorTramsWindowLit);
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
    setShadowColour(this.details, 4, c);
  }

  /** Lit windows at night (color.trams.windowLit). */
  setNight(night: boolean): void {
    if (night === this.night) return;
    this.night = night;
    this.nightDirty = true;
  }

  /** Heights of the city (specs/terrain.md); null = flat. */
  terrain: Terrain | null = null;

  /** Writes the instance buffers; call once per frame before scene.render. */
  update(playerLayer: number): void {
    const lift = this.tuning.layers.deckLiftM;
    const inTunnel = playerLayer < 0;
    const max = this.carM.length / 16;
    let n = 0;
    for (const c of this.trams.items) {
      if (c.layer < 0 !== inTunnel || n >= max) continue;
      const h = baseHeight(this.terrain, c.x, c.y, c.layer, lift, this.terrain?.vehicleZ(c.x, c.y, c.heading, c.layer)) + Z.car;
      // Babylon rotates about +Y clockwise seen from above; world headings are CCW. A hit sways
      // the whole tram about its long axis (specs/ram.md 6).
      const sway = tramSway(c.tram.swayT, this.tuning.ram);
      if (sway !== 0) {
        Matrix.RotationXToRef(sway, this.m);
        Matrix.RotationYToRef(-c.heading, this.tmp);
        this.m.multiplyToRef(this.tmp, this.m);
      } else {
        Matrix.RotationYToRef(-c.heading, this.m);
      }
      this.m.setTranslationFromFloats(c.x, h, c.y);
      this.m.copyToArray(this.carM, 16 * n);
      n++;
    }
    if (this.nightDirty) {
      this.nightDirty = false;
      const col = this.night ? this.winNight : this.winDay;
      for (let i = 0; i < max; i++) this.winC.set(col, 4 * i);
      this.windows.thinInstanceBufferUpdated('color');
    }
    setCount(this.body, n);
    setCount(this.details, n);
    setCount(this.windows, n);
    this.body.thinInstanceBufferUpdated('matrix');
    this.details.thinInstanceBufferUpdated('matrix');
    this.windows.thinInstanceBufferUpdated('matrix');
  }

  dispose(): void {
    for (const mesh of [this.body, this.details, this.windows]) mesh.dispose();
    this.mat.dispose();
  }
}

/** Rectangle ±hl × ±hw with corners rounded by r, centred at the origin. */
function roundedRect(t: Tris, hl: number, hw: number, r: number, h: number, c: Rgba): void {
  t.rect(0, 0, 0, -hl + r, -hw, hl - r, hw, h, c);
  t.rect(0, 0, 0, -hl, -hw + r, -hl + r, hw - r, h, c);
  t.rect(0, 0, 0, hl - r, -hw + r, hl, hw - r, h, c);
  for (const [x, y] of [[hl - r, hw - r], [-hl + r, hw - r], [-hl + r, -hw + r], [hl - r, -hw + r]] as const) {
    t.disc(x, y, r, h, c, 8);
  }
}
