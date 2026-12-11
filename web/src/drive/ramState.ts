import type { TuningRam } from '../gen/tuning';
import { Prng } from '../rules/prng';

/**
 * Tank state shared by traffic and the tank (specs/ram.md v1): the P0 style draw
 * (vectors/ram.json), the visual arc (P2) and the per-car state. No physics imports.
 */

const TWO_PI = 2 * Math.PI;

export type RamStyle = 'ball' | 'barrel' | 'flip';

export interface RamDraw {
  style: RamStyle;
  turns: number;
  dir: number;
}

/** seed = (imul(id, 2654435761) + tick) mod 2^32 (specs/ram.md "Losování stylu letu"). */
export function ramSeed(id: number, tick: number): number {
  return (Math.imul(id, 2654435761) + (tick >>> 0)) >>> 0;
}

/** Style id of a parked car from its generated position (specs/ram.md). */
export function parkedRamId(x0: number, y0: number): number {
  return (Math.imul(Math.floor(x0), 73856093) ^ Math.imul(Math.floor(y0), 19349663)) >>> 0;
}

/** The P0 draw: one weighted style, then turns and side; always three draws in this order. */
export function drawStyle(seed: number, weights: readonly [number, number, number]): RamDraw {
  const total = weights[0] + weights[1] + weights[2];
  if (total <= 0) throw new Error('ram.styles: weights sum to 0');
  const r = new Prng(seed);
  const w = r.nextInt(total);
  const style: RamStyle = w < weights[0] ? 'ball' : w < weights[0] + weights[1] ? 'barrel' : 'flip';
  const turns = 1 + r.nextInt(3);
  const dir = r.nextInt(2);
  return { style, turns, dir };
}

export function styleWeights(r: TuningRam): [number, number, number] {
  return [r.styles.ball, r.styles.barrel, r.styles.flip];
}

/** Visual arc of a flung car (P2): height, roll and pitch stepped with the physics. */
export class RamArc {
  style: RamStyle = 'ball';
  turns = 1;
  dir = 0;
  z = 0;
  vz = 0;
  roll = 0;
  pitch = 0;
  bounces = 0;
  /** Time since the launch and the duration of the first arc. */
  t = 0;
  T = 0;
  /** The first touchdown happened. */
  landed = true;
  onRoof = false;
  roofT = 0;

  reset(): void {
    this.z = this.vz = this.roll = this.pitch = this.t = this.T = this.roofT = 0;
    this.bounces = 0;
    this.landed = true;
    this.onRoof = false;
    this.style = 'ball';
  }

  start(d: RamDraw, launchMps: number, r: TuningRam, dt: number): void {
    this.reset();
    const g = r.gravityMps2;
    let vz = r.launch.hopMps * Math.min(2, launchMps / (20 * r.launch.speedFactor));
    let style = d.style;
    if (style === 'ball') vz *= r.ballHop;
    const T = (2 * vz) / g;
    // Too weak an arc for a tumble: drawn as a ball (specs/ram.md "Podívaná").
    if (style !== 'ball' && T < 2 * dt) style = 'ball';
    this.style = style;
    this.turns = d.turns;
    this.dir = d.dir;
    this.vz = vz;
    this.T = T;
    this.landed = vz <= 0;
  }

  get sign(): number {
    return this.dir === 0 ? 1 : -1;
  }

  step(dt: number, r: TuningRam): void {
    this.t += dt;
    if (this.z > 0 || this.vz !== 0) {
      this.z += this.vz * dt;
      this.vz -= r.gravityMps2 * dt;
      if (this.z <= 0 && this.vz < 0) {
        this.z = 0;
        if (!this.landed) {
          this.landed = true;
          if (this.style === 'barrel') this.roll = 0;
          if (this.style === 'flip') {
            this.pitch = this.sign * Math.PI;
            this.onRoof = true;
            this.roofT = 0;
          }
        }
        if (this.bounces < r.maxBounces && Math.abs(this.vz) > 1) {
          this.vz = -this.vz * r.bounce;
          this.bounces++;
        } else {
          this.vz = 0;
        }
      }
    }
    if (!this.landed && this.T > 0) {
      const f = Math.min(1, this.t / this.T);
      if (this.style === 'barrel') this.roll = this.sign * this.turns * 2 * Math.PI * f;
      else if (this.style === 'flip') this.pitch = this.sign * Math.PI * f;
    }
    if (this.onRoof) {
      this.roofT += dt;
      if (this.roofT >= r.roofS) {
        const f = r.flipBackS > 0 ? (this.roofT - r.roofS) / r.flipBackS : 1;
        if (f >= 1) {
          this.pitch = 0;
          this.onRoof = false;
        } else {
          this.pitch = this.sign * Math.PI * (1 + f);
        }
      }
    }
  }

  /** On its wheels on the ground: the landing countdown may start. */
  get onWheels(): boolean {
    return this.landed && !this.onRoof && this.z === 0 && this.vz === 0;
  }

  /** The underside faces up (drawn in color.traffic.underside). */
  get upsideDown(): boolean {
    return Math.cos(this.roll) * Math.cos(this.pitch) < 0;
  }
}

export const RAM_NONE = 0;
export const RAM_WOKEN = 1;
export const RAM_FLY = 2;
export const RAM_LAND = 3;

/** Per-car tank state (specs/ram.md "Stav"). */
export class RamState {
  mode = RAM_NONE;
  wakeT = 0;
  flyT = 0;
  readonly arc = new RamArc();
  stray = false;
  strayT = 0;
  /** 1 = opaque; falls to 0 while a stray car vanishes. */
  fade = 1;
  /** Overlap with the player in the previous step (start-of-overlap detection). */
  touching = false;
  /** Launched by the player in this step: traffic emits its hit event once. */
  hitNow = false;
  hitImpact = 0;
  /** Velocity before the physics step (chain launches use it). */
  preVx = 0;
  preVy = 0;
  /** Launched by another flying car. */
  chained = false;
  /** x, y of the launch (rest distance in scenarios). */
  launchX = 0;
  launchY = 0;
  /** Traffic step count of the launch. */
  launchTick = -1;

  get flying(): boolean {
    return this.mode === RAM_FLY;
  }

  /** Flying or landing: physics and the arc belong to the tank. */
  get airborne(): boolean {
    return this.mode === RAM_FLY || this.mode === RAM_LAND;
  }
}

/** Tram sway angle t seconds after a hit (specs/ram.md 6), 0 outside. */
export function tramSway(t: number, r: TuningRam): number {
  if (t < 0 || t >= r.tramSwayS) return 0;
  return r.tramSwayRad * Math.sin((TWO_PI * t) / 0.6) * (1 - t / r.tramSwayS);
}
