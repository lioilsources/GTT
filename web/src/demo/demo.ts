import type { TuningDemo } from '../gen/tuning';

/**
 * ?demo=<id> (specs/bench.md v3 "Demo záběr", L-S9): the only demo is `roadster`. The demo pins
 * the city, keeps the game quiet (no intro card, no Spolu, clear weather, no debug HUD) and runs
 * the world with a fixed frame time.
 */
export const DEMO_IDS = ['roadster'] as const;

export function isDemo(params: URLSearchParams): boolean {
  return (DEMO_IDS as readonly string[]).includes(params.get('demo') ?? '');
}

/** The parameters the game starts with in demo mode (a copy; `params` stays as it was). */
export function demoParams(params: URLSearchParams, demo: TuningDemo): URLSearchParams {
  const p = new URLSearchParams(params);
  p.set('city', demo.city);
  for (const k of ['debug', 'bench', 'route', 'spot', 'mg', 'gallery', 'skits', 'cars', 'play', 'flat', 'passport', 'about']) p.delete(k);
  p.set('nointro', '');
  p.set('solo', '');
  p.set('weather', 'clear');
  p.set('camera', demo.camera);
  return p;
}

/** Replaces every entry of `dst` with those of `src` (the page keeps one params object). */
export function assignParams(dst: URLSearchParams, src: URLSearchParams): void {
  for (const k of [...dst.keys()]) dst.delete(k);
  for (const [k, v] of src) dst.append(k, v);
}

/** Demo time (s) of the og.png still: og_at_s, or the middle of the hop when it is 0. */
export function ogMoment(demo: TuningDemo, hopAt: number, airS: number): number {
  return demo.ogAtS > 0 ? demo.ogAtS : hopAt + airS / 2;
}
