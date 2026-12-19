import './coop.css';

import type { DriveWorld } from '../drive/driveWorld';
import type { MessageKey } from '../gen/i18n';
import { cityIdNames, cityIdValues, minigameIdValues, type MinigameId } from '../gen/ids';
import { MatchMode, SignalKind, Status, ThingKind, type ContactInfo } from '../gen/pb/coop_pb';
import { tokens } from '../gen/tokens';
import type { Tuning } from '../gen/tuning';
import { readCoop } from '../loop/economy';
import type { LoopBook, LoopOutcome } from '../loop/logic';
import { padRoot } from '../gamepad/focus';
import { h } from '../minigames/dom';
import { registerPhoneApp, type PhoneApi } from '../phone';
import type { CoopClient, Peer } from './client';
import type { Name } from './identity';
import { drawQr, qrEncode } from './qr';
import {
  AFTER_GAME, badges, DeviceLists, Encounters, hex, INVITES, isInvite, partyCode, partyFromUrl, partyLink, pickThing,
  ringCentre, signalKey, STANDING, type Thing, type ThingWorld,
} from './social';

/**
 * Spolu S2 in client W (specs/coop.md v4 "Signály, parta a kontakty v klientovi"): horn and signal
 * wheel, bubbles and invitation cards, peer card (signal to one, mute, block, add to contacts),
 * crew with link and QR, the Contacts app, high five, convoy, the first game together, People
 * stamps, the feed card and the counts of Trips. Rewards go through specs/economy.md v2.
 */

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

export interface SocialLoop {
  book: LoopBook;
  onOutcome: Array<(o: LoopOutcome) => void>;
  save(): Promise<void>;
  readonly playing: MinigameId | null;
  /** S3: the seed of the next game at a spot (a challenge), null = random. */
  seedFor?: ((spotId: string) => number | null) | null;
  /** S4 hooks (specs/coop.md v6, LoopApi): hold a start, the match level, a table seat, a common start. */
  gate?: ((spotId: string) => boolean) | null;
  levelFor?: ((spotId: string) => number | null) | null;
  tableFor?: ((spotId: string) => import('../minigames/api').TableSeat | null) | null;
  worldOpts?: ((spotId: string) => import('../minigames/api').WorldStartOpts | null) | null;
  start?: (spotId: string) => void;
  worldGames?: Partial<Record<MinigameId, unknown>>;
}

/** S4: an accepted invitation (the inviter on ACCEPT, the invited on Jedu). */
export interface Accepted {
  peer: Peer;
  kind: SignalKind;
  thing: Thing;
  mode: MatchMode;
  inviter: boolean;
}

export interface SocialEnv {
  client: CoopClient;
  lists: DeviceLists;
  tuning: Tuning;
  t: T;
  cityIndex: number;
  drive: DriveWorld;
  phone: PhoneApi;
  params: URLSearchParams;
  /** HUD layer for the horn button, or null (no horn). */
  buttons: HTMLElement | null;
  loop: SocialLoop | null;
  nameOf: (n: Name) => string;
  /** Landmark index of the meetup running or near, else null. */
  meet: () => number | null;
  paused: () => boolean;
}

/**
 * v9 (M28-R5, specs/raceworld.md v3 "Pozvánka na závod"): the race module behind INVITE_RACE with a
 * track (THING_RACE). Without it, or while races do not go through the server, the wheel invites
 * to a landmark as before.
 */
export interface RaceInvite {
  /** Races go through the server (protocol 6): the invitation carries a track. */
  on(): boolean;
  /** The track to invite to: the room's open race, else the nearest start; null = none. */
  pick(): number | null;
  /** The track's name, or null when the city has no such track. */
  name(track: number): string | null;
  /** Sending: announce or join like the announce button; false = not sent (the reason was shown). */
  send(track: number): boolean;
  /** Invited and Jedu: join the room's open race on the track, else a quiet navigation to its start. */
  go(track: number): boolean;
  /** An invitation card to the track is up: the race offer of that race stays away (one card). */
  shown(track: number): void;
}

export interface SocialApi {
  /** v9: INVITE_RACE with a track (set by the race module), or null. */
  race: RaceInvite | null;
  /** Own POSE_FLAG_HORN now. */
  horn(nowMs: number): boolean;
  /** Every frame after the client update. */
  update(nowMs: number, dt: number): void;
  /** The bubble text under a peer's tag, or null. */
  bubble(slot: number, nowMs: number): string | null;
  /** A peer honked recently (the tag shows 📯). */
  honking(slot: number, nowMs: number): boolean;
  /** The name tag rectangles of this frame (CSS px), for taps. */
  tagRects: Map<number, { x: number; y: number; w: number; h: number }>;
  /** A tap on the game canvas (CSS px): true when it hit a name tag (the peer card opens). */
  tap(x: number, y: number): boolean;
  /** Crew and blocked sections of the Settings app. */
  settings(host: HTMLElement): () => void;
  /** The People section of the Passport. */
  peopleSection(): HTMLElement;
  /** The feed card "X is driving N m from you", or null. */
  feedCard(): HTMLElement | null;
  openWheel(to: number): void;
  /** Honk now (the HUD tap; controller L3, specs/gamepad.md "Akce jízdy"). */
  honk(): void;
  /** S3: a short honk (thanks for a sign). */
  onHonk: Array<() => void>;
  /** S3: more groups at the end of the signal wheel to everyone (the signs); close shuts the wheel. */
  wheelExtra: Array<(close: () => void) => HTMLElement[]>;
  /** S3: the mutual contact check (challenges of contacts first). */
  isContact(idHex: string): boolean;
  /** S3: navigation to a spot like a feed card (index in spots.yaml order). */
  goSpot(index: number): boolean;
  /** S4: an invitation was accepted (games together, convoy). */
  onAccept: Array<(a: Accepted) => void>;
  /** S4: rewards through economy (op coop, caps); returns the amount paid. */
  pay(kind: 'win' | 'team' | 'arrive' | 'duo', p: { id: Uint8Array }): number;
  /** S4: a peer met in a game together (Add to contacts becomes available). */
  playedWith(idHex: string): void;
  /** S5: the group photo of a meetup hour through economy v5 (op coop, kind meet); the amount paid. */
  payMeet(hour: number, cars: number): number;
  /** S5: navigation to a landmark (index in landmarks.yaml order), silent. */
  goLandmark(index: number): boolean;
  /** S5: a card like an invitation (one at a time); returns its close. */
  card(el: HTMLElement, seconds: number): () => void;
  /** S5: more rows in the crew section of Settings (the crew week), and a re-render of it. */
  crewExtra: Array<() => HTMLElement | null>;
  refreshSettings(): void;
}

const SIGNAL_ACCEPT = SignalKind.SIGNAL_ACCEPT, SIGNAL_DECLINE = SignalKind.SIGNAL_DECLINE;

let audio: AudioContext | null = null;
/** A short two-tone honk; silent without a user gesture or audio. */
function honkSound(volume: number): void {
  try {
    audio ??= new AudioContext();
    if (audio.state === 'suspended') void audio.resume();
    if (audio.state !== 'running') return;
    const now = audio.currentTime;
    const g = audio.createGain();
    g.gain.setValueAtTime(0.0001, now);
    g.gain.exponentialRampToValueAtTime(0.12 * volume, now + 0.02);
    g.gain.setValueAtTime(0.12 * volume, now + 0.28);
    g.gain.exponentialRampToValueAtTime(0.0001, now + 0.36);
    g.connect(audio.destination);
    for (const f of [392, 494]) {
      const o = audio.createOscillator();
      o.type = 'square';
      o.frequency.value = f;
      o.connect(g);
      o.start(now);
      o.stop(now + 0.38);
    }
  } catch {
    // no audio
  }
}

export function installSocial(env: SocialEnv): SocialApi {
  const { client, lists, tuning, t, drive, phone } = env;
  const ct = tuning.coop;
  const city = drive.city;
  const nameArr = (n: Name): [number, number, number] => [n.adj, n.noun, n.num];
  const nameOfArr = (a: [number, number, number]): string => env.nameOf({ adj: a[0], noun: a[1], num: a[2] });
  let now = 0;

  // ---------- the game data an invitation points at (pack order = coop lists)
  const districtCentres = city.districts.map((d) => ringCentre(d.ring));
  const world = (): ThingWorld => {
    const d = city.districtAt(drive.car.x, drive.car.y);
    const own = d ? city.districts.findIndex((x) => x.name === d) : -1;
    return {
      spots: city.spots.items.map((s) => ({ minigame: s.minigame, kind: s.kind, x: s.x / 10, y: s.y / 10 })),
      landmarks: city.landmarks.items.map((l) => ({ x: l.x / 10, y: l.y / 10 })),
      districts: districtCentres,
      meet: env.meet(),
      ownDistrict: own >= 0 ? own : null,
    };
  };
  const validThing = (th: Thing | null): th is Thing => {
    if (!th) return false;
    if (th.kind === ThingKind.THING_SPOT) return th.index < city.spots.items.length;
    if (th.kind === ThingKind.THING_LANDMARK) return th.index < city.landmarks.items.length;
    if (th.kind === ThingKind.THING_DISTRICT) return th.index < city.districts.length;
    if (th.kind === ThingKind.THING_RACE) return !!api.race && api.race.name(th.index) !== null;
    return false;
  };
  const thingName = (th: Thing): string => {
    if (th.kind === ThingKind.THING_SPOT) return city.spots.items[th.index]?.name ?? '';
    if (th.kind === ThingKind.THING_LANDMARK) return city.landmarks.items[th.index]?.name ?? '';
    if (th.kind === ThingKind.THING_RACE) return api.race?.name(th.index) ?? '';
    return city.districts[th.index]?.name ?? '';
  };
  const sigText = (k: SignalKind, th: Thing | null): string => {
    const spot = th && th.kind === ThingKind.THING_SPOT ? city.spots.items[th.index] : undefined;
    if (th && th.kind === ThingKind.THING_RACE) return t('coopSig_inviteRaceTrack', { track: thingName(th) });
    const place = th ? thingName(th) : '…';
    const game = spot?.minigame ? t(`mg_${spot.minigame}` as MessageKey) : '…';
    return t(signalKey(k), { game, place, landmark: place, district: place });
  };

  // ---------- navigation to a thing or a point
  const navPoint = (id: string, name: string, x: number, y: number): boolean => {
    const hit = city.graph.nearest(x, y, tuning.nav.searchM * 10, (e) => e.kept);
    if (!hit) {
      phone.toast(t('noRoute'));
      return false;
    }
    return phone.navigateTo({ id, name, edge: hit.edge.index, parkX: Math.round(hit.x * 10), parkY: Math.round(hit.y * 10) }, true);
  };
  const goThing = (th: Thing): boolean => {
    if (th.kind === ThingKind.THING_RACE) return api.race?.go(th.index) ?? false;
    if (th.kind === ThingKind.THING_SPOT) {
      const s = city.spots.items[th.index];
      if (!s) return false;
      return s.minigame ? phone.acceptSpot(s.id, tuning.feed.difficultyBase) : phone.navigate(s.id);
    }
    if (th.kind === ThingKind.THING_LANDMARK) {
      const l = city.landmarks.items[th.index];
      return !!l && navPoint(`coop:lm:${l.id}`, l.name, l.x / 10, l.y / 10);
    }
    const c = districtCentres[th.index], d = city.districts[th.index];
    return !!c && !!d && navPoint(`coop:district:${th.index}`, d.name, c.x, c.y);
  };

  // ---------- who is around
  const peerPos = (p: Peer): { x: number; y: number } | null => {
    if (p.track.visible) return { x: p.track.x, y: p.track.y };
    return p.dot && now - p.dot.at < ct.mapEveryS * 3000 ? p.dot : null;
  };
  const peerDist = (p: Peer): number => {
    const q = peerPos(p);
    return q ? Math.hypot(q.x - drive.car.x, q.y - drive.car.y) : Infinity;
  };
  const visiblePeers = (): Peer[] => [...client.peers.values()].filter((p) => !lists.isBlocked(hex(p.id)));

  // ---------- floating DOM: sheets and cards
  let sheet: HTMLElement | null = null;
  const closeSheet = (): void => {
    sheet?.remove();
    sheet = null;
  };
  const showSheet = (el: HTMLElement): void => {
    closeSheet();
    // Controller (specs/gamepad.md v2): Spolu sheets do not pause, yet while one is up the
    // controller works it like an overlay (kind `coop`, outside the pause registry).
    padRoot(el, 'coop', { close: closeSheet });
    sheet = el;
    document.body.append(el);
  };
  const cards: HTMLElement[] = [];
  const showCard = (el: HTMLElement, seconds: number): (() => void) => {
    const close = (): void => {
      el.remove();
      const i = cards.indexOf(el);
      if (i >= 0) cards.splice(i, 1);
    };
    for (const c of cards.splice(0)) c.remove();
    cards.push(el);
    document.body.append(el);
    if (seconds > 0) setTimeout(close, seconds * 1000);
    return close;
  };

  // ---------- signals
  const sentTo = new Set<string>(), gotFrom = new Set<string>(), playedWith = new Set<string>(), offeredBy = new Set<string>();
  let lastInvite: { thing: Thing; at: number; kind: SignalKind; mode: MatchMode } | null = null;
  // S4: how to play an INVITE_GAME together (the mode row of the wheel).
  let inviteMode: MatchMode = MatchMode.MATCH_VERSUS;
  const modeKey = (m: MatchMode): MessageKey => (m === MatchMode.MATCH_TEAM ? 'coopMode_team' : m === MatchMode.MATCH_TABLE ? 'coopMode_table' : 'coopMode_versus');
  const tableAt = (th: Thing | null): boolean => {
    const g = th && th.kind === ThingKind.THING_SPOT ? city.spots.items[th.index]?.minigame : undefined;
    return !!g && tuning.coop.tableGames.includes(g);
  };
  let lastGameEnd = -Infinity;
  const bubbles = new Map<number, { text: string; until: number }>();

  const send = (k: SignalKind, to: number, th: Thing | null): void => {
    const around = visiblePeers().filter((p) => peerDist(p) <= ct.aoiM);
    if (to === 0 && around.length === 0) {
      phone.toast(t('coopWheelNobody'));
      return;
    }
    const mode = k === SignalKind.SIGNAL_INVITE_GAME && (inviteMode !== MatchMode.MATCH_TABLE || tableAt(th)) ? inviteMode : MatchMode.MATCH_VERSUS;
    if (client.signalWaitMs > 0 && client.state === 'joined') {
      phone.toast(t('coopSignalWait'));
      return;
    }
    // v9: a track invitation announces (or joins) the race first, like the announce button.
    if (th && th.kind === ThingKind.THING_RACE && !(api.race?.send(th.index) ?? false)) {
      closeSheet();
      return;
    }
    if (!client.signal(k, to, th, mode)) {
      phone.toast(client.state === 'joined' ? t('coopSignalWait') : t('coopOffline'));
      return;
    }
    const target = to ? client.peers.get(to) : null;
    for (const p of target ? [target] : around) sentTo.add(hex(p.id));
    if (isInvite(k) && th) lastInvite = { thing: th, at: now, kind: k, mode };
    const text = sigText(k, th);
    phone.toast(t('coopSignalSent', { text: k === SignalKind.SIGNAL_INVITE_GAME ? t('coopInviteMode', { text, mode: t(modeKey(mode)) }) : text }));
    closeSheet();
  };

  /** The thing of a wheel invitation: v9 a track for INVITE_RACE when races go through the server. */
  const thingFor = (k: SignalKind, w: ThingWorld, x: number, y: number): Thing | null => {
    if (k === SignalKind.SIGNAL_INVITE_RACE && api.race?.on()) {
      const i = api.race.pick();
      return i === null ? null : { kind: ThingKind.THING_RACE, index: i };
    }
    return pickThing(k, w, x, y, ct.inviteRangeM);
  };

  const openWheel = (to: number): void => {
    const peer = to ? client.peers.get(to) : undefined;
    const w = world(), car = drive.car;
    const button = (k: SignalKind): HTMLElement => {
      const inv = isInvite(k);
      const th = inv ? thingFor(k, w, car.x, car.y) : null;
      const b = h('button.coop-btn', { type: 'button', disabled: inv && !th, onclick: () => send(k, to, th) }, sigText(k, th));
      b.dataset['kind'] = String(k);
      return b;
    };
    const group = (title: MessageKey, ks: readonly SignalKind[]): HTMLElement[] =>
      [h('div.coop-group-title', {}, t(title)), h('div.coop-grid', {}, ...ks.map(button))];
    // S4: the mode of INVITE_GAME (at one table only at a spot of a table game).
    const gameThing = pickThing(SignalKind.SIGNAL_INVITE_GAME, w, car.x, car.y, ct.inviteRangeM);
    if (inviteMode === MatchMode.MATCH_TABLE && !tableAt(gameThing)) inviteMode = MatchMode.MATCH_VERSUS;
    const modeRow = h('div.coop-row.coop-modes', {}, ...[MatchMode.MATCH_VERSUS, MatchMode.MATCH_TEAM, MatchMode.MATCH_TABLE].map((m) => {
      const b = h('button.coop-btn.coop-mode', {
        type: 'button', disabled: m === MatchMode.MATCH_TABLE && !tableAt(gameThing),
        className: `coop-btn coop-mode${m === inviteMode ? ' primary' : ''}`,
        onclick: () => {
          inviteMode = m;
          for (const x of modeRow.querySelectorAll<HTMLElement>('.coop-mode')) x.classList.toggle('primary', x.dataset['mode'] === String(m));
        },
      }, t(modeKey(m)));
      b.dataset['mode'] = String(m);
      return b;
    }));
    const after = now - lastGameEnd < ct.afterGameS * 1000;
    showSheet(h('div.coop-sheet.coop-wheel', {},
      h('div.coop-sheet-head', {}, h('span', {}, peer ? t('coopWheelTo', { name: env.nameOf(peer.name) }) : t('coopWheelTitle')),
        h('button.round', { type: 'button', title: t('close'), 'data-pad-close': '', onclick: closeSheet }, '✕')),
      ...group('coopWheelStanding', STANDING),
      h('div.coop-group-title', {}, t('coopWheelMode')), modeRow,
      ...group('coopWheelInvites', INVITES),
      ...(after ? group('coopWheelAfter', AFTER_GAME) : []),
      ...(to ? [] : api.wheelExtra.flatMap((f) => f(closeSheet)))));
  };

  const showInvite = (p: Peer, kind: SignalKind, th: Thing, text0: string, mode: MatchMode): void => {
    const from = p.slot, name = env.nameOf(p.name);
    const text = kind === SignalKind.SIGNAL_INVITE_GAME ? t('coopInviteMode', { text: text0, mode: t(modeKey(mode)) }) : text0;
    let close = (): void => {};
    const el = h('div.coop-card.coop-invite', {},
      h('div.coop-card-title', {}, t('coopInviteFrom', { name })),
      h('div', {}, text),
      h('div.coop-row', {},
        h('button.coop-btn.primary.coop-go', { type: 'button', onclick: () => {
          client.signal(SIGNAL_ACCEPT, from, null);
          playedWith.add(hex(p.id));
          goThing(th);
          for (const f of api.onAccept) f({ peer: p, kind, thing: th, mode, inviter: false });
          close();
        } }, t('coopGo')),
        h('button.coop-btn.coop-notnow', { type: 'button', onclick: () => {
          client.signal(SIGNAL_DECLINE, from, null);
          close();
        } }, t('coopNotNow'))));
    el.dataset['kind'] = String(kind);
    close = showCard(el, ct.inviteShowS);
  };

  const onSignals = (): void => {
    for (const s of client.inbox.splice(0)) {
      const p = client.peers.get(s.from);
      if (!p) continue;
      const key = hex(p.id), name = env.nameOf(p.name);
      if (lists.isMuted(key) || lists.isBlocked(key)) continue;
      gotFrom.add(key);
      if (s.kind === SIGNAL_ACCEPT) {
        playedWith.add(key);
        if (lastInvite && now - lastInvite.at < ct.inviteShowS * 3000) {
          // A track invitation: the inviter is in the race already (no navigation).
          if (lastInvite.thing.kind !== ThingKind.THING_RACE) goThing(lastInvite.thing);
          phone.toast(t('coopInviteGoing', { name, place: thingName(lastInvite.thing) }));
          for (const f of api.onAccept) f({ peer: p, kind: lastInvite.kind, thing: lastInvite.thing, mode: lastInvite.mode, inviter: true });
        } else phone.toast(t('coopSignalFrom', { name, text: t('coopSig_accept') }));
        continue;
      }
      if (s.kind === SIGNAL_DECLINE) {
        phone.toast(t('coopInviteDeclined', { name }));
        continue;
      }
      const th = validThing(s.thing) ? s.thing : null;
      const text = sigText(s.kind, th);
      if (isInvite(s.kind)) {
        if (th && th.kind === ThingKind.THING_RACE) api.race?.shown(th.index);
        if (th) showInvite(p, s.kind, th, text, s.mode);
        continue;
      }
      bubbles.set(s.from, { text, until: now + ct.signalShowS * 1000 });
      if (!api.tagRects.has(s.from)) phone.toast(t('coopSignalFrom', { name, text }));
    }
  };

  // ---------- contacts
  const isContact = (key: string): boolean => !!client.contacts?.some((c) => !c.pending && hex(c.id) === key);
  const eligible = (key: string): boolean => (gotFrom.has(key) && sentTo.has(key)) || playedWith.has(key) || offeredBy.has(key);
  let known = new Set<string>();
  const onContacts = (): void => {
    const mutual = new Set((client.contacts ?? []).filter((c) => !c.pending).map((c) => hex(c.id)));
    for (const c of client.contacts ?? []) {
      const k = hex(c.id);
      if (!c.pending && !known.has(k) && contactsAsked) phone.toast(t('coopContactAdded', { name: env.nameOf(c.name ?? { adj: 0, noun: 0, num: 1 }) }));
    }
    known = mutual;
    contactsAsked = true;
    refreshContacts();
  };
  let contactsAsked = false;
  const addContact = (p: { id: Uint8Array; name: Name }): void => {
    if (client.contact(p.id, true)) phone.toast(t('coopContactAsked', { name: env.nameOf(p.name) }));
    else phone.toast(t('coopOffline'));
  };
  const onOffers = (): void => {
    for (const o of client.offers.splice(0)) {
      const p = client.peers.get(o.from);
      const key = hex(o.id);
      if (!p || lists.isBlocked(key) || lists.isMuted(key)) continue;
      offeredBy.add(key);
      let close = (): void => {};
      const el = h('div.coop-card.coop-offer', {},
        h('div.coop-card-title', {}, t('coopContactOffer', { name: env.nameOf(p.name) })),
        h('div.coop-row', {},
          h('button.coop-btn.primary.coop-accept', { type: 'button', onclick: () => {
            client.contact(o.id, true);
            close();
          } }, t('coopContactAccept')),
          h('button.coop-btn', { type: 'button', onclick: () => close() }, t('coopNotNow'))));
      close = showCard(el, ct.inviteShowS);
    }
  };

  // ---------- peer card (tap on a name tag)
  const openPeer = (slot: number): void => {
    const p = client.peers.get(slot);
    if (!p) return;
    const key = hex(p.id), name = env.nameOf(p.name);
    const muted = lists.isMuted(key);
    showSheet(h('div.coop-sheet.coop-peer', {},
      h('div.coop-sheet-head', {}, h('span', {}, name), h('button.round', { type: 'button', title: t('close'), 'data-pad-close': '', onclick: closeSheet }, '✕')),
      h('button.coop-btn.coop-peer-wheel', { type: 'button', onclick: () => openWheel(slot) }, t('coopWheelTitle')),
      eligible(key) && !isContact(key)
        ? h('button.coop-btn.coop-peer-add', { type: 'button', onclick: () => {
          addContact(p);
          closeSheet();
        } }, t('coopAddContact'))
        : null,
      h('button.coop-btn.coop-peer-mute', { type: 'button', onclick: () => {
        lists.setMuted(key, nameArr(p.name), !muted);
        if (!muted) phone.toast(t('coopMuted', { name }));
        closeSheet();
      } }, t(muted ? 'coopUnmute' : 'coopMute')),
      h('button.coop-btn.coop-peer-block', { type: 'button', onclick: () => {
        lists.setBlocked(key, nameArr(p.name), true);
        client.block(p.id, true);
        bubbles.delete(slot);
        phone.toast(t('coopBlocked', { name }));
        closeSheet();
      } }, t('coopBlock'))));
  };

  // ---------- horn
  let hornUntil = -Infinity;
  const honk = (): void => {
    hornUntil = now + ct.hornS * 1000;
    honkSound(1);
    for (const f of api.onHonk) f();
  };
  let pressAt = -1, holdTimer = 0;
  const press = (): void => {
    if (pressAt >= 0) return;
    pressAt = now;
    holdTimer = window.setTimeout(() => {
      holdTimer = 0;
      pressAt = -1;
      openWheel(0);
    }, ct.wheelHoldMs);
  };
  const release = (): void => {
    if (pressAt < 0) return;
    pressAt = -1;
    if (holdTimer) {
      clearTimeout(holdTimer);
      holdTimer = 0;
      honk();
    }
  };
  if (env.buttons) {
    const btn = h('button.round.coop-horn', { type: 'button', title: t('coopHorn') }, '📯');
    btn.id = 'btn-horn';
    btn.addEventListener('pointerdown', (e) => {
      e.preventDefault();
      btn.setPointerCapture(e.pointerId);
      press();
    });
    btn.addEventListener('pointerup', release);
    btn.addEventListener('pointercancel', () => {
      pressAt = -1;
      if (holdTimer) clearTimeout(holdTimer);
      holdTimer = 0;
    });
    btn.addEventListener('contextmenu', (e) => e.preventDefault());
    env.buttons.append(btn);
    window.addEventListener('keydown', (e) => {
      if (e.code === 'KeyH' && !e.repeat) press();
    });
    window.addEventListener('keyup', (e) => {
      if (e.code === 'KeyH') release();
    });
  }
  const heard = new Map<number, number>();

  // ---------- crew (?party=)
  let viaLink = false;
  const fromUrl = partyFromUrl(env.params, ct.partyCodeBytes);
  if (fromUrl) {
    lists.setParty(fromUrl);
    viaLink = true;
    try {
      const u = new URL(location.href);
      u.searchParams.delete('party');
      history.replaceState(history.state, '', u.toString());
    } catch {
      // no history API: the parameter stays in the address
    }
  }
  let refreshSettings = (): void => {};
  let refreshContacts = (): void => {};

  client.listeners.push((e) => {
    switch (e) {
      case 'signal':
        onSignals();
        break;
      case 'offer':
        onOffers();
        break;
      case 'contacts':
        onContacts();
        break;
      case 'partyCode':
        lists.setParty(client.partyCode);
        refreshSettings();
        break;
      case 'room':
        if (viaLink && client.roomParty.length > 0) phone.toast(t('coopPartyJoined'));
        viaLink = false;
        client.contactsGet();
        refreshSettings();
        break;
      case 'partyBad':
        lists.setParty(null);
        viaLink = false;
        phone.toast(t('coopPartyBad'));
        refreshSettings();
        break;
      default:
        break;
    }
  });

  // ---------- rewards (economy.md v2), people, the game together
  const loop = env.loop;
  if (loop) loop.book.eco = { ...loop.book.eco, coop: readCoop(lists.readEco()) };
  const enc = new Encounters(ct);
  const duoWith = new Map<string, Peer>();
  const pay = (kind: 'highfive' | 'convoy' | 'duo', p: Peer): void => {
    if (!loop) return;
    const day = Math.floor(client.nowS() / 86400);
    const last = loop.book.pay({ by: 'player', op: 'coop', kind, peer: hex(p.id), day });
    lists.writeEco(loop.book.eco.coop);
    if (last.amount <= 0) return;
    const name = env.nameOf(p.name);
    phone.toast(t(kind === 'highfive' ? 'coopHighFive' : kind === 'convoy' ? 'coopConvoy' : 'coopDuo', { name, amount: last.amount }));
    void loop.save();
  };
  loop?.onOutcome.push((o) => {
    lastGameEnd = now;
    const first = [...duoWith.values()][0];
    if (first && !o.aborted) {
      for (const p of duoWith.values()) playedWith.add(hex(p.id));
      pay('duo', first);
      if (!isContact(hex(first.id))) {
        let close = (): void => {};
        const el = h('div.coop-card', {},
          h('div.coop-card-title', {}, env.nameOf(first.name)),
          h('div.coop-row', {},
            h('button.coop-btn.primary', { type: 'button', onclick: () => {
              addContact(first);
              close();
            } }, t('coopAddContact')),
            h('button.coop-btn', { type: 'button', onclick: () => close() }, t('coopNotNow'))));
        close = showCard(el, ct.inviteShowS);
      }
    }
    duoWith.clear();
  });

  let whereTimer = 0;
  const update = (nowMs: number, dt: number): void => {
    now = nowMs;
    for (const [slot, b] of bubbles) if (b.until < now) bubbles.delete(slot);
    if (client.state !== 'joined') return;
    const car = drive.car;
    if ((whereTimer -= dt) <= 0) {
      whereTimer = 1;
      const d = city.districtAt(car.x, car.y);
      const i = d ? city.districts.findIndex((x) => x.name === d) : -1;
      client.where(i + 1);
    }
    const day = Math.floor(client.nowS() / 86400);
    const peers = visiblePeers();
    // heard honks, first meetings
    for (const p of peers) {
      const d = peerDist(p);
      if (p.hornAt > (heard.get(p.slot) ?? -Infinity)) {
        heard.set(p.slot, p.hornAt);
        if (d <= ct.hornHearM) honkSound(0.5);
      }
      if (p.track.visible && d <= ct.meetM && lists.meet(hex(p.id), nameArr(p.name), day)) {
        phone.toast(t('coopPeopleStamp', { name: env.nameOf(p.name) }));
      }
    }
    // the game together: a peer playing the same minigame close by
    const playing = loop?.playing ?? null;
    if (playing) {
      const idx = minigameIdValues.indexOf(playing);
      for (const p of peers) {
        if (p.status === Status.MINIGAME && p.minigame === idx && peerDist(p) <= ct.duoRangeM) duoWith.set(hex(p.id), p);
      }
      return;
    }
    if (env.paused() || !loop) return;
    const own = { x: car.x, y: car.y, vx: Math.cos(car.heading) * car.forwardSpeed, vy: Math.sin(car.heading) * car.forwardSpeed, layer: car.layer };
    const movers = peers
      .filter((p) => p.track.visible && p.status !== Status.PHONE && p.status !== Status.MINIGAME)
      .map((p) => ({ key: hex(p.id), p, x: p.track.x, y: p.track.y, vx: Math.cos(p.track.heading) * p.track.speed, vy: Math.sin(p.track.heading) * p.track.speed, layer: p.track.layer }));
    for (const ev of enc.update(nowMs / 1000, dt, own, movers)) {
      const m = movers.find((x) => x.key === ev.key);
      if (m) pay(ev.kind, m.p);
    }
  };

  // ---------- Contacts app (specs/phone.md v6)
  registerPhoneApp('contacts', (host) => {
    const list = h('div.taxi-app.coop-contacts', {});
    host.append(h('div.travel', {}, h('div.travel-title', {}, t('coopContactsTitle')), list));
    const render = (): void => {
      if (client.state !== 'joined' && !client.contacts) {
        list.replaceChildren(h('p.coop-muted', {}, t('coopOffline')));
        return;
      }
      const cs = (client.contacts ?? []).filter((c) => !lists.isBlocked(hex(c.id)));
      if (cs.length === 0) {
        list.replaceChildren(h('p.coop-muted', {}, t('coopContactsNone')));
        return;
      }
      list.replaceChildren(...cs.map((c) => contactRow(c)));
    };
    const contactRow = (c: ContactInfo): HTMLElement => {
      const name = env.nameOf(c.name ?? { adj: 0, noun: 0, num: 1 });
      const cityId = cityIdValues[c.city];
      const cityName = cityId ? cityIdNames[cityId] : '';
      const district = c.online && c.city === env.cityIndex && c.district > 0 ? city.districts[c.district - 1]?.name : undefined;
      const status = c.pending ? t('coopContactPending') : !c.online ? t('coopContactOffline')
        : district ? t('coopContactOnlineIn', { city: cityName, district }) : t('coopContactOnline', { city: cityName });
      const follow = (): void => {
        if (c.city === env.cityIndex) {
          if (navPoint('coop:peer', name, c.xDm / 10, c.yDm / 10)) phone.phone.close();
        } else {
          phone.toast(t('coopFollowCity', { city: cityName }));
          phone.phone.launch('travel');
        }
      };
      return h('div.coop-contact', {},
        h('span.travel-name', {}, name),
        h('span.coop-muted', {}, status),
        h('div.coop-row', {},
          h('button.coop-btn.primary.coop-follow', { type: 'button', disabled: c.pending || !c.online, onclick: follow }, t('coopFollow')),
          h('button.coop-btn', { type: 'button', onclick: () => {
            client.contact(c.id, false);
          } }, t('coopContactRemove'))));
    };
    render();
    refreshContacts = render;
    client.contactsGet();
    const timer = setInterval(() => client.contactsGet(), ct.contactsRefreshS * 1000);
    return () => {
      clearInterval(timer);
      refreshContacts = () => {};
    };
  });

  // ---------- Settings: crew and blocked
  const settings = (host: HTMLElement): (() => void) => {
    const box = h('div.taxi-app.coop-party', {});
    const render = (): void => {
      const code = client.roomParty.length > 0 ? client.roomParty : lists.party();
      const rows: Array<HTMLElement | null> = [h('h3', {}, t('coopParty'))];
      if (code && code.length > 0) {
        const link = partyLink(location, code);
        const qr = qrEncode(link);
        const canvas = h('canvas.coop-qr', {});
        if (qr) drawQr(canvas, qr, 180, tokens.colorCoopNoteInk, tokens.colorCoopNote);
        rows.push(
          h('p.coop-party-code', {}, t('coopPartyIn', { code: partyCode(code) })),
          qr ? canvas : null,
          h('p.coop-link', {}, link),
          h('div.coop-row', {},
            h('button.coop-btn.primary.coop-share', { type: 'button', onclick: () => {
              const nav = navigator as Navigator & { share?: (d: { url: string; title?: string }) => Promise<void> };
              if (nav.share) void nav.share({ url: link, title: t('coopParty') }).catch(() => {});
              else void navigator.clipboard?.writeText(link).then(() => phone.toast(t('coopPartyCopied')), () => {});
            } }, t('coopPartyShare')),
            h('button.coop-btn.coop-leave', { type: 'button', onclick: () => {
              client.partyLeave();
              lists.setParty(null);
              render();
            } }, t('coopPartyLeave'))));
      } else {
        rows.push(h('button.travel-row.coop-party-new', { type: 'button', onclick: () => {
          if (!client.partyNew()) phone.toast(t('coopOffline'));
        } }, h('span.travel-name', {}, t('coopPartyNew'))));
      }
      for (const f of api.crewExtra) rows.push(f());
      rows.push(h('p.coop-muted', {}, t('coopPartyHint')));
      if (lists.blocked.length > 0) {
        rows.push(h('h3', {}, t('coopBlockedList')));
        for (const b of lists.blocked) {
          rows.push(h('div.coop-row', {}, h('span.travel-name', {}, nameOfArr(b.name)),
            h('button.coop-btn', { type: 'button', onclick: () => {
              lists.setBlocked(b.id, b.name, false);
              const id = Uint8Array.from(b.id.match(/../g) ?? [], (x) => Number.parseInt(x, 16));
              client.block(id, false);
              render();
            } }, t('coopUnblock'))));
        }
      }
      box.replaceChildren(...rows.filter((x): x is HTMLElement => !!x));
    };
    render();
    refreshSettings = render;
    host.append(box);
    return () => {
      refreshSettings = () => {};
      box.remove();
    };
  };

  // ---------- People section of the Passport
  const peopleSection = (): HTMLElement => {
    const n = lists.people.length;
    const b = badges(n, ct.peopleBadges);
    const got = ct.peopleBadges.slice(0, b.badges).map((k) => t('coopBadge', { count: k }));
    const grid = h('div.pp-grid', {}, ...lists.people.map((p) =>
      h('button.pp-stamp.got', { type: 'button', disabled: true }, h('span.pp-stamp-mark', {}, '★'), h('span.pp-stamp-name', {}, nameOfArr(p.name)))));
    return h('section.pp-section.coop-people', {},
      h('h2', {}, t('coopPeopleTitle'), h('span.pp-count', {}, t('coopPeopleCount', { count: n }))),
      got.length || b.next ? h('p.pp-muted', {}, [...got, b.next ? t('coopBadgeNext', { count: b.next }) : ''].filter(Boolean).join(' · ')) : null,
      n ? grid : h('p.pp-muted', {}, t('coopPeopleEmpty')));
  };

  // ---------- feed card
  const feedCard = (): HTMLElement | null => {
    if (client.state !== 'joined') return null;
    let best: Peer | null = null, bd = ct.feedPeopleM;
    for (const p of visiblePeers()) {
      const d = peerDist(p);
      if (d <= bd) {
        bd = d;
        best = p;
      }
    }
    if (!best) return null;
    const p = best, name = env.nameOf(p.name);
    return h('div.coop-feed-card', {},
      h('span.coop-feed-label', {}, t('coopFeedLabel')),
      h('span.coop-feed-text', {}, t('coopDistance', { name, meters: Math.round(bd / 10) * 10 })),
      h('button.coop-btn.primary', { type: 'button', onclick: () => {
        const q = peerPos(p);
        if (q && navPoint('coop:peer', name, q.x, q.y)) phone.phone.close();
      } }, t('coopGo')));
  };

  const api: SocialApi = {
    race: null,
    horn: (nowMs) => nowMs < hornUntil,
    honk,
    update,
    bubble: (slot, nowMs) => {
      const b = bubbles.get(slot);
      return b && b.until >= nowMs ? b.text : null;
    },
    honking: (slot, nowMs) => {
      const p = client.peers.get(slot);
      return !!p && nowMs - p.hornAt < 1500;
    },
    tagRects: new Map(),
    tap(x, y) {
      for (const [slot, r] of api.tagRects) {
        if (x >= r.x && x <= r.x + r.w && y >= r.y && y <= r.y + r.h) {
          openPeer(slot);
          return true;
        }
      }
      return false;
    },
    settings,
    peopleSection,
    feedCard,
    openWheel,
    onHonk: [],
    wheelExtra: [],
    isContact,
    goSpot: (i) => goThing({ kind: ThingKind.THING_SPOT, index: i }),
    onAccept: [],
    pay: (kind, p) => {
      if (!loop) return 0;
      const day = Math.floor(client.nowS() / 86400);
      const last = loop.book.pay({ by: 'player', op: 'coop', kind, peer: hex(p.id), day });
      lists.writeEco(loop.book.eco.coop);
      void loop.save();
      return last.amount;
    },
    playedWith: (k) => playedWith.add(k),
    payMeet: (hour, cars) => {
      if (!loop) return 0;
      const day = Math.floor(client.nowS() / 86400);
      const last = loop.book.pay({ by: 'player', op: 'coop', kind: 'meet', peer: `meet:${hour}`, day, cars });
      lists.writeEco(loop.book.eco.coop);
      void loop.save();
      return last.amount;
    },
    goLandmark: (i) => goThing({ kind: ThingKind.THING_LANDMARK, index: i }),
    card: showCard,
    crewExtra: [],
    refreshSettings: () => refreshSettings(),
  };
  return api;
}
