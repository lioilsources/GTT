import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { World } from 'planck';
import { parse } from 'yaml';
import { beforeAll, describe, expect, it } from 'vitest';

import { audioAction } from '../src/audio/sound';
import { Car } from '../src/drive/car';
import { ControlInput, fullThrottle } from '../src/drive/controls';
import { DriveWorld } from '../src/drive/driveWorld';
import { BADGED, installGamepad } from '../src/gamepad';
import { ActiveDevice, composeInput, padInput, padPart, type InputPart } from '../src/gamepad/compose';
import { CTX_ORDER, visibleCtx } from '../src/gamepad/ctx';
import { LookState } from '../src/gamepad/look';
import { BUTTON_IDS, checkGamepadConfig, EDGE, gamepadConfig, GamepadRules, gamepadStep, HELD, type GamepadMode, type GamepadState } from '../src/gamepad/rules';
import { buttonFor, controlRows, DEFAULT_PREFS, GAMEPAD_KEY, readGamepadPrefs, writeGamepadPrefs } from '../src/gamepad/settings';
import { GamepadSource, perMille, pickPad, readPad, type PadLike } from '../src/gamepad/source';
import { ThrottleHint } from '../src/gamepad/throttleHint';
import { messages } from '../src/gen/i18n';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { hudCycle, padCycle, padToggle, type RadioPrefs } from '../src/radio/stations';
import { cockpitShift, lookPitch, prevCameraMode, nextCameraMode, CAMERA_MODES } from '../src/render/chase';
import { CameraRig } from '../src/render/worldView';
import { canonical, replayers, type VectorFile } from '../src/rules/vectors';
import { chunkPath, type PackSource } from '../src/world/citypack';
import { prepareChunk, type ChunkData } from '../src/world/chunk';
import { City } from '../src/world/model';

// specs/gamepad.md v2 (P0 module, P1 source, composition and throttle, P2 look, HUD, settings), plans 08 J2 and 09 G2.
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const cfg = gamepadConfig(tuning);

/** A fake W3C pad: axes −1..1 (up negative), buttons by index. */
function fakePad(p: { axes?: number[]; pressed?: Record<number, number>; mapping?: string; id?: string; connected?: boolean } = {}): PadLike {
  const buttons = Array.from({ length: 17 }, (_, i) => {
    const v = p.pressed?.[i] ?? 0;
    return { value: v, pressed: v > 0.5 };
  });
  return { id: p.id ?? 'Backbone One', connected: p.connected ?? true, mapping: p.mapping ?? 'standard', axes: p.axes ?? [0, 0, 0, 0], buttons };
}

describe('P0 vectors (vectors/gamepad.json)', () => {
  const v = JSON.parse(readFileSync(join(root, 'vectors', 'gamepad.json'), 'utf8')) as VectorFile;
  it('module and spec version', () => {
    expect(v.module).toBe('gamepad');
    expect(v.specVersion).toBe(new GamepadRules().specVersion);
  });
  for (const c of v.cases) {
    it(c.name, () => {
      const states = replayers['gamepad']!(c);
      c.steps.forEach((s, i) => expect(canonical(states[i]), `step ${i}`).toBe(canonical(s.state)));
    });
  }
});

describe('config from tuning', () => {
  it('16 buttons per mode, only actions of that mode, nav on the d-pad only', () => {
    expect(() => checkGamepadConfig(cfg)).not.toThrow();
    for (const mode of ['drive', 'overlay', 'minigame'] as GamepadMode[]) {
      const row = cfg.map[mode];
      expect(row).toHaveLength(16);
      row.forEach((a, i) => {
        if (a === 'none') return;
        expect([...HELD[mode], ...EDGE[mode]]).toContain(a);
        if (a === 'nav') expect(i).toBeGreaterThanOrEqual(12);
      });
    }
    // Plan 09 ch. 3 (spec v2 "Mapování za jízdy").
    expect(cfg.map.drive.slice(0, 10)).toEqual(['ctx1', 'hop', 'radio_toggle', 'hud', 'daynight', 'ctx2', 'brake', 'throttle', 'passport', 'phone']);
    expect(cfg.map.drive.slice(10)).toEqual(['horn', 'look_back', 'view_next', 'view_prev', 'radio_prev', 'radio_next']);
    expect(cfg.stick).toEqual({ up: 'boost', down: 'handbrake' });
    expect(cfg.map.overlay[9]).toBe('close');
  });
  it('controls table: map.drive in index order without none, then the left and the right stick; all in i18n', () => {
    const rows = controlRows(tuning);
    const drive = tuning.gamepad.map.drive.toJson() as Record<string, string>;
    const buttons = BUTTON_IDS.filter((id) => drive[id] !== 'none');
    expect(rows.slice(0, buttons.length)).toEqual(buttons.map((id) => [`gamepadBtn_${id}`, `gamepadAct_${drive[id]}`]));
    expect(rows[0]).toEqual(['gamepadBtn_a', 'gamepadAct_ctx1']);
    expect(rows.slice(buttons.length)).toEqual([
      ['gamepadBtn_ls', 'gamepadAct_steer'],
      ['gamepadBtn_ls_up', 'gamepadAct_boost'],
      ['gamepadBtn_ls_down', 'gamepadAct_handbrake'],
      ['gamepadBtn_rs', 'gamepadAct_look'],
    ]);
    for (const [b, a] of rows) {
      for (const lang of ['cs', 'en'] as const) {
        expect(messages[lang][b], b).toBeTruthy();
        expect(messages[lang][a], a).toBeTruthy();
      }
    }
    // A stick direction set to none has no row.
    const noStick = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8').replace('stick: {up: boost, down: handbrake}', 'stick: {up: none, down: handbrake}')));
    expect(controlRows(noStick).map(([b]) => b)).not.toContain('gamepadBtn_ls_up');
  });
  it('HUD badges: context 1 and 2, Skok, radio, day / night, phone and Passport have a button', () => {
    expect(BADGED.map(([a]) => a)).toEqual(['hop', 'radio_toggle', 'daynight', 'phone', 'passport']);
    for (const a of [...BADGED.map(([x]) => x), 'ctx1', 'ctx2', 'hud']) expect(buttonFor(tuning, a), a).not.toBeNull();
    expect(buttonFor(tuning, 'ctx1')).toBe('a');
    expect(buttonFor(tuning, 'ctx2')).toBe('r1');
    expect(buttonFor(tuning, 'hop')).toBe('b');
    expect(buttonFor(tuning, 'hud')).toBe('y');
  });
});

describe('source (fake getGamepads)', () => {
  it('per mille: rounded, clamped, no −0', () => {
    expect(perMille(0.1234)).toBe(123);
    expect(perMille(1.7)).toBe(1000);
    expect(perMille(-1.7)).toBe(-1000);
    expect(Object.is(perMille(-0.0001), 0)).toBe(true);
    expect(perMille(-0.5, 0)).toBe(0);
    expect(perMille(Number.NaN)).toBe(0);
  });
  it('inverts the Y axes (W3C up is negative) and reads buttons 0..15 only', () => {
    const r = readPad(fakePad({ axes: [0.5, -1, -0.25, 0.4], pressed: { 0: 1, 7: 0.42, 16: 1 } }));
    expect(r.axes).toEqual([500, 1000, -250, -400]);
    expect(r.buttons).toHaveLength(16);
    expect(r.buttons[0]).toBe(1000);
    expect(r.buttons[7]).toBe(420);
  });
  it('a digital button pressed with value 0 counts as 1000', () => {
    const p = fakePad();
    const buttons = p.buttons.map((b, i) => (i === 1 ? { value: 0, pressed: true } : b));
    expect(readPad({ ...p, buttons }).buttons[1]).toBe(1000);
  });
  it('first connected standard pad; non-standard and disconnected are ignored', () => {
    const odd = fakePad({ mapping: '', id: 'odd' });
    const off = fakePad({ connected: false, id: 'off' });
    const std = fakePad({ id: 'std' });
    const two = fakePad({ id: 'two' });
    expect(pickPad([null, odd, off, std, two])?.id).toBe('std');
    expect(pickPad([odd])).toBeNull();
    expect(pickPad(null)).toBeNull();
  });
  it('connected once; a short drop-out is ignored; a longer one disconnects', () => {
    let pads: (PadLike | null)[] = [];
    const s = new GamepadSource(() => pads, tuning.gamepad.disconnectGraceS);
    expect(s.poll(0.016)).toEqual({ pad: null, event: null });
    pads = [fakePad()];
    expect(s.poll(0.016).event).toBe('connected');
    expect(s.poll(0.016).event).toBeNull();
    // Drop-out shorter than the grace: zeros, no event, back without a new "connected".
    pads = [];
    const half = tuning.gamepad.disconnectGraceS / 2;
    expect(s.poll(half)).toEqual({ pad: null, event: null });
    pads = [fakePad()];
    expect(s.poll(0.016).event).toBeNull();
    // Gone mid-frame for longer than the grace.
    pads = [null];
    expect(s.poll(half).event).toBeNull();
    expect(s.poll(half + 0.01).event).toBe('disconnected');
    expect(s.connected).toBe(false);
    expect(s.poll(1).event).toBeNull();
  });
});

describe('input composition (specs/controls.md v5)', () => {
  const part = (p: Partial<InputPart>): InputPart => ({ steer: 0, brake: 0, throttle: 0, boost: false, handbrake: false, ...p });
  it('steer = largest magnitude, ties in order touch, keyboard, controller; brake max; OR', () => {
    const out = new ControlInput();
    composeInput(out, [part({ steer: 0.3, brake: 0.2 }), part({ steer: -1 }), part({ steer: 0.5, brake: 0.7, boost: true })]);
    expect(out.steer).toBe(-1);
    expect(out.brake).toBe(0.7);
    expect(out.boost).toBe(true);
    expect(out.handbrake).toBe(false);
    composeInput(out, [part({ steer: 1 }), part({ steer: -1, handbrake: true }), part({ steer: -1 })]);
    expect(out.steer).toBe(1);
    expect(out.handbrake).toBe(true);
    composeInput(out, [part({}), part({}), part({ steer: -0.25 })]);
    expect(out.steer).toBe(-0.25);
  });
  it('v2: the throttle only with the pedal (controller active), otherwise 0 and the auto cruise', () => {
    const out = new ControlInput();
    composeInput(out, [part({}), part({}), part({ throttle: 0.6 })], true);
    expect(out.pedal).toBe(true);
    expect(out.throttle).toBe(0.6);
    composeInput(out, [part({}), part({}), part({ throttle: 0.6 })]);
    expect(out.pedal).toBe(false);
    expect(out.throttle).toBe(0);
  });
  it('module per mille → ControlInput units; active device follows input', () => {
    const rules = new GamepadRules();
    let s: GamepadState = rules.init(cfg, 0);
    const buttons = new Array<number>(16).fill(0);
    s = gamepadStep(cfg, s, { by: 'player', op: 'step', dtMs: 16, mode: 'drive', axes: [0, 0, 0, 0], buttons: [...buttons] });
    buttons[6] = 1000; // L2 full: brake 1
    s = gamepadStep(cfg, s, { by: 'player', op: 'step', dtMs: 16, mode: 'drive', axes: [1000, 0, 0, 0], buttons });
    const p = padPart(s);
    expect(p.steer).toBe(1);
    expect(p.brake).toBe(1);
    expect(padInput(s)).toBe(true);
    const d = new ActiveDevice('touch');
    const seen: string[] = [];
    d.listeners.push((x) => seen.push(x));
    d.set('gamepad');
    d.set('gamepad');
    d.set('keyboard');
    expect(seen).toEqual(['gamepad', 'keyboard']);
  });
});

describe('context buttons (specs/gamepad.md "Akce jízdy")', () => {
  it('order Zvednout > Foťák > Bar > Hrát > Přesednout > Metro > Na silnici, visible only', () => {
    expect(CTX_ORDER[0]).toBe('booth-answer');
    expect(CTX_ORDER[CTX_ORDER.length - 1]).toBe('flow-road');
    const els = new Map(CTX_ORDER.map((id) => [id, { id, hidden: true as boolean | string, isConnected: true }]));
    const by = (id: string): { id: string; hidden: boolean | string; isConnected: boolean } | null => els.get(id as never) ?? null;
    expect(visibleCtx(by)).toEqual([]);
    els.get('car-action')!.hidden = false;
    els.get('photo-open')!.hidden = false;
    els.get('flow-road')!.hidden = 'until-found';
    expect(visibleCtx(by).map((e) => e.id)).toEqual(['photo-open', 'car-action']);
    els.get('photo-open')!.isConnected = false;
    expect(visibleCtx(by).map((e) => e.id)).toEqual(['car-action']);
  });
});

describe('camera: previous view and stick look (specs/camera.md v4)', () => {
  const L = tuning.gamepad.look;
  it('previous view is the cycle backwards', () => {
    for (const m of CAMERA_MODES) expect(nextCameraMode(prevCameraMode(m))).toBe(m);
    expect(prevCameraMode('topdown')).toBe('cockpit');
  });
  it('follows the stick at follow_rate and returns at return_rate', () => {
    const l = new LookState();
    l.step(0.1, 1000, 0, false, 'chase', false, L);
    const max = (L.yawMaxDeg.chase * Math.PI) / 180;
    expect(l.yaw).toBeCloseTo(max * (1 - Math.exp(-0.1 * L.followRate)), 6);
    for (let i = 0; i < 300; i++) l.step(1 / 60, 1000, 0, false, 'chase', false, L);
    expect(l.yaw).toBeCloseTo(max, 3);
    const y0 = l.yaw;
    l.step(0.1, 0, 0, false, 'chase', false, L);
    expect(l.yaw).toBeCloseTo(y0 * Math.exp(-0.1 * L.returnRate), 6);
    for (let i = 0; i < 600; i++) l.step(1 / 60, 0, 0, false, 'chase', false, L);
    expect(l.zero).toBe(true);
  });
  it('look back is 180° in 3D, the view behind the car from above; invertY flips y', () => {
    const l = new LookState();
    for (let i = 0; i < 300; i++) l.step(1 / 60, 500, 0, true, 'cockpit', false, L);
    expect(Math.abs(l.yaw)).toBeCloseTo(Math.PI, 3);
    l.snap();
    for (let i = 0; i < 300; i++) l.step(1 / 60, 1000, 1000, true, 'topdown', false, L);
    expect(l.x).toBeCloseTo(1, 3);
    expect(l.y).toBeCloseTo(-1, 3);
    l.snap();
    for (let i = 0; i < 300; i++) l.step(1 / 60, 0, 1000, false, 'chase', true, L);
    expect(l.y).toBeCloseTo(-1, 3);
  });
  it('snaps to zero on a teleport (rig.snap)', () => {
    const rig = new CameraRig();
    rig.look.step(0.5, 1000, 1000, false, 'topdown', false, L);
    expect(rig.look.zero).toBe(false);
    rig.snap(0, 0, 0, tuning);
    expect(rig.look.zero).toBe(true);
  });
  it('top-down pan: the view moves pan_frac view widths right and forward; labels follow', () => {
    const rig = new CameraRig();
    rig.snap(0, 0, Math.PI / 2, tuning); // north up
    const W = 400, H = 800;
    const before = rig.toScreen(0, 0, W, H, tuning, 0);
    rig.look.x = 1;
    rig.look.y = 0;
    const vw = rig.viewWidth;
    expect(rig.panOffset(tuning).x).toBeCloseTo(L.panFrac * vw, 6);
    expect(rig.panOffset(tuning).y).toBeCloseTo(0, 6);
    // The car moves left on screen by pan_frac of the width.
    const after = rig.toScreen(0, 0, W, H, tuning, 0);
    expect(before.x - after.x).toBeCloseTo(L.panFrac * W, 3);
    rig.look.x = 0;
    rig.look.y = 1;
    expect(rig.panOffset(tuning).y).toBeCloseTo(L.panFrac * vw, 6);
    expect(rig.toScreen(0, 0, W, H, tuning, 0).y - before.y).toBeCloseTo(L.panFrac * W, 3);
    // No pan in the 3D views.
    rig.project = () => ({ x: 0, y: 0 });
    expect(rig.panOffset(tuning)).toEqual({ x: 0, y: 0 });
  });
  it('chase pitch raises the target, cockpit horizon shift moves the horizon down', () => {
    const p = { eye: { x: 0, y: 0, z: 10 }, target: { x: 20, y: 0, z: 0 } };
    expect(lookPitch(p, 0)).toBe(p);
    const up = lookPitch(p, L.pitchMaxDeg);
    const base = Math.atan2(-10, 20);
    expect(Math.atan2(up.target.z - 10, 20)).toBeCloseTo(base + (L.pitchMaxDeg * Math.PI) / 180, 6);
    expect(up.eye).toEqual(p.eye);
    const c = tuning.camera.cockpit;
    expect(cockpitShift(c, L.horizonShift) - cockpitShift(c)).toBeCloseTo(-2 * L.horizonShift, 9);
  });
});

describe('radio on the controller (specs/radio.md "UI", gamepad v2)', () => {
  const ids = ['a', 'b', 'c'];
  const p = (on: boolean, station: string): RadioPrefs => ({ on, station, volume: 1 });
  it('d-pad without the off position: off → last station, then wraps around both ways', () => {
    expect(padCycle(p(false, 'b'), ids, 1)).toEqual(p(true, 'b'));
    expect(padCycle(p(false, 'b'), ids, -1)).toEqual(p(true, 'b'));
    expect(padCycle(p(true, 'b'), ids, 1)).toEqual(p(true, 'c'));
    expect(padCycle(p(true, 'c'), ids, 1)).toEqual(p(true, 'a'));
    expect(padCycle(p(true, 'a'), ids, -1)).toEqual(p(true, 'c'));
    expect(padCycle(p(true, 'b'), ids, -1)).toEqual(p(true, 'a'));
    // Never off, whatever the number of presses.
    let q = p(true, 'a');
    for (let i = 0; i < 7; i++) {
      q = padCycle(q, ids, i % 2 ? -1 : 1);
      expect(q.on).toBe(true);
    }
    // An unknown saved station turns on the first one.
    expect(padCycle(p(false, 'zz'), ids, 1)).toEqual(p(true, 'a'));
  });
  it('X toggles: on with the last station, off keeps it; the HUD tap still has the off position', () => {
    expect(padToggle(p(false, 'c'))).toEqual(p(true, 'c'));
    expect(padToggle(p(true, 'c'))).toEqual(p(false, 'c'));
    expect(hudCycle(p(true, 'c'), ids)).toEqual(p(false, 'a'));
  });
});

describe('device setting metro:gamepad', () => {
  it('defaults rotate on, invertY off; bad data = defaults; round trip', () => {
    const data = new Map<string, string>();
    const s = { getItem: (k: string) => data.get(k) ?? null, setItem: (k: string, v: string) => void data.set(k, v) };
    expect(readGamepadPrefs(s)).toEqual(DEFAULT_PREFS);
    expect(DEFAULT_PREFS).toEqual({ rotate: true, invertY: false });
    data.set(GAMEPAD_KEY, '{bad');
    expect(readGamepadPrefs(s)).toEqual(DEFAULT_PREFS);
    data.set(GAMEPAD_KEY, JSON.stringify({ invertY: 'yes', rotate: false }));
    expect(readGamepadPrefs(s)).toEqual({ rotate: false, invertY: false });
    writeGamepadPrefs({ rotate: true, invertY: true }, s);
    expect(readGamepadPrefs(s)).toEqual({ rotate: true, invertY: true });
    const throwing = { getItem: () => { throw new Error('blocked'); }, setItem: () => { throw new Error('blocked'); } };
    expect(readGamepadPrefs(throwing)).toEqual(DEFAULT_PREFS);
    expect(() => writeGamepadPrefs(DEFAULT_PREFS, throwing)).not.toThrow();
  });
});

/** A controller feature over a fake source, without the DOM. */
function rig(enabled = true) {
  let pads: (PadLike | null)[] = [];
  const toasts: string[] = [];
  const calls: string[] = [];
  const disconnects: GamepadMode[] = [];
  const look = new LookState();
  const handlers = Object.fromEntries(['hop', 'ctx1', 'ctx2', 'view_next', 'view_prev', 'radio_next', 'radio_prev', 'radio_toggle', 'daynight',
    'passport', 'phone', 'hud', 'horn', 'close']
    .map((a) => [a, () => void calls.push(a)]));
  const f = installGamepad({
    tuning, t: (k) => k, enabled, look, cameraMode: () => 'chase', toast: (x) => toasts.push(x), handlers,
    onDisconnect: (m) => disconnects.push(m), initialDevice: 'touch',
    source: new GamepadSource(() => pads, tuning.gamepad.disconnectGraceS),
  });
  return { f, toasts, calls, disconnects, look, set: (p: PadLike | null) => (pads = p ? [p] : []) };
}

describe('controller feature (P1, P2)', () => {
  it('connect toast, edge actions, the held horn on its press, the drive part; overlay zeroes it', () => {
    const r = rig();
    r.set(fakePad({ axes: [1, 0, 0, 0], pressed: { 1: 1, 7: 1 } }));
    r.f.frame(1 / 60, 'drive');
    expect(r.toasts[0]).toBe('gamepadConnected');
    // Connected while holding B: the first step blocks held buttons (safety latch), so no hop yet.
    expect(r.calls).toEqual([]);
    expect(r.f.part.steer).toBe(1);
    expect(r.f.active.device).toBe('gamepad');
    expect(r.f.pedal).toBe(true);
    r.set(fakePad({ axes: [1, 0, 0, 0] }));
    r.f.frame(1 / 60, 'drive');
    // B = hop, L3 = horn, R2 = throttle (spec v2 "Mapování za jízdy").
    r.set(fakePad({ pressed: { 1: 1, 10: 1, 7: 1 } }));
    r.f.frame(1 / 60, 'drive');
    expect(r.calls).toEqual(['horn', 'hop']);
    expect(r.f.part.throttle).toBe(1);
    expect(r.f.part.boost).toBe(false);
    r.f.frame(1 / 60, 'drive');
    expect(r.calls).toEqual(['horn', 'hop']);
    r.f.frame(1 / 60, 'overlay');
    expect(r.f.part).toEqual({ steer: 0, brake: 0, throttle: 0, boost: false, handbrake: false });
    expect(r.f.pedal).toBe(false);
    // Menu in the overlay closes it.
    r.set(fakePad());
    r.f.frame(1 / 60, 'overlay');
    r.set(fakePad({ pressed: { 9: 1 } }));
    r.f.frame(1 / 60, 'overlay');
    expect(r.calls).toContain('close');
  });
  it('v2 buttons: A ctx1, R1 ctx2, X radio, Y HUD, L1 day / night, ⋯ Passport, d-pad views and stations', () => {
    const r = rig();
    r.set(fakePad());
    r.f.frame(1 / 60, 'drive');
    for (const [i, a] of [[0, 'ctx1'], [5, 'ctx2'], [2, 'radio_toggle'], [3, 'hud'], [4, 'daynight'], [8, 'passport'], [9, 'phone'],
      [12, 'view_next'], [13, 'view_prev'], [14, 'radio_prev'], [15, 'radio_next']] as const) {
      r.calls.length = 0;
      r.set(fakePad({ pressed: { [i]: 1 } }));
      r.f.frame(1 / 60, 'drive');
      r.set(fakePad());
      r.f.frame(1 / 60, 'drive');
      expect(r.calls, a).toEqual([a]);
    }
  });
  it('left stick up = boost (full throttle), down = handbrake', () => {
    const r = rig();
    r.set(fakePad());
    r.f.frame(1 / 60, 'drive');
    r.set(fakePad({ axes: [0, -1, 0, 0] }));
    r.f.frame(1 / 60, 'drive');
    expect(r.f.part.boost).toBe(true);
    expect(r.f.part.throttle).toBe(1);
    r.set(fakePad({ axes: [0, 1, 0, 0] }));
    r.f.frame(1 / 60, 'drive');
    expect(r.f.part.boost).toBe(false);
    expect(r.f.part.handbrake).toBe(true);
  });
  it('throttle hint: standing without throttle for throttle_hint_s, once until the car moved', () => {
    const r = rig();
    r.set(fakePad({ pressed: { 11: 1 } })); // R3 = look back: the controller becomes active
    r.f.frame(1 / 60, 'drive');
    r.set(fakePad());
    const idle = { throttle: 0, brake: 0, boost: false };
    const wait = (s: number, speed = 0, input = idle): void => {
      for (let t = 0; t < s; t += 0.1) {
        r.f.frame(0.1, 'drive');
        r.f.afterDrive(0.1, speed, input);
      }
    };
    wait(tuning.gamepad.throttleHintS - 0.5);
    expect(r.toasts).not.toContain('throttleHintPad');
    wait(1 + tuning.nav.toastS * 3);
    expect(r.toasts.filter((x) => x === 'throttleHintPad')).toHaveLength(1);
    // Still standing: no second one.
    wait(tuning.gamepad.throttleHintS * 3);
    expect(r.toasts.filter((x) => x === 'throttleHintPad')).toHaveLength(1);
    // The car moved: the next stop may show it again.
    wait(0.2, tuning.drive.stopSpeedMps * 4);
    wait(tuning.gamepad.throttleHintS + tuning.nav.toastS * 2);
    expect(r.toasts.filter((x) => x === 'throttleHintPad')).toHaveLength(2);
    // Touch active, or brake held: no hint.
    const h = new ThrottleHint(tuning.gamepad.throttleHintS, tuning.drive.stopSpeedMps);
    for (let i = 0; i < 100; i++) expect(h.step(0.1, false, 0, idle)).toBe(false);
    for (let i = 0; i < 100; i++) expect(h.step(0.1, true, 0, { ...idle, brake: 0.5 })).toBe(false);
    for (let i = 0; i < 100; i++) expect(h.step(0, true, 0, idle)).toBe(false);
  });
  it('audio and rotate hints once; disconnect after the grace pauses the drive and shows the HUD', () => {
    const r = rig();
    r.set(fakePad({ pressed: { 0: 1 } }));
    r.f.frame(1 / 60, 'drive');
    // The hint waits for the connect toast (one toast slot, nav.toast_s each).
    expect(r.toasts).toEqual(['gamepadConnected']);
    for (let i = 0; i < 4; i++) r.f.frame(tuning.nav.toastS / 3, 'drive');
    expect(r.toasts.filter((x) => x === 'gamepadAudioHint')).toHaveLength(1);
    r.f.setHudHidden(true);
    expect(r.f.hudHidden).toBe(true);
    r.set(null);
    r.f.frame(tuning.gamepad.disconnectGraceS / 2, 'drive');
    expect(r.disconnects).toEqual([]);
    r.f.frame(tuning.gamepad.disconnectGraceS, 'drive');
    expect(r.disconnects).toEqual(['drive']);
    expect(r.toasts).toContain('gamepadDisconnected');
    expect(r.f.hudHidden).toBe(false);
    expect(r.f.state.down).toBe(0);
    expect(r.f.part.boost).toBe(false);
    expect(r.f.active.device).toBe('touch');
  });
  it('look follows the right stick while driving and snaps when an overlay opens', () => {
    const r = rig();
    r.set(fakePad({ axes: [0, 0, 1, 0] }));
    for (let i = 0; i < 30; i++) r.f.frame(1 / 60, 'drive');
    expect(r.look.yaw).toBeGreaterThan(0.5);
    r.f.frame(1 / 60, 'overlay');
    expect(r.look.zero).toBe(true);
  });
  it('?bench / ?demo / autopilot: no source, nothing happens', () => {
    const r = rig(false);
    r.set(fakePad({ axes: [1, 0, 0, 0], pressed: { 5: 1 } }));
    r.f.frame(1 / 60, 'drive');
    r.f.frame(1 / 60, 'drive');
    expect(r.toasts).toEqual([]);
    expect(r.f.part.steer).toBe(0);
    expect(r.f.connected).toBe(false);
  });
});

/**
 * Headless drive on an empty world with a fake controller (specs/gamepad.md v2 "Testy", plan 09 G2):
 * one controller frame, one composition and one fixed drive step per frame, like the game loop.
 */
describe('headless drive with a fake controller: throttle on R2 (specs/drive.md v8)', () => {
  const T = tuning.drive, dt = 1 / T.stepHz;
  const spec = JSON.parse(readFileSync(join(root, 'content', 'cars', 'm0_coupe.json'), 'utf8')) as CarSpec;
  const cruise = tuning.speedMps.cruise;
  function world(v = 0) {
    const w = new World({ x: 0, y: 0 });
    const car = new Car(w, spec, T, 0, 0, 0, tuning.carScale);
    car.body.setLinearVelocity({ x: v, y: 0 });
    const r = rig();
    const input = new ControlInput(), touch = new ControlInput(), keys = new ControlInput();
    const speed = (): number => {
      const u = car.body.getLinearVelocity();
      return u.x * Math.cos(car.heading) + u.y * Math.sin(car.heading);
    };
    const step = (p: PadLike | null): void => {
      if (p !== undefined) r.set(p);
      r.f.frame(dt, 'drive');
      input.reset();
      composeInput(input, [touch, keys, r.f.part], r.f.pedal);
      car.drive(input, dt, cruise, tuning.speedMps.topDefault);
      w.step(dt, T.velocityIterations, T.positionIterations);
    };
    const run = (s: number, p: PadLike | null): void => {
      for (let i = 0; i < Math.round(s * T.stepHz); i++) step(p);
    };
    /** The engine sound action of this step (specs/audio.md, as installEngineAudio builds it). */
    const sound = () => audioAction({
      forwardSpeed: car.forwardSpeed, accel: car.accel, power: car.spec.power * car.powerScale, fullThrottle: fullThrottle(input, T),
      rearSlip: car.rearSlip, braking: car.braking, surface: 'asphalt',
    });
    return { car, r, input, speed, step, run, sound };
  }
  /** The controller is connected and active (R3 = look back tapped), nothing else held. */
  const active = (d: ReturnType<typeof world>): void => {
    d.step(fakePad());
    d.step(fakePad({ pressed: { 11: 1 } }));
    d.step(fakePad());
    expect(d.r.f.active.device).toBe('gamepad');
  };

  it('without R2 the car stays still; the engine idles (throttlePm 0)', () => {
    const d = world();
    active(d);
    d.run(4, fakePad());
    expect(d.input.pedal).toBe(true);
    expect(Math.abs(d.speed())).toBeLessThan(T.stopSpeedMps);
    expect(d.sound().throttlePm).toBe(0);
  });
  it('with R2 it drives about cruise; off the throttle it coasts and the engine drops to idle', () => {
    const d = world();
    active(d);
    d.run(10, fakePad({ pressed: { 7: 1 } }));
    expect(d.input.throttle).toBe(1);
    expect(d.speed()).toBeGreaterThan(cruise * 0.9);
    expect(d.speed()).toBeLessThan(cruise + T.overspeedMps + 0.5);
    expect(d.sound().throttlePm).toBe(1000);
    // Half the trigger: half the cruise.
    d.run(10, fakePad({ pressed: { 7: 0.5 } }));
    const dead = tuning.gamepad.triggerDeadPm;
    const half = cruise * ((500 - dead) / (1000 - dead));
    expect(d.speed()).toBeLessThan(half + T.overspeedMps + 0.5);
    expect(d.speed()).toBeGreaterThan(half * 0.8);
    // Released: the car coasts, the engine sound gets no throttle.
    const v0 = d.speed();
    d.run(1, fakePad());
    expect(d.speed()).toBeLessThan(v0);
    expect(d.sound().throttlePm).toBe(0);
    // Engine braking stops at brake_min_mps, then only the drag slows it (specs/drive.md v8).
    d.run(20, fakePad());
    expect(Math.abs(d.speed())).toBeLessThanOrEqual(T.brakeMinMps);
    expect(d.sound().throttlePm).toBe(0);
  });
  it('with touch or keyboard (no pedal) it drives by itself to cruise as before', () => {
    const d = world();
    d.step(fakePad());
    expect(d.r.f.active.device).toBe('touch');
    d.run(10, fakePad());
    expect(d.input.pedal).toBe(false);
    expect(d.speed()).toBeGreaterThan(cruise * 0.9);
    // The controller drove, then a touch: back to the auto cruise without R2.
    const e = world();
    active(e);
    e.run(2, fakePad());
    expect(Math.abs(e.speed())).toBeLessThan(T.stopSpeedMps);
    e.r.f.active.set('keyboard');
    e.run(10, fakePad());
    expect(e.input.pedal).toBe(false);
    expect(e.speed()).toBeGreaterThan(cruise * 0.9);
  });
  it('one-thumb U-turn: the left stick sideways and down at city speed (uturn gate `turn`)', () => {
    const d = world();
    active(d);
    d.run(8, fakePad({ pressed: { 7: 1 } }));
    expect(d.speed()).toBeGreaterThan(T.uturn.minMps);
    // Only the left stick, R2 released: steer right + handbrake (W3C y down = positive).
    let turned = false;
    for (let i = 0; i < 3 * T.stepHz && !turned; i++) {
      d.step(fakePad({ axes: [0.75, 0.75, 0, 0] }));
      expect(d.input.handbrake).toBe(true);
      expect(d.input.steer).toBeGreaterThanOrEqual(T.uturn.minSteer);
      turned = d.car.uturn.last === 'turn';
    }
    expect(turned).toBe(true);
    expect(d.car.uturn.turns).toBe(1);
    expect(Math.cos(d.car.heading)).toBeLessThan(-0.95);
  });
});

const pack = join(root, 'build', 'packs', 'nyc');
describe.skipIf(!existsSync(pack))('headless drive with a fake controller', () => {
  const source: PackSource = { read: async (p) => new Uint8Array(readFileSync(join(pack, p))) };
  const car = JSON.parse(readFileSync(join(root, 'content', 'cars', 'm0_coupe.json'), 'utf8')) as CarSpec;
  let city: City;
  const chunks: ChunkData[] = [];
  beforeAll(async () => {
    city = await City.load(source);
    // Only the chunks within 1 km of the start: the drive is 200 m.
    const near = city.manifest.chunks.filter((c) =>
      Math.hypot((c.x + 0.5) * city.chunkM - city.startX, (c.y + 0.5) * city.chunkM - city.startY) < 1000);
    for (const c of near) chunks.push(await prepareChunk(await source.read(chunkPath(c.x, c.y))));
  }, 120000);

  it('drives 200 m on R2, then L2 brakes to a stop', () => {
    const d = new DriveWorld(city, car, tuning);
    for (const c of chunks) d.addChunk(c);
    if (d.traffic) d.traffic.solid = false;
    const r = rig();
    const touch = new ControlInput(), keys = new ControlInput();
    const step = (p: PadLike): void => {
      r.set(p);
      r.f.frame(1 / 60, 'drive');
      d.input.reset();
      composeInput(d.input, [touch, keys, r.f.part], r.f.pedal);
      d.update(1 / 60);
    };
    // Connect with nothing held, then hold R2 (throttle).
    step(fakePad());
    const x0 = d.car.x, y0 = d.car.y;
    let dist = 0, px = x0, py = y0, top = 0, frames = 0;
    while (dist < 200 && frames < 60 * 30) {
      step(fakePad({ pressed: { 7: 1 } }));
      expect(d.input.pedal).toBe(true);
      expect(d.input.throttle).toBe(1);
      dist += Math.hypot(d.car.x - px, d.car.y - py);
      px = d.car.x;
      py = d.car.y;
      top = Math.max(top, d.car.speed);
      frames++;
    }
    expect(dist).toBeGreaterThanOrEqual(200);
    expect(top).toBeGreaterThan(tuning.speedMps.cruise * 0.9);
    let t = 0;
    while (d.car.forwardSpeed > tuning.drive.brakeMinMps && t < 10) {
      step(fakePad({ pressed: { 6: 1 } }));
      expect(d.input.brake).toBe(1);
      t += 1 / 60;
    }
    expect(t).toBeLessThan(6);
  }, 60000);
});
