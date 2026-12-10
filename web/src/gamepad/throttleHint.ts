/**
 * Throttle hint (specs/gamepad.md v2 "Nápověda plynu"): with the controller active, while driving
 * (not the autopilot), the car standing (|v| < drive.stop_speed_mps) without throttle, brake and
 * boost for `gamepad.throttle_hint_s` of game time → show `throttleHintPad` once; the next one only
 * after the car moved. Pure logic, not persisted.
 */
export class ThrottleHint {
  private still = 0;
  private armed = true;

  constructor(
    private readonly hintS: number,
    private readonly stopSpeedMps: number,
  ) {}

  /**
   * One frame of game time (0 while paused). [eligible] = active device controller, drive mode, no
   * autopilot. True = show the toast now.
   */
  step(dt: number, eligible: boolean, speed: number, input: { throttle: number; brake: number; boost: boolean }): boolean {
    if (Math.abs(speed) >= this.stopSpeedMps) {
      this.armed = true;
      this.still = 0;
      return false;
    }
    if (dt <= 0) return false;
    if (!eligible || input.throttle > 0 || input.brake > 0 || input.boost) {
      this.still = 0;
      return false;
    }
    this.still += dt;
    if (!this.armed || this.still < this.hintS) return false;
    this.armed = false;
    this.still = 0;
    return true;
  }
}
