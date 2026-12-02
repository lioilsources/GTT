import type { Car } from './car';
import type { DriveWorld } from './driveWorld';
import type { MessageKey } from '../gen/i18n';
import { h } from '../minigames/dom';

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

/**
 * HUD label after a finished quick 180 (specs/drive.md v3 "HUD"): "Otočka!" for `uturn.toast_s`.
 * Counts finished turns of the current car, so several fixed steps per frame never lose one.
 */
export class UturnHud {
  private readonly toast = h('div.pill', { id: 'uturn-toast', hidden: true });
  private timer = 0;
  private car: Car | null = null;
  private turns = 0;

  constructor(
    readonly drive: DriveWorld,
    t: T,
    hud: HTMLElement,
    readonly toastS: number,
  ) {
    this.toast.textContent = t('uturnDone');
    hud.append(this.toast);
  }

  /** Per frame after drive.update, with the real time since the last call. */
  update(dt: number): void {
    const c = this.drive.car;
    if (c !== this.car) {
      this.car = c;
      this.turns = c.uturn.turns;
    }
    if (c.uturn.turns !== this.turns) {
      this.turns = c.uturn.turns;
      this.timer = this.toastS;
      this.toast.hidden = false;
    }
    if (this.timer > 0 && (this.timer -= dt) <= 0) this.toast.hidden = true;
  }
}
