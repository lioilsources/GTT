import type { Prng } from '../rules/prng';
import type { Tuning } from '../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../minigames/rules';

/**
 * Game controller, specs/gamepad.md v1 (P0, vector module `gamepad`): raw controller state in per
 * mille (axes, buttons in W3C standard order 0..15) to the drive input, the look vector and edge
 * actions. Integers only; one step per frame of the game loop.
 */
export type GamepadMode = 'drive' | 'overlay' | 'minigame';

/** Button ids by W3C standard index (A bottom, B right, X left, Y top); 16 = Home is never read. */
export const BUTTON_IDS = [
  'a', 'b', 'x', 'y', 'l1', 'r1', 'l2', 'r2', 'options', 'menu', 'l3', 'r3', 'up', 'down', 'left', 'right',
] as const;
export type ButtonId = (typeof BUTTON_IDS)[number];

export interface GamepadConfig {
  deadPm: number;
  expoPm: number;
  trigDeadPm: number;
  onPm: number;
  offPm: number;
  navOnPm: number;
  navFirstMs: number;
  navRepeatMs: number;
  map: Record<GamepadMode, string[]>;
}

export interface GamepadState {
  mode: '' | GamepadMode;
  down: number;
  blocked: number;
  navDir: '' | 'up' | 'down' | 'left' | 'right';
  navMs: number;
  steer: number;
  brake: number;
  boost: boolean;
  handbrake: boolean;
  horn: boolean;
  lookBack: boolean;
  pointer: boolean;
  lx: number;
  ly: number;
  rx: number;
  ry: number;
  actions: string[];
}

export type GamepadAction = {
  by: 'player';
  op: 'step';
  dtMs: number;
  mode: GamepadMode;
  axes: number[];
  buttons: number[];
};

/** Held actions and edge actions allowed per mode (spec "Config"). */
export const HELD: Record<GamepadMode, readonly string[]> = {
  drive: ['boost', 'brake', 'handbrake', 'horn', 'look_back'],
  overlay: [],
  minigame: ['pointer'],
};
export const EDGE: Record<GamepadMode, readonly string[]> = {
  drive: ['hop', 'ctx1', 'ctx2', 'view_next', 'view_prev', 'radio_next', 'radio_prev', 'phone', 'hud'],
  overlay: ['confirm', 'back', 'close', 'tab_prev', 'tab_next', 'nav'],
  minigame: ['pause', 'nav'],
};
const MODES: readonly GamepadMode[] = ['drive', 'overlay', 'minigame'];
const NAV_DIRS = ['up', 'down', 'left', 'right'] as const;

/** The P0 config from `gamepad` in content/tuning.yaml. */
export function gamepadConfig(t: Tuning): GamepadConfig {
  const g = t.gamepad;
  const m = g.map.toJson() as Record<GamepadMode, Record<ButtonId, string>>;
  const row = (mode: GamepadMode): string[] => BUTTON_IDS.map((id) => m[mode][id] as string);
  return {
    deadPm: g.stickDeadPm,
    expoPm: g.steerExpoPm,
    trigDeadPm: g.triggerDeadPm,
    onPm: g.boostOnPm,
    offPm: g.boostOffPm,
    navOnPm: g.navOnPm,
    navFirstMs: g.navRepeatFirstMs,
    navRepeatMs: g.navRepeatMs,
    map: { drive: row('drive'), overlay: row('overlay'), minigame: row('minigame') },
  };
}

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);

/** Throws when [c] breaks the spec's "init selže" list. */
export function checkGamepadConfig(c: GamepadConfig): void {
  const bad = (): never => {
    throw new Error('gamepad: bad config');
  };
  for (const k of ['deadPm', 'expoPm', 'trigDeadPm', 'onPm', 'offPm', 'navOnPm', 'navFirstMs', 'navRepeatMs'] as const) {
    if (!isInt(c[k])) bad();
  }
  if (c.deadPm < 0 || c.deadPm >= 1000 || c.expoPm < 0 || c.expoPm > 1000) bad();
  if (c.trigDeadPm < 0 || c.trigDeadPm >= 1000 || c.offPm < 0 || c.offPm > c.onPm || c.onPm >= 1000) bad();
  if (c.navOnPm <= 0 || c.navOnPm > 1000 || c.navFirstMs < 1 || c.navRepeatMs < 1) bad();
  if (!c.map || typeof c.map !== 'object') bad();
  for (const mode of MODES) {
    const row = c.map[mode];
    if (!Array.isArray(row) || row.length !== 16) bad();
    row.forEach((a, i) => {
      if (typeof a !== 'string') bad();
      if (a === 'none') return;
      if (!HELD[mode].includes(a) && !EDGE[mode].includes(a)) bad();
      if (a === 'nav' && i < 12) bad();
    });
  }
}

export function gamepadInit(): GamepadState {
  return {
    mode: '', down: 0, blocked: 0, navDir: '', navMs: 0,
    steer: 0, brake: 0, boost: false, handbrake: false, horn: false, lookBack: false, pointer: false,
    lx: 0, ly: 0, rx: 0, ry: 0, actions: [],
  };
}

/** Largest r with r² ≤ n (n ≥ 0). */
export function isqrt(n: number): number {
  let r = Math.floor(Math.sqrt(n));
  while (r * r > n) r--;
  while ((r + 1) * (r + 1) <= n) r++;
  return r;
}

const trunc = (a: number, b: number): number => Math.trunc(a / b);

/** Radial dead zone of one stick (spec step 3). */
export function deadZone(x: number, y: number, deadPm: number): [number, number] {
  const len = isqrt(x * x + y * y);
  if (len <= deadPm) return [0, 0];
  const l = Math.min(1000, trunc((len - deadPm) * 1000, 1000 - deadPm));
  return [trunc(x * l, len) || 0, trunc(y * l, len) || 0];
}

/** One step (spec "Pravidla step"); returns a new state. */
export function gamepadStep(c: GamepadConfig, prev: GamepadState, a: GamepadAction): GamepadState {
  const s: GamepadState = { ...prev, actions: [] };
  // 1. press with hysteresis
  let down = prev.down;
  for (let i = 0; i < 16; i++) {
    const v = a.buttons[i] as number;
    if (v > c.onPm) down |= 1 << i;
    else if (v < c.offPm) down &= ~(1 << i);
  }
  // 2. safety latch after a mode change
  let blocked = prev.blocked;
  if (a.mode !== prev.mode) blocked |= down;
  blocked &= down;
  const live = down & ~blocked;
  const edge = live & ~prev.down;
  // 3. dead zones
  const [lx, ly] = deadZone(a.axes[0] as number, a.axes[1] as number, c.deadPm);
  const [rx, ry] = deadZone(a.axes[2] as number, a.axes[3] as number, c.deadPm);
  s.lx = lx; s.ly = ly; s.rx = rx; s.ry = ry;
  const map = c.map[a.mode];
  const held = (action: string): boolean => map.some((m, i) => m === action && (live & (1 << i)) !== 0);
  // 4. drive
  s.steer = 0; s.brake = 0; s.boost = false; s.handbrake = false; s.horn = false; s.lookBack = false;
  if (a.mode === 'drive') {
    const ax = Math.abs(lx);
    const st = trunc(ax * (1000 - c.expoPm) * 1000 + c.expoPm * ax * ax, 1_000_000);
    s.steer = lx < 0 ? -st : st;
    let brake = 0;
    map.forEach((m, i) => {
      if (m !== 'brake' || (blocked & (1 << i)) !== 0) return;
      const v = a.buttons[i] as number;
      // Triggers brake gradually from their own dead zone, not from the press threshold.
      const analog = i === 6 || i === 7;
      const b = analog ? (v <= c.trigDeadPm ? 0 : trunc((v - c.trigDeadPm) * 1000, 1000 - c.trigDeadPm)) : (live & (1 << i)) !== 0 ? 1000 : 0;
      brake = Math.max(brake, b);
    });
    s.brake = brake;
    s.boost = held('boost');
    s.handbrake = held('handbrake');
    s.horn = held('horn');
    s.lookBack = held('look_back');
  }
  // 5. pointer
  s.pointer = a.mode === 'minigame' && held('pointer');
  // 6. edge actions
  for (let i = 0; i < 16; i++) {
    const m = map[i] as string;
    if ((edge & (1 << i)) !== 0 && m !== 'nav' && EDGE[a.mode].includes(m)) s.actions.push(m);
  }
  // 7. focus steps
  if (a.mode === 'drive') {
    s.navDir = '';
    s.navMs = 0;
  } else {
    let d: GamepadState['navDir'] = '';
    for (let k = 0; k < 4; k++) {
      const i = 12 + k;
      if (map[i] === 'nav' && (live & (1 << i)) !== 0) {
        d = NAV_DIRS[k] as GamepadState['navDir'];
        break;
      }
    }
    if (d === '') {
      const m = Math.max(Math.abs(lx), Math.abs(ly));
      if (m >= c.navOnPm) d = Math.abs(lx) > Math.abs(ly) ? (lx > 0 ? 'right' : 'left') : ly > 0 ? 'up' : 'down';
    }
    if (d === '') {
      s.navDir = '';
      s.navMs = 0;
    } else if (d !== prev.navDir) {
      s.actions.push(`nav_${d}`);
      s.navDir = d;
      s.navMs = c.navFirstMs;
    } else {
      s.navMs = prev.navMs - a.dtMs;
      if (s.navMs <= 0) {
        s.actions.push(`nav_${d}`);
        s.navMs += c.navRepeatMs;
        if (s.navMs <= 0) s.navMs = c.navRepeatMs;
      }
    }
  }
  // 8.
  s.mode = a.mode;
  s.down = down;
  s.blocked = blocked;
  return s;
}

export class GamepadRules implements Rules<GamepadState, GamepadAction, RulesResult, GamepadConfig> {
  readonly id = 'gamepad';
  readonly specVersion = 1;
  private cfg: GamepadConfig | null = null;

  get config(): GamepadConfig {
    if (!this.cfg) throw new Error('gamepad: init first');
    return this.cfg;
  }

  init(config: GamepadConfig, _seed: number): GamepadState {
    checkGamepadConfig(config);
    this.cfg = config;
    return gamepadInit();
  }

  legalActions(_s: GamepadState): GamepadAction[] {
    return [{ by: 'player', op: 'step', dtMs: 16, mode: 'drive', axes: [0, 0, 0, 0], buttons: new Array<number>(16).fill(0) }];
  }

  apply(state: GamepadState, a: GamepadAction): GamepadState {
    const okAxes = Array.isArray(a.axes) && a.axes.length === 4 && a.axes.every((v) => isInt(v) && v >= -1000 && v <= 1000);
    const okButtons = Array.isArray(a.buttons) && a.buttons.length === 16 && a.buttons.every((v) => isInt(v) && v >= 0 && v <= 1000);
    if (a.by !== 'player' || a.op !== 'step' || !isInt(a.dtMs) || a.dtMs < 0 || !MODES.includes(a.mode) || !okAxes || !okButtons) {
      throw new IllegalAction(this.id, a);
    }
    return gamepadStep(this.config, state, a);
  }

  aiAction(_s: GamepadState, _level: number, _ai: Prng): GamepadAction {
    throw new Error('gamepad: no opponent');
  }

  result(_s: GamepadState): RulesResult | null {
    return null;
  }
}
