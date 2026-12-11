import type { ControlInput } from '../drive/controls';
import type { GamepadState } from './rules';

/**
 * One place that composes the drive input (specs/controls.md v5 "Ovladač a skládání vstupu"): touch,
 * keyboard and controller; steer = the value with the largest magnitude (ties: touch, keyboard,
 * controller), brake = max, boost and handbrake = OR. Touch and keyboard keep working with a pad.
 * v2 (specs/gamepad.md "Plyn", specs/drive.md v8): throttle = max, used only with the pedal (the
 * active device is the controller); touch and keyboard keep the automatic cruise.
 */
export interface InputPart {
  steer: number;
  brake: number;
  /** 0..1, the controller trigger (touch and keyboard: 0). */
  throttle: number;
  boost: boolean;
  handbrake: boolean;
}

export type Device = 'touch' | 'keyboard' | 'gamepad';

/** The drive part of a module step: per mille → ControlInput units. */
export function padPart(s: GamepadState): InputPart {
  return { steer: s.steer / 1000, brake: s.brake / 1000, throttle: s.throttle / 1000, boost: s.boost, handbrake: s.handbrake };
}

/**
 * Writes the composition of [parts] (in priority order for steer ties) into [out]. [pedal] = the
 * controller throttle drives the car (specs/drive.md v8); without it throttle stays 0 (auto cruise).
 */
export function composeInput(out: ControlInput, parts: readonly InputPart[], pedal = false): void {
  let steer = 0, brake = 0, throttle = 0, boost = false, handbrake = false;
  for (const p of parts) {
    if (Math.abs(p.steer) > Math.abs(steer)) steer = p.steer;
    brake = Math.max(brake, p.brake);
    throttle = Math.max(throttle, p.throttle);
    boost ||= p.boost;
    handbrake ||= p.handbrake;
  }
  out.steer = steer;
  out.brake = brake;
  out.pedal = pedal;
  out.throttle = pedal ? throttle : 0;
  out.boost = boost;
  out.handbrake = handbrake;
}

/** The controller gave input this step: a button down or a stick out of its dead zone. */
export function padInput(s: GamepadState): boolean {
  return s.down !== 0 || s.lx !== 0 || s.ly !== 0 || s.rx !== 0 || s.ry !== 0;
}

/**
 * Active device (specs/gamepad.md "Aktivní zařízení"): the source of the last input. Presentation
 * only (hints, badges, touch pads, focus ring).
 */
export class ActiveDevice {
  device: Device;
  readonly listeners: Array<(d: Device) => void> = [];

  constructor(initial: Device) {
    this.device = initial;
  }

  set(d: Device): void {
    if (d === this.device) return;
    this.device = d;
    for (const l of this.listeners) l(d);
  }

  get pad(): boolean {
    return this.device === 'gamepad';
  }
}
