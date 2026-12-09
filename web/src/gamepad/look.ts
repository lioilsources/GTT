import type { TuningGamepadLook } from '../gen/tuning';
import type { CameraMode } from '../render/chase';

/**
 * Look with the right stick (specs/camera.md v4 "Pohled páčkou"): presentation only. The state is a
 * yaw (radians, chase and cockpit) and the normalised axes `x`, `y` (−1..1): pitch (chase), horizon
 * shift (cockpit) or pan of the view (topdown, high), scaled by the renderer with `gamepad.look`.
 * Every value glides exponentially to its target: `follow_rate` while the stick is out of its dead
 * zone or look-back is held, `return_rate` otherwise (target 0: it comes back by itself).
 */
export class LookState {
  yaw = 0;
  x = 0;
  y = 0;

  /** Straight ahead now (overlay opened, teleport, view switch). */
  snap(): void {
    this.yaw = 0;
    this.x = 0;
    this.y = 0;
  }

  get zero(): boolean {
    return this.yaw === 0 && this.x === 0 && this.y === 0;
  }

  /**
   * One frame: [rx], [ry] the module's stick after the dead zone (per mille, up positive), [back]
   * look-back held (R3), [invertY] the device setting.
   */
  step(dt: number, rx: number, ry: number, back: boolean, mode: CameraMode, invertY: boolean, c: TuningGamepadLook): void {
    const sx = rx / 1000, sy = (invertY ? -ry : ry) / 1000;
    let ty = sy, tx = 0, tyaw = 0;
    if (mode === 'chase' || mode === 'cockpit') {
      const max = ((mode === 'chase' ? c.yawMaxDeg.chase : c.yawMaxDeg.cockpit) * Math.PI) / 180;
      // Look-back takes precedence over the X axis.
      tyaw = back ? Math.PI : sx * max;
    } else {
      tx = sx;
      // Topdown / high: the view behind the car takes precedence over the Y axis.
      if (back) ty = -1;
    }
    const active = rx !== 0 || ry !== 0 || back;
    const k = 1 - Math.exp(-dt * (active ? c.followRate : c.returnRate));
    // Between 120° and 180° the shorter way round.
    this.yaw = wrap(this.yaw + wrap(tyaw - this.yaw) * k);
    this.x += (tx - this.x) * k;
    this.y += (ty - this.y) * k;
    // Settle to an exact zero so the renderer can skip the look.
    if (!active && Math.abs(this.yaw) < 1e-4 && Math.abs(this.x) < 1e-4 && Math.abs(this.y) < 1e-4) this.snap();
  }
}

function wrap(a: number): number {
  while (a > Math.PI) a -= 2 * Math.PI;
  while (a < -Math.PI) a += 2 * Math.PI;
  return a;
}
