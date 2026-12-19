// The race host (specs/raceworld.md "Hostitel"): the one place that holds the P0 race state and
// its clock. The client only calls the actions below and reads `race`. The local host (no
// network, alone in the room) applies them to a local Race on the game clock; the Spolu host of R4
// sends them as messages and mirrors the server state, with the server clock.
import { Race, type RaceConfig, type RaceState } from './rules';

export interface AnnounceOpts {
  track: number;
  laps: number;
  collisions: boolean;
  fp: number;
  tier: number;
  seed: number;
}

export interface RaceHost {
  /** The P0 race (state and queries); for the Spolu host a mirror of the server. */
  readonly race: Race;
  /** Room clock, ms (local: game time since the host was made; Spolu: server time). */
  now(): number;
  /** The id of this player in the race. */
  readonly me: string;
  /** True when other people may be in the race (results wait for `done`, the clock runs in pauses). */
  readonly shared: boolean;
  announce(o: AnnounceOpts): RaceState;
  ready(): RaceState;
  cp(lap: number, cp: number, ms: number): RaceState;
  leave(why: 'gaveup' | 'away'): RaceState;
  damage(dv: number, kind: 'car' | 'side' | 'wall', by: string): RaceState;
  hit(k: number, ms: number, dv: number, by: string): RaceState;
  /** Advances the clock by a world step (local host only; Spolu ignores it). */
  advance(dtMs: number): void;
  /** Ends the race state (results closed). */
  close(): void;
  /** Spolu: the server time of the end (RaceEnd), null before it; the local host has none. */
  endAt?(): number | null;
}

/** The host without a network (Z4): announce `alone`, the clock is the game time. */
export class LocalRaceHost implements RaceHost {
  readonly race: Race;
  readonly me = 'me';
  readonly shared = false;
  private clock = 0;

  constructor(config: RaceConfig) {
    this.race = new Race(config);
  }

  now(): number {
    return Math.floor(this.clock);
  }

  advance(dtMs: number): void {
    this.clock += Math.max(0, dtMs);
    this.race.tick(this.now());
  }

  announce(o: AnnounceOpts): RaceState {
    return this.race.apply({ op: 'announce', id: this.me, track: o.track, laps: o.laps, collisions: o.collisions, fp: o.fp, tier: o.tier, seed: o.seed, now: this.now(), alone: true });
  }

  ready(): RaceState {
    return this.race.apply({ op: 'ready', id: this.me, now: this.now() });
  }

  cp(lap: number, cp: number, ms: number): RaceState {
    return this.race.apply({ op: 'cp', id: this.me, lap, cp, ms, now: this.race.s.t0 + ms });
  }

  leave(why: 'gaveup' | 'away'): RaceState {
    return this.race.apply({ op: 'leave', id: this.me, why, now: this.now() });
  }

  damage(dv: number, kind: 'car' | 'side' | 'wall', by: string): RaceState {
    return this.race.apply({ op: 'damage', id: this.me, dv, kind, by, now: this.now() });
  }

  hit(k: number, ms: number, dv: number, by: string): RaceState {
    return this.race.apply({ op: 'hit', k, ms, dv, by, now: this.now() });
  }

  close(): void {
    this.race.apply({ op: 'close' });
  }
}
