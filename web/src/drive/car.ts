import { Body, Fixture, Polygon, World, type Vec2Value } from 'planck';

import type { TuningDrive } from '../gen/tuning';
import type { CarSpec } from '../gen/schema';
import { fullThrottle, type ControlInput } from './controls';
import { axleGrips, drivetrainOf, type AxleGrips, type Drivetrain } from './drivetrain';
import { uturnConfig, uturnInit, uturnStep, type UturnAction, type UturnConfig, type UturnState } from './uturn';

/** Collision categories. */
export const CAT_BUILDINGS = 1;
export const CAT_CAR = 2;
/** AI traffic (specs/traffic.md): collides with the player's car and, on the ground, parked cars. */
export const CAT_TRAFFIC = 4;
/** Parked cars (specs/cars.md): dynamic bodies the player and traffic can push. */
export const CAT_PARKED = 8;
/** Tram cars (specs/trams.md): kinematic, never pushed; collide with the player in the same layer. */
export const CAT_TRAM = 64;
/** Pedestrian-zone bollard lines (specs/zones.md): static, layer 0, collide with the player only. */
export const CAT_ZONE = 32;
/** A car flung by the player's tank (specs/ram.md): collides with traffic, parked cars, trams, buildings and the player. */
export const CAT_FLYING = 128;

/**
 * Whether the player's mask contains CAT_ZONE (specs/zones.md "Kdo smí do zóny"): micro vehicles
 * pass bollards, and a car whose centre is inside a zone always gets out again.
 */
export function zoneMask(carClass: CarSpec['class'], insideZone: boolean): boolean {
  return carClass !== 'micro' && !insideZone;
}

const clamp = (v: number, lo: number, hi: number): number => Math.min(hi, Math.max(lo, v));

/**
 * Player car on a planck.js body with the custom tyre model of specs/drive.md (port of
 * drive_core car.dart): each step the lateral velocity at each axle is cancelled by an
 * impulse capped by that axle's grip; past the cap the axle slides, which is the drift.
 */
export class Car {
  readonly body: Body;
  readonly halfLength: number;
  readonly halfWidth: number;
  private readonly fixture: Fixture;

  /** Current front wheel angle (radians, + = left). */
  wheelAngle = 0;
  layer = 0;
  /** CAT_ZONE is in the mask (only effective on layer 0); see zoneMask. */
  zone = false;
  /** In the air (specs/hop.md): the mask holds buildings only. */
  airborne = false;
  /** Lateral slip left over at each axle in the last step, m/s (skid marks). */
  rearSlip = 0;
  frontSlip = 0;
  braking = false;
  /** Multiplies both axles' grip (weather input, specs/weather.md); 1 = the spec's grip. */
  gripScale = 1;
  /** Surface under the car (specs/nature.md "Jízda"): × brake deceleration; 1 on asphalt. */
  brakeScale = 1;
  /** Forest (specs/flow.md "Les"): × engine force; 1 elsewhere. */
  powerScale = 1;
  /** Derby damage (specs/raceworld.md "Zpomalení"): × top speed; 1 elsewhere. */
  topScale = 1;
  /** Share of the artery numbers (specs/artery.md): 0 = city, 1 = on a fast road. */
  arteryMix = 0;
  reversing = false;
  /** Longitudinal engine/brake acceleration of the last drive step (m/s²); 0 = no throttle. */
  accel = 0;
  /** Quick 180 gate (specs/drive.md v3 "Brána otočky"); `uturn.last` is this step's event. */
  readonly uturn: UturnState = uturnInit();
  private readonly uturnCfg: UturnConfig;
  private readonly uturnAct: UturnAction = { by: 'player', op: 'step', handbrake: false, throttle: false, steerPm: 0, speedCms: 0, rotMrad: 0, hit: false };
  /** Drivetrain of specs/drive.md v6 "Pohon"; null = no drivetrain model (micro, the v5 rules). */
  readonly drivetrain: Drivetrain | null;
  private readonly grips: AxleGrips = { front: 0, rear: 0 };
  /** Spin of step 3b: nose at the start, entry speed, rotation so far, velocity set last step. */
  private uturnUx = 0;
  private uturnUy = 0;
  private uturnV0 = 0;
  private uturnRot = 0;
  private uturnVx = 0;
  private uturnVy = 0;
  /** The car left drive() (hop, jump) since the last step: a running spin is called off. */
  private uturnAway = false;

  // Scratch vectors: no allocations in the step.
  private readonly f: Vec2Value = { x: 0, y: 0 };
  private readonly p: Vec2Value = { x: 0, y: 0 };

  constructor(
    readonly world: World,
    readonly spec: CarSpec,
    readonly t: TuningDrive,
    x: number,
    y: number,
    heading: number,
    readonly scale: number,
  ) {
    this.halfLength = (spec.length_m * scale) / 2;
    this.halfWidth = (spec.width_m * scale) / 2;
    this.body = world.createBody({
      type: 'dynamic',
      position: { x, y },
      angle: heading,
      angularDamping: t.angularDamping,
      bullet: true,
    });
    // Box2D v3 (client F) uses a box rounded by body_round_m; planck has no rounded polygons,
    // so the same outline is approximated by a box with chamfered corners.
    const r = t.bodyRoundM, hl = this.halfLength + r, hw = this.halfWidth + r;
    const outline = [
      { x: hl, y: hw - r }, { x: hl - r, y: hw }, { x: -hl + r, y: hw }, { x: -hl, y: hw - r },
      { x: -hl, y: -hw + r }, { x: -hl + r, y: -hw }, { x: hl - r, y: -hw }, { x: hl, y: -hw + r },
    ];
    this.fixture = this.body.createFixture({
      shape: new Polygon(outline),
      density: spec.mass / (4 * this.halfLength * this.halfWidth),
      friction: t.carFriction,
      restitution: t.carRestitution,
      filterCategoryBits: CAT_CAR,
      filterMaskBits: CAT_BUILDINGS | CAT_TRAFFIC | CAT_PARKED | CAT_TRAM | CAT_FLYING,
    });
    // Same mass as client F: its density over the area of the rounded box, not of the chamfer.
    const density = spec.mass / (4 * this.halfLength * this.halfWidth);
    const mass = density * ((2 * this.halfLength + 2 * r) * (2 * this.halfWidth + 2 * r) - (4 - Math.PI) * r * r);
    const k = mass / this.body.getMass();
    this.body.setMassData({ mass, center: { x: 0, y: 0 }, I: this.body.getInertia() * k });
    this.drivetrain = drivetrainOf(t, spec.drivetrain);
    this.uturnCfg = uturnConfig(t, this.drivetrain);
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
  get speed(): number {
    const v = this.body.getLinearVelocity();
    return Math.sqrt(v.x * v.x + v.y * v.y);
  }
  get axleOffset(): number {
    return this.halfLength * this.t.axleOffset;
  }

  /** Signed speed along the car's nose. */
  get forwardSpeed(): number {
    const a = this.body.getAngle(), v = this.body.getLinearVelocity();
    return v.x * Math.cos(a) + v.y * Math.sin(a);
  }

  /** Sideways slip angle of the whole car (radians), 0 when slow. */
  get slipAngle(): number {
    const a = this.body.getAngle(), v = this.body.getLinearVelocity();
    if (Math.sqrt(v.x * v.x + v.y * v.y) < this.t.countersteerMinMps) return 0;
    const c = Math.cos(a), s = Math.sin(a);
    const f = v.x * c + v.y * s;
    const l = -v.x * s + v.y * c;
    return Math.atan2(l, Math.abs(f));
  }

  setLayer(l: number): void {
    if (l === this.layer) return;
    this.layer = l;
    this.refilter();
  }

  /** Adds or removes CAT_ZONE from the mask (zoneMask); refilters only on a change. */
  setZone(on: boolean): void {
    if (on === this.zone) return;
    this.zone = on;
    this.refilter();
  }

  /** Hop take-off / landing (specs/hop.md): buildings only in the air, the layer mask back on landing. */
  setAirborne(on: boolean): void {
    if (on === this.airborne) return;
    this.airborne = on;
    this.refilter();
  }

  private refilter(): void {
    if (this.airborne) {
      // In the air (specs/hop.md v2): buildings only, and they only exist on the ground layer.
      this.fixture.setFilterData({ groupIndex: 0, categoryBits: CAT_CAR, maskBits: this.layer === 0 ? CAT_BUILDINGS : 0 });
      return;
    }
    // Buildings, parked cars and bollards only exist on the ground layer; bridges and tunnels use
    // rails instead. Traffic cars and trams switch their own masks by layer (traffic.ts, trams.ts).
    const ground = CAT_BUILDINGS | CAT_PARKED | (this.zone ? CAT_ZONE : 0);
    this.fixture.setFilterData({ groupIndex: 0, categoryBits: CAT_CAR, maskBits: (this.layer === 0 ? ground : 0) | CAT_TRAFFIC | CAT_TRAM | CAT_FLYING });
  }

  /**
   * Applies controls and tyre forces; call before world.step. [slopeF] = the slope acceleration
   * along the heading this step (m/s², + = pulls forward, i.e. downhill; specs/terrain.md "Svah"),
   * which the cruise hold cancels (specs/drive.md v2 step 2); 0 on the flat.
   */
  drive(input: ControlInput, dt: number, cruise: number, top: number, slopeF = 0): void {
    const t = this.t, spec = this.spec, body = this.body;
    const ang = body.getAngle();
    const fx = Math.cos(ang), fy = Math.sin(ang);
    const v = body.getLinearVelocity();
    const vx = v.x, vy = v.y;
    const w = body.getAngularVelocity();
    const m = body.getMass();
    const speedF = vx * fx + vy * fy;
    const speed = Math.sqrt(vx * vx + vy * vy);
    const am = this.arteryMix, art = t.artery;
    const cityTop = Math.min(top, spec.top_speed);
    const topSpeed = (cityTop + (spec.top_speed * art.topScale - cityTop) * am) * this.topScale;
    const px = this.x, py = this.y;

    // Steering: wheels turn at steer_speed, less lock at speed.
    let lock = t.steerLockRad - t.steerLockDropRad * clamp(speed / Math.max(topSpeed, 1), 0, 1);
    if (am > 0 && speed > 1) lock += (Math.min(lock, Math.atan((art.steerLatMps2 * 2 * this.axleOffset) / (speed * speed))) - lock) * am;
    let target = -input.steer * lock;
    const slip = this.slipAngle;
    if (speedF > t.countersteerMinMps && Math.abs(slip) > t.countersteerMinSlipRad &&
      Math.abs(input.steer) < (this.drivetrain?.countersteerMaxInput ?? t.countersteerMaxInput)) {
      target += clamp(slip * (this.drivetrain?.countersteerGain ?? t.countersteerGain), -lock, lock);
    }
    const maxStep = spec.steer_speed * dt;
    this.wheelAngle += clamp(target - this.wheelAngle, -maxStep, maxStep);

    // Quick 180 (specs/drive.md v3 step 3b): the gate, then the spin instead of steps 2–5.
    if (spec.class !== 'micro' && this.uturnSpin(input, dt, speedF, vx, vy, fx, fy)) return;

    // Longitudinal: auto-throttle to cruise (or top with boost), brake, reverse.
    // v8: with a controller throttle the wanted speed follows the trigger.
    const pedal = input.pedal;
    const pedalThr = input.boost ? 1 : clamp(input.throttle, 0, 1);
    const wantSpeed = input.boost ? topSpeed : Math.min(cruise * (pedal ? pedalThr : 1), topSpeed);
    let accel = 0;
    this.braking = false;
    this.reversing = false;
    if (input.brake > 0) {
      if (speedF > t.brakeMinMps) {
        accel = -spec.brake * input.brake * this.brakeScale;
        this.braking = true;
      } else {
        this.reversing = true;
        accel = speedF > -t.reverseMaxMps ? -spec.power * this.powerScale * t.reversePower : 0;
      }
    } else if (pedal) {
      // v8: throttle up to the wanted speed, engine braking above it; off the throttle it coasts.
      if (pedalThr <= 0) accel = speedF > 0 ? -Math.min(t.pedal.coastMps2, speedF / dt) : 0;
      else if (speedF > wantSpeed + t.overspeedMps) accel = -t.engineBrakeMps2;
      else if (speedF < wantSpeed) accel = spec.power * this.powerScale * pedalThr * (1 - clamp(speedF / topSpeed, 0, 1) ** 2);
    } else if (!input.coast) {
      const auto = input.throttle <= 0;
      const thr = auto ? (speedF < wantSpeed ? 1 : 0) : input.throttle;
      const k = 1 - clamp(speedF / topSpeed, 0, 1) ** 2;
      accel = spec.power * this.powerScale * thr * k;
      // Cruise hold (specs/drive.md v2): at or above the wanted speed the engine cancels the
      // downhill pull, so the car neither runs away nor needs the overspeed brake to settle.
      const hold = auto && !input.boost && !input.handbrake && speedF >= wantSpeed ? clamp(slopeF, 0, t.cruiseHoldMps2) : 0;
      if (hold > 0) accel = -hold;
      if (speedF > wantSpeed + t.overspeedMps) accel = -t.engineBrakeMps2 - hold;
    }
    if (input.handbrake) {
      accel = Math.min(accel, speedF > t.brakeMinMps ? -t.handbrakeDecelMps2 : 0);
      // Kick the tail out: yaw towards the steer direction, stronger with speed. Micro vehicles
      // only slow down (specs/zones.md "Mikrovozidla": handbrake_yaw × 0).
      if (speedF > t.handbrakeMinMps && spec.class !== 'micro') {
        const k = clamp(speedF / t.handbrakeYawRefMps, 0, t.handbrakeYawMax);
        const yaw = t.handbrakeYaw * (this.drivetrain?.handbrakeYaw ?? 1);
        body.applyAngularImpulse(-input.steer * body.getInertia() * yaw * k * dt, true);
      }
    }
    this.accel = accel;
    const rearOff = -this.axleOffset;
    const d = this.drivetrain;
    const full = fullThrottle(input, t);
    // v6 power yaw: full throttle on a driven rear axle kicks the tail towards the steer, like the
    // handbrake, until the slip angle into the turn reaches power_yaw_max_slip_rad.
    if (d !== null && d.powerYaw > 0 && full && accel > 0 && !input.handbrake && speedF > t.handbrakeMinMps &&
      input.steer * slip < t.drivetrain.powerYawMaxSlipRad) {
      const k = clamp(speedF / t.handbrakeYawRefMps, 0, 1) * Math.min(1, accel / (spec.power * this.powerScale));
      body.applyAngularImpulse(-input.steer * body.getInertia() * d.powerYaw * k * dt, true);
    }
    this.f.x = fx * accel * m;
    this.f.y = fy * accel * m;
    this.p.x = px + fx * rearOff;
    this.p.y = py + fy * rearOff;
    body.applyForce(this.f, this.p, true);

    // Drag: rolling + air.
    const drag = m * (t.dragLinear + t.dragQuadratic * speed) * (1 + (art.dragScale - 1) * am);
    this.f.x = -vx * drag;
    this.f.y = -vy * drag;
    body.applyForceToCenter(this.f, true);

    // Lateral tyre impulses.
    const g = this.gripScale;
    let frontGrip = spec.grip_front * g;
    let rearGrip = (input.handbrake ? spec.grip_rear * spec.drift_bias : spec.grip_rear) * g;
    if (d !== null) {
      // v6: load transfer and the friction circle of the driven tyres.
      axleGrips(t, d, accel, spec.power * this.powerScale, full, frontGrip, rearGrip, this.grips);
      frontGrip = this.grips.front;
      rearGrip = this.grips.rear;
    }
    this.frontSlip = this.axle(this.axleOffset, this.wheelAngle, frontGrip, dt, fx, fy, vx, vy, w, m, px, py);
    this.rearSlip = this.axle(rearOff, 0, rearGrip, dt, fx, fy, vx, vy, w, m, px, py);
    if (speed < t.stopSpeedMps && input.brake === 0 && input.steer === 0) {
      body.setAngularVelocity(w * t.stopSpinDamping);
    }
  }

  /**
   * Steps the quick-180 gate and, while it spins, sets the body's velocity and spin (drive step 3b).
   * Returns true when this step was a spin step (steps 2–5 are skipped).
   */
  private uturnSpin(input: ControlInput, dt: number, speedF: number, vx: number, vy: number, fx: number, fy: number): boolean {
    const g = this.uturn, a = this.uturnAct, u = this.t.uturn, body = this.body;
    const spinning = g.phase === 'spin' || g.phase === 'donut';
    a.handbrake = input.handbrake;
    a.throttle = fullThrottle(input, this.t);
    a.steerPm = Math.round(clamp(input.steer, -1, 1) * 1000);
    a.speedCms = Math.floor(speedF * 100);
    a.rotMrad = spinning ? Math.floor(this.uturnRot * 1000) : 0;
    a.hit = spinning && (this.uturnAway || Math.hypot(vx - this.uturnVx, vy - this.uturnVy) > u.abortMps);
    this.uturnAway = false;
    uturnStep(this.uturnCfg, g, a);
    if (g.last === 'start') {
      this.uturnUx = fx;
      this.uturnUy = fy;
      this.uturnV0 = speedF;
      this.uturnRot = 0;
    } else if (g.last === 'turn') {
      const k = u.keep * this.uturnV0;
      body.setLinearVelocity({ x: fx * k, y: fy * k });
      body.setAngularVelocity(0);
    } else if (g.last === 'donut') {
      this.uturnRot = 0;
    } else if (g.last === 'donutEnd') {
      // v5: the car grips again and drives where it points.
      const k = this.t.donut.exitMps;
      body.setLinearVelocity({ x: fx * k, y: fy * k });
      body.setAngularVelocity(0);
    }
    if (g.phase === 'donut') {
      this.donutStep(fullThrottle(input, this.t), dt, fx, fy);
      return true;
    }
    if (g.phase !== 'spin') return false;
    const w = g.dir * Math.min(Math.PI / (u.timeS * (this.drivetrain?.uturnTime ?? 1)), (Math.PI - this.uturnRot) / dt);
    this.uturnRot += Math.abs(w) * dt;
    const p = this.uturnRot / Math.PI;
    // v4: the pivot ahead of the centre slides in the old axis; the body turns round it, so the
    // tail swings out and overtakes the nose (J-turn), velocity of the centre = vp + ω × (−d · nose).
    const k = this.uturnV0 * ((1 - p) - p * u.keep);
    const vpx = this.uturnUx * k, vpy = this.uturnUy * k;
    const d = u.pivot * this.halfLength;
    this.uturnVx = vpx + w * d * fy;
    this.uturnVy = vpy - w * d * fx;
    body.setLinearVelocity({ x: this.uturnVx, y: this.uturnVy });
    body.setAngularVelocity(w);
    // Skid per axle: the velocity across the nose at the axle (the tail draws the wide arc).
    const lat = -vpx * fy + vpy * fx, axle = this.axleOffset;
    this.frontSlip = Math.abs(lat + w * (axle - d));
    this.rearSlip = Math.abs(lat + w * (-axle - d));
    this.accel = 0;
    this.braking = false;
    this.reversing = false;
    return true;
  }

  /**
   * Donut (specs/drive.md v5 step 3c): the tail spins round a pivot at the front that creeps nose
   * first; the spin rate eases towards dir · yaw (× boost_yaw with boost).
   */
  private donutStep(boost: boolean, dt: number, fx: number, fy: number): void {
    const n = this.t.donut, body = this.body;
    const w0 = body.getAngularVelocity();
    const dv = this.drivetrain;
    const target = this.uturn.dir * n.yawRadS * (dv?.donutYaw ?? 1) * (boost ? dv?.donutBoostYaw ?? n.boostYaw : 1);
    const w = w0 + clamp(target - w0, -n.yawAccel * dt, n.yawAccel * dt);
    this.uturnRot += Math.abs(w) * dt;
    const vpx = fx * n.crawlMps, vpy = fy * n.crawlMps;
    const d = n.pivot * this.halfLength;
    this.uturnVx = vpx + w * d * fy;
    this.uturnVy = vpy - w * d * fx;
    body.setLinearVelocity({ x: this.uturnVx, y: this.uturnVy });
    body.setAngularVelocity(w);
    const lat = -vpx * fy + vpy * fx, axle = this.axleOffset;
    this.frontSlip = Math.abs(lat + w * (axle - d));
    this.rearSlip = Math.abs(lat + w * (-axle - d));
    this.accel = 0;
    this.braking = false;
    this.reversing = false;
  }

  /**
   * One step in the air (specs/hop.md): no input, no tyres (drive step 5 skipped), no spin; the
   * linear velocity only loses drag (step 4). Call before world.step instead of drive().
   */
  fly(): void {
    const t = this.t, body = this.body;
    const v = body.getLinearVelocity();
    const vx = v.x, vy = v.y;
    const speed = Math.sqrt(vx * vx + vy * vy);
    const drag = body.getMass() * (t.dragLinear + t.dragQuadratic * speed);
    this.f.x = -vx * drag;
    this.f.y = -vy * drag;
    body.applyForceToCenter(this.f, true);
    body.setAngularVelocity(0);
    this.braking = false;
    this.reversing = false;
    this.rearSlip = 0;
    this.frontSlip = 0;
    this.uturnAway = true;
  }

  /**
   * One step airborne after a terrain edge (specs/terrain.md "Skok"): no tyres, throttle, brake,
   * steering or slope, only drag; the angular velocity is kept. Call before world.step.
   */
  coast(): void {
    const t = this.t, body = this.body;
    const v = body.getLinearVelocity();
    const speed = Math.sqrt(v.x * v.x + v.y * v.y);
    const drag = body.getMass() * (t.dragLinear + t.dragQuadratic * speed);
    this.f.x = -v.x * drag;
    this.f.y = -v.y * drag;
    body.applyForceToCenter(this.f, true);
    this.uturnAway = true;
    this.accel = 0;
    this.braking = false;
    this.reversing = false;
    this.rearSlip = 0;
    this.frontSlip = 0;
  }

  /** Cancels lateral velocity at an axle up to its grip; returns the remaining slip (m/s). */
  private axle(
    offset: number, steerAngle: number, grip: number, dt: number, fx: number, fy: number,
    vx: number, vy: number, w: number, m: number, px: number, py: number,
  ): number {
    const rx = fx * offset, ry = fy * offset;
    const vpx = vx - w * ry, vpy = vy + w * rx;
    const c = Math.cos(steerAngle), s = Math.sin(steerAngle);
    const dx = fx * c - fy * s, dy = fx * s + fy * c; // wheel direction
    const nx = -dy, ny = dx; // wheel lateral
    const vlat = vpx * nx + vpy * ny;
    const mAxle = m / 2;
    let j = -vlat * mAxle;
    const maxJ = grip * mAxle * dt;
    let slip = 0;
    if (Math.abs(j) > maxJ) {
      slip = (Math.abs(j) - maxJ) / mAxle;
      j = Math.sign(j) * maxJ;
    }
    this.f.x = nx * j;
    this.f.y = ny * j;
    this.p.x = px + rx;
    this.p.y = py + ry;
    this.body.applyLinearImpulse(this.f, this.p, true);
    return slip;
  }

  destroy(): void {
    this.world.destroyBody(this.body);
  }
}
