import { type Body, type Fixture, type World } from 'planck';

import type { Tuning, TuningRam } from '../gen/tuning';
import { drawStyle, parkedRamId, RAM_FLY, RAM_LAND, RAM_NONE, RAM_WOKEN, ramSeed, RamState, styleWeights } from './ramState';
export * from './ramState';
import type { CarPose } from '../peds/pedestrians';
import { obbOverlap, type Traffic, type TrafficCar } from '../traffic/traffic';
import { CAT_BUILDINGS, CAT_CAR, CAT_FLYING, CAT_PARKED, CAT_TRAFFIC, CAT_TRAM, type Car } from './car';

/**
 * Tank (specs/ram.md v1): the player's car plows on, struck cars fly, chain on, land and come
 * back. The style draw is P0 (vectors/ram.json), the physics P1 (scenarios/ram), the arc P2.
 */

export type RamClass = 'car' | 'parked' | 'police';

/** A parked car the tank can fling (the fleet registers its body). */
export class ParkedRam {
  readonly ram = new RamState();
  readonly baseDensity: number;
  readonly id: number;
  readonly layer = 0;
  constructor(
    readonly key: object,
    readonly body: Body,
    readonly fixture: Fixture,
    readonly halfLength: number,
    readonly halfWidth: number,
    x0: number,
    y0: number,
    readonly linearDamping: number,
    readonly angularDamping: number,
  ) {
    this.baseDensity = fixture.getDensity();
    this.id = parkedRamId(x0, y0);
  }

  get x(): number {
    return this.body.getPosition().x;
  }
  get y(): number {
    return this.body.getPosition().y;
  }
  get heading(): number {
    return this.body.getAngle();
  }
}

/** What the tank needs of a target (a traffic car or a parked car). */
interface Target {
  t: TrafficCar | null;
  p: ParkedRam | null;
}

/** A tank impact for sound, camera and tests. */
export interface RamImpact {
  mps: number;
  chain: boolean;
  tram: boolean;
  heavy: boolean;
}

/**
 * The tank (specs/ram.md): wakes cars ahead before contact, launches them on contact, chains,
 * flies, lands, returns or vanishes; keeps the player's speed. Owned by DriveWorld.
 */
export class Ram {
  readonly parked: ParkedRam[] = [];
  /** Player's speed hold after a hit (specs/ram.md 3). */
  keepT = 0;
  keepMps = 0;
  private keepUx = 1;
  private keepUy = 0;
  /** Player velocity before the step. */
  private v0x = 0;
  private v0y = 0;
  /** Counters for tests and the debug panel. */
  launches = 0;
  chains = 0;
  flyingMax = 0;
  /** Game time of the last heavy hit (camera shake, specs/terrain.md mechanism). */
  shakeAt = -Infinity;
  /** Impacts since the client last drained them (sound). */
  readonly impacts: RamImpact[] = [];
  /** Water test of the drive world (stray at landing). */
  inWater: (x: number, y: number) => boolean = () => false;
  /** A parked car vanished (the fleet forgets it). */
  onParkedVanish: ((p: ParkedRam) => void) | null = null;
  private readonly list: Target[] = [];
  private stepCount = 0;
  /** Game time (DriveWorld.time), set every step. */
  time = 0;

  constructor(
    readonly world: World,
    readonly tuning: Tuning,
  ) {}

  get r(): TuningRam {
    return this.tuning.ram;
  }

  addParked(p: ParkedRam): void {
    this.parked.push(p);
  }

  removeParked(key: object): void {
    const i = this.parked.findIndex((q) => q.key === key);
    if (i >= 0) this.parked.splice(i, 1);
  }

  parkedOf(key: object): ParkedRam | null {
    return this.parked.find((q) => q.key === key) ?? null;
  }

  /** Number of cars in the fly state. */
  get flying(): number {
    let n = 0;
    for (const t of this.targets(this.lastTraffic)) if ((t.t?.ram ?? t.p!.ram).mode === RAM_FLY) n++;
    return n;
  }

  private targets(traffic: Traffic | null): Target[] {
    const l = this.list;
    l.length = 0;
    if (traffic) for (const c of traffic.cars) l.push({ t: c, p: null });
    for (const p of this.parked) l.push({ t: null, p });
    return l;
  }

  private lastTraffic: Traffic | null = null;

  /** Cancels the speed hold (rescue, teleport, water). */
  cancelKeep(): void {
    this.keepT = 0;
  }

  // ---------- before the physics step

  /** After traffic.preStep: wake cars ahead of the player and of flying cars (specs/ram.md 1). */
  preStep(dt: number, player: Car, traffic: Traffic | null, playerSolid: boolean, airborne: boolean): void {
    const r = this.r;
    this.lastTraffic = traffic;
    this.stepCount++;
    const pv = player.body.getLinearVelocity();
    this.v0x = pv.x;
    this.v0y = pv.y;
    const list = this.targets(traffic);
    let flying = 0;
    for (const g of list) {
      const s = g.t?.ram ?? g.p!.ram;
      const b = g.t?.body ?? g.p!.body;
      const v = b.getLinearVelocity();
      s.preVx = v.x;
      s.preVy = v.y;
      if (s.mode === RAM_FLY) flying++;
      if (s.mode === RAM_WOKEN) s.wakeT -= dt;
    }
    const round = this.tuning.drive.bodyRoundM;
    if (playerSolid && !airborne) {
      this.wakeAhead(list, player.x, player.y, player.heading, player.halfLength + round, player.halfWidth + round, pv.x, pv.y, player.layer, player.body.getMass(), flying, null);
    }
    for (const g of list) {
      const s = g.t?.ram ?? g.p!.ram;
      if (s.mode !== RAM_FLY) continue;
      const c = g.t ?? g.p!;
      this.wakeAhead(list, c.x, c.y, c.heading, c.halfLength, c.halfWidth, s.preVx, s.preVy, c.layer, player.body.getMass(), flying, g);
    }
    // Wake ran out without a hit: kinematic again (specs/ram.md 1).
    for (const g of list) {
      const s = g.t?.ram ?? g.p!.ram;
      if (s.mode === RAM_WOKEN && s.wakeT <= 0) this.unwake(g, traffic);
    }
    void r;
  }

  private wakeAhead(
    list: Target[], px: number, py: number, ph: number, phl: number, phw: number, vx: number, vy: number,
    layer: number, playerMass: number, flying: number, self: Target | null,
  ): void {
    const r = this.r;
    if (flying >= r.maxFlying) return;
    const v = Math.hypot(vx, vy);
    if (v < r.launchMinMps) return;
    const ux = vx / v, uy = vy / v, nx = -uy, ny = ux;
    const th0 = Math.atan2(uy, ux);
    const ap = ext(phl, phw, ph - th0), ep = ext(phw, phl, ph - th0);
    const margin = this.tuning.traffic.hitMarginM;
    const reach = r.wakeM + phl + 40;
    for (const g of list) {
      if (g === self) continue;
      const c = g.t ?? g.p!;
      const s = c.ram;
      if (s.airborne || c.layer !== layer) continue;
      const dx = c.x - px, dy = c.y - py;
      if (dx * dx + dy * dy > reach * reach) continue;
      const lx = dx * ux + dy * uy;
      if (lx <= 0) continue;
      const ly = dx * nx + dy * ny;
      const ac = ext(c.halfLength, c.halfWidth, c.heading - th0), ec = ext(c.halfWidth, c.halfLength, c.heading - th0);
      if (Math.abs(ly) >= ep + ec + margin) continue;
      const gap = lx - ap - ac;
      if (gap > r.wakeM) continue;
      // Closing speed along û (a traffic car's lane velocity, a parked car's body velocity).
      // A loose (pushed) traffic car moves with its body, not along its lane.
      let cvx: number, cvy: number;
      if (g.t && !g.t.loose) {
        cvx = Math.cos(g.t.heading) * g.t.speed;
        cvy = Math.sin(g.t.heading) * g.t.speed;
      } else {
        cvx = s.preVx;
        cvy = s.preVy;
      }
      if ((vx - cvx) * ux + (vy - cvy) * uy < r.launchMinMps) continue;
      this.wake(g, playerMass);
    }
  }

  private wake(g: Target, playerMass: number): void {
    const r = this.r;
    const s = (g.t ?? g.p!).ram;
    s.wakeT = r.wakeHoldS;
    if (s.mode === RAM_WOKEN) return;
    s.mode = RAM_WOKEN;
    if (g.t) {
      const c = g.t;
      if (!c.loose) {
        const v = c.body.getLinearVelocity();
        const vx = v.x, vy = v.y, w = c.body.getAngularVelocity();
        c.body.setDynamic();
        c.body.setLinearDamping(0);
        c.body.setAngularDamping(0);
        c.body.setLinearVelocity({ x: vx, y: vy });
        c.body.setAngularVelocity(w);
        c.body.setAwake(true);
      }
      setMass(c.body, c.fixture, r.massRatio * playerMass, c.halfLength, c.halfWidth);
    } else {
      const p = g.p!;
      setMass(p.body, p.fixture, r.massRatio * playerMass, p.halfLength, p.halfWidth);
      p.body.setAwake(true);
    }
  }

  private unwake(g: Target, traffic: Traffic | null): void {
    const s = (g.t ?? g.p!).ram;
    s.mode = RAM_NONE;
    s.wakeT = 0;
    if (g.t) {
      const c = g.t;
      c.fixture.setDensity(this.tuning.traffic.massKg / (4 * c.halfLength * c.halfWidth));
      if (!c.loose) {
        c.body.setKinematic();
        if (traffic) c.s = traffic.projectOnEdge(c);
      } else {
        c.body.resetMassData();
      }
    } else {
      const p = g.p!;
      p.fixture.setDensity(p.baseDensity);
      p.body.resetMassData();
    }
  }

  /** A woken traffic car is pushed the old way (slow contact): its own mass back. */
  dropWake(c: TrafficCar): void {
    if (c.ram.mode !== RAM_WOKEN) return;
    c.ram.mode = RAM_NONE;
    c.ram.wakeT = 0;
    c.fixture.setDensity(this.tuning.traffic.massKg / (4 * c.halfLength * c.halfWidth));
    c.body.resetMassData();
  }

  // ---------- after the physics step

  /**
   * Before traffic.postStep: player launches, chains, flight, landing, vanishing
   * (specs/ram.md 2, 4). Traffic then emits the hit event of a player launch.
   */
  postStep(dt: number, player: Car, traffic: Traffic | null, playerSolid: boolean, airborne: boolean): void {
    const r = this.r;
    const list = this.targets(traffic);
    let flying = 0;
    for (const g of list) {
      const s = (g.t ?? g.p!).ram;
      s.hitNow = false;
      if (s.mode === RAM_FLY) flying++;
    }
    // Player launches.
    const round = this.tuning.drive.bodyRoundM;
    const ph = player.heading, pc = Math.cos(ph), ps = Math.sin(ph);
    const phl = player.halfLength + round, phw = player.halfWidth + round;
    const margin = this.tuning.traffic.hitMarginM;
    const pm = player.body.getMass();
    let keep = Infinity;
    for (const g of list) {
      const c = g.t ?? g.p!;
      const s = c.ram;
      const same = playerSolid && !airborne && c.layer === player.layer;
      const touch = same && obbOverlap(player.x, player.y, pc, ps, phl, phw, c.x, c.y, Math.cos(c.heading), Math.sin(c.heading), c.halfLength, c.halfWidth, margin);
      const start = touch && !s.touching;
      s.touching = touch;
      if (!start) continue;
      if (s.airborne) {
        // Through an already flying car: the player keeps its speed, no hit event, no relaunch.
        const fv = Math.hypot(this.v0x - s.preVx, this.v0y - s.preVy);
        if (fv >= r.launchMinMps) {
          const v0 = Math.hypot(this.v0x, this.v0y);
          keep = Math.min(keep, v0 * (classOf(g) === 'police' ? r.keep.heavy : r.keep.light));
        }
        continue;
      }
      if (flying >= r.maxFlying) continue;
      let cvx: number, cvy: number;
      if (g.t && !g.t.loose) {
        cvx = Math.cos(g.t.heading) * g.t.speed;
        cvy = Math.sin(g.t.heading) * g.t.speed;
      } else {
        cvx = s.preVx;
        cvy = s.preVy;
      }
      const rel = Math.hypot(this.v0x - cvx, this.v0y - cvy);
      if (rel < r.launchMinMps) continue;
      const cls = classOf(g);
      if (this.factor(cls) <= 0) continue;
      this.launch(g, this.v0x, this.v0y, player.x, player.y, ph, phl, phw, false, pm, traffic);
      flying++;
      s.hitNow = true;
      s.hitImpact = rel;
      const heavy = cls === 'police';
      const v0 = Math.hypot(this.v0x, this.v0y);
      keep = Math.min(keep, v0 * (heavy ? r.keep.heavy : r.keep.light));
      this.impact({ mps: rel, chain: false, tram: false, heavy });
      if (rel >= r.shakeMinMps) this.shakeAt = this.time;
    }
    if (keep !== Infinity) {
      this.keepT = r.keepS;
      this.keepMps = keep;
      const v0 = Math.hypot(this.v0x, this.v0y);
      this.keepUx = this.v0x / v0;
      this.keepUy = this.v0y / v0;
    }
    // Chains (specs/ram.md 4).
    for (const f of list) {
      const fc = f.t ?? f.p!;
      const fs = fc.ram;
      if (fs.mode !== RAM_FLY || flying >= r.maxFlying) continue;
      const fv = Math.hypot(fs.preVx, fs.preVy);
      if (fv < r.launchMinMps) continue;
      const fcos = Math.cos(fc.heading), fsin = Math.sin(fc.heading);
      for (const g of list) {
        if (g === f || flying >= r.maxFlying) continue;
        const c = g.t ?? g.p!;
        if (c.ram.airborne || c.layer !== fc.layer) continue;
        const dx = c.x - fc.x, dy = c.y - fc.y;
        const reach = fc.halfLength + c.halfLength + margin + 1;
        if (dx * dx + dy * dy > reach * reach) continue;
        if (!obbOverlap(fc.x, fc.y, fcos, fsin, fc.halfLength, fc.halfWidth, c.x, c.y, Math.cos(c.heading), Math.sin(c.heading), c.halfLength, c.halfWidth, margin)) continue;
        if (this.factor(classOf(g)) <= 0) continue;
        this.launch(g, fs.preVx, fs.preVy, fc.x, fc.y, fc.heading, fc.halfLength, fc.halfWidth, true, pm, traffic);
        flying++;
        this.chains++;
        this.impact({ mps: fv, chain: true, tram: false, heavy: false });
      }
    }
    this.flyingMax = Math.max(this.flyingMax, flying);
    // Flight, landing, return, vanishing.
    for (const g of [...list]) this.flyStep(g, dt, player, traffic);
  }

  private impact(i: RamImpact): void {
    if (this.impacts.length >= 16) this.impacts.shift();
    this.impacts.push(i);
  }

  private factor(cls: RamClass): number {
    const k = this.r.classFactor;
    return cls === 'police' ? k.police : cls === 'parked' ? k.parked : k.car;
  }

  private launch(
    g: Target, vx: number, vy: number, sx: number, sy: number, sh: number, shl: number, shw: number,
    chain: boolean, playerMass: number, traffic: Traffic | null,
  ): void {
    const r = this.r;
    const c = g.t ?? g.p!;
    const s = c.ram;
    const v = Math.hypot(vx, vy);
    const ux = vx / v, uy = vy / v, nx = -uy, ny = ux;
    const th0 = Math.atan2(uy, ux);
    const dx = c.x - sx, dy = c.y - sy;
    const ly = dx * nx + dy * ny;
    const side = ly >= 0 ? 1 : -1;
    const sb = c.layer !== 0 ? 0 : r.launch.sideBias;
    let lx = (1 - sb) * ux + sb * side * nx, lyy = (1 - sb) * uy + sb * side * ny;
    const ll = Math.hypot(lx, lyy);
    lx /= ll;
    lyy /= ll;
    const k = this.factor(classOf(g));
    const vL = v * (chain ? r.chainFactor : r.launch.speedFactor) * k;
    const ep = ext(shw, shl, sh - th0), ec = ext(c.halfWidth, c.halfLength, c.heading - th0);
    const w = r.launch.spinRadS * (v / 20) * Math.max(-1, Math.min(1, ly / (ep + ec)));
    const b = c.body;
    if (g.t) {
      const t = g.t;
      t.speed = 0;
      t.hitTimer = 0;
      t.pushTimer = 0;
      t.braking = false;
      if (!t.police) t.blocking = false;
      t.loose = true;
    }
    b.setDynamic();
    b.setLinearDamping(r.flyLinearDamping);
    b.setAngularDamping(r.flyLinearDamping);
    b.setBullet(true);
    c.fixture.setRestitution(r.flyRestitution);
    setMass(b, c.fixture, r.massRatio * playerMass, c.halfLength, c.halfWidth);
    b.setLinearVelocity({ x: vL * lx, y: vL * lyy });
    b.setAngularVelocity(w);
    b.setAwake(true);
    s.mode = RAM_FLY;
    s.flyT = 0;
    s.wakeT = 0;
    s.stray = false;
    s.strayT = 0;
    s.fade = 1;
    s.chained = chain;
    s.launchX = c.x;
    s.launchY = c.y;
    const tick = traffic ? traffic.stepCount : this.stepCount;
    s.launchTick = tick;
    s.arc.start(drawStyle(ramSeed(g.t ? g.t.id : g.p!.id, tick), styleWeights(r)), vL, r, 1 / this.tuning.drive.stepHz);
    this.setFlyMask(g, true);
    this.launches++;
  }

  /** Filter of a flying car (CAT_FLYING) or back to its own category. */
  private setFlyMask(g: Target, fly: boolean): void {
    const c = g.t ?? g.p!;
    if (fly) {
      const ground = c.layer === 0;
      const mask = CAT_CAR | CAT_TRAFFIC | CAT_FLYING | CAT_PARKED | CAT_TRAM | (ground ? CAT_BUILDINGS : 0);
      c.fixture.setFilterData({ groupIndex: 0, categoryBits: CAT_FLYING, maskBits: mask });
      if (g.t) g.t.mask = -1;
    } else if (g.t) {
      // traffic.postStep sets its mask again on the next step.
      g.t.mask = -1;
      const ground = c.layer === 0 ? CAT_PARKED | CAT_BUILDINGS | CAT_TRAM : 0;
      g.t.fixture.setFilterData({ groupIndex: 0, categoryBits: CAT_TRAFFIC, maskBits: CAT_CAR | CAT_FLYING | ground });
    } else {
      c.fixture.setFilterData({ groupIndex: 0, categoryBits: CAT_PARKED, maskBits: CAT_CAR | CAT_BUILDINGS | CAT_PARKED | CAT_TRAFFIC | CAT_TRAM | CAT_FLYING });
    }
  }

  private flyStep(g: Target, dt: number, player: Car, traffic: Traffic | null): void {
    const r = this.r;
    const c = g.t ?? g.p!;
    const s = c.ram;
    if (!s.airborne) return;
    s.arc.step(dt, r);
    const b = c.body;
    if (s.mode === RAM_FLY) {
      s.flyT += dt;
      const v = b.getLinearVelocity();
      if (Math.hypot(v.x, v.y) < r.settleMps || s.flyT >= r.flyMaxS) this.land(g, traffic);
      return;
    }
    // Landing: stray cars vanish; others wait to be on their wheels.
    if (s.stray) {
      s.strayT += dt;
      const d = Math.hypot(c.x - player.x, c.y - player.y);
      if (d > r.vanishViewM) {
        this.vanish(g, traffic);
        return;
      }
      if (s.strayT >= r.strayMaxS) {
        s.fade -= dt / 0.4;
        if (s.fade <= 0) this.vanish(g, traffic);
      }
      return;
    }
    if (!s.arc.onWheels) return;
    s.mode = RAM_NONE;
    s.arc.reset();
    if (g.t) {
      // Step 7 of specs/traffic.md from here: loose for hit_stop_s, then back to the lane.
      g.t.hitTimer = this.tuning.traffic.hitStopS;
      g.t.loose = true;
    }
  }

  private land(g: Target, traffic: Traffic | null): void {
    const c = g.t ?? g.p!;
    const s = c.ram;
    s.mode = RAM_LAND;
    const b = c.body;
    b.setBullet(false);
    c.fixture.setRestitution(this.tuning.drive.carRestitution);
    if (g.t) {
      const t = this.tuning.traffic;
      b.setLinearDamping(t.pushLinearDamping);
      b.setAngularDamping(t.pushAngularDamping);
      c.fixture.setDensity(t.massKg / (4 * c.halfLength * c.halfWidth));
    } else {
      const p = g.p!;
      b.setLinearDamping(p.linearDamping);
      b.setAngularDamping(p.angularDamping);
      c.fixture.setDensity(p.baseDensity);
    }
    b.resetMassData();
    this.setFlyMask(g, false);
    s.stray = this.strayAt(g, traffic);
  }

  /** Where a landed car may not stay (specs/ram.md 4 "Mizení"). */
  strayAt(g: Target, traffic: Traffic | null): boolean {
    const c = g.t ?? g.p!;
    if (c.layer === 0 && (this.inWater(c.x, c.y) || this.inBuilding(c.x, c.y))) return true;
    if (g.t && traffic) {
      const d = traffic.edgeDistance(g.t);
      if (d > this.r.despawnM) return true;
      if (g.t.layer !== 0 && d > g.t.edge.width / 2) return true;
    }
    return false;
  }

  /** The point lies inside a colliding building footprint. */
  inBuilding(x: number, y: number): boolean {
    let hit = false;
    const p = { x, y };
    this.world.queryAABB({ lowerBound: { x: x - 0.01, y: y - 0.01 }, upperBound: { x: x + 0.01, y: y + 0.01 } }, (f) => {
      if ((f.getFilterCategoryBits() & CAT_BUILDINGS) !== 0 && f.getBody().isStatic() && f.testPoint(p)) {
        hit = true;
        return false;
      }
      return true;
    });
    return hit;
  }

  private vanish(g: Target, traffic: Traffic | null): void {
    if (g.t) {
      traffic?.removeCar(g.t);
    } else {
      const p = g.p!;
      this.removeParked(p.key);
      this.onParkedVanish?.(p);
    }
  }

  // ---------- after the wall response

  /** Speed hold of the player (specs/ram.md 3); call after the wall and tree response. */
  keepStep(dt: number, player: Car): void {
    if (this.keepT <= 0) return;
    this.keepT -= dt;
    const b = player.body;
    const v = b.getLinearVelocity();
    const l = Math.hypot(v.x, v.y);
    if (l >= this.keepMps) return;
    let ux = this.keepUx, uy = this.keepUy;
    if (l >= 0.1 * this.keepMps) {
      ux = v.x / l;
      uy = v.y / l;
    }
    b.setLinearVelocity({ x: ux * this.keepMps, y: uy * this.keepMps });
  }

  /** A tram hit (sound and shake; the slide is DriveWorld's). */
  tramHit(mps: number): void {
    this.impact({ mps, chain: false, tram: true, heavy: true });
    if (mps >= this.r.shakeMinMps) this.shakeAt = this.time;
  }

  /** Flying traffic and parked cars as cars pedestrians dodge (specs/pedestrians.md v3). */
  pedCars(out: CarPose[], traffic: Traffic | null): void {
    for (const g of this.targets(traffic)) {
      const c = g.t ?? g.p!;
      if (!c.ram.airborne) continue;
      const v = c.body.getLinearVelocity();
      out.push({ x: c.x, y: c.y, heading: c.heading, halfLength: c.halfLength, halfWidth: c.halfWidth, vx: v.x, vy: v.y });
    }
  }

  /** Clears every tank state (new city, traffic reset). */
  reset(): void {
    this.keepT = 0;
    this.impacts.length = 0;
    void this.lastTraffic;
  }
}

function classOf(g: Target): RamClass {
  return g.p ? 'parked' : g.t!.police ? 'police' : 'car';
}

/** Half extent of a box with halves (a along its heading, b across) along a direction θ off its heading. */
function ext(a: number, b: number, th: number): number {
  return a * Math.abs(Math.cos(th)) + b * Math.abs(Math.sin(th));
}

function setMass(b: Body, f: Fixture, mass: number, hl: number, hw: number): void {
  f.setDensity(mass / (4 * hl * hw));
  b.resetMassData();
}

