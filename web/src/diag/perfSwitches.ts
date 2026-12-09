/** Systems the debug panel can switch off (specs/diag.md v2 "Přepínače výkonu"). */
export const PERF_SWITCHES = ['radio', 'coop', 'traffic', 'peds', 'trams', 'trees', 'audio'] as const;
export type PerfSwitch = (typeof PERF_SWITCHES)[number];

/** W storage of the switches (specs/diag.md "Klient W"): `{"off": [...]}`. */
export const PERF_OFF_KEY = 'metropole:perf_off';

export interface PerfStore {
  getItem(k: string): string | null;
  setItem(k: string, v: string): void;
}

const isSwitch = (n: unknown): n is PerfSwitch => typeof n === 'string' && (PERF_SWITCHES as readonly string[]).includes(n);

/** The off set of a stored text; unknown names are ignored. */
export function parsePerfSwitches(text: string | null): Set<PerfSwitch> {
  if (text === null) return new Set();
  try {
    const j = JSON.parse(text) as unknown;
    const list = j !== null && typeof j === 'object' ? (j as { off?: unknown }).off : undefined;
    return new Set(Array.isArray(list) ? list.filter(isSwitch) : []);
  } catch {
    return new Set();
  }
}

/** `?perf_off=radio,traffic` → {radio, traffic}; unknown names are ignored. */
export function parsePerfOff(param: string | null): Set<PerfSwitch> {
  return new Set((param ?? '').split(',').map((s) => s.trim()).filter(isSwitch));
}

/** The switches of the page: stored ones plus `?perf_off=` (forced, not stored). */
export class PerfSwitches {
  private readonly off_ = new Set<PerfSwitch>();
  readonly listeners: Array<() => void> = [];

  constructor(private readonly store: PerfStore | null, private readonly forced_: ReadonlySet<PerfSwitch> = new Set()) {
    try {
      for (const s of parsePerfSwitches(store?.getItem(PERF_OFF_KEY) ?? null)) this.off_.add(s);
    } catch {
      // No storage: everything on.
    }
  }

  on(s: PerfSwitch): boolean {
    return !this.off_.has(s) && !this.forced_.has(s);
  }

  /** Off by `?perf_off=`: the panel shows it off and cannot turn it on. */
  forced(s: PerfSwitch): boolean {
    return this.forced_.has(s);
  }

  get off(): Set<PerfSwitch> {
    return new Set([...this.off_, ...this.forced_]);
  }

  set(s: PerfSwitch, on: boolean): void {
    if (on ? !this.off_.delete(s) : this.off_.has(s)) return;
    if (!on) this.off_.add(s);
    try {
      this.store?.setItem(PERF_OFF_KEY, JSON.stringify({ off: PERF_SWITCHES.filter((x) => this.off_.has(x)) }));
    } catch {
      // Private mode or full storage: the switch lasts this visit only.
    }
    for (const l of this.listeners) l();
  }
}
