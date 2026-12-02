import type { TuningDrive } from '../gen/tuning';
import type { CarSpec } from '../gen/schema';

/** Per-drivetrain numbers of `drive.drivetrain.<rwd|fwd|awd>` (specs/drive.md v6 "Pohon"). */
export interface Drivetrain {
  frontShare: number;
  traction: number;
  powerYaw: number;
  handbrakeYaw: number;
  countersteerGain: number;
  countersteerMaxInput: number;
  uturnTime: number;
  donutYaw: number;
  donutBoostYaw: number;
  donutThrottleHold: boolean;
}

/** The car's drivetrain parameters; null for a car without `drivetrain` (micro: the v5 model). */
export function drivetrainOf(t: TuningDrive, kind: CarSpec['drivetrain']): Drivetrain | null {
  return kind ? t.drivetrain[kind] : null;
}

/** Axle grips of one drive step (m/s², lateral cap of each axle), see [axleGrips]. */
export interface AxleGrips {
  front: number;
  rear: number;
}

/**
 * Step 5 of specs/drive.md v6: lateral grip of each axle after the load transfer and the friction
 * circle of the driven tyres. [accel] = the longitudinal acceleration of steps 2–3 (m/s², + =
 * forward engine force), [power] = the engine's full acceleration (`power` × surface), [full] = the
 * player asks for power (boost or the throttle key), otherwise the auto-throttle uses only
 * `cruise_use` of it. [gripF], [gripR] = the axle grips of v5 (handbrake, weather included).
 */
export function axleGrips(
  t: TuningDrive, d: Drivetrain, accel: number, power: number, full: boolean, gripF: number, gripR: number, out: AxleGrips,
): AxleGrips {
  const g = t.drivetrain;
  const use = accel > 0 ? (full ? 1 : g.cruiseUse) : 0;
  const along = accel > 0 ? accel * use : accel;
  const shift = Math.min(g.loadMax, Math.max(-g.loadMax, along * g.loadTransfer));
  const thr = power > 0 ? Math.min(1, accel * use / power) : 0;
  out.front = circle(gripF * (1 - shift), d.traction * d.frontShare * thr, g.minLateral);
  out.rear = circle(gripR * (1 + shift), d.traction * (1 - d.frontShare) * thr, g.minLateral);
  return out;
}

/** Lateral grip left of [grip] when the fraction [x] of it pulls lengthwise, at least [min] of it. */
function circle(grip: number, x: number, min: number): number {
  return grip * Math.max(min, Math.sqrt(Math.max(0, 1 - x * x)));
}
