import type { MessageKey } from '../gen/i18n';
import type { TuningDrive } from '../gen/tuning';
import type { HintStore } from './boostHint';
import type { ControlSchemeId } from './controls';

/**
 * The U-turn hint (specs/drive.md v4 "Nápověda otočky"): a toast when the handbrake is held at
 * U-turn speed for `uturn.hint_after_s` without a turn, at most `uturn.hint_max` times per device.
 * Pure logic; `shown` is what the client persists.
 */
export class UturnHint {
  private held = false;
  /** Seconds the current press has been held; null = no count running. */
  private count: number | null = null;

  constructor(readonly t: TuningDrive, public shown: number) {}

  /**
   * One frame of game time (0 while paused). [turned] = the gate spins or a turn is done this drive.
   * 'show' = show the toast, 'used' = the player knows the U-turn.
   */
  step(dt: number, handbrake: boolean, speed: number, turned: boolean): 'show' | 'used' | null {
    const u = this.t.uturn;
    const press = handbrake && !this.held;
    this.held = handbrake;
    if (turned) {
      this.count = null;
      if (this.shown >= u.hintMax) return null;
      this.shown = u.hintMax;
      return 'used';
    }
    if (this.shown >= u.hintMax || dt <= 0) return null;
    if (!handbrake) {
      this.count = null;
      return null;
    }
    if (press) this.count = Math.abs(speed) >= u.minMps ? 0 : null;
    if (this.count === null) return null;
    this.count += dt;
    if (this.count < u.hintAfterS) return null;
    this.count = null;
    this.shown += 1;
    return 'show';
  }
}

/** The hint text for the active scheme; `keyboard` = a device with a fine pointer. */
export function uturnHintKey(scheme: ControlSchemeId, keyboard: boolean): MessageKey {
  if (keyboard) return 'uturnHintKeys';
  return scheme === 'a' ? 'uturnHintA' : scheme === 'b' ? 'uturnHintB' : 'uturnHintC';
}

export const UTURN_HINT_KEY = 'metropole:uturnHint';

/** The persisted count; 0 without storage or with a bad value. */
export function readUturnHint(store: HintStore | null): number {
  try {
    const n = Number.parseInt(store?.getItem(UTURN_HINT_KEY) ?? '', 10);
    return Number.isFinite(n) && n > 0 ? n : 0;
  } catch {
    return 0;
  }
}

export function writeUturnHint(store: HintStore | null, shown: number): void {
  try {
    store?.setItem(UTURN_HINT_KEY, String(shown));
  } catch {
    // Storage blocked: the hint may show again next start.
  }
}
