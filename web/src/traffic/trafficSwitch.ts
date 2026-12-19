/** localStorage key of the Settings switch "Provoz ve městě" (specs/traffic.md v8); '0' = off. */
export const TRAFFIC_ON_KEY = 'metropole:trafficOn';

/**
 * Whether traffic cars, trams and police run (specs/traffic.md v8 "Vypínač provozu"): a race
 * closes the track whatever the setting (`suppressed`, Z5); benchmark and demo ignore the player's
 * choice (`ignoreUser`) but not a race.
 */
export function trafficLive(userOn: boolean, suppressed: boolean, ignoreUser: boolean): boolean {
  return !suppressed && (userOn || ignoreUser);
}

/** Everything but '0' is on; a missing key is on. */
export function parseTrafficOn(v: string | null): boolean {
  return v !== '0';
}

/**
 * The one traffic switch of a session: the player's setting, the race suppression and the
 * benchmark override, combined by trafficLive. Listeners hear every change of `live`.
 */
export class TrafficSwitch {
  private userOn_: boolean;
  private suppressed_ = false;
  private ignoreUser_: boolean;
  private readonly listeners: Array<(live: boolean) => void> = [];

  constructor(userOn = true, ignoreUser = false) {
    this.userOn_ = userOn;
    this.ignoreUser_ = ignoreUser;
  }

  get live(): boolean {
    return trafficLive(this.userOn_, this.suppressed_, this.ignoreUser_);
  }

  get userOn(): boolean {
    return this.userOn_;
  }

  set userOn(v: boolean) {
    this.change(() => (this.userOn_ = v));
  }

  /** Set by a race (closed track, Z5); the setting comes back when it is cleared. */
  get suppressed(): boolean {
    return this.suppressed_;
  }

  set suppressed(v: boolean) {
    this.change(() => (this.suppressed_ = v));
  }

  get ignoreUser(): boolean {
    return this.ignoreUser_;
  }

  set ignoreUser(v: boolean) {
    this.change(() => (this.ignoreUser_ = v));
  }

  /** Calls fn on every change of `live`; returns the unsubscribe function. */
  onChange(fn: (live: boolean) => void): () => void {
    this.listeners.push(fn);
    return () => {
      const i = this.listeners.indexOf(fn);
      if (i >= 0) this.listeners.splice(i, 1);
    };
  }

  private change(set: () => void): void {
    const before = this.live;
    set();
    const after = this.live;
    if (after !== before) for (const fn of [...this.listeners]) fn(after);
  }
}
