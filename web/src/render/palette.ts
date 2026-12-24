import { GroundKind } from '../gen/pb/citypack_pb';
import { tokens } from '../gen/tokens';
import type { TuningLook } from '../gen/tuning';

/** An RGBA colour with channels 0..1. */
export type Rgba = readonly [number, number, number, number];

/** Parses #RRGGBB or #RRGGBBAA (design/tokens.json). */
export function rgba(hex: string, alpha = 1): Rgba {
  const v = hex.slice(1);
  const a = v.length === 8 ? parseInt(v.slice(6, 8), 16) / 255 : 1;
  return [parseInt(v.slice(0, 2), 16) / 255, parseInt(v.slice(2, 4), 16) / 255, parseInt(v.slice(4, 6), 16) / 255, a * alpha];
}

/** Air of a city by day (specs/citylook.md): sky, haze over the 3D world and the veil of all views. */
export interface Air {
  zenith: Rgba; horizon: Rgba; haze: Rgba;
  /** The haze ramp of the 3D views, metres from the eye. */
  start: number; end: number;
  /** Veil opacity: `tint` everywhere plus `veil` towards the screen edge from `veilInner`. */
  tint: number; veil: number; veilInner: number;
  shadowRatio: number;
}

/** Night of a city (specs/citylook.md v2 "Noc"). */
export interface NightLook {
  zenith: Rgba; horizon: Rgba;
  /** Share of glowing windows and their colours (hex). */
  lit: number; litA: string; litB: string;
  lamp: Rgba;
  neon: Rgba[]; neonShare: number; neonMaxH: number; neonEdge: number;
}

/** World colours and lighting from design/tokens.json (port of world_engine palette.dart). */
export interface Palette {
  land: Rgba; water: Rgba; park: Rgba; plaza: Rgba; pedestrian: Rgba; rail: Rgba;
  sidewalk: Rgba; asphalt: Rgba; alley: Rgba; marking: Rgba; centerLine: Rgba;
  bridgeDeck: Rgba; bridgeEdge: Rgba; tunnel: Rgba; landmark: Rgba;
  facades: Rgba[];
  /** Ground shadow under the player's car, traffic and patrols (specs/style.md `shadow`). */
  shadow: Rgba;
  /** Flat vector look (specs/style.md v2): roof, parapet band and building cast shadow; absent = v1. */
  roof?: Rgba;
  roofEdge?: Rgba;
  castShadow?: Rgba;
  roofLight: number; sunX: number; sunY: number; ambient: number;
  /** Colour of the sunlight on walls and ordinary roofs (specs/citylook.md); absent = white. */
  sun?: Rgba;
  /** The city's air; absent = the shared sky and no veil (night, unknown city, look off). */
  air?: Air;
  /** The city's own night; absent = the shared one. */
  nightLook?: NightLook;
  night: boolean;
}

export const dayPalette: Palette = {
  land: rgba(tokens.colorWorldDayLand), water: rgba(tokens.colorWorldDayWater), park: rgba(tokens.colorWorldDayPark),
  plaza: rgba(tokens.colorWorldDayPlaza), pedestrian: rgba(tokens.colorWorldDayPedestrian), rail: rgba(tokens.colorWorldDayRail), sidewalk: rgba(tokens.colorWorldDaySidewalk),
  asphalt: rgba(tokens.colorWorldDayAsphalt), alley: rgba(tokens.colorWorldDayAlley), marking: rgba(tokens.colorWorldDayMarking),
  centerLine: rgba(tokens.colorWorldDayCenterLine), bridgeDeck: rgba(tokens.colorWorldDayBridgeDeck),
  bridgeEdge: rgba(tokens.colorWorldDayBridgeEdge), tunnel: rgba(tokens.colorWorldDayTunnel), landmark: rgba(tokens.colorWorldDayLandmark),
  facades: tokens.colorWorldDayFacades.map((c) => rgba(c)),
  shadow: rgba(tokens.colorCarShadow),
  roofLight: tokens.lightDayRoofLight, sunX: tokens.lightDaySunX, sunY: tokens.lightDaySunY, ambient: tokens.lightDayAmbient,
  night: false,
};

export const nightPalette: Palette = {
  land: rgba(tokens.colorWorldNightLand), water: rgba(tokens.colorWorldNightWater), park: rgba(tokens.colorWorldNightPark),
  plaza: rgba(tokens.colorWorldNightPlaza), pedestrian: rgba(tokens.colorWorldNightPedestrian), rail: rgba(tokens.colorWorldNightRail), sidewalk: rgba(tokens.colorWorldNightSidewalk),
  asphalt: rgba(tokens.colorWorldNightAsphalt), alley: rgba(tokens.colorWorldNightAlley), marking: rgba(tokens.colorWorldNightMarking),
  centerLine: rgba(tokens.colorWorldNightCenterLine), bridgeDeck: rgba(tokens.colorWorldNightBridgeDeck),
  bridgeEdge: rgba(tokens.colorWorldNightBridgeEdge), tunnel: rgba(tokens.colorWorldNightTunnel), landmark: rgba(tokens.colorWorldNightLandmark),
  facades: tokens.colorWorldNightFacades.map((c) => rgba(c)),
  shadow: rgba(tokens.colorCarShadow),
  roofLight: tokens.lightNightRoofLight, sunX: tokens.lightNightSunX, sunY: tokens.lightNightSunY, ambient: tokens.lightNightAmbient,
  night: true,
};

const CITY_KEYS = [
  'land', 'water', 'park', 'plaza', 'pedestrian', 'rail', 'sidewalk', 'asphalt', 'alley', 'marking',
  'centerLine', 'bridgeDeck', 'bridgeEdge', 'tunnel', 'landmark', 'shadow',
] as const;

/** Token key prefix of a city skin: `nyc` → `colorCityNyc`, `new-york` → `colorCityNewYork`. */
export function cityTokenPrefix(cityId: string): string {
  return 'colorCity' + cityId.split(/[-_]/).filter((w) => w).map((w) => w[0]!.toUpperCase() + w.slice(1)).join('');
}

/** Optional style A keys (specs/style.md v2); a missing one means the thing is not drawn (or v1 roof). */
const OPTIONAL_CITY_KEYS = ['roof', 'roofEdge', 'castShadow'] as const;

const cityCache = new Map<string, Palette>();

/**
 * Day palette of a city skin (specs/style.md "Paleta"): `color.city.<id>` with the shared day
 * lights (`light.day`). A city without a complete skin in the tokens gets `color.world.day`.
 * Night stays `nightPalette` for every city.
 */
export function cityPalette(cityId: string): Palette {
  const hit = cityCache.get(cityId);
  if (hit) return hit;
  const tk = tokens as unknown as Record<string, unknown>;
  const pre = cityTokenPrefix(cityId);
  const key = (k: string): string => pre + k[0]!.toUpperCase() + k.slice(1);
  const facades = tk[key('facades')];
  let p = dayPalette;
  if (CITY_KEYS.every((k) => typeof tk[key(k)] === 'string') && Array.isArray(facades) && facades.length > 0) {
    const c = Object.fromEntries(CITY_KEYS.map((k) => [k, rgba(tk[key(k)] as string)])) as Record<(typeof CITY_KEYS)[number], Rgba>;
    p = { ...dayPalette, ...c, facades: (facades as string[]).map((h) => rgba(h)), night: false };
    for (const k of OPTIONAL_CITY_KEYS) {
      const v = tk[key(k)];
      if (typeof v === 'string') p[k] = rgba(v);
    }
  }
  cityCache.set(cityId, p);
  return p;
}

/** Fog of the 3D views without a city's air, metres from the eye (specs/terrain.md). */
export const FOG_START_M = 500;
export const FOG_END_M = 1500;

const lerp = (a: number, b: number, k: number): number => a + (b - a) * k;

/**
 * The day palette [p] of [cityId] with the city's air and light (specs/citylook.md): needs
 * `look.enabled`, `look.air.enabled`, the city in `look.air.haze_k` and its four colours.
 */
export function withAir(p: Palette, cityId: string, look: TuningLook): Palette {
  const a = look.air;
  const h = a.hazeK.get(cityId), ambient = a.ambient.get(cityId), shadowRatio = a.shadowRatio.get(cityId);
  if (!look.enabled || !a.enabled || p.night || h === undefined || ambient === undefined || shadowRatio === undefined) return p;
  const tk = tokens as unknown as Record<string, unknown>, pre = cityTokenPrefix(cityId);
  const [zenith, horizon, haze, sun] = ['SkyZenith', 'SkyHorizon', 'Haze', 'Sun'].map((k) => tk[pre + k]);
  if (typeof zenith !== 'string' || typeof horizon !== 'string' || typeof haze !== 'string' || typeof sun !== 'string') return p;
  return {
    ...p, ambient, sun: rgba(sun),
    air: {
      zenith: rgba(zenith), horizon: rgba(horizon), haze: rgba(haze),
      start: lerp(FOG_START_M, a.nearStartM, h), end: lerp(FOG_END_M, a.nearEndM, h),
      tint: a.tint * h, veil: a.veil * h, veilInner: a.veilInner, shadowRatio,
    },
  };
}

/** The night palette of [cityId]: the shared one × `nightTint`, with its windows, lamps and neon. */
export function withNight(p: Palette, cityId: string, look: TuningLook): Palette {
  const n = look.night, lit = n.lit.get(cityId), share = n.neonShare.get(cityId);
  if (!look.enabled || !n.enabled || !p.night || lit === undefined || share === undefined) return p;
  const tk = tokens as unknown as Record<string, unknown>, pre = cityTokenPrefix(cityId);
  const [tintHex, litA, litB, lamp] = ['NightTint', 'NightLitA', 'NightLitB', 'NightLamp'].map((k) => tk[pre + k]);
  const neon = tk[`${pre}Neon`];
  if (typeof tintHex !== 'string' || typeof litA !== 'string' || typeof litB !== 'string' || typeof lamp !== 'string' || !Array.isArray(neon)) return p;
  const t = rgba(tintHex), mul = (c: Rgba): Rgba => [c[0] * t[0], c[1] * t[1], c[2] * t[2], c[3]];
  const c = Object.fromEntries(CITY_KEYS.map((k) => [k, mul(p[k])])) as Record<(typeof CITY_KEYS)[number], Rgba>;
  return {
    ...p, ...c, shadow: p.shadow, facades: p.facades.map(mul),
    nightLook: {
      zenith: mul(rgba(tokens.colorWorldSkyNightZenith)), horizon: mul(rgba(tokens.colorWorldSkyNightHorizon)),
      lit, litA, litB, lamp: rgba(lamp),
      neon: (neon as string[]).map((h) => rgba(h)), neonShare: share, neonMaxH: n.neonMaxHM, neonEdge: n.neonEdgeM,
    },
  };
}

/** Neon colour of a building's crown at night, null = none (specs/citylook.md "Neon"). */
export function neonOf(pal: Palette, b: { seed: number; height: number; landmark: number }): Rgba | null {
  const n = pal.nightLook;
  if (!n || n.neon.length === 0 || b.landmark > 0 || b.height >= n.neonMaxH) return null;
  return ((b.seed >>> 24) & 255) / 256 < n.neonShare ? n.neon[(b.seed >>> 0) % n.neon.length]! : null;
}

/** Wall colour [c] facing (nx, ny): ambient plus the sunlit part in the sun's colour, × [k]. */
export function litWall(c: Rgba, pal: Palette, nx: number, ny: number, k = 1): Rgba {
  const lit = (1 - pal.ambient) * Math.max(0, nx * pal.sunX + ny * pal.sunY), s = pal.sun;
  const ch = (i: 0 | 1 | 2): number => Math.min(1, c[i] * k * (pal.ambient + lit * (s ? s[i] : 1)));
  return [ch(0), ch(1), ch(2), 1];
}

/** Roof colour [c] × [k] in the sun's colour. */
export function litRoof(c: Rgba, pal: Palette, k = 1): Rgba {
  const s = pal.sun;
  return [Math.min(1, c[0] * k * (s ? s[0] : 1)), Math.min(1, c[1] * k * (s ? s[1] : 1)), Math.min(1, c[2] * k * (s ? s[2] : 1)), 1];
}

/** Inks of a city skin (`color.city.<id>.inks`, risograph), empty without them. */
export function cityInks(cityId: string): Rgba[] {
  const v = (tokens as unknown as Record<string, unknown>)[cityTokenPrefix(cityId) + 'Inks'];
  return Array.isArray(v) ? (v as string[]).map((h) => rgba(h)) : [];
}

export function groundColor(p: Palette, k: GroundKind): Rgba {
  switch (k) {
    case GroundKind.WATER: return p.water;
    case GroundKind.PARK: return p.park;
    case GroundKind.PLAZA: return p.plaza;
    case GroundKind.PEDESTRIAN: return p.pedestrian;
    case GroundKind.RAIL: return p.rail;
    default: return p.land;
  }
}

/** The colour the distance fades to in the 3D views: the city's haze, else the shared horizon. */
export function horizonColor(pal: Palette): Rgba {
  return pal.air?.haze ?? pal.nightLook?.horizon ?? rgba(pal.night ? tokens.colorWorldSkyNightHorizon : tokens.colorWorldSkyHorizon);
}
