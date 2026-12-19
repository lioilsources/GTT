// One race of the player in the world, P1 of specs/raceworld.md ("Průběh", "Jízda", "Konec",
// "Derby sám"): from the car pose per world step it derives the grid slot, lights, checkpoints,
// laps, missed checkpoints, off track, wrong way, the return to the track and the end, and calls
// the P0 actions through the host. Pure: no DOM, no Babylon, no physics; the client places the car
// where the events say and holds its input while `hold`.
import type { TuningRace } from '../gen/tuning';
import type { RaceHost } from './host';
import { raceWindow, type RaceRow } from './rules';
import { layerGroup, type Pose, type Projection, type TrackDef } from './track';

export interface CarSample {
  x: number;
  y: number;
  heading: number;
  /** m/s, ≥ 0 */
  speed: number;
  layer: number;
}

export type RaceEvent =
  | { kind: 'place'; pose: Pose; why: 'grid' | 'cut' | 'track' }
  | { kind: 'grid'; slot: number }
  | { kind: 'light'; n: number }
  | { kind: 'go' }
  | { kind: 'cp'; lap: number; cp: number; ms: number; split: number | null; vs: 'leader' | 'best' | null }
  | { kind: 'lap'; lap: number; lapMs: number }
  | { kind: 'missed'; on: boolean }
  | { kind: 'offTrack'; on: boolean }
  | { kind: 'wrongWay'; on: boolean }
  | { kind: 'fastest'; id: string; ms: number }
  | { kind: 'finish'; place: number; ms: number }
  | { kind: 'wrecked' }
  | { kind: 'takedown'; k: number }
  | { kind: 'over'; rows: RaceRow[]; endMs: number };

/** Pose of a computer driver for drawing and the derby body (metres, radians). */
export interface AiPose {
  k: number;
  id: string;
  x: number;
  y: number;
  heading: number;
  layer: number;
  speed: number;
  wrecked: boolean;
  /** Wrecked longer than derby.wreck_hide_s: not drawn, no body. */
  hidden: boolean;
}

/** The race of the player: one session per announce (a rematch is a new session). */
export class RaceSession {
  readonly events: RaceEvent[] = [];
  /** The player's input is held (on the grid until T0, wrecked). */
  hold = false;
  /** Last projection on the line (null before the run or after a move until the next step). */
  proj: Projection | null = null;
  offTrack = false;
  wrongWay = false;
  missed = false;
  /** ms off the track / against the direction so far. */
  private offMs = 0;
  private wrongMs = 0;
  private lights = 0;
  private wasRun = false;
  private placedSlot = -1;
  private fastestMs = -1;
  private finished = false;
  private wreckedSeen = false;
  over = false;
  rows: RaceRow[] = [];
  /** Race time of the end (results), ms. */
  endMs = -1;
  /** Times at which each entry reached each progress count (cps), for gaps and splits. */
  readonly cpTimes = new Map<string, number[]>();
  /** Last hit time per computer driver (derby gap). */
  private lastHit = new Map<number, number>();
  private takedowns = new Set<number>();

  constructor(
    readonly track: TrackDef,
    readonly t: TuningRace,
    readonly host: RaceHost,
    /** The player's personal record of this track (race ms), or null. */
    readonly record: { ms: number } | null = null,
  ) {}

  get race() {
    return this.host.race;
  }
  get state() {
    return this.host.race.s;
  }
  get me() {
    return this.state.entries.find((e) => e.id === this.host.me && e.ai < 0) ?? null;
  }
  /** Race time now, ms (negative before T0). */
  get ms(): number {
    return this.host.now() - this.state.t0;
  }
  /** Lights on now (0–5). */
  get lightsOn(): number {
    return this.lights;
  }
  get ncp(): number {
    return this.track.cps.length;
  }
  /** The checkpoint the player must pass next. */
  get next(): number {
    const e = this.me;
    if (!e) return 0;
    return e.cp + 1 < this.ncp ? e.cp + 1 : 0;
  }

  private emit(e: RaceEvent): void {
    this.events.push(e);
  }

  /** Takes the events of the last step(s). */
  drain(): RaceEvent[] {
    return this.events.splice(0, this.events.length);
  }

  /** The nearest grid slot pose of the player (P0 slot), or null before ready. */
  slotPose(): Pose | null {
    const e = this.me;
    return e && e.grid >= 0 ? this.track.grid[Math.min(e.grid, this.track.grid.length - 1)]! : null;
  }

  /** The pose of the last passed checkpoint along the track (spec "Návrat na trať"). */
  lastCpPose(): Pose {
    const e = this.me;
    const c = this.track.cps[e ? e.cp : 0] ?? this.track.cps[0]!;
    return { x: c.x, y: c.y, heading: Math.atan2(c.dirY, c.dirX) };
  }

  /** raceToTrack, a rescue or a water fall during the run: back to the last checkpoint. */
  toTrack(why: 'cut' | 'track' = 'track'): boolean {
    if (this.state.phase !== 'run' || this.finished || this.over) return false;
    const e = this.me;
    if (!e || e.out !== '') return false;
    const p = this.lastCpPose();
    this.emit({ kind: 'place', pose: p, why });
    this.proj = null;
    this.offMs = 0;
    this.wrongMs = 0;
    if (this.offTrack) this.emit({ kind: 'offTrack', on: false });
    if (this.wrongWay) this.emit({ kind: 'wrongWay', on: false });
    if (this.missed) this.emit({ kind: 'missed', on: false });
    this.offTrack = this.wrongWay = this.missed = false;
    return true;
  }

  /** Gives the race up (raceGiveUp). */
  giveUp(): void {
    if (this.over) return;
    this.host.leave('gaveup');
    this.hold = false;
    this.finishIfSettled();
  }

  /** Top speed multiplier from the damage (spec "Zpomalení"); 1 without collisions. */
  topScale(maxHp: number, slowFrom: number, slowPm: number): number {
    const e = this.me;
    if (!e || !this.state.collisions || maxHp <= slowFrom) return 1;
    const k = Math.max(0, Math.min(1, (e.hp - slowFrom) / (maxHp - slowFrom)));
    return 1 - (1 - slowPm / 1000) * k;
  }

  /**
   * Derby: the player's car touched computer driver k (spec "Náraz hráče do jezdce"). dv in dm/s;
   * `attacker` = the player moved into the contact faster.
   */
  contactAi(k: number, dv: number, attacker: boolean): void {
    const st = this.state;
    if (!st.collisions || st.phase !== 'run' || this.over) return;
    const ms = this.ms;
    const last = this.lastHit.get(k);
    if (last !== undefined && ms - last < this.t.derby.hitGapMs) return;
    this.lastHit.set(k, ms);
    this.host.hit(k, ms, dv, attacker ? this.host.me : '');
    const e = this.me;
    if (e && e.ms < 0 && e.out === '') this.host.damage(dv, attacker ? 'car' : 'side', '');
    this.checkWrecks();
  }

  /**
   * Derby between people (spec v2 "Derby mezi lidmi"): the player's car touched the car of racer
   * `id`. Only the own damage; the other client counts its own side.
   */
  contactPeer(id: string, dv: number, attacker: boolean): void {
    const st = this.state;
    if (!st.collisions || st.phase !== 'run' || this.over) return;
    const ms = this.ms;
    const last = this.peerHit.get(id);
    if (last !== undefined && ms - last < this.t.derby.hitGapMs) return;
    this.peerHit.set(id, ms);
    const e = this.me;
    if (e && e.ms < 0 && e.out === '') this.host.damage(dv, attacker ? 'car' : 'side', '');
  }
  private peerHit = new Map<string, number>();

  /** Derby: a wall, building or rail hit at dv dm/s into it. */
  contactWall(dv: number): void {
    const st = this.state;
    if (!st.collisions || st.phase !== 'run' || this.over) return;
    const e = this.me;
    if (!e || e.ms >= 0 || e.out !== '') return;
    this.host.damage(dv, 'wall', '');
    this.checkWrecks();
  }

  private checkWrecks(): void {
    for (const e of this.state.entries) {
      if (e.ai < 0 || this.takedowns.has(e.ai)) continue;
      const d = this.race.driver(e.ai);
      if (d && d.wrecked && d.wreckBy === this.host.me) {
        this.takedowns.add(e.ai);
        this.emit({ kind: 'takedown', k: e.ai });
      }
    }
    const me = this.me;
    if (me && me.out === 'wrecked' && !this.wreckedSeen) {
      this.wreckedSeen = true;
      this.hold = true;
      this.emit({ kind: 'wrecked' });
    }
  }

  /** Computer drivers at the current race time (drawing, bodies, arrows). */
  aiPoses(): AiPose[] {
    const out: AiPose[] = [];
    const ms = Math.max(0, this.ms);
    const st = this.state;
    if (st.phase === 'none') return out;
    const g = this.track.geom;
    for (const e of st.entries) {
      if (e.ai < 0) continue;
      const d = this.race.driver(e.ai);
      if (!d) continue;
      const p = d.at(st.phase === 'run' || st.phase === 'done' ? ms : 0);
      const s = p.s / 10;
      // Heading from the line around s (smooth over vertices).
      const a = g.at(s - 3), b = g.at(s + 3);
      const heading = Math.atan2(b.y - a.y, b.x - a.x);
      const p2 = d.at((st.phase === 'run' || st.phase === 'done' ? ms : 0) + 250);
      const speed = Math.max(0, (p2.d - p.d) / 10 / 0.25);
      const hidden = p.wrecked && ms - d.wreckAt > this.t.derby.wreckHideS * 1000;
      out.push({ k: e.ai, id: e.id, x: p.x / 10, y: p.y / 10, heading, layer: p.layer, speed: p.wrecked ? 0 : speed, wrecked: p.wrecked, hidden });
    }
    return out;
  }

  /** One world step: dtMs of game time (0 while paused) and the car after the physics step. */
  step(dtMs: number, car: CarSample): void {
    if (this.over) return;
    this.host.advance(dtMs);
    const st = this.state;
    const now = this.host.now();
    const e = this.me;
    if (st.phase === 'none' || !e) {
      // The race went away (closed, or the player left before the run).
      this.over = true;
      this.hold = false;
      this.rows = [];
      this.emit({ kind: 'over', rows: [], endMs: -1 });
      return;
    }
    const t = this.t;
    // ---- grid: settle in the zone, or get placed when the lights come on
    if ((st.phase === 'open' || st.phase === 'gather') && e.grid < 0 && car.speed < t.gridStopMps) {
      const zone2 = t.gridZoneM * t.gridZoneM;
      const near = this.track.grid.some((g) => (g.x - car.x) ** 2 + (g.y - car.y) ** 2 <= zone2);
      if (near && layerGroup(car.layer) === layerGroup(this.track.cps[0]!.layer)) this.host.ready();
    }
    if (e.grid >= 0 && this.placedSlot !== e.grid && (st.phase === 'open' || st.phase === 'gather' || st.phase === 'lights')) {
      this.placedSlot = e.grid;
      this.emit({ kind: 'place', pose: this.slotPose()!, why: 'grid' });
      this.emit({ kind: 'grid', slot: e.grid });
    }
    if (st.phase === 'open' || st.phase === 'gather' || st.phase === 'lights') this.hold = e.grid >= 0;
    // ---- lights
    if (st.phase === 'lights') {
      const from = st.t0 - t.lightsS * 1000;
      const n = Math.max(0, Math.min(5, Math.floor((now - from) / t.lightsStepMs) + 1));
      while (this.lights < n) this.emit({ kind: 'light', n: ++this.lights });
    }
    if (st.phase === 'run' || st.phase === 'done') {
      if (!this.wasRun) {
        this.wasRun = true;
        this.lights = 0;
        this.hold = e.out === 'wrecked';
        this.emit({ kind: 'go' });
      }
    }
    if (st.phase === 'run' && e.ms < 0 && e.out === '') this.drive(dtMs, car);
    // ---- standings, fastest lap, progress times
    const sMap = st.phase === 'run' && this.proj && !this.offTrack ? { [this.host.me]: Math.round(this.proj.s * 10) } : undefined;
    this.rows = st.phase === 'run' || st.phase === 'done' ? this.race.standings(now, sMap) : this.rows;
    for (const r of this.rows) {
      let a = this.cpTimes.get(r.id);
      if (!a) this.cpTimes.set(r.id, (a = []));
      if (r.cps > 0 && a[r.cps] === undefined) a[r.cps] = r.cpMs;
      if (r.ms >= 0 && a[st.laps * this.ncp] === undefined) a[st.laps * this.ncp] = r.ms;
      if (r.best >= 0 && (this.fastestMs < 0 || r.best < this.fastestMs)) {
        this.fastestMs = r.best;
        this.fastest = r.id;
        this.emit({ kind: 'fastest', id: r.id, ms: r.best });
      }
    }
    this.checkWrecks();
    if (!this.finished && e.ms >= 0) {
      this.finished = true;
      this.hold = false;
      const place = this.rows.find((r) => r.id === this.host.me)?.place ?? 0;
      this.emit({ kind: 'finish', place, ms: e.ms });
    }
    this.finishIfSettled();
  }

  /** Id of the holder of the fastest lap so far ('' none). */
  fastest = '';

  /** Time left of the finish window after the first finisher (ms), or −1. */
  windowLeft(): number {
    const st = this.state;
    if (st.phase !== 'run' || st.first < 0) return -1;
    // Alone against the computer there is no window (specs/race.md v2).
    if (st.entries.filter((x) => x.ai < 0).length < 2) return -1;
    return Math.max(0, st.t0 + st.first + raceWindow(this.t, st.first) - this.host.now());
  }

  private drive(dtMs: number, car: CarSample): void {
    const t = this.t, g = this.track.geom, e = this.me!;
    const ms = this.ms;
    const p = g.project(car.x, car.y, car.layer, this.proj ? this.proj.s : null, t.projectWindowM);
    this.proj = p;
    // ---- off track (Z15)
    const off = p.dist > t.offTrackM || layerGroup(car.layer) !== layerGroup(p.layer);
    if (off !== this.offTrack) {
      this.offTrack = off;
      this.emit({ kind: 'offTrack', on: off });
    }
    this.offMs = off ? this.offMs + dtMs : 0;
    if (off && this.offMs >= t.offTrackS * 1000) {
      this.toTrack('cut');
      return;
    }
    // ---- wrong way
    const hx = Math.cos(car.heading), hy = Math.sin(car.heading);
    const ang = Math.acos(Math.max(-1, Math.min(1, hx * p.dirX + hy * p.dirY)));
    const against = !off && car.speed >= t.wrongWayMinMps && ang > t.wrongWayRad;
    this.wrongMs = against ? this.wrongMs + dtMs : 0;
    const ww = this.wrongMs >= t.wrongWayS * 1000;
    if (ww !== this.wrongWay) {
      this.wrongWay = ww;
      this.emit({ kind: 'wrongWay', on: ww });
    }
    // ---- checkpoint
    const next = this.next;
    const c = this.track.cps[next]!;
    const reach = t.cpRadiusM + c.halfWidth;
    if (layerGroup(car.layer) === layerGroup(c.layer) && (car.x - c.x) ** 2 + (car.y - c.y) ** 2 <= reach * reach) {
      const prevLapMs = e.lapMs;
      const st = this.host.cp(e.lap, next, ms);
      if (st.last === 'ok') {
        const m = this.me!;
        const cps = m.lap * this.ncp + m.cp;
        let split: number | null = null;
        let vs: 'leader' | 'best' | null = null;
        const leader = this.rows[0];
        if (leader && leader.id !== this.host.me) {
          const lt = this.cpTimes.get(leader.id)?.[cps];
          if (lt !== undefined) {
            split = ms - lt;
            vs = 'leader';
          }
        } else if (this.record) {
          // Par of the personal record at this point: record × driven distance / race distance.
          const d = next === 0 ? m.lap * g.length : m.lap * g.length + c.s;
          split = ms - Math.floor((this.record.ms * d) / (st.laps * g.length));
          vs = 'best';
        }
        this.emit({ kind: 'cp', lap: m.lap, cp: next, ms, split, vs });
        if (next === 0) this.emit({ kind: 'lap', lap: m.lap, lapMs: ms - prevLapMs });
        if (this.missed) {
          this.missed = false;
          this.emit({ kind: 'missed', on: false });
        }
      }
      return;
    }
    // ---- missed checkpoint: on the track and well past it in this lap
    if (!off && !this.missed) {
      const d = g.delta(c.s, p.s);
      if (d > t.missedCpM && d < g.length / 2) {
        this.missed = true;
        this.emit({ kind: 'missed', on: true });
      }
    }
  }


  /** Results when the race is settled for the player (spec "Konec"). */
  private finishIfSettled(): void {
    if (this.over) return;
    const st = this.state;
    const e = this.me;
    if (st.phase === 'done') {
      // Spolu: the server's end time (RaceEnd.end_ms), the same rows for every client.
      this.end((this.host.endAt?.() ?? this.host.now()) - st.t0);
      return;
    }
    if (this.host.shared || !e || st.phase !== 'run') return;
    if (e.ms < 0 && e.out === '') return;
    // Alone against the computer: the end is known now (the drivers are on rails). No window
    // after the winner alone (specs/raceworld.md v4).
    let lastAi = 0;
    let all = true;
    for (const x of st.entries) {
      if (x.ai < 0) continue;
      const d = this.race.driver(x.ai);
      if (!d) continue;
      const f = d.finish();
      if (f >= 0) lastAi = Math.max(lastAi, f);
      else if (!d.wrecked) all = false;
    }
    let end = this.t.timeCapS * 1000;
    if (all) end = Math.min(end, Math.max(lastAi, e.ms >= 0 ? e.ms : 0, this.ms));
    end = Math.max(end, this.ms);
    this.end(end);
  }

  private end(endMs: number): void {
    this.over = true;
    this.hold = false;
    this.endMs = endMs;
    this.rows = this.race.standings(this.state.t0 + endMs);
    this.emit({ kind: 'over', rows: this.rows, endMs });
  }
}
