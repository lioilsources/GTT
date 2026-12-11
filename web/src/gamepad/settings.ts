import type { MessageKey } from '../gen/i18n';
import type { Tuning } from '../gen/tuning';
import { BUTTON_IDS, type ButtonId } from './rules';

/**
 * Device setting of the controller (specs/gamepad.md "Nastavení zařízení", not the game save):
 * localStorage `metro:gamepad` = {rotate, invertY}; unreadable or missing fields = defaults.
 */
export const GAMEPAD_KEY = 'metro:gamepad';

export interface GamepadPrefs {
  /** F only (turn the phone to landscape with a pad); kept so both clients share the shape. */
  rotate: boolean;
  invertY: boolean;
}

export const DEFAULT_PREFS: GamepadPrefs = { rotate: true, invertY: false };

export interface PrefStore {
  getItem(k: string): string | null;
  setItem(k: string, v: string): void;
}

function defaultStore(): PrefStore | null {
  try {
    return typeof localStorage === 'undefined' ? null : localStorage;
  } catch {
    return null;
  }
}

export function readGamepadPrefs(store: PrefStore | null = defaultStore()): GamepadPrefs {
  try {
    const raw = store?.getItem(GAMEPAD_KEY);
    if (!raw) return { ...DEFAULT_PREFS };
    const j = JSON.parse(raw) as Record<string, unknown>;
    return {
      rotate: typeof j['rotate'] === 'boolean' ? j['rotate'] : DEFAULT_PREFS.rotate,
      invertY: typeof j['invertY'] === 'boolean' ? j['invertY'] : DEFAULT_PREFS.invertY,
    };
  } catch {
    return { ...DEFAULT_PREFS };
  }
}

export function writeGamepadPrefs(p: GamepadPrefs, store: PrefStore | null = defaultStore()): void {
  try {
    store?.setItem(GAMEPAD_KEY, JSON.stringify({ rotate: p.rotate, invertY: p.invertY }));
  } catch {
    // Storage blocked (private window): the setting lasts for this page only.
  }
}

/** Label key of a button id (`gamepadBtn_<id>`, plus the stick rows `ls`, `ls_up`, `ls_down`, `rs`). */
export function buttonKey(id: ButtonId | 'ls' | 'ls_up' | 'ls_down' | 'rs'): MessageKey {
  return `gamepadBtn_${id}` as MessageKey;
}

/** Label key of an action (`gamepadAct_<action>`). */
export function actionKey(action: string): MessageKey {
  return `gamepadAct_${action}` as MessageKey;
}

/**
 * Rows of the "controls while driving" table (specs/gamepad.md v2 "Mapování za jízdy"): `map.drive`
 * in index order without `none`, then the left stick (steer, up = `map.stick.up`, down =
 * `map.stick.down`, a `none` direction has no row) and the right stick (look).
 */
export function controlRows(t: Tuning): Array<[MessageKey, MessageKey]> {
  const m = t.gamepad.map.drive.toJson() as Record<ButtonId, string>;
  const rows: Array<[MessageKey, MessageKey]> = [];
  for (const id of BUTTON_IDS) {
    const a = m[id];
    if (a && a !== 'none') rows.push([buttonKey(id), actionKey(a)]);
  }
  rows.push([buttonKey('ls'), actionKey('steer')]);
  const stick = t.gamepad.map.stick;
  if (stick.up !== 'none') rows.push([buttonKey('ls_up'), actionKey(stick.up)]);
  if (stick.down !== 'none') rows.push([buttonKey('ls_down'), actionKey(stick.down)]);
  rows.push([buttonKey('rs'), actionKey('look')]);
  return rows;
}

/** The button that triggers [action] while driving (first in index order), or null. */
export function buttonFor(t: Tuning, action: string): ButtonId | null {
  const m = t.gamepad.map.drive.toJson() as Record<ButtonId, string>;
  return BUTTON_IDS.find((id) => m[id] === action) ?? null;
}
