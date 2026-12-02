import type { Car } from './car';
import type { DriveWorld } from './driveWorld';
import type { MessageKey } from '../gen/i18n';
import { h } from '../minigames/dom';

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

/**
 * HUD label after a finished quick 180 (specs/drive.md v3 "HUD"): "Otočka!" for `uturn.toast_s`;
 * v5: "Donut!" for `donut.toast_s` after the first full lap of a donut. Counts finished turns and
 * donuts of the current car, so several fixed steps per frame never lose one.
 */
export class UturnHud {
  private readonly toast = h('div.pill', { id: 'uturn-toast', hidden: true });
  private timer = 0;
  private car: Car | null = null;
  private turns = 0;
  /** The donut (count) whose first lap was already shown. */
  private donut = 0;

  constructor(
    readonly drive: DriveWorld,
    t: T,
    hud: HTMLElement,
    readonly toastS: number,
    readonly donutToastS = toastS,
  ) {
    this.t = t;
    this.toast.textContent = t('uturnDone');
    hud.append(this.toast);
  }

  private readonly t: T;

  private show(key: MessageKey, s: number): void {
    this.toast.textContent = this.t(key);
    this.timer = s;
    this.toast.hidden = false;
  }

  /** Per frame after drive.update, with the real time since the last call. */
  update(dt: number): void {
    const c = this.drive.car;
    if (c !== this.car) {
      this.car = c;
      this.turns = c.uturn.turns;
      this.donut = c.uturn.donuts;
    }
    if (c.uturn.turns !== this.turns) {
      this.turns = c.uturn.turns;
      this.show('uturnDone', this.toastS);
    }
    if (c.uturn.lap >= 1 && c.uturn.donuts !== this.donut) {
      this.donut = c.uturn.donuts;
      this.show('donutDone', this.donutToastS);
    }
    if (this.timer > 0 && (this.timer -= dt) <= 0) this.toast.hidden = true;
  }
}
