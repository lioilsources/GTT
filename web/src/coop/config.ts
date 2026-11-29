/**
 * When Spolu runs (specs/coop.md v2 "Klient"): the server address is build configuration (C12,
 * `VITE_COOP_SERVER`, see web/.env.example), never tuning. A build without it has Spolu off.
 */

/** Parameters of automated runs and deep links: no Spolu (?coopsim measures without a server). */
export const COOP_SKIP_PARAMS = ['solo', 'bench', 'demo', 'gallery', 'mg', 'skits', 'cars'] as const;
/** Settings switch in localStorage; '0' = off. */
export const COOP_ON_KEY = 'metropole:coopOn';

export interface KeyStore {
  getItem(k: string): string | null;
  setItem(k: string, v: string): void;
}

/** The server base of this build ('' = none). */
export function buildServer(): string {
  const v = (import.meta.env as Record<string, string | undefined>)['VITE_COOP_SERVER'];
  return typeof v === 'string' ? v.trim().replace(/\/+$/, '') : '';
}

/** https://host → wss://host/v1/ws (http → ws for a local server). */
export function wsUrl(base: string): string {
  return `${base.replace(/^http/, 'ws')}/v1/ws`;
}

export function citiesUrl(base: string): string {
  return `${base.replace(/^ws/, 'http')}/v1/cities`;
}

/** The settings switch (default on, K3); storage errors read as on. */
export function readCoopOn(store: KeyStore | null): boolean {
  try {
    return store?.getItem(COOP_ON_KEY) !== '0';
  } catch {
    return true;
  }
}

export function writeCoopOn(store: KeyStore | null, on: boolean): void {
  try {
    store?.setItem(COOP_ON_KEY, on ? '1' : '0');
  } catch {
    // blocked storage: the switch holds until reload
  }
}

/** Pure: whether this page may run Spolu at all (the settings switch comes on top). */
export function coopAllowed(params: URLSearchParams, server: string, enabled: boolean): boolean {
  return enabled && server !== '' && !COOP_SKIP_PARAMS.some((p) => params.has(p));
}

/** `?coopsim=N` (only with ?bench or ?debug): N made-up cars, no server. 0 = off. */
export function simCount(params: URLSearchParams, max: number): number {
  if (!params.has('coopsim') || !(params.has('bench') || params.has('debug'))) return 0;
  const n = Number.parseInt(params.get('coopsim') ?? '', 10);
  return Number.isFinite(n) ? Math.max(0, Math.min(max, n)) : 0;
}
