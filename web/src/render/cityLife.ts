import type { Material } from '@babylonjs/core/Materials/material';
import { VertexBuffer } from '@babylonjs/core/Buffers/buffer';
import type { StandardMaterial } from '@babylonjs/core/Materials/standardMaterial';
import { Mesh } from '@babylonjs/core/Meshes/mesh';
import { VertexData } from '@babylonjs/core/Meshes/mesh.vertexData';
import type { Scene } from '@babylonjs/core/scene';

import { GreenClass, WaterClass } from '../gen/pb/citypack_pb';
import type { Tuning } from '../gen/tuning';
import type { DriveWorld } from '../drive/driveWorld';
import type { ChunkData } from '../world/chunk';
import type { City } from '../world/model';
import { AirLife, lifeStrength, type LifeView } from './airLife';
import { baseHeight, Tris } from './geometry';
import { DYNAMIC_LAYERS } from './risograph';
import { detailRules, streetDetails, type DetailRules } from './streetDetails';
import { treeLook } from './treeShapes';

/** Room of the life mesh: no thing has more vertices or triangles than a bird (14, 10) or a puff (9, 8). */
const THING_V = 14, THING_I = 30;
/** The flat details lie just over the road markings and building shadows. */
const FLAT_LIFT = 0.02;

/**
 * Meshes of the street details and the life in the air (specs/citylook.md v6, v7): one still mesh per
 * chunk, built one chunk a frame, and one small mesh written again every frame.
 */
export class CityLife {
  private readonly rules: DetailRules | null;
  private readonly air: AirLife;
  private readonly details = new Map<number, Mesh | null>();
  private readonly mesh: Mesh | null = null;
  private readonly pos: Float32Array;
  private readonly col: Float32Array;
  private readonly idx: Uint16Array;
  private version = 0;
  private strength = 1;
  private allow = { life: true, details: true };
  private night = false;
  private readonly tris = new Tris();

  constructor(
    readonly scene: Scene, readonly city: City, readonly tuning: Tuning, readonly drive: DriveWorld,
    private readonly mat: StandardMaterial, private readonly world: (m: Mesh) => Mesh,
  ) {
    mat.backFaceCulling = false;
    this.rules = detailRules(tuning, city.id);
    this.air = new AirLife(city, drive.nature, tuning, treeLook(city.id, tuning.look), (x, y) => this.ground(x, y));
    const n = this.air.idle ? 0 : tuning.look.life.max;
    this.pos = new Float32Array(3 * THING_V * n);
    this.col = new Float32Array(4 * THING_V * n);
    this.idx = new Uint16Array(THING_I * n);
    if (n === 0) return;
    const m = (this.mesh = new Mesh('city-life', scene)), vd = new VertexData();
    vd.positions = this.pos;
    vd.colors = this.col;
    vd.indices = this.idx;
    vd.applyToMesh(m, true);
    m.material = mat as Material;
    m.hasVertexAlpha = true;
    m.isPickable = false;
    m.alwaysSelectAsActiveMesh = true;
    m.doNotSyncBoundingInfo = true;
    m.layerMask = DYNAMIC_LAYERS;
    m.setEnabled(false);
  }

  private ground(x: number, y: number): number {
    return baseHeight(this.drive.terrain, x, y, 0, 0) + FLAT_LIFT + (this.drive.terrain.enabled ? 0 : 0.11);
  }

  setQuality(q: { life: boolean; details: boolean }): void {
    this.allow = { life: q.life, details: q.details };
  }

  /** Weights of rain and fog (specs/weather.md). */
  setWeather(rain: number, fog: number): void {
    this.strength = lifeStrength(rain, fog, this.tuning.look.life.clearMin);
  }

  /** Day or night changed: the colours are in the vertices. */
  setNight(night: boolean): void {
    if (night === this.night) return;
    this.night = night;
    for (const m of this.details.values()) m?.dispose();
    this.details.clear();
  }

  chunkAdded(): void {
    this.version++;
  }

  chunkRemoved(key: number): void {
    this.details.get(key)?.dispose();
    this.details.delete(key);
    this.version++;
  }

  /** Per frame: [chunks] by key with the drawn ones marked, axes of the view; nothing in a tunnel. */
  update(chunks: ReadonlyMap<number, { data: ChunkData; near: boolean }>, view: LifeView, tunnel: boolean): void {
    const show = this.allow.details && !tunnel, car = this.drive.car;
    if (this.rules) {
      let next: [number, ChunkData] | null = null, best = Infinity;
      const cm = this.city.chunkM;
      for (const [k, c] of chunks) {
        const m = this.details.get(k);
        if (m) m.setEnabled(show && c.near);
        else if (m === undefined && show && c.near) {
          const d = Math.hypot((c.data.x + 0.5) * cm - car.x, (c.data.y + 0.5) * cm - car.y);
          if (d < best) { best = d; next = [k, c.data]; }
        }
      }
      if (next) this.details.set(next[0], this.build(next[1], next[0]));
    }
    const m = this.mesh;
    if (!m) return;
    const t = this.tris;
    t.pos.length = t.col.length = t.idx.length = t.uv.length = t.surf.length = 0;
    if (this.allow.life && !tunnel) this.air.build(t, car.x, car.y, this.version, this.drive.time, this.strength, this.night, view);
    m.setEnabled(!t.empty);
    if (t.empty) return;
    this.pos.fill(0).set(t.pos);
    this.col.fill(0).set(t.col);
    this.idx.fill(0).set(t.idx);
    m.updateVerticesData(VertexBuffer.PositionKind, this.pos);
    m.updateVerticesData(VertexBuffer.ColorKind, this.col);
    m.updateIndices(this.idx);
  }

  private build(c: ChunkData, key: number): Mesh | null {
    const t = new Tris(), nature = this.drive.nature;
    streetDetails(c.x, c.y, this.city.graph.edgesIn(c.x, c.y, this.city.chunkM).map((i) => this.city.graph.edges[i]!), c.buildings, this.rules!, {
      cityId: this.city.id, tuning: this.tuning, night: this.night, chunkM: this.city.chunkM,
      ground: (x, y) => this.ground(x, y),
      shore: (x, y) => nature.waterAt(x, y)?.cls === WaterClass.WATER_SEA || nature.greenAt(x, y)?.cls === GreenClass.GREEN_SAND,
    }, t);
    if (t.empty) return null;
    const m = new Mesh(`details-${key}`, this.scene), vd = new VertexData();
    vd.positions = new Float32Array(t.pos);
    vd.colors = new Float32Array(t.col);
    vd.indices = t.vertexCount > 65535 ? new Uint32Array(t.idx) : new Uint16Array(t.idx);
    vd.applyToMesh(m, false);
    m.material = this.mat as Material;
    m.hasVertexAlpha = false;
    m.isPickable = false;
    m.doNotSyncBoundingInfo = true;
    m.freezeWorldMatrix();
    return this.world(m);
  }

  /** Numbers for tests and the debug panel. */
  get stats(): { chunks: number; things: number } {
    return { chunks: [...this.details.values()].filter((m) => m?.isEnabled()).length, things: this.mesh?.isEnabled() ? this.air.count : 0 };
  }

  dispose(): void {
    for (const m of this.details.values()) m?.dispose();
    this.details.clear();
    this.mesh?.dispose();
  }
}
