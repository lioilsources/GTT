import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { parse } from 'yaml';
import { beforeAll, describe, expect, it } from 'vitest';

import { ControlInput } from '../src/drive/controls';
import { DriveWorld } from '../src/drive/driveWorld';
import { installGamepad } from '../src/gamepad';
import { ActiveDevice, composeInput, padInput, padPart, type InputPart } from '../src/gamepad/compose';
import { CTX_ORDER, visibleCtx } from '../src/gamepad/ctx';
import { LookState } from '../src/gamepad/look';
import { BUTTON_IDS, checkGamepadConfig, EDGE, gamepadConfig, GamepadRules, gamepadStep, HELD, type GamepadMode, type GamepadState } from '../src/gamepad/rules';
import { controlRows, DEFAULT_PREFS, GAMEPAD_KEY, readGamepadPrefs, writeGamepadPrefs } from '../src/gamepad/settings';
import { GamepadSource, perMille, pickPad, readPad, type PadLike } from '../src/gamepad/source';
import { messages } from '../src/gen/i18n';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { hudCycle, hudCyclePrev, type RadioPrefs } from '../src/radio/stations';
import { cockpitShift, lookPitch, prevCameraMode, nextCameraMode, CAMERA_MODES } from '../src/render/chase';
import { CameraRig } from '../src/render/worldView';
import { canonical, replayers, type VectorFile } from '../src/rules/vectors';
import { chunkPath, type PackSource } from '../src/world/citypack';
import { prepareChunk, type ChunkData } from '../src/world/chunk';
import { City } from '../src/world/model';

// specs/gamepad.md v1 (P0 module, P1 source and composition, P2 look, HUD, settings), plan 08 J2.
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
    // Plan 08 table 4.1.
    expect(cfg.map.drive[0]).toBe('boost');
    expect(cfg.map.drive[9]).toBe('phone');
    expect(cfg.map.overlay[9]).toBe('close');
  });
  it('every label and action of the controls table is in i18n', () => {
    const rows = controlRows(tuning);
    expect(rows[0]).toEqual(['gamepadBtn_ls', 'gamepadAct_steer']);
    expect(rows[1]).toEqual(['gamepadBtn_rs', 'gamepadAct_look']);
    expect(rows.length).toBe(2 + BUTTON_IDS.filter((id) => (tuning.gamepad.map.drive.toJson() as Record<string, string>)[id] !== 'none').length);
    for (const [b, a] of rows) {
      expect(messages.cs[b]).toBeTruthy();
      expect(messages.en[a]).toBeTruthy();
    }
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
  const part = (p: Partial<InputPart>): InputPart => ({ steer: 0, brake: 0, boost: false, handbrake: false, ...p });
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

describe('radio ← (specs/radio.md "UI")', () => {
  const ids = ['a', 'b', 'c'];
  const p = (on: boolean, station: string): RadioPrefs => ({ on, station, volume: 1 });
  it('off → last station, playing → previous, before the first → off; → undoes it', () => {
    expect(hudCyclePrev(p(false, 'b'), ids)).toEqual(p(true, 'b'));
    expect(hudCyclePrev(p(true, 'b'), ids)).toEqual(p(true, 'a'));
    const off = hudCyclePrev(p(true, 'a'), ids);
    expect(off).toEqual(p(false, 'c'));
    expect(hudCyclePrev(off, ids)).toEqual(p(true, 'c'));
    expect(hudCycle(hudCyclePrev(p(true, 'c'), ids), ids)).toEqual(p(true, 'c'));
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
  const handlers = Object.fromEntries(['hop', 'ctx1', 'ctx2', 'view_next', 'view_prev', 'radio_next', 'radio_prev', 'phone', 'hud', 'horn', 'close']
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
    r.set(fakePad({ axes: [1, 0, 0, 0], pressed: { 5: 1, 7: 1 } }));
    r.f.frame(1 / 60, 'drive');
    expect(r.toasts[0]).toBe('gamepadConnected');
    // Connected while holding R1: the first step blocks held buttons (safety latch), so no hop yet.
    expect(r.calls).toEqual([]);
    expect(r.f.part.steer).toBe(1);
    expect(r.f.active.device).toBe('gamepad');
    r.set(fakePad({ axes: [1, 0, 0, 0] }));
    r.f.frame(1 / 60, 'drive');
    r.set(fakePad({ pressed: { 5: 1, 10: 1, 7: 1 } }));
    r.f.frame(1 / 60, 'drive');
    expect(r.calls).toEqual(['horn', 'hop']);
    expect(r.f.part.boost).toBe(true);
    r.f.frame(1 / 60, 'drive');
    expect(r.calls).toEqual(['horn', 'hop']);
    r.f.frame(1 / 60, 'overlay');
    expect(r.f.part).toEqual({ steer: 0, brake: 0, boost: false, handbrake: false });
    // Menu in the overlay closes it.
    r.set(fakePad());
    r.f.frame(1 / 60, 'overlay');
    r.set(fakePad({ pressed: { 9: 1 } }));
    r.f.frame(1 / 60, 'overlay');
    expect(r.calls).toContain('close');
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

  it('drives 200 m on A (boost), then B brakes to a stop', () => {
    const d = new DriveWorld(city, car, tuning);
    for (const c of chunks) d.addChunk(c);
    if (d.traffic) d.traffic.solid = false;
    const r = rig();
    const touch = new ControlInput(), keys = new ControlInput();
    const step = (p: PadLike): void => {
      r.set(p);
      r.f.frame(1 / 60, 'drive');
      d.input.reset();
      composeInput(d.input, [touch, keys, r.f.part]);
      d.update(1 / 60);
    };
    // Connect with nothing held, then hold A.
    step(fakePad());
    const x0 = d.car.x, y0 = d.car.y;
    let dist = 0, px = x0, py = y0, top = 0, frames = 0;
    while (dist < 200 && frames < 60 * 30) {
      step(fakePad({ pressed: { 0: 1 } }));
      expect(d.input.boost).toBe(true);
      dist += Math.hypot(d.car.x - px, d.car.y - py);
      px = d.car.x;
      py = d.car.y;
      top = Math.max(top, d.car.speed);
      frames++;
    }
    expect(dist).toBeGreaterThanOrEqual(200);
    expect(top).toBeGreaterThan(tuning.speedMps.cruise);
    let t = 0;
    while (d.car.forwardSpeed > tuning.drive.brakeMinMps && t < 10) {
      step(fakePad({ pressed: { 1: 1 } }));
      expect(d.input.brake).toBe(1);
      t += 1 / 60;
    }
    expect(t).toBeLessThan(6);
  }, 60000);
});
