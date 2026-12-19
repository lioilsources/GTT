// The Spolu race host (specs/raceworld.md "Hostitel Spolu", specs/coop.md v8 "Závody", M28-R4):
// the race lives on the server; this host sends the actions as messages and keeps a mirror of the
// P0 state (with the track, so the computer drivers come from aiPos like everyone else's) built
// from RaceOpen, RaceField, RaceState and RaceHit. The clock is the server clock. Own checkpoints,
// damage and hits apply to the mirror at once (the session sees them in the same frame); the
// server's rows win for everyone else and for the player once they are not behind. The phase done
// waits for RaceEnd, so every client ends at the same server time with the same rows.
import type { AnnounceOpts, RaceHost } from './host';
import { Race, type RaceConfig, type RaceEntry, type RaceOut, type RacePhase, type RaceState } from './rules';

/** Messages to the server (the race part of coop.proto ClientMsg). */
export type RaceSend =
  | { case: 'raceNew'; value: { track: number; laps: number; collisions: boolean; fp: number; tier: number; ncp: number; lenDm: number } }
  | { case: 'raceJoin'; value: { race: number; fp: number; tier: number } }
  | { case: 'raceReady'; value: { race: number } }
  | { case: 'raceCp'; value: { race: number; lap: number; cp: number; ms: number } }
  | { case: 'raceLeave'; value: { race: number } }
  | { case: 'raceDmg'; value: { race: number; hp: number } }
  | { case: 'raceHit'; value: { race: number; k: number; ms: number; dv: number; by: number } };

/** The server's view of the room race (RaceOpen), plain numbers. */
export interface RaceOpenInfo {
  race: number;
  track: number;
  startMs: number;
  from: number;
  laps: number;
  collisions: boolean;
  fp: number;
  phase: RacePhase;
  people: number;
}

export interface RaceRacerInfo {
  id: string;
  slot: number;
  tier: number;
  grid: number;
  name: { adj: number; noun: number; num: number } | null;
}

export interface RaceFieldInfo {
  race: number;
  racers: RaceRacerInfo[];
  ai: number;
  level: number;
  seed: number;
  startMs: number;
  laps: number;
}

export interface RaceRowInfo {
  i: number;
  lap: number;
  cp: number;
  cpMs: number;
  ms: number;
  best: number;
  out: RaceOut;
  hp: number;
  td: number;
  /** Wrecked: progress and race ms of the wreck (the standings order wrecks by them). */
  wCps: number;
  wMs: number;
}

export interface RaceBestInfo {
  id: string;
  name: { adj: number; noun: number; num: number } | null;
  ms: number;
  lapMs: number;
}

export interface RaceRecordInfo {
  track: number;
  day: RaceBestInfo | null;
  all: RaceBestInfo | null;
}

export interface RaceEndInfo {
  race: number;
  order: number[];
  record: RaceRecordInfo | null;
  endMs: number;
}

/** The link to the coop client this host needs. */
export interface RaceLink {
  serverNowMs(): number;
  send(m: RaceSend): void;
}

export const PHASES: readonly RacePhase[] = ['none', 'open', 'gather', 'lights', 'run', 'done'];
export const OUTS: readonly RaceOut[] = ['', 'gaveup', 'away', 'dnf', 'wrecked'];
const RANK: Record<RacePhase, number> = { none: 0, open: 1, gather: 2, lights: 3, run: 4, done: 5 };

export const hexId = (b: Uint8Array): string => Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');

const human = (id: string, tier: number): RaceEntry => ({
  id, ai: -1, tier, grid: -1, lap: 0, cp: 0, cpMs: 0, lapMs: 0, best: -1, ms: -1, out: '', hp: 0, hpAt: 0, td: 0, wCps: 0, wMs: 0,
});

export class SpoluRaceHost implements RaceHost {
  readonly race: Race;
  /** The connection was lost during the race: finish locally against the computer. */
  lost = false;
  get shared(): boolean {
    return !this.lost;
  }
  /** Server id of the race (0 until RaceOpen). */
  id = 0;
  /** People of the last RaceField (racer index order). */
  racers: RaceRacerInfo[] = [];
  /** RaceEnd once it came. */
  end: RaceEndInfo | null = null;
  /** Refused (busy, full, pack, closed): the session ends. */
  refused: 'busy' | 'full' | 'pack' | 'closed' | null = null;
  private readyAt = -Infinity;
  private dmgSent = 0;
  private dmgAt = -Infinity;
  private fieldPhase: RacePhase = 'none';

  constructor(
    config: RaceConfig,
    private readonly link: RaceLink,
    readonly me: string,
    private readonly dmgRateMs: number,
    /** race.derby.hit_echo_ms: an own hit without an echo by then was refused. */
    private readonly hitEchoMs: number,
  ) {
    this.race = new Race(config);
  }

  now(): number {
    return Math.floor(this.link.serverNowMs());
  }

  /** The server time of the end (RaceEnd), for the session's results. */
  endAt(): number | null {
    return this.end ? this.end.endMs : null;
  }

  advance(): void {
    if (this.refused) {
      this.race.s.phase = 'none';
      return;
    }
    if (this.race.s.phase === 'none') return;
    this.race.tick(this.now());
    const s = this.race.s;
    // done only from RaceEnd (or when the link is lost: then the local end, spec "Výpadek spojení")
    if (this.end) s.phase = 'done';
    else if (s.phase === 'done' && !this.lost) s.phase = 'run';
    // An own hit without an echo was refused by the server (late, over the cap): drop it.
    const n = this.pendingHits.length;
    if (!this.lost) for (let i = n - 1; i >= 0; i--) if (this.now() - this.pendingHits[i]!.at > this.hitEchoMs) this.pendingHits.splice(i, 1);
    if (this.pendingHits.length !== n) this.syncHits();
    this.flushDmg();
  }

  /** Announce: RaceNew; the mirror is open until RaceOpen says more. */
  announce(o: AnnounceOpts): RaceState {
    const st = this.race.apply({ op: 'announce', id: this.me, track: o.track, laps: o.laps, collisions: o.collisions, fp: o.fp, tier: o.tier, seed: 0, now: this.now(), alone: false });
    this.link.send({ case: 'raceNew', value: { track: o.track, laps: o.laps, collisions: o.collisions, fp: o.fp, tier: o.tier, ncp: this.race.ncp, lenDm: this.race.lenDm } });
    return st;
  }

  /** Enter the open race of the room (RaceJoin); the session starts with the field that names me. */
  join(open: RaceOpenInfo, tier: number): void {
    this.id = open.race;
    this.onOpen(open);
    this.link.send({ case: 'raceJoin', value: { race: open.race, fp: open.fp, tier } });
  }

  ready(): RaceState {
    const now = this.now();
    if (this.id !== 0 && now - this.readyAt >= 1000) {
      this.readyAt = now;
      this.link.send({ case: 'raceReady', value: { race: this.id } });
    }
    return this.race.s;
  }

  cp(lap: number, cp: number, ms: number): RaceState {
    const st = this.race.apply({ op: 'cp', id: this.me, lap, cp, ms, now: this.race.s.t0 + ms });
    if (st.last === 'ok' && this.id !== 0) this.link.send({ case: 'raceCp', value: { race: this.id, lap, cp, ms } });
    return st;
  }

  leave(why: 'gaveup' | 'away'): RaceState {
    const st = this.race.apply({ op: 'leave', id: this.me, why, now: this.now() });
    if (this.id !== 0) this.link.send({ case: 'raceLeave', value: { race: this.id } });
    return st;
  }

  damage(dv: number, kind: 'car' | 'side' | 'wall', by: string): RaceState {
    const st = this.race.apply({ op: 'damage', id: this.me, dv, kind, by, now: this.now() });
    this.flushDmg();
    return st;
  }

  /** Own hit: into the mirror until its echo (the server's order decides the cap for everyone). */
  hit(k: number, ms: number, dv: number, by: string): RaceState {
    const st = this.race.apply({ op: 'hit', k, ms, dv, by, now: this.now() });
    if (st.last === 'ok' && this.id !== 0) {
      this.pendingHits.push({ k, ms, dv, by, at: this.now() });
      this.link.send({ case: 'raceHit', value: { race: this.id, k, ms, dv, by: by === this.me ? 1 : 0 } });
    }
    return st;
  }

  close(): void {
    // Results closed: the server frees the room when everyone has (RaceLeave in done).
    if (this.id !== 0 && this.end) this.link.send({ case: 'raceLeave', value: { race: this.id } });
    this.race.apply({ op: 'close' });
  }

  /** The own damage to the server, at most one rise per race.derby.dmg_rate_s (RaceDmg). */
  private flushDmg(): void {
    const e = this.mine();
    if (!e || this.id === 0 || e.hp <= this.dmgSent) return;
    const now = this.now();
    if (now - this.dmgAt < this.dmgRateMs) return;
    this.dmgAt = now;
    this.dmgSent = e.hp;
    this.link.send({ case: 'raceDmg', value: { race: this.id, hp: e.hp } });
  }

  private mine(): RaceEntry | undefined {
    return this.race.s.entries.find((x) => x.id === this.me && x.ai < 0);
  }

  // ---------- from the server

  onOpen(o: RaceOpenInfo): void {
    if (this.id === 0) this.id = o.race;
    if (o.race !== this.id) return;
    const s = this.race.s;
    if (o.phase === 'none') {
      if (!this.end) this.refused = 'closed';
      return;
    }
    s.t0 = o.startMs;
    s.track = o.track;
    s.laps = o.laps;
    s.collisions = o.collisions;
    s.fp = o.fp;
    if (RANK[o.phase] > RANK[s.phase] && o.phase !== 'done') s.phase = o.phase;
  }

  onRefuse(race: number, why: 'busy' | 'full' | 'pack' | 'closed'): void {
    if (this.id !== 0 && race !== this.id && why !== 'busy') return;
    this.refused = why;
    this.race.s.phase = 'none';
  }

  /** RaceField: rebuild the entries (people in entry order, then the computer drivers). */
  onField(f: RaceFieldInfo): void {
    if (this.id === 0) this.id = f.race;
    if (f.race !== this.id) return;
    const s = this.race.s;
    const old = new Map(s.entries.filter((e) => e.ai < 0).map((e) => [e.id, e]));
    const entries: RaceEntry[] = f.racers.map((r) => ({ ...(old.get(r.id) ?? human(r.id, r.tier)), tier: r.tier, grid: r.grid }));
    for (let k = 0; k < f.ai; k++) entries.push({ ...human(`ai${k}`, f.level - 1), ai: k, grid: f.racers.length + k });
    this.racers = f.racers;
    s.entries = entries;
    s.seed = f.seed;
    s.level = f.level;
    s.t0 = f.startMs;
    s.laps = f.laps;
    s.slots = f.racers.filter((r) => r.grid >= 0).length;
    // The computer drivers are in: the gather has begun (the mirror's own tick must not fill again).
    if (f.ai > 0 && RANK[s.phase] < RANK.gather) s.phase = 'gather';
    if (RANK[s.phase] < RANK.open) s.phase = 'open';
    this.fieldPhase = s.phase;
  }

  /** RaceState: the server's rows; mine only when it is not behind the mirror. */
  onState(rows: RaceRowInfo[]): void {
    const s = this.race.s;
    for (const r of rows) {
      const rc = this.racers[r.i];
      if (!rc) continue;
      const e = s.entries.find((x) => x.id === rc.id && x.ai < 0);
      if (!e) continue;
      if (e.id === this.me) {
        const behind = r.lap * this.race.ncp + r.cp < e.lap * this.race.ncp + e.cp || (r.ms < 0 && e.ms >= 0);
        if (behind && r.out === '') {
          e.hp = Math.max(e.hp, r.hp);
          continue;
        }
      }
      e.lap = r.lap;
      e.cp = r.cp;
      e.cpMs = r.cpMs;
      e.ms = r.ms;
      e.best = r.best;
      e.out = r.out;
      e.td = r.td;
      e.wCps = r.wCps;
      e.wMs = r.wMs;
      if (e.id !== this.me || r.hp > e.hp) e.hp = r.hp;
    }
  }

  /** RaceHit from the server (by = racer index + 1): the server's list, then own hits not yet echoed. */
  onHit(k: number, ms: number, dv: number, by: number): void {
    const id = by > 0 ? this.racers[by - 1]?.id ?? '' : '';
    if (this.serverHits.some((h) => h.k === k && h.ms === ms && h.dv === dv && h.by === id)) return; // resent after a reconnect
    this.serverHits.push({ k, ms, dv, by: id });
    const i = this.pendingHits.findIndex((h) => h.k === k && h.ms === ms && h.dv === dv);
    if (i >= 0) this.pendingHits.splice(i, 1);
    this.syncHits();
  }

  private syncHits(): void {
    this.race.s.hits = [...this.serverHits, ...this.pendingHits.map(({ k, ms, dv, by }) => ({ k, ms, dv, by }))];
    this.race.forgetDrivers();
  }
  private readonly serverHits: Array<{ k: number; ms: number; dv: number; by: string }> = [];
  private readonly pendingHits: Array<{ k: number; ms: number; dv: number; by: string; at: number }> = [];

  onEnd(e: RaceEndInfo): void {
    if (e.race !== this.id) return;
    this.end = e;
    this.race.s.phase = 'done';
  }

  /** The phase of the last field (tests). */
  get lastFieldPhase(): RacePhase {
    return this.fieldPhase;
  }
}
