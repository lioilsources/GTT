// @vitest-environment happy-dom
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

import { parse } from 'yaml';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';

import { installBooths } from '../src/booths';
import { CarsHud } from '../src/cars/ui';
import { DialogueSession } from '../src/dialogue/session';
import { mountDialogue } from '../src/dialogue/ui';
import { showIntro } from '../src/firstrun/intro';
import { installGamepad, type GamepadFeature } from '../src/gamepad';
import { padHooks, padModeOf, padRoot, PadNav, pickDirection, type Box, type NavDir, type Pt } from '../src/gamepad/focus';
import { LookState } from '../src/gamepad/look';
import { GamepadSource, type PadLike } from '../src/gamepad/source';
import type { MessageKey } from '../src/gen/i18n';
import type { CarSpec, NpcPack } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { mountLoopResult } from '../src/loop/ui';
import type { LoopOutcome } from '../src/loop/logic';
import { h } from '../src/minigames/dom';
import { overlays } from '../src/pause';
import { mountAbout, mountPassport, mountPostcard } from '../src/passport/ui';
import { PassportTracker, type PassportLandmark } from '../src/passport/tracker';
import { feedConfig, FeedRules, type FeedCandidate, type FeedState } from '../src/phone/feed';
import { mountFeed } from '../src/phone/feedView';
import { Phone, registerPhoneApp } from '../src/phone/phone';
import { installPhoto } from '../src/photo';
import { installShops } from '../src/shops';
import { installFastTravel } from '../src/travel/fastTravel';

// specs/gamepad.md v2 "Překryvy ovladačem" (plan 08 J4 = plan 09 G3): every overlay opens, moves the
// focus, activates something and closes with the controller only (a fake pad through installGamepad).
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const t = (k: MessageKey): string => k;

describe('pickDirection (pure)', () => {
  const from: Pt = { x: 0, y: 0 };
  const cases: Array<[string, Pt[], NavDir, number]> = [
    ['nearest below', [{ x: 0, y: 50 }, { x: 0, y: 20 }], 'down', 1],
    ['cross offset counts twice', [{ x: 30, y: 40 }, { x: 0, y: 90 }], 'down', 1], // 40+60=100 vs 90
    ['ahead beats a near one behind', [{ x: 0, y: -5 }, { x: 0, y: 300 }], 'down', 1],
    ['nothing in that direction', [{ x: 0, y: 10 }, { x: -5, y: 40 }], 'up', -1],
    ['level is not ahead', [{ x: 0, y: 0 }, { x: 40, y: 0 }], 'down', -1],
    ['right', [{ x: -50, y: 0 }, { x: 60, y: 10 }, { x: 30, y: 40 }], 'right', 1], // 60+20=80 vs 30+80=110
    ['left', [{ x: -20, y: 30 }, { x: -70, y: 0 }], 'left', 1], // 20+60=80 vs 70
    ['tie keeps the earlier', [{ x: 10, y: 10 }, { x: -10, y: 10 }], 'down', 0],
    ['empty', [], 'up', -1],
  ];
  for (const [name, cands, dir, want] of cases) it(name, () => expect(pickDirection(from, cands, dir)).toBe(want));
});

describe('padModeOf', () => {
  it('minigame > pausing overlay or overlay root > drive', () => {
    expect(padModeOf(true, true, () => true)).toBe('minigame');
    expect(padModeOf(false, true, () => false)).toBe('overlay');
    expect(padModeOf(false, false, () => true)).toBe('overlay');
    expect(padModeOf(false, false, () => false)).toBe('drive');
  });
});

// ---------- harness: a fake pad through the real controller feature

/** Layout for happy-dom (no layout engine): every element one row in document order. */
const rows = (el: Element): Box => {
  const all = [...document.body.querySelectorAll('*')];
  const i = all.indexOf(el);
  return i < 0 ? { left: 0, top: 0, width: 0, height: 0 } : { left: 0, top: i * 40, width: 100, height: 30 };
};

/** W3C standard pad indices (A 0, B 1, L1 4, R1 5, Menu 9, cross 12–15). */
const BTN = { a: 0, b: 1, l1: 4, r1: 5, menu: 9, up: 12, down: 13, left: 14, right: 15 } as const;
type Btn = keyof typeof BTN;

function fakePad(pressed: number[] = [], axes = [0, 0, 0, 0]): PadLike {
  const buttons = Array.from({ length: 17 }, (_, i) => ({ value: pressed.includes(i) ? 1 : 0, pressed: pressed.includes(i) }));
  return { id: 'Fake Pad', connected: true, mapping: 'standard', axes, buttons };
}

interface Rig {
  nav: PadNav;
  pad: GamepadFeature;
  closes: number;
  /** One frame with the mode main.ts would compute. */
  frame(p?: PadLike, dt?: number): void;
  /** An idle frame (the mode may have changed: the latch), then press and release [bs] in turn. */
  press(...bs: Btn[]): void;
  readonly focused: HTMLElement | null;
}

function rig(): Rig {
  let pads: PadLike[] = [fakePad()];
  const nav = new PadNav({ registry: overlays, scrollPxS: tuning.gamepad.cursor.speedPxS, rect: rows });
  const r: Rig = {
    nav,
    closes: 0,
    pad: null as unknown as GamepadFeature,
    frame(p = fakePad(), dt = 1 / 60) {
      pads = [p];
      r.pad.frame(dt, padModeOf(overlays.isOpen('minigame'), overlays.paused, () => nav.active));
    },
    press(...bs) {
      r.frame();
      for (const b of bs) {
        r.frame(fakePad([BTN[b]]));
        r.frame();
      }
    },
    get focused() {
      return nav.focused;
    },
  };
  r.pad = installGamepad({
    tuning, t, enabled: true, look: new LookState(), cameraMode: () => 'chase', toast: () => {},
    handlers: { close: () => void r.closes++ }, onDisconnect: () => {}, initialDevice: 'touch', nav,
    source: new GamepadSource(() => pads, tuning.gamepad.disconnectGraceS),
  });
  // Connect, then one idle frame in the current mode (the latch drops held buttons on mode changes).
  r.frame();
  r.frame();
  return r;
}

let pad: Rig;
beforeEach(() => {
  overlays.clear();
  document.body.replaceChildren();
  pad = rig();
});
afterEach(() => overlays.clear());

/** Presses [b] until [want] has the focus (at most n times). */
function navTo(b: Btn, want: Element, n = 20): void {
  for (let i = 0; i < n && pad.focused !== want; i++) pad.press(b);
  expect(pad.focused).toBe(want);
}

// ---------- the generic mechanism

describe('PadNav generic', () => {
  it('focuses the main element on open, shows the ring only for the controller, moves, activates, closes', () => {
    const clicks: string[] = [];
    const sheet = padRoot(h('div.mg-sheet', {},
      h('button', { type: 'button', 'data-pad-close': '', onclick: () => sheet.remove() }, 'x'),
      h('button', { type: 'button', disabled: true }, 'off'),
      h('button.go', { type: 'button', onclick: () => clicks.push('go') }, 'go'),
      h('button.two', { type: 'button', onclick: () => clicks.push('two') }, 'two')), 'booth');
    document.body.append(sheet);
    const release = overlays.open('booth');
    pad.frame();
    // Still touch: no focus yet.
    expect(pad.focused).toBeNull();
    pad.press('down');
    expect(document.body.classList.contains('pad-active')).toBe(true);
    // The first press moved off the main element ("go", not the close button) to "two".
    expect(pad.focused?.className).toContain('two');
    expect(pad.focused?.classList.contains('pad-focus')).toBe(true);
    pad.press('up', 'up');
    // Disabled buttons are skipped; the close button is reachable.
    expect(pad.focused?.hasAttribute('data-pad-close')).toBe(true);
    pad.press('down', 'a');
    expect(clicks).toEqual(['go']);
    pad.press('b');
    expect(sheet.isConnected).toBe(false);
    release();
    pad.frame();
    expect(pad.focused).toBeNull();
  });

  it('a card without Close: B and Menu press the main button; Menu with no overlay root falls back to the handler', () => {
    let done = 0;
    const card = padRoot(h('div', {}, h('button', { type: 'button', onclick: () => void done++ }, 'ok')), 'result');
    document.body.append(card);
    const release = overlays.open('result');
    pad.press('b');
    pad.press('menu');
    expect(done).toBe(2);
    card.remove();
    pad.press('menu');
    expect(pad.closes).toBe(1);
    release();
  });

  it('right stick scrolls the focused list', () => {
    const list = h('div', {}, ...[1, 2, 3].map((i) => h('button', { type: 'button' }, String(i))));
    let top = 0;
    Object.defineProperty(list, 'scrollHeight', { get: () => 1000 });
    Object.defineProperty(list, 'clientHeight', { get: () => 100 });
    Object.defineProperty(list, 'scrollTop', { get: () => top, set: (v: number) => void (top = v) });
    document.body.append(padRoot(h('div', {}, list), 'shop'));
    const release = overlays.open('shop');
    pad.press('down');
    // W3C stick down = +1 → module ry −1000 → content scrolls down.
    pad.frame(fakePad([], [0, 0, 0, 1]), 0.1);
    expect(top).toBeCloseTo(tuning.gamepad.cursor.speedPxS * 0.1, 3);
    release();
  });

  it('the Map takes the triggers and both sticks; the d-pad still moves the focus', () => {
    const got: number[][] = [];
    const map = padHooks(h('div', {}), { analog: (a) => (got.push([a.zoomIn, a.zoomOut, a.x, a.y]), true) });
    const sheet = padRoot(h('div', {}, h('button.one', { type: 'button' }, '1'), h('button.two', { type: 'button' }, '2'), map), 'phone');
    document.body.append(sheet);
    const release = overlays.open('phone');
    pad.press('down');
    const at = pad.focused;
    pad.frame(fakePad([7], [0, 1, 0, 0]), 0.1);
    expect(got.at(-1)).toEqual([1, 0, 0, -1]);
    expect(pad.focused).toBe(at);
    pad.frame(fakePad([6], [0, 0, 1, 0]), 0.1);
    expect(got.at(-1)).toEqual([0, 1, 1, 0]);
    pad.frame();
    pad.press('up');
    expect(pad.focused).not.toBe(at);
    release();
  });

  it('a Spolu sheet does not pause yet takes the controller (overlay mode)', () => {
    let sent = 0;
    const sheet = padRoot(h('div.coop-sheet', {},
      h('button.round', { type: 'button', 'data-pad-close': '' }, '✕'),
      h('button.coop-btn', { type: 'button', onclick: () => void sent++ }, 'hi')), 'coop', { close: () => sheet.remove() });
    document.body.append(sheet);
    expect(overlays.paused).toBe(false);
    expect(pad.nav.active).toBe(true);
    pad.frame();
    pad.press('a');
    expect(sent).toBe(1);
    pad.press('menu');
    expect(sheet.isConnected).toBe(false);
    expect(pad.nav.active).toBe(false);
  });
});

// ---------- every overlay

describe('overlays with the controller', () => {
  it('phone: home tile → app (slider, button) → B home → B close; Menu closes from an app', () => {
    let hits = 0;
    registerPhoneApp('settings', (host) => {
      host.append(h('div', {},
        h('button.set-a', { type: 'button', onclick: () => void hits++ }, 'a'),
        h('input.set-vol', { type: 'range', min: '0', max: '10', step: '1', value: '5' })));
      return () => {};
    });
    const phone = new Phone(document.body, tuning.phone, t);
    phone.open();
    pad.frame();
    pad.press('down');
    const tiles = [...phone.root.querySelectorAll<HTMLButtonElement>('.phone-app')];
    const settings = tiles[tiles.length - 1]!;
    navTo('down', settings);
    pad.press('a');
    expect(phone.currentApp).toBe('settings');
    expect(pad.focused?.className).toBe('set-a pad-focus');
    pad.press('a');
    expect(hits).toBe(1);
    pad.press('down');
    const vol = phone.root.querySelector<HTMLInputElement>('.set-vol')!;
    expect(pad.focused).toBe(vol);
    pad.press('right');
    expect(vol.value).toBe('6');
    pad.press('b');
    expect(phone.isOpen && phone.currentApp === null).toBe(true);
    expect(pad.focused?.classList.contains('phone-app')).toBe(true);
    pad.press('b');
    expect(phone.isOpen).toBe(false);
    phone.open('settings');
    pad.press('menu');
    expect(phone.isOpen).toBe(false);
  });

  it('phone feed (spot cards): Jedu has the focus, cross down = next card, A accepts', () => {
    const cand = (spot: string): FeedCandidate => ({ spot, game: 'dama', engine: 'board', local: false, district: '', distDm: 11000, visits: 0, landmark: false });
    const rules = new FeedRules();
    let state: FeedState = rules.init({ ...feedConfig(tuning.feed, ['a', 'b', 'c', 'd'].map(cand), {}, []), deckSize: 4 }, 3);
    const accepted: string[] = [];
    registerPhoneApp('feed', (host) => mountFeed(host, {
      t, phone: tuning.phone, nav: tuning.nav, imperial: false, deck: () => ({ rules, state }), setState: (s) => void (state = s),
      spotName: (id) => id, onAccept: (id) => void accepted.push(id),
    }));
    const phone = new Phone(document.body, tuning.phone, t);
    phone.open('feed');
    pad.press('down');
    expect(state.at).toBe(1);
    const cur = pad.focused!;
    expect(cur.classList.contains('feed-go')).toBe(true);
    const want = state.deck[1]!.spot;
    pad.press('a');
    expect(accepted).toEqual([want]);
    pad.press('b', 'b');
    expect(phone.isOpen).toBe(false);
  });

  it('garage: tabs on L1 / R1, focus on the first element of each, B closes', () => {
    const spec = JSON.parse(readFileSync(join(root, 'content', 'cars', `${tuning.cars.startCar}.json`), 'utf8')) as CarSpec;
    let selected = '';
    const fleet = {
      spec, testing: null, garage: { id: 'g' }, owned: [spec.id], specs: new Map([[spec.id, spec]]), tuning,
      state: { driving: 'other', stolen: false, cash: 100 }, drive: { city: { id: 'nyc' } },
      canSelect: () => true, select: (id: string) => void (selected = id), buyable: () => [], canTest: () => false, canRefillHop: () => false,
      endTest: () => false, atGarage: () => true, action: () => null,
    };
    const hud = new CarsHud(fleet as never, t, document.body, () => {});
    let tuned = 0;
    hud.tabs.push({ id: 'tuning', label: 'garageTabTuning', order: 1, render: () => h('div', {}, h('button.tune', { type: 'button', onclick: () => void tuned++ }, 'up')) });
    hud.openGarage();
    pad.press('r1');
    expect(pad.focused?.className).toContain('tune');
    pad.press('a');
    expect(tuned).toBe(1);
    pad.press('l1');
    expect(pad.focused?.textContent).toContain(spec.name);
    pad.press('a');
    expect(selected).toBe(spec.id);
    expect(hud.busy).toBe(false);
    hud.openGarage();
    pad.press('b');
    expect(hud.busy).toBe(false);
    expect(overlays.isOpen('garage')).toBe(false);
  });

  it('passport: first stamp → postcard (A) → B back, R1 jumps to the People section, Menu closes; About', () => {
    const lm = { id: 'empire_state', name: 'Empire', hero: true, x: 0, y: 0, heightM: 300 };
    const tracker = new PassportTracker({ landmarks: [lm], districts: ['Midtown'], spotMinigames: [] } as never, tuning.passport, ['landmark:empire_state']);
    let unmount = (): void => {};
    let people = 0;
    const env = { t };
    unmount = mountPassport(document.body, env, tracker, {
      cityName: 'NYC',
      onClose: () => unmount(),
      onAbout: () => {},
      onPostcard: (l: PassportLandmark) => void mountPostcard(document.body, env, l, 0),
      extra: () => [h('section', {}, h('button.people', { type: 'button', onclick: () => void people++ }, 'p'))],
    });
    pad.frame();
    pad.press('down', 'up');
    expect(pad.focused?.classList.contains('pp-stamp')).toBe(true);
    pad.press('a');
    expect(overlays.isOpen('postcard')).toBe(true);
    expect(pad.focused?.classList.contains('pp-postcard')).toBe(true);
    pad.press('b');
    expect(overlays.isOpen('postcard')).toBe(false);
    expect(pad.focused?.classList.contains('pp-stamp')).toBe(true);
    pad.press('r1');
    expect(pad.focused?.className).toContain('people');
    pad.press('a');
    expect(people).toBe(1);
    pad.press('menu');
    expect(overlays.isOpen('passport')).toBe(false);
    const closeAbout = mountAbout(document.body, env, { overtureRelease: 'x', builtAt: '' }, () => closeAbout());
    pad.press('down');
    expect(pad.focused?.tagName).toBe('A');
    pad.press('b');
    expect(overlays.isOpen('about')).toBe(false);
  });

  it('postcard: the card is its own button, A closes it', () => {
    let closed = 0;
    mountPostcard(document.body, { t }, { id: 'empire_state', heightM: 300, name: 'E', x: 0, y: 0 }, 0, () => void closed++);
    pad.press('a');
    expect(closed).toBe(1);
    expect(overlays.isOpen('postcard')).toBe(false);
  });

  it('result card: A on "Jet dál", B confirms it too (no Close)', () => {
    const o = {
      spot: 's', minigame: 'dama', stars: 2, score: 10, aborted: false, cash: { base: 10, trip: 0, band: 0, first: 0, amount: 10 },
      booth: 0, snack: 0, total: 100, firstTime: false, newBest: false, stamp: false, hasStamp: true,
    } as unknown as LoopOutcome;
    const got: string[] = [];
    mountLoopResult(document.body, t, o, { drive: () => void got.push('drive'), feed: () => void got.push('feed') });
    pad.frame();
    pad.press('down', 'a');
    expect(got).toEqual(['feed']);
    mountLoopResult(document.body, t, o, { drive: () => void got.push('drive'), feed: () => void got.push('feed') });
    pad.press('b');
    expect(got).toEqual(['feed', 'drive']);
    expect(overlays.isOpen('result')).toBe(false);
  });

  it('NPC dialogue: replies by A to the end, B leaves mid-way or confirms "Hotovo"', () => {
    const pack: NpcPack = {
      characters: parse(readFileSync(join(root, 'content/npc/characters.yaml'), 'utf8')).characters,
      skits: readdirSync(join(root, 'content/npc/skits')).filter((f) => f.endsWith('.yaml'))
        .map((f) => parse(readFileSync(join(root, 'content/npc/skits', f), 'utf8'))),
    };
    const run = (): { session: DialogueSession; closed: () => number } => {
      const session = new DialogueSession(pack, tuning.npc, 'nyc', 1);
      const ch = pack.characters.find((c) => session.canStart(c.id, 'street'))!;
      session.startSkit(ch.id, 'street');
      let n = 0;
      const unmount = mountDialogue(document.body, session, { locale: 'cs', t }, () => {
        n++;
        unmount();
      });
      return { session, closed: () => n };
    };
    const a = run();
    pad.press('down', 'up');
    expect(pad.focused?.classList.contains('npc-reply')).toBe(true);
    for (let i = 0; i < 10 && a.session.beat; i++) pad.press('a');
    expect(a.session.beat).toBeUndefined();
    pad.press('b');
    expect(a.closed()).toBe(1);
    expect(overlays.isOpen('dialogue')).toBe(false);
    const b = run();
    pad.press('b');
    expect(b.closed()).toBe(1);
  });

  it('first run card: "Jedeme" has the focus, up = a city, B stays', () => {
    let got: string | null | undefined;
    const release = overlays.open('intro');
    showIntro({ parent: document.body, t, cities: ['nyc', 'prague'], names: { nyc: 'NYC', prague: 'Praha' }, current: 'nyc', onClose: (c) => {
      got = c;
      release();
    } });
    pad.press('up');
    expect(pad.focused?.dataset['city']).toBe('prague');
    pad.press('down');
    expect(pad.focused?.className).toContain('intro-go');
    pad.press('b');
    expect(got).toBeNull();
  });

  // Booth, shop and metro run their real features over a stub world (one spot each).
  const spot = (id: string, kind: string, xM: number, minigame = ''): Record<string, unknown> =>
    ({ id, kind, name: id, parkX: xM * 10, parkY: 0, parkHeading: 0, minigame, lookX: xM * 10 + 200, lookY: 0, subjectDm: 200 });
  const stubs = (spots: Array<Record<string, unknown>>) => {
    const hud = h('div', {});
    document.body.append(hud);
    const phone = {
      phone: { isOpen: false, close() {}, open() {} }, nav: { active: false }, mapPoints: [], onAccept: [], accepted: [] as string[],
      acceptSpot(id: string) {
        phone.accepted.push(id);
      },
    };
    const loop = { busy: false, inWorldGame: false, book: {}, noPlay: new Set(), savedSouvenirs: [], savedStations: ['m1', 'm2'], save: async () => {}, yieldTo: null };
    const fleet = { state: { cash: 1000 }, setCash(c: number) {
      fleet.state.cash = c;
    } };
    const car = { x: 0, y: 0, speed: 0, layer: 0, heading: 0 };
    const rigStub = { x: 0, y: 0, heading: 0, viewWidth: 100, toScreen: () => ({ x: 200, y: 300 }), screenAngle: () => 0 };
    return {
      phone, loop, fleet, car, hud,
      env: {
        city: { id: 'nyc', spots: { items: spots }, landmarks: { items: [] }, graph: {} }, tuning, t, locale: 'cs',
        drive: { car }, fleet, phone, loop, carsHud: { yieldTo: null, tabs: [] }, wanted: () => 0, npcPack: null, hud, rig: rigStub,
        police: null, peds: null, onMoved() {}, size: () => ({ w: 400, h: 600 }),
        tracker: { stamps: [], photo() {} },
      },
    };
  };

  it('booth: "Jedu" has the focus, down / up, A goes; B skips', () => {
    const s = stubs([spot('b1', 'booth', 100), spot('g1', 'game', 500, 'piskvorky')]);
    const booths = installBooths(s.env as never);
    for (let i = 0; i < 200 && !booths.world?.ringing; i++) booths.update(1, 0);
    expect(booths.answer()).not.toBeNull();
    pad.press('down', 'up');
    expect(pad.focused?.hasAttribute('data-pad-close')).toBe(false);
    pad.press('a');
    expect(s.phone.accepted).toEqual(['g1']);
    expect(overlays.isOpen('booth')).toBe(false);
    booths.clear();
    for (let i = 0; i < 400 && !booths.world?.ringing; i++) booths.update(1, 0);
    expect(booths.answer()).not.toBeNull();
    pad.press('b');
    expect(overlays.isOpen('booth')).toBe(false);
  });

  it('shop: buy with A, B back', () => {
    const s = stubs([spot('f1', 'food', 0)]);
    const shops = installShops(s.env as never);
    expect(shops.open('f1')).toBe(true);
    pad.frame();
    pad.press('down', 'up');
    expect(pad.focused?.textContent).toBe('shopBuy');
    pad.press('a');
    expect(s.fleet.state.cash).toBe(1000 - tuning.shops.priceFood);
    pad.press('b');
    expect(overlays.isOpen('shop')).toBe(false);
  });

  it('metro card: the first line has the focus, down to Close, A closes', () => {
    const s = stubs([spot('m1', 'subway', 0), spot('m2', 'subway', 2000)]);
    const travel = installFastTravel(s.env as never);
    expect(travel.openMetro()).toBe(true);
    pad.press('up');
    expect(pad.focused?.textContent).toContain('travelFare');
    navTo('down', document.querySelector('.travel-card [data-pad-close]')!);
    pad.press('a');
    expect(overlays.isOpen('travel')).toBe(false);
  });

  it('Camera: A shows the frame, up / down size it, A shoots, B closes', () => {
    const s = stubs([spot('p1', 'photo', 0)]);
    const photo = installPhoto(s.env as never);
    expect(photo.open()).toBe(true);
    pad.press('a', 'up', 'down', 'a');
    const toast = document.getElementById('photo-toast')!;
    expect(toast.hidden).toBe(false);
    expect(toast.textContent).not.toBe('');
    if (overlays.isOpen('photo')) pad.press('b');
    expect(overlays.isOpen('photo')).toBe(false);
  });

  it('inner hooks: a phone sub-page goes back to its list before home', () => {
    registerPhoneApp('contacts', (host) => {
      let sub = false;
      const render = (): void => {
        page.replaceChildren(sub
          ? h('button.detail', { type: 'button' }, 'detail')
          : h('button.item', { type: 'button', onclick: () => {
            sub = true;
            render();
          } }, 'item'));
      };
      const page = padHooks(h('div', {}), {
        back: () => {
          if (!sub) return false;
          sub = false;
          render();
          return true;
        },
        scope: () => (sub ? 'detail' : 'list'),
      });
      render();
      host.append(page);
      return () => {};
    });
    const phone = new Phone(document.body, tuning.phone, t);
    phone.open('contacts');
    pad.press('a');
    expect(pad.focused?.className).toContain('detail');
    pad.press('b');
    expect(pad.focused?.className).toContain('item');
    expect(phone.currentApp).toBe('contacts');
    pad.press('b');
    expect(phone.currentApp).toBeNull();
  });
});
