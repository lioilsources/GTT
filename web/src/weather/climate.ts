import type { MessageKey } from '../gen/i18n';
import { tokens } from '../gen/tokens';
import type { TuningWeather, TuningWeatherRainSkins } from '../gen/tuning';
import type { WeatherKind } from './rules';

/** Climate of a city (specs/citylook.md v2 "Podnebí"): weights of the kinds and how rain and fog look. */
export type RainSkin = keyof Pick<TuningWeatherRainSkins, 'rain' | 'drizzle' | 'downpour' | 'snow'>;
export type FogSkin = 'fog' | 'sea' | 'smog' | 'dust' | 'haze';

export interface Climate {
  /** Clear, rain, fog. */
  weights: [number, number, number];
  rain: RainSkin;
  fog: FogSkin;
}

const RAIN: Record<RainSkin, MessageKey> = { rain: 'weatherRain', drizzle: 'weatherDrizzle', downpour: 'weatherDownpour', snow: 'weatherSnow' };
const FOG: Record<FogSkin, { text: MessageKey; color: string }> = {
  fog: { text: 'weatherFog', color: tokens.colorWeatherFog },
  sea: { text: 'weatherSea', color: tokens.colorWeatherFogSea },
  smog: { text: 'weatherSmog', color: tokens.colorWeatherFogSmog },
  dust: { text: 'weatherDust', color: tokens.colorWeatherFogDust },
  haze: { text: 'weatherHaze', color: tokens.colorWeatherFogHaze },
};

/** The climate of [cityId]; an unknown city has the one of New York with plain rain and fog. */
export function climateOf(t: TuningWeather, cityId: string): Climate {
  const of = (m: { toJson(): unknown }): unknown => (m.toJson() as Record<string, unknown>)[cityId];
  const w = (of(t.weights) as number[] | undefined) ?? t.weights.nyc, r = String(of(t.rainSkin) ?? 'rain'), f = String(of(t.fogSkin) ?? 'fog');
  return { weights: [w[0] ?? 0, w[1] ?? 0, w[2] ?? 0], rain: r in RAIN ? (r as RainSkin) : 'rain', fog: f in FOG ? (f as FogSkin) : 'fog' };
}

export const rainColor = (c: Climate): string => (c.rain === 'snow' ? tokens.colorWeatherSnow : tokens.colorWeatherRain);
export const fogColor = (c: Climate): string => FOG[c.fog].color;

/** Toast and icon text of a kind in this climate. */
export function weatherText(c: Climate, k: WeatherKind): MessageKey {
  return k === 'rain' ? RAIN[c.rain] : k === 'fog' ? FOG[c.fog].text : 'weatherClear';
}
