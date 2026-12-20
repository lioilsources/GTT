import type { MessageKey } from '../gen/i18n';
import type { Tuning } from '../gen/tuning';
import { h } from '../minigames/dom';
import type { CameraMode } from '../render/chase';
import type { ControlInput } from '../drive/controls';
import { ActiveDevice, padInput, padPart, type Device, type InputPart } from './compose';
import { visibleCtx } from './ctx';
import type { LookState } from './look';
import { gamepadConfig, GamepadRules, gamepadStep, type GamepadConfig, type GamepadMode, type GamepadState } from './rules';
import { buttonFor, buttonKey, controlRows, readGamepadPrefs, writeGamepadPrefs, type GamepadPrefs } from './settings';
import type { PadNav } from './focus';
import { GamepadSource, idlePad, type RawPad } from './source';
import { ThrottleHint } from './throttleHint';
import './gamepad.css';

/**
 * Controller in client W (specs/gamepad.md v2 P1/P2, plan 08 phases J2 and J4, plan 09 G2 and G3): reads the pad
 * once per frame, steps the P0 module, hands the drive part and the pedal flag to the input
 * composition, runs the edge actions, drives the stick look, the HUD toggle and the button badges,
 * the connect / disconnect toasts, the throttle hint, the Settings section and the debug row.
 */
type T = (k: MessageKey, a?: Record<string, string | number>) => string;

/** Edge actions of the drive mode plus the held horn (on its press) and overlay `close`. */
export type PadHandlers = Partial<Record<string, () => void>>;

export interface GamepadEnv {
  tuning: Tuning;
  t: T;
  /** False for ?bench, ?demo and the autopilot: the controller is ignored (no source at all). */
  enabled: boolean;
  /** Stick look state (the camera rig's). */
  look: LookState;
  cameraMode: () => CameraMode;
  toast: (text: string) => void;
  /** Action handlers by module action name (`hop`, `ctx1`, …, `horn`, `close`). */
  handlers: PadHandlers;
  /** The pad went away for longer than the grace in [mode] (drive: open the phone). */
  onDisconnect: (mode: GamepadMode) => void;
  /** The active device at start (touch on touch screens, keyboard with a fine pointer). */
  initialDevice: Device;
  /** Source override (tests); default the browser's navigator.getGamepads. */
  source?: GamepadSource | null;
  /**
   * Overlay focus and actions (specs/gamepad.md v2 "Překryvy ovladačem"): in overlay mode the
   * module's overlay actions and the right stick go here first; unhandled ones to [handlers].
   */
  nav?: PadNav | null;
}

export interface GamepadFeature {
  readonly state: GamepadState;
  /** The drive part of this frame's step (zero outside `drive` and without a pad). */
  readonly part: InputPart;
  /**
   * v2 (specs/gamepad.md "Plyn"): the controller throttle drives the car — the active device is the
   * controller while driving. False when disabled (?bench, ?demo, autopilot).
   */
  readonly pedal: boolean;
  readonly active: ActiveDevice;
  readonly prefs: GamepadPrefs;
  /** The HUD is hidden by the controller's `hud` action (not saved). */
  readonly hudHidden: boolean;
  /** The raw frame last read (zeros without a pad). */
  readonly raw: RawPad;
  readonly connected: boolean;
  /** Once per frame of the game loop before the drive step; [dt] real seconds. */
  frame(dt: number, mode: GamepadMode): void;
  /**
   * After the drive step: the throttle hint (specs/gamepad.md v2 "Nápověda plynu"). [stepDt] game
   * seconds (0 while paused), [speed] the car speed (m/s), [input] the composed drive input.
   */
  afterDrive(stepDt: number, speed: number, input: Pick<ControlInput, 'throttle' | 'brake' | 'boost'>): void;
  setHudHidden(hidden: boolean): void;
  /** The Settings app section (specs/phone.md v9 "Ovladač"). */
  settings(): HTMLElement;
  /** Text of the debug row "Ovladač" (specs/gamepad.md "Ladění"). */
  debugLines(): string;
}

const ZERO: InputPart = { steer: 0, brake: 0, throttle: 0, boost: false, handbrake: false };

/**
 * Drive actions whose HUD button gets the controller letter (specs/gamepad.md v2 "Mapování za
 * jízdy": context 1 and 2 via [visibleCtx], Skok, radio, day / night, phone, Passport; the HUD
 * toggle has no button in W).
 */
export const BADGED: ReadonlyArray<[action: string, id: string]> = [
  ['hop', 'hop'], ['radio_toggle', 'btn-radio'], ['daynight', 'btn-night'], ['phone', 'btn-phone'], ['passport', 'btn-passport'],
];

export function installGamepad(env: GamepadEnv): GamepadFeature {
  const { tuning, t } = env;
  const cfg: GamepadConfig = gamepadConfig(tuning);
  const rules = new GamepadRules();
  let state = rules.init(cfg, 0);
  let part: InputPart = ZERO;
  let raw = idlePad();
  let mode: GamepadMode = 'drive';
  let hudHidden = false;
  let prefs = readGamepadPrefs();
  const active = new ActiveDevice(env.initialDevice);
  const source = env.enabled ? (env.source !== undefined ? env.source : GamepadSource.browser(tuning.gamepad.disconnectGraceS)) : null;
  const hasDom = typeof document !== 'undefined';

  // The pad is invisible to the page until a button press (plans/M12_GAMEPAD.md J0): poll only after
  // a pad was announced, or right away when one is already there.
  let armed = env.source !== undefined;
  // A user gesture unlocks audio; a pad press is none (specs/gamepad.md P2).
  let gesture = false;
  if (hasDom && typeof window !== 'undefined' && source) {
    window.addEventListener('gamepadconnected', () => (armed = true));
    window.addEventListener('gamepaddisconnected', () => (armed = true));
    try {
      armed ||= (navigator.getGamepads?.() ?? []).some((p) => p !== null);
    } catch {
      // No Gamepad API in this context: stay unarmed.
    }
    window.addEventListener('pointerdown', (e) => {
      if (!e.isTrusted) return;
      gesture = true;
      if (e.pointerType === 'touch') active.set('touch');
    }, true);
    window.addEventListener('keydown', (e) => {
      if (!e.isTrusted) return;
      gesture = true;
      active.set('keyboard');
    }, true);
  }
  const audioLocked = (): boolean => {
    if (gesture) return false;
    const ua = typeof navigator !== 'undefined' ? (navigator as unknown as { userActivation?: { hasBeenActive: boolean } }).userActivation : undefined;
    return !(ua?.hasBeenActive ?? false);
  };

  // ---------- HUD classes and badges
  const body = hasDom ? document.body : null;
  const setHudHidden = (hidden: boolean): void => {
    hudHidden = hidden;
    body?.classList.toggle('hud-hidden', hidden);
  };
  const label = (action: string): string | null => {
    const id = buttonFor(tuning, action);
    return id ? t(buttonKey(id)) : null;
  };
  const ctxLabels = [label('ctx1'), label('ctx2')];
  const paintDevice = (d: Device): void => {
    body?.classList.toggle('pad-active', d === 'gamepad');
    body?.classList.toggle('kbd-active', d === 'keyboard');
  };
  active.listeners.push(paintDevice);
  paintDevice(active.device);
  const badges = (): void => {
    if (!hasDom) return;
    for (const [action, id] of BADGED) {
      const el = document.getElementById(id);
      const l = label(action);
      if (el && l && el.dataset['pad'] !== l) el.dataset['pad'] = l;
    }
    const ctx = visibleCtx((id) => document.getElementById(id));
    for (const el of document.querySelectorAll<HTMLElement>('[data-pad-ctx]')) {
      if (!ctx.includes(el)) {
        delete el.dataset['pad'];
        delete el.dataset['padCtx'];
      }
    }
    ctx.slice(0, 2).forEach((el, i) => {
      const l = ctxLabels[i];
      if (!l) return;
      el.dataset['pad'] = l;
      el.dataset['padCtx'] = '';
    });
  };

  // ---------- toasts: one slot on screen, so the controller's own toasts queue (nav.toast_s each)
  const queue: string[] = [];
  let toastLeft = 0;
  const toast = (text: string): void => void queue.push(text);
  const flushToasts = (dt: number): void => {
    toastLeft -= dt;
    if (toastLeft > 0 || queue.length === 0) return;
    env.toast(queue.shift()!);
    toastLeft = tuning.nav.toastS;
  };

  // ---------- hints
  let audioHinted = false, rotateHinted = false;
  const throttleHint = new ThrottleHint(tuning.gamepad.throttleHintS, tuning.drive.stopSpeedMps);
  let tick = 0;
  let wasHorn = false;
  const dispatch = (a: string): void => env.handlers[a]?.();

  const frame = (dt: number, m: GamepadMode): void => {
    if (!source) return;
    mode = m;
    const { pad, event } = armed ? source.poll(dt) : { pad: null, event: null };
    if (event === 'connected') toast(t('gamepadConnected'));
    raw = pad ?? idlePad();
    const dtMs = Math.max(0, Math.round(dt * 1000));
    state = gamepadStep(cfg, state, { by: 'player', op: 'step', dtMs, mode: m, axes: raw.axes, buttons: raw.buttons });
    if (event === 'disconnected') {
      // The zero step above released everything; a fresh init, the HUD back, the phone over the drive.
      state = rules.init(cfg, 0);
      part = ZERO;
      wasHorn = false;
      env.look.snap();
      setHudHidden(false);
      queue.length = 0;
      toastLeft = 0;
      toast(t('gamepadDisconnected'));
      flushToasts(0);
      env.onDisconnect(m);
      if (active.pad) active.set(env.initialDevice);
      return;
    }
    part = m === 'drive' ? padPart(state) : ZERO;
    if (padInput(state)) {
      active.set('gamepad');
      if (!audioHinted && audioLocked()) {
        audioHinted = true;
        toast(t('gamepadAudioHint'));
      }
    }
    if (active.pad && !rotateHinted && typeof window !== 'undefined' && window.innerHeight > window.innerWidth) {
      rotateHinted = true;
      toast(t('gamepadRotateHint'));
    }
    if (state.horn && !wasHorn) dispatch('horn');
    wasHorn = state.horn;
    // Overlays (J4 / G3): focus on open, the right stick scrolls, the overlay actions act on the
    // topmost overlay; Menu falls back to [handlers].close when no overlay took it.
    const overlay = m === 'overlay';
    const trigger = (i: number): number =>
      state.blocked & (1 << i) ? 0 : Math.max(0, raw.buttons[i]! - cfg.trigDeadPm) / (1000 - cfg.trigDeadPm);
    const analog = overlay && active.pad && (env.nav?.analog({
      dt, zoomIn: trigger(7), zoomOut: trigger(6), x: (state.lx + state.rx) / 1000, y: (state.ly + state.ry) / 1000,
    }) ?? false);
    const stickNav = analog && (state.lx !== 0 || state.ly !== 0);
    env.nav?.frame(dt, overlay && !analog ? state.ry : 0, overlay && active.pad);
    for (const a of state.actions) {
      if (stickNav && a.startsWith('nav_')) continue;
      if (overlay && env.nav?.action(a)) continue;
      dispatch(a);
    }
    // Look (specs/camera.md v4): only while driving; an overlay or a minigame straightens it at once.
    if (m === 'drive') env.look.step(dt, state.rx, state.ry, state.lookBack, env.cameraMode(), prefs.invertY, tuning.gamepad.look);
    else env.look.snap();
    flushToasts(dt);
    tick += dt;
    if (tick >= 0.1) {
      tick = 0;
      if (active.pad) badges();
    }
  };

  return {
    get state() {
      return state;
    },
    get part() {
      return part;
    },
    get pedal() {
      return source !== null && mode === 'drive' && active.pad;
    },
    active,
    get prefs() {
      return prefs;
    },
    get hudHidden() {
      return hudHidden;
    },
    get raw() {
      return raw;
    },
    get connected() {
      return source?.connected ?? false;
    },
    frame,
    afterDrive(stepDt, speed, input) {
      const eligible = source !== null && mode === 'drive' && active.pad;
      if (throttleHint.step(stepDt, eligible, speed, input)) toast(t('throttleHintPad'));
    },
    setHudHidden,
    settings() {
      const status = source?.connected ? source.id : t('gamepadNone');
      const box = h('input.sound-on', { type: 'checkbox', 'aria-label': t('gamepadInvertY') });
      box.checked = prefs.invertY;
      box.addEventListener('change', () => {
        prefs = { ...prefs, invertY: box.checked };
        writeGamepadPrefs(prefs);
      });
      const rows = controlRows(tuning).map(([b, a]) => h('tr', {}, h('td.gp-btn', {}, t(b)), h('td', {}, t(a))));
      return h('div.sound-settings.gp-settings', {},
        h('p.sound-title', {}, t('gamepadTitle')),
        h('p.gp-status', {}, status),
        h('div.sound-row', {}, h('label.sound-label', {}, box, h('span', {}, t('gamepadInvertY')))),
        h('p.sound-title.gp-controls-title', {}, t('gamepadControls')),
        h('table.gp-controls', {}, h('tbody', {}, ...rows)));
    },
    debugLines() {
      const s = state;
      const down = raw.buttons.map((v, i) => (v > 0 ? `${i}:${v}` : '')).filter(Boolean).join(' ');
      const flags = [s.boost && 'boost', s.handbrake && 'hand', s.horn && 'horn', s.lookBack && 'back', s.pointer && 'ptr'].filter(Boolean).join(' ');
      return [
        `${t('gamepadTitle')}: ${source?.connected ? source.id : '—'}`,
        `axes ${raw.axes.join(' ')}  btn ${down || '—'}`,
        `mode ${mode}  device ${active.device}`,
        `steer ${s.steer} brake ${s.brake} throttle ${s.throttle} stick ${s.stickY || '—'} ${flags}  look ${s.rx} ${s.ry}  act ${s.actions.join(' ') || '—'}`,
      ].join('\n');
    },
  };
}
