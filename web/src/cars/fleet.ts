import { Body, Box } from 'planck';

import type { CarSpec } from '../gen/schema';
import type { Tuning } from '../gen/tuning';
import { CAT_BUILDINGS, CAT_CAR, CAT_FLYING, CAT_PARKED, CAT_TRAFFIC, CAT_TRAM } from '../drive/car';
import type { DriveWorld } from '../drive/driveWorld';
import { ParkedRam } from '../drive/ram';
import { hopCharges } from '../drive/hop';
import type { ChunkData } from '../world/chunk';
import { chunkKey } from '../world/model';
import { tunedSpec, type Levels } from '../garage/rules';
import { boardCandidate, generateParked, type ParkedCar } from './parked';
import { carsConfig, CarsRules, type CarOwner, type CarsAction, type CarsState } from './rules';

/** Collision mask of a parked car (specs/cars.md; CAT_FLYING: specs/ram.md). */
export const PARKED_MASK = CAT_CAR | CAT_BUILDINGS | CAT_PARKED | CAT_TRAFFIC | CAT_TRAM | CAT_FLYING;

/** Hooks for later features: police reads `stolen`, dialogues play the owner's quip. */
export interface CarEventMap {
  stolen: { car: string; x: number; y: number };
  ownerQuip: { car: string; x: number; y: number };
  carChanged: { car: string };
  /** A car bought in the garage (M1-S11: the loop saves). */
  bought: { car: string; price: number };
}
export type CarEvent = keyof CarEventMap;

/** The garage's parking point (spot kind `garage`), metres. */
export interface GaragePoint {
  id: string;
  x: number;
  y: number;
  heading: number;
}

/**
 * Cars of one session (specs/cars.md): the P0 ownership state, parked cars as dynamic bodies,
 * boarding and the garage. No UI; the HUD asks `candidate()` / `atGarage()` and calls `board` / `select`.
 */
export class CarFleet {
  readonly rules = new CarsRules();
  state: CarsState;
  readonly parked: ParkedCar[] = [];
  /** Bumped when the parked set changes (the renderer rebuilds its mesh). */
  version = 0;
  private readonly bodies = new Map<ParkedCar, Body>();
  private readonly listeners: { [K in CarEvent]: Array<(e: CarEventMap[K]) => void> } = { stolen: [], ownerQuip: [], carChanged: [], bought: [] };

  constructor(
    readonly drive: DriveWorld,
    readonly specs: ReadonlyMap<string, CarSpec>,
    readonly tuning: Tuning,
    readonly garage: GaragePoint | null,
  ) {
    const prices: Record<string, number> = {};
    for (const [id, s] of specs) prices[id] = s.price;
    this.state = this.rules.init(carsConfig(tuning.cars, prices), 0);
    // Traffic drives round parked cars (specs/traffic.md step 8).
    if (drive.traffic) drive.traffic.parked = this.parked;
    // A flung parked car that ended in water or a building vanishes (specs/ram.md "Mizení").
    drive.ram.onParkedVanish = (pr) => this.removeParked(pr.key as ParkedCar);
  }

  /** The car driven now: the test-drive car while one runs, else the car of the state. */
  get spec(): CarSpec {
    return this.specs.get(this.testing?.car ?? this.state.driving)!;
  }

  /**
   * Garage test drive (specs/testdrive.md, P2): the car tried and the game seconds left. The
   * cars state does not know about it (`driving` stays the own car the player drove out with).
   */
  testing: { car: string; left: number } | null = null;

  /** Upgrade levels of an own car (the garage sets this, specs/garage.md); none by default. */
  levelsOf: (car: string) => Levels = () => ({});

  /** True when the driven car is the player's own (not stolen): upgrades and looks apply. */
  get drivingOwn(): boolean {
    return !this.testing && this.state.owned.includes(this.state.driving) && !this.state.stolen;
  }

  /**
   * Parameters the body is built from (specs/garage.md "Účinek na jízdu"): the catalog car with
   * its upgrades for an own car; a stolen car drives by the catalog.
   */
  get drivenSpec(): CarSpec {
    const spec = this.spec;
    return this.drivingOwn ? tunedSpec(spec, this.levelsOf(spec.id), this.tuning.garage) : spec;
  }

  /** Rebuilds the driven body in place at rest from drivenSpec (after the garage, at start). */
  rebuild(): void {
    this.drive.rebuildCar(this.drivenSpec);
  }

  on<K extends CarEvent>(event: K, fn: (e: CarEventMap[K]) => void): () => void {
    const list = this.listeners[event] as Array<(e: CarEventMap[K]) => void>;
    list.push(fn);
    return () => list.splice(list.indexOf(fn) >>> 0, 1);
  }

  private emit<K extends CarEvent>(event: K, e: CarEventMap[K]): void {
    for (const fn of this.listeners[event] as Array<(e: CarEventMap[K]) => void>) fn(e);
  }

  private apply(a: CarsAction): void {
    this.state = this.rules.apply(this.state, a);
  }

  // ---------- parked cars

  addChunk(c: ChunkData): void {
    const key = chunkKey(c.x, c.y);
    if (this.parked.some((p) => p.chunk === key)) return;
    const car = this.drive.car;
    const kept = this.parked.filter((p) => p.chunk === null);
    const city = this.drive.city;
    // Models are filtered by the pack's cityId (specs/cars.md).
    for (const p of generateParked(city.graph, c.x, c.y, key, this.tuning, this.specs, kept, { x: car.x, y: car.y }, city.id, city.manifest.driveSide === 'left')) {
      this.addParked(p);
    }
  }

  removeChunk(c: ChunkData): void {
    const key = chunkKey(c.x, c.y);
    for (const p of this.parked.filter((q) => q.chunk === key)) this.removeParked(p);
  }

  /** Forgets cars the player left behind once they are far away (cars.parked.forget_m). */
  update(): void {
    this.syncPoses();
    const c = this.drive.car, f = this.tuning.cars.parked.forgetM;
    for (const p of [...this.parked]) {
      if (p.chunk === null && (p.x - c.x) ** 2 + (p.y - c.y) ** 2 > f * f) this.removeParked(p);
    }
  }

  /**
   * Pushed cars: copy the pose of awake bodies back after every physics step (specs/cars.md), so the
   * drawing never lags behind the collision body (plan 09 D4).
   */
  syncPoses(): void {
    for (const [p, b] of this.bodies) {
      if (!b.isAwake()) continue;
      const q = b.getPosition(), a = b.getAngle();
      if (Math.abs(q.x - p.x) + Math.abs(q.y - p.y) + Math.abs(a - p.heading) < 1e-3) continue;
      p.x = q.x;
      p.y = q.y;
      p.heading = a;
      this.version++;
    }
  }

  private addParked(p: ParkedCar): void {
    const spec = this.specs.get(p.carId);
    if (!spec) return;
    const s = this.tuning.carScale, d = this.tuning.drive, t = this.tuning.cars.parked;
    p.hl = (spec.length_m * s) / 2;
    p.hw = (spec.width_m * s) / 2;
    const body = this.drive.world.createBody({
      type: 'dynamic',
      position: { x: p.x, y: p.y },
      angle: p.heading,
      linearDamping: t.linearDamping,
      angularDamping: t.angularDamping,
    });
    body.createFixture({
      shape: new Box(p.hl, p.hw),
      density: (spec.mass * t.massFactor) / (4 * p.hl * p.hw),
      friction: d.carFriction,
      restitution: d.carRestitution,
      filterCategoryBits: CAT_PARKED,
      filterMaskBits: PARKED_MASK,
    });
    this.bodies.set(p, body);
    this.drive.ram.addParked(new ParkedRam(p, body, body.getFixtureList()!, p.hl, p.hw, p.x, p.y, t.linearDamping, t.angularDamping));
    this.parked.push(p);
    this.version++;
  }

  private removeParked(p: ParkedCar): void {
    const i = this.parked.indexOf(p);
    if (i < 0) return;
    this.parked.splice(i, 1);
    this.drive.ram.removeParked(p);
    const b = this.bodies.get(p);
    if (b) this.drive.world.destroyBody(b);
    this.bodies.delete(p);
    this.version++;
  }

  // ---------- boarding

  private stopped(limit: number): boolean {
    const c = this.drive.car;
    return c.layer === 0 && c.speed <= limit;
  }

  /** The parked car the player can switch to now, or null. */
  candidate(): ParkedCar | null {
    const t = this.tuning.cars;
    if (!this.stopped(t.boardSpeedMps)) return null;
    const c = this.drive.car;
    // Not a car still in the air or rolling back onto its wheels (specs/ram.md).
    const ram = this.drive.ram;
    return boardCandidate(this.parked.filter((p) => !(ram.parkedOf(p)?.ram.airborne ?? false)), c.x, c.y, t.boardDistanceM);
  }

  private seen: ParkedCar | null = null;
  private boardAge = Infinity;
  private garageAge = Infinity;

  /**
   * The context button with hysteresis (cars.action_hold_s, specs/cars.md): call once per HUD
   * tick with the time since the last call. Board wins over the garage.
   */
  action(dt: number): { kind: 'board'; car: ParkedCar } | { kind: 'garage' } | null {
    const t = this.tuning.cars, c = this.drive.car;
    const now = this.candidate();
    if (now) {
      this.seen = now;
      this.boardAge = 0;
    } else {
      this.boardAge += dt;
    }
    this.garageAge = this.atGarage() ? 0 : this.garageAge + dt;
    const s = this.seen;
    if (s && this.boardAge <= t.actionHoldS && c.layer === 0 && this.parked.includes(s) && (s.x - c.x) ** 2 + (s.y - c.y) ** 2 <= t.boardDistanceM ** 2) {
      return { kind: 'board', car: s };
    }
    const g = this.garage;
    if (g && this.garageAge <= t.actionHoldS && c.layer === 0 && (c.x - g.x) ** 2 + (c.y - g.y) ** 2 <= t.garageRadiusM ** 2) {
      return { kind: 'garage' };
    }
    return null;
  }

  /** Who owns the car the player drives now, if it were left parked. */
  private currentOwner(): CarOwner {
    return this.drivingOwn ? 'player' : 'npc';
  }

  /** "Přesednout": the current car stays parked, the player drives the parked one. */
  board(p: ParkedCar): void {
    // A test drive ends first: the own car is left parked here, the test car vanishes.
    this.endTest(false);
    const c = this.drive.car;
    const left: ParkedCar = { carId: this.state.driving, owner: this.currentOwner(), x: c.x, y: c.y, heading: c.heading, chunk: null };
    this.apply({ by: 'player', op: 'board', car: p.carId, owner: p.owner });
    this.removeParked(p);
    this.drive.replaceCar(this.drivenSpec, p.x, p.y, p.heading);
    this.addParked(left);
    if (p.owner === 'npc') {
      this.emit('stolen', { car: p.carId, x: p.x, y: p.y });
      this.emit('ownerQuip', { car: p.carId, x: p.x, y: p.y });
    }
    this.emit('carChanged', { car: p.carId });
  }

  // ---------- garage

  atGarage(): boolean {
    const g = this.garage;
    if (!g || !this.stopped(this.tuning.cars.garageSpeedMps)) return false;
    const c = this.drive.car, r = this.tuning.cars.garageRadiusM;
    return (c.x - g.x) ** 2 + (c.y - g.y) ** 2 <= r * r;
  }

  /** Owned cars in the garage list, in the order they were acquired. */
  get owned(): readonly string[] {
    return this.state.owned;
  }

  /** True when the garage would let the player drive out with [car]. */
  canSelect(car: string): boolean {
    return this.rules.legalActions(this.state).some((a) => a.op === 'select' && a.car === car);
  }

  /** Cars for sale (M1-S11 shows them once there is cash). */
  buyable(): string[] {
    return this.rules.buyable(this.state);
  }

  buy(car: string): void {
    const before = this.state.cash;
    this.apply({ by: 'player', op: 'buy', car });
    this.emit('bought', { car, price: before - this.state.cash });
  }

  /** Cash lives in the cars state (specs/economy.md); the economy writes it back here. */
  setCash(cash: number): void {
    this.state = { ...this.state, cash: Math.max(0, Math.floor(cash)) };
  }

  /** Loads a saved ownership state (specs/save.md); swaps the driven body when the car differs. */
  restore(s: { cash: number; owned: readonly string[]; driving: string }): void {
    const prices: Record<string, number> = {};
    for (const [id, spec] of this.specs) prices[id] = spec.price;
    const owned = s.owned.filter((c) => this.specs.has(c));
    if (owned.length === 0) return;
    const driving = owned.includes(s.driving) ? s.driving : owned[0]!;
    this.state = this.rules.init({ prices, cash: Math.max(0, s.cash), owned, driving }, 0);
    if (this.drive.spec.id !== driving) {
      const c = this.drive.car;
      this.drive.replaceCar(this.drivenSpec, c.x, c.y, c.heading);
      this.emit('carChanged', { car: driving });
    }
  }

  /** "Doplnit vzduch" is offered: the driven car has `hop` and its tank is not full (specs/hop.md). */
  canRefillHop(): boolean {
    const full = hopCharges(this.drive.spec);
    return full !== null && this.drive.hop.charges < full;
  }

  /** Refills the air tank to full, for free; false when there was nothing to refill. */
  refillHop(): boolean {
    return this.drive.hop.refill(this.drive.spec);
  }

  /**
   * Where a car from the garage appears: its parking point, or with [here] (the garage opened
   * from the phone away from the spot, specs/testdrive.md v2) the player's car's place and heading.
   */
  private spawnPoint(g: GaragePoint, here: boolean): { x: number; y: number; heading: number } {
    const c = this.drive.car;
    return here ? { x: c.x, y: c.y, heading: c.heading } : g;
  }

  /**
   * Drive out of the garage with an owned car; the current one stays inside (or is towed away).
   * [here]: the garage list was opened from the phone away from the spot.
   */
  select(car: string, here = false): void {
    const g = this.garage;
    if (!g) return;
    this.testing = null;
    const at = this.spawnPoint(g, here);
    this.apply({ by: 'player', op: 'select', car });
    for (const p of this.parked.filter((q) => q.chunk === null && q.owner === 'player' && q.carId === car)) this.removeParked(p);
    this.drive.replaceCar(this.drivenSpec, at.x, at.y, at.heading);
    this.emit('carChanged', { car });
  }

  // ---------- test drive (specs/testdrive.md)

  /** A car for sale can be tried: a garage, a known car the player does not own. */
  canTest(car: string): boolean {
    return this.garage !== null && this.specs.has(car) && !this.state.owned.includes(car);
  }

  /**
   * Starts a test drive of [car] on the garage's parking point: the catalog car (no upgrades,
   * default look), not owned. A stolen car is towed first (`select` of the first own car).
   */
  startTest(car: string, here = false): boolean {
    const g = this.garage;
    if (!g || !this.canTest(car)) return false;
    const at = this.spawnPoint(g, here);
    const first = this.state.owned[0];
    if (this.state.stolen && first !== undefined) this.apply({ by: 'player', op: 'select', car: first });
    // The own car stays in the garage: copies of it left parked in town go.
    for (const p of this.parked.filter((q) => q.chunk === null && q.owner === 'player' && q.carId === this.state.driving)) this.removeParked(p);
    this.testing = { car, left: this.tuning.cars.testDriveS };
    this.drive.replaceCar(this.drivenSpec, at.x, at.y, at.heading);
    this.emit('carChanged', { car });
    return true;
  }

  /**
   * Counts the test drive down by [dt] game seconds and ends it when the time is up. True when
   * it ended on this call (the HUD shows "Zkušební jízda skončila").
   */
  tickTest(dt: number): boolean {
    const t = this.testing;
    if (!t) return false;
    t.left = Math.max(0, t.left - dt);
    return t.left <= 0 && this.endTest();
  }

  /**
   * Ends a test drive: the own car of the state comes back in place of the test car (same place
   * and heading, at rest). False when none ran.
   */
  endTest(notify = true): boolean {
    if (!this.testing) return false;
    this.testing = null;
    const c = this.drive.car;
    this.drive.replaceCar(this.drivenSpec, c.x, c.y, c.heading);
    if (notify) this.emit('carChanged', { car: this.state.driving });
    return true;
  }

  /** Debug cash (specs/testdrive.md "Ladicí hotovost"): cash += economy.debug_grant. */
  grantDebugCash(): number {
    this.setCash(this.state.cash + this.tuning.economy.debugGrant);
    return this.state.cash;
  }
}
