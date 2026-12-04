import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { gzipSync } from 'node:zlib';

import { create, toBinary, type DescMessage, type MessageShape } from '@bufbuild/protobuf';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { ArtIndex } from '../src/art/rules';
import { EdgeSchema, GraphSchema, LandmarksSchema, ManifestSchema, NodeSchema, RoadClass, SpotsSchema } from '../src/gen/pb/citypack_pb';
import { Tuning } from '../src/gen/tuning';
import { buildingTris, buildRoads, Tris } from '../src/render/geometry';
import { cityPalette, dayPalette, type Rgba } from '../src/render/palette';
import {
  packSurfaceMaps, SURFACE_NONE, SURFACE_ROAD, SURFACE_ROOF, SURFACE_SIDEWALK, surfaceCityOn, surfaceFactor, surfaceMapPath, surfaceMaps, surfaceSize,
  surfaceUniforms, type SurfaceFrame,
} from '../src/render/surface';
import type { BuildingData, ChunkData } from '../src/world/chunk';
import { City } from '../src/world/model';

const root = join(__dirname, '..', '..');
const yaml = (): Tuning => Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const tuning = yaml();
const gz = <D extends DescMessage>(schema: D, m: MessageShape<D>): Uint8Array => new Uint8Array(gzipSync(toBinary(schema, m)));

const frame = (f: Partial<SurfaceFrame> = {}): SurfaceFrame => ({ cityId: 'prague', night: false, maps: [true, true, true], eye: null, tunnel: false, ...f });

describe('surface textures: uniforms (specs/style.md v3)', () => {
  it('k = intensity per kind by day, × night_scale at night; 1 / tile of the city', () => {
    const s = tuning.surface;
    const u = surfaceUniforms(s, frame());
    expect(u.k).toEqual([s.intensity.road, s.intensity.sidewalk, s.intensity.roof]);
    expect(u.invTile[0]).toBeCloseTo(1 / s.roadTileM.prague, 9);
    expect(u.invTile[1]).toBeCloseTo(1 / s.sidewalkTileM.prague, 9);
    expect(u.invTile[2]).toBeCloseTo(1 / s.roofTileM.prague, 9);
    const n = surfaceUniforms(s, frame({ night: true }));
    for (let i = 0; i < 3; i++) expect(n.k[i]).toBeCloseTo(u.k[i]! * s.nightScale, 9);
  });

  it('fade only in a 3D view (eye given), from above none', () => {
    const s = tuning.surface;
    expect(surfaceUniforms(s, frame()).eye[3]).toBe(0);
    const u = surfaceUniforms(s, frame({ eye: [1, 2, 3] }));
    expect(u.eye).toEqual([1, 2, 3, 1]);
    expect(u.fade).toEqual([s.fadeStartM, s.fadeEndM]);
  });

  it('switch off, city off, unknown city, missing map or a tunnel roof = k 0 (the plain colours of v2)', () => {
    const t = yaml();
    t.surface.enabled = false;
    expect(surfaceUniforms(t.surface, frame()).k).toEqual([0, 0, 0]);
    t.surface.enabled = true;
    t.surface.cities.prague = false;
    expect(surfaceCityOn(t.surface, 'prague')).toBe(false);
    expect(surfaceUniforms(t.surface, frame()).k).toEqual([0, 0, 0]);
    expect(surfaceCityOn(tuning.surface, 'atlantis')).toBe(false);
    expect(surfaceUniforms(tuning.surface, frame({ cityId: 'atlantis' })).k).toEqual([0, 0, 0]);
    expect(surfaceUniforms(tuning.surface, frame({ maps: [true, false, true] })).k[1]).toBe(0);
    expect(surfaceUniforms(tuning.surface, frame({ maps: [false, false, false] })).k).toEqual([0, 0, 0]);
    const tun = surfaceUniforms(tuning.surface, frame({ tunnel: true }));
    expect(tun.k[2]).toBe(0);
    expect(tun.k[0]).toBe(tuning.surface.intensity.road);
  });

  it('the factor: 1 − k × (1 − d), d = 1 or k = 0 keeps the colour, fades out with distance in 3D', () => {
    expect(surfaceFactor(0.45, 1, null, 60, 180)).toBe(1);
    expect(surfaceFactor(0, 0.2, null, 60, 180)).toBe(1);
    expect(surfaceFactor(0.5, 0.6, null, 60, 180)).toBeCloseTo(0.8, 9);
    expect(surfaceFactor(0.5, 0.6, 30, 60, 180)).toBeCloseTo(0.8, 9);
    expect(surfaceFactor(0.5, 0.6, 120, 60, 180)).toBeCloseTo(0.9, 9);
    expect(surfaceFactor(0.5, 0.6, 500, 60, 180)).toBe(1);
  });
});

describe('surface textures: maps', () => {
  it('maps come from the asset index; a missing one is null, no index = none', () => {
    const ix = new ArtIndex([surfaceMapPath('nyc', 'road'), surfaceMapPath('nyc', 'roof')]);
    expect(surfaceMaps(ix, 'nyc')).toEqual(['cities/nyc/surface/road.png', null, 'cities/nyc/surface/roof.png']);
    expect(surfaceMaps(new ArtIndex(), 'nyc')).toEqual([null, null, null]);
  });

  it('packs road / sidewalk / roof into R / G / B, a missing map white', () => {
    const grey = (v: number): Uint8ClampedArray => new Uint8ClampedArray([v, v, v, 255, v, v, v, 255, v, v, v, 255, v, v, v, 255]);
    expect([...packSurfaceMaps([grey(10), null, grey(30)], 2).slice(0, 4)]).toEqual([10, 255, 30, 255]);
  });

  it('size_px as a power of two up to 512', () => {
    expect([surfaceSize(512), surfaceSize(256), surfaceSize(300), surfaceSize(4096), surfaceSize(1)]).toEqual([512, 256, 256, 512, 16]);
  });
});

/** Two kept edges and an alley on the ground, one bridge edge (layer 1). */
async function city(): Promise<City> {
  const edge = (y: number, kept: boolean, layer = 0): ReturnType<typeof create<typeof EdgeSchema>> =>
    create(EdgeSchema, { from: 0, to: 1, points: [0, y * 10, 1000, y * 10], class: RoadClass.PRIMARY, lanes: 4, kept, widthM: 40, layerFrom: layer, layerTo: layer, bridge: layer > 0 });
  const files: Record<string, Uint8Array> = {
    'manifest.pb': gz(ManifestSchema, create(ManifestSchema, { formatVersion: 1, cityId: 'test', chunkM: 256 })),
    'graph.pb': gz(GraphSchema, create(GraphSchema, {
      names: [''], nodes: [create(NodeSchema, { x: 0, y: 500 }), create(NodeSchema, { x: 1000, y: 500 })],
      edges: [edge(50, true), edge(80, false), edge(110, true, 1)],
    })),
    'landmarks.pb': gz(LandmarksSchema, create(LandmarksSchema, {})),
    'spots.pb': gz(SpotsSchema, create(SpotsSchema, {})),
  };
  return City.load({ read: async (p) => files[p] ?? Promise.reject(new Error(p)) });
}

/** Surface kinds of the vertices with colour c. */
function kindsOf(t: Tris, c: Rgba): Set<number> {
  const out = new Set<number>();
  for (let v = 0; v < t.vertexCount; v++) {
    if (t.col[4 * v] === c[0] && t.col[4 * v + 1] === c[1] && t.col[4 * v + 2] === c[2]) out.add(t.surf[v]!);
  }
  return out;
}

describe('surface textures: kinds in the geometry', () => {
  it('asphalt, alleys and decks are road, the sidewalk pass sidewalk, markings, tunnel and bridge edge none', async () => {
    const pal = dayPalette;
    const roads = buildRoads(await city(), tuning, pal);
    const ground = new Tris(), bridge = new Tris();
    for (const r of roads.values()) {
      expect(r.ground.surf.length).toBe(r.ground.vertexCount);
      for (const [a, b] of [[r.ground, ground], [r.bridge, bridge]] as const) {
        b.pos.push(...a.pos);
        b.col.push(...a.col);
        b.surf.push(...a.surf);
      }
    }
    expect(kindsOf(ground, pal.asphalt)).toEqual(new Set([SURFACE_ROAD]));
    expect(kindsOf(ground, pal.sidewalk)).toEqual(new Set([SURFACE_SIDEWALK]));
    expect(kindsOf(ground, pal.alley)).toEqual(new Set([SURFACE_ROAD]));
    expect(kindsOf(ground, pal.marking)).toEqual(new Set([SURFACE_NONE]));
    expect(kindsOf(ground, pal.centerLine)).toEqual(new Set([SURFACE_NONE]));
    expect(kindsOf(bridge, pal.bridgeDeck)).toEqual(new Set([SURFACE_ROAD]));
    expect(kindsOf(bridge, pal.bridgeEdge)).toEqual(new Set([SURFACE_NONE]));
  });

  it('roofs of ordinary buildings are roof; walls, the parapet band and landmark roofs none', () => {
    const b = (landmark: number): BuildingData => ({
      xy: Float32Array.from([0, 0, 10, 0, 10, 10, 0, 10]), ringEnds: Int32Array.from([4]),
      roof: Uint16Array.from([0, 1, 2, 0, 2, 3]), height: 30, minHeight: 0, landmark, collide: true,
      seed: 7, cx: 5, cy: 5, radius: 7.1, wallU: Float32Array.from([0, 10, 20, 30]),
    });
    const chunk = (landmark: number): ChunkData => ({ x: 0, y: 0, ground: [], barriers: [], buildings: [b(landmark)] });
    // Style A (NYC): walls (16 vertices), the roof (4), the parapet band (16).
    const t = new Tris();
    buildingTris(chunk(0), cityPalette('nyc'), tuning, t);
    expect(t.surf.slice(0, 16).every((k) => k === SURFACE_NONE)).toBe(true);
    expect(t.surf.slice(16, 20)).toEqual([SURFACE_ROOF, SURFACE_ROOF, SURFACE_ROOF, SURFACE_ROOF]);
    expect(t.surf.slice(20).every((k) => k === SURFACE_NONE)).toBe(true);
    expect(t.surf.length).toBe(t.vertexCount);
    const lm = new Tris();
    buildingTris(chunk(1), dayPalette, tuning, lm);
    expect(lm.surf.every((k) => k === SURFACE_NONE)).toBe(true);
  });
});
