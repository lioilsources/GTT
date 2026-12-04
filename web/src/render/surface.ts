import type { TuningSurface } from '../gen/tuning';

/**
 * Surface textures, pure part (specs/style.md v3 "Textury povrchů"): which surface a vertex is,
 * where the detail maps live, the shader uniforms of a frame and the packed map texture. The
 * shader (surfacePlugin.ts) computes `colour × (1 − k × (1 − d))` with d from the map at the
 * fragment's world position / tile; `surfaceFactor` mirrors it for tests.
 */

/** Per-vertex surface kind (the `surfKind` vertex attribute). 0 = no texture (markings, walls, …). */
export const SURFACE_NONE = 0;
export const SURFACE_ROAD = 1;
export const SURFACE_SIDEWALK = 2;
export const SURFACE_ROOF = 3;

/** The textured surfaces in kind order (kind = index + 1); also the map file names. */
export const SURFACE_KINDS = ['road', 'sidewalk', 'roof'] as const;
export type SurfaceKindName = (typeof SURFACE_KINDS)[number];

/** Vertex buffer kind of the surface attribute. */
export const SURFACE_ATTRIBUTE = 'surfKind';

/** surface.cities.<id>: the city has textures at all (unknown city = off). */
export function surfaceCityOn(s: TuningSurface, cityId: string): boolean {
  return Object.prototype.hasOwnProperty.call(s.cities, cityId) && (s.cities as unknown as Record<string, unknown>)[cityId] === true;
}

/** Path of a detail map relative to `assets/` (as listed in assets/index.json). */
export function surfaceMapPath(cityId: string, kind: SurfaceKindName): string {
  return `cities/${cityId}/surface/${kind}.png`;
}

/** The map path per kind (road, sidewalk, roof), null where the index has no such file. */
export function surfaceMaps(index: { has(path: string): boolean }, cityId: string): (string | null)[] {
  return SURFACE_KINDS.map((k) => {
    const p = surfaceMapPath(cityId, k);
    return index.has(p) ? p : null;
  });
}

/** Map size in pixels: surface.size_px as a power of two in 16..512 (the maps are 512²). */
export function surfaceSize(sizePx: number): number {
  let s = 16;
  while (s * 2 <= Math.min(512, sizePx)) s *= 2;
  return s;
}

/** Uniforms of one frame. k and invTile per kind (road, sidewalk, roof); eye.w 1 = fade with distance. */
export interface SurfaceUniforms {
  k: [number, number, number];
  invTile: [number, number, number];
  eye: [number, number, number, number];
  fade: [number, number];
}

export interface SurfaceFrame {
  cityId: string;
  night: boolean;
  /** The maps loaded per kind (a missing map = plain colour for that kind). */
  maps: readonly boolean[];
  /** Chase or cockpit eye in Babylon axes (x, up, world y); null from above (no fade). */
  eye: [number, number, number] | null;
  /** The car is in a tunnel: roofs are see-through from above, without texture. */
  tunnel: boolean;
}

/**
 * Uniforms of a frame: k = surface.intensity.<kind> (× night_scale at night), 0 where the
 * switch, the city or the map is off (factor 1 = the plain colours of v2); 1 / tile per kind.
 */
export function surfaceUniforms(s: TuningSurface, f: SurfaceFrame): SurfaceUniforms {
  const on = s.enabled && surfaceCityOn(s, f.cityId);
  const scale = f.night ? s.nightScale : 1;
  const ks = [s.intensity.road, s.intensity.sidewalk, s.intensity.roof];
  const tiles = [s.roadTileM.get(f.cityId), s.sidewalkTileM.get(f.cityId), s.roofTileM.get(f.cityId)];
  const k = [0, 0, 0] as [number, number, number];
  const invTile = [0, 0, 0] as [number, number, number];
  for (let i = 0; i < 3; i++) {
    const tile = tiles[i];
    const off = !on || !f.maps[i] || tile === undefined || tile <= 0 || (i === SURFACE_ROOF - 1 && f.tunnel);
    k[i] = off ? 0 : Math.max(0, Math.min(1, ks[i]! * scale));
    invTile[i] = tile !== undefined && tile > 0 ? 1 / tile : 0;
  }
  const e = f.eye;
  return { k, invTile, eye: e ? [e[0], e[1], e[2], 1] : [0, 0, 0, 0], fade: [s.fadeStartM, s.fadeEndM] };
}

export function smoothstep(e0: number, e1: number, x: number): number {
  if (e1 <= e0) return x < e0 ? 0 : 1;
  const t = Math.max(0, Math.min(1, (x - e0) / (e1 - e0)));
  return t * t * (3 - 2 * t);
}

/**
 * The colour factor the shader applies: 1 − k' × (1 − d), k' = k × (1 − smoothstep(fade, dist))
 * in a 3D view (dist = distance from the eye), k' = k from above (dist null).
 */
export function surfaceFactor(k: number, d: number, dist: number | null, fadeStart: number, fadeEnd: number): number {
  const kk = dist === null ? k : k * (1 - smoothstep(fadeStart, fadeEnd, dist));
  return 1 - kk * (1 - d);
}

/**
 * One RGBA texture of `size`² with the road map in R, sidewalk in G, roof in B (each a grey map
 * as RGBA pixels, its red channel taken); a missing map is white (d = 1, no change).
 */
export function packSurfaceMaps(maps: readonly (Uint8ClampedArray | Uint8Array | null)[], size: number): Uint8Array {
  const n = size * size;
  const out = new Uint8Array(n * 4);
  for (let c = 0; c < 3; c++) {
    const m = maps[c];
    for (let i = 0; i < n; i++) out[4 * i + c] = m && m.length >= 4 * n ? m[4 * i]! : 255;
  }
  for (let i = 0; i < n; i++) out[4 * i + 3] = 255;
  return out;
}
