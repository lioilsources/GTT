// Races in client W (specs/raceworld.md, M28-R2): tracks from races.pb, announce (Races app,
// start marker, debug panel, ?race=<id>), staging cut, grid, lights, the run with the session of
// session.ts, the computer drivers as ghosts (or derby bodies), the HUD, results, rewards and the
// save. Alone against the computer through LocalRaceHost; with Spolu on protocol 6 through the
// Spolu host (spolu.ts, specs/raceworld.md v2 "Závod Spolu"): offers, the pill, joining, derby
// between people and the end from RaceEnd.
import { Box, type Body, type Contact, type Fixture } from 'planck';

import type { CarFleet } from '../cars/fleet';
import { Autopilot } from '../drive/autopilot';
import { CAT_BUILDINGS, CAT_CAR, CAT_TRAM } from '../drive/car';
import { RoutePath } from '../drive/route';
import type { DriveWorld } from '../drive/driveWorld';
import type { CoopClient, RaceIn } from '../coop/client';
import type { RaceInvite } from '../coop/socialUi';
import { nameText, nameWords } from '../coop/names';
import type { MessageKey } from '../gen/i18n';
import { carIdValues, cityIdValues } from '../gen/ids';
import type { CarSpec, SaveRace } from '../gen/schema';
import { tokens } from '../gen/tokens';
import type { Tuning } from '../gen/tuning';
import type { LoopApi } from '../loop';
import { readRace } from '../loop/economy';
import { normalizeSave, saveConfig } from '../loop/save';
import type { SaveStore } from '../loop/store';
import { h } from '../minigames/dom';
import type { WorldMinigame } from '../minigames/api';
import { overlays } from '../pause';
import { registerPhoneApp, type PhoneApi } from '../phone';
import type { NavTarget } from '../phone/nav';
import { CoopView, type GhostCar } from '../render/coopView';
import type { WorldView } from '../render/worldView';
import { drunkInput } from '../shops/shops';
import type { TrafficSwitch } from '../traffic/trafficSwitch';
import { decodeRaces, type PackSource } from '../world/citypack';
import type { City } from '../world/model';
import { drawAiLabels, drawCpBar, drawEdgeArrow, drawLightsHud, drawPointer, drawSmoke, drawStart, drawBarriers, drawTrackLine, type DrawFrame } from './draw';
import { LocalRaceHost, type RaceHost } from './host';
import { gapToLeader, raceNames, RaceHud, showResults, towerRows } from './hud';
import { applyOutcome, gapText, licencePts, raceOutcome, raceTime, utcDay } from './results';
import { installTrophies } from './cups';
import { raceAward, raceTier, type RaceRow } from './rules';
import { RaceSession, type AiPose, type RaceEvent } from './session';
import { hexId, OUTS, PHASES, SpoluRaceHost, type RaceOpenInfo, type RaceRecordInfo } from './spolu';
import { raceAudioWake, raceTone } from './sound';
import { nextTurn, raceTurns, trackLeft, type RaceTurn } from './turns';
import { layerGroup, raceConfig, trackDef, type Pose, type TrackDef } from './track';

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

/** localStorage of the race day state (economy v6) and the Settings switch of offers. */
export const RACE_ECO_KEY = 'metropole:raceEco';
export const RACE_OFFERS_KEY = 'metropole:raceOffers';

export interface RaceEnv {
  city: City;
  tuning: Tuning;
  t: T;
  drive: DriveWorld;
  fleet: CarFleet;
  phone: PhoneApi;
  loop: LoopApi;
  view: WorldView;
  trafficSwitch: TrafficSwitch;
  police: { readonly wantedLevel: number; clearRoadblock(): void };
  source: PackSource;
  hud: HTMLElement;
  specs: ReadonlyMap<string, CarSpec>;
  /** Ghosts of Spolu this frame (the 3D shapes draw ours after them). */
  coopGhosts: () => readonly GhostCar[];
  params: URLSearchParams;
  debug: boolean;
  store: { getItem(k: string): string | null; setItem(k: string, v: string): void } | null;
  /** After the car was moved (spawned): the view rebuilds the car mesh and snaps the camera. */
  onMoved(): void;
  /** Spolu (R4): the client when there is one; races go through the server on protocol 6. */
  coop?: () => CoopClient | null;
  /** Spolu card slot (one card at a time); returns its close, or null without Spolu. */
  coopCard?: (el: HTMLElement, seconds: number) => (() => void) | null;
}

export interface RaceApi {
  readonly tracks: readonly TrackDef[];
  /** A race is announced and not yet closed (the loop sees a world game). */
  readonly active: boolean;
  readonly session: RaceSession | null;
  /** Ids of the last results in order (smoke tests: both browsers of a Spolu race agree). */
  readonly lastResult: readonly string[] | null;
  /** Announces a race on a track (by index); false when it cannot start now. */
  announce(track: number, collisions: boolean, opts?: { debug?: boolean }): boolean;
  /** Once per frame after the drive step: stepDt = world dt (0 paused), dt = real dt. */
  update(stepDt: number, dt: number): void;
  /** After the controls: holds the car on the grid (and wrecked). */
  brake(): void;
  draw(ctx: CanvasRenderingContext2D, w: number, h: number): void;
  /** Back to the last checkpoint (raceToTrack); false when not racing. */
  toTrack(): boolean;
  /** A rescue or water fall during a race (no tow fee): the last checkpoint, or the staging point before the run. */
  rescue(): boolean;
  giveUp(): void;
  /** Settings block "Nabídky závodů". */
  settings(): HTMLElement;
  /** Debug panel rows: one announce button per track. */
  debugEl(): HTMLElement;
  /** v9: INVITE_RACE with a track (specs/raceworld.md v3 "Pozvánka na závod"). */
  readonly invite: RaceInvite;
  /** Passport page "Závody" (specs/racecups.md). */
  passportPage(): HTMLElement;
  /** Cups of this city on the garage shelf; null without cups. */
  shelfSection(): HTMLElement | null;
  /** Spolu hook: the player holds the record of UTC `day` (counts race.held once a day). */
  noteDayRecord(day: number): void;
}

export async function installRace(env: RaceEnv): Promise<RaceApi> {
  const { city, tuning, t, drive, phone, loop, view } = env;
  const rt = tuning.race;
  // ---------- tracks (races.pb; none in an older pack or a city without races.yaml)
  const halfWidthAt = (x: number, y: number): number | null => {
    const hit = city.graph.near(x, y, rt.viaSearchM).filter((e) => e.edge.kept).sort((a, b) => a.dist - b.dist)[0];
    return hit ? hit.edge.width / 2 : null;
  };
  const tracks: TrackDef[] = await env.source.read('races.pb')
    .then((b) => decodeRaces(b))
    .then((r) => r.items.map((x, i) => trackDef(x, i, rt, halfWidthAt)))
    .catch((): TrackDef[] => []);
  // Junctions of a track (specs/raceworld.md v5), found once when it is first raced.
  const turnsOf = new Map<string, RaceTurn[]>();
  const turns = (d: TrackDef): RaceTurn[] => {
    let v = turnsOf.get(d.id);
    if (!v) turnsOf.set(d.id, (v = raceTurns(d.geom, city.graph, rt)));
    return v;
  };
  const title = (d: TrackDef): string => {
    const k = `race_${d.id}_title` as MessageKey;
    const s = t(k);
    return s === k ? d.id : s;
  };

  // ---------- save part, licence over all cities
  let racePart: SaveRace = loop.savedRace;
  let othersPts = 0;
  // Race parts of the other cities (licence, trophies; specs/racecups.md).
  const othersRace = new Map<string, SaveRace>();
  const loadOthers = async (store: SaveStore): Promise<void> => {
    let sum = 0;
    for (const id of cityIdValues) {
      if (id === city.id) continue;
      const raw = await store.read(id).catch(() => null);
      if (raw === null || raw === undefined) continue;
      const part = normalizeSave(saveConfig(tuning, id, carIdValues), raw).race;
      if (part) othersRace.set(id, part);
      sum += licencePts([part]);
    }
    othersPts = sum;
  };
  void loadOthers(loop.store);
  loop.race = () => racePart;
  const licence = (): number => othersPts + licencePts([racePart]);
  const tierName = (tier: number): string => t(`raceTier${Math.max(0, Math.min(4, tier))}` as MessageKey);
  const trophies = installTrophies({
    t, city: city.id, store: env.store, podiumPhotosMax: rt.podiumPhotosMax, podiumConfetti: rt.podiumConfetti,
    current: () => racePart, others: () => othersRace,
    licence: () => t('raceLicense', { tier: tierName(raceTier(rt.license, licence())), pts: licence() }),
  });

  // ---------- names of the computer drivers (Spolu word lists, always with raceAiTag)
  const words = nameWords(tuning.coop.nameNumMax);
  let aiNames: string[] = [];
  // The local player id stays after the host closes (results); Spolu players keep their own ids.
  let meId = 'me';
  // Names of the people in a Spolu race (RaceField), by P0 id.
  const humanNames = new Map<string, string>();
  const nameOf = (r: { id: string; ai: number }): string => (r.ai < 0 ? (r.id === meId ? t('raceYou') : humanNames.get(r.id) ?? r.id) : aiNames[r.ai] ?? r.id);
  const setAiNames = (seed: number, ks: number[]): void => {
    aiNames = raceNames(seed, ks, words.adjectives, words.nouns)
      .map((n) => `${t(`coopAdj_${n.adj}` as MessageKey)} ${t(`coopNoun_${n.noun}` as MessageKey)}`);
  };

  // ---------- state
  let host: RaceHost | null = null;
  let session: RaceSession | null = null;
  let def: TrackDef | null = null;
  let collisions = false;
  let lastCollisions = false;
  let results: { close(): void } | null = null;
  let releaseResults: (() => void) | null = null;
  let cutting = false;
  let navOn = false;
  let clock = 0;
  const ais: AiPose[] = [];

  const hud = new RaceHud(t, env.hud);
  const coopView = new CoopView(view.scene, tuning, env.specs);
  coopView.terrain = city.terrain;
  const ghosts: GhostCar[] = [];

  // ---------- context buttons: announce at a start, back to the track
  const announceBtn = h('button.round', { id: 'race-announce', type: 'button', hidden: true }, t('raceAnnounce'));
  const trackBtn = h('button.round', { id: 'race-track', type: 'button', hidden: true }, t('raceToTrack'));
  const ctxBox = h('div', { style: { position: 'absolute', left: '50%', transform: 'translateX(-50%)', bottom: 'calc(env(safe-area-inset-bottom) + 20px)', display: 'flex', gap: '8px', pointerEvents: 'auto' } }, announceBtn, trackBtn);
  env.hud.append(ctxBox);
  let markerTrack = -1;
  announceBtn.addEventListener('click', () => {
    raceAudioWake();
    if (markerTrack >= 0) api.announce(markerTrack, lastCollisions);
  });
  trackBtn.addEventListener('click', () => api.toTrack());
  // The phone is the pause menu (specs/flow.md): "Vzdát závod" on its home screen during a race.
  const giveUpBtn = h('button.phone-action', { type: 'button', hidden: true, onclick: () => {
    phone.phone.close();
    api.giveUp();
  } }, t('raceGiveUp'));
  phone.phone.homeActions.push(giveUpBtn);

  // The race is a world game for the loop: no minigame, camera, garage, shop, booth, taxi or metro.
  const worldGame: WorldMinigame = { get active() {
    return host !== null;
  }, start: () => {} };
  (loop.worldGames as Record<string, WorldMinigame>)['race'] = worldGame;

  // ---------- derby bodies of the computer drivers (and of the other people, from PEER_KEY on)
  const PEER_KEY = 1000;
  const bodies = new Map<number, { body: Body; fixture: Fixture }>();
  const t2 = tuning.traffic, hlAi = (t2.carLengthM * tuning.carScale) / 2, hwAi = (t2.carWidthM * tuning.carScale) / 2;
  const bodyOf = (k: number): { body: Body; fixture: Fixture } => {
    let b = bodies.get(k);
    if (!b) {
      const body = drive.world.createBody({ type: 'kinematic', position: { x: 0, y: 0 }, angle: 0 });
      const fixture = body.createFixture({ shape: new Box(hlAi, hwAi), friction: tuning.drive.carFriction, restitution: tuning.drive.carRestitution, filterCategoryBits: CAT_TRAM, filterMaskBits: 0 });
      body.setUserData(k >= PEER_KEY ? { racePeer: '' } : { raceAi: k });
      bodies.set(k, (b = { body, fixture }));
    }
    return b;
  };
  const dropBodies = (): void => {
    for (const b of bodies.values()) drive.world.destroyBody(b.body);
    bodies.clear();
  };
  const onContact = (c: Contact): void => {
    const s = session;
    if (!s || !s.state.collisions) return;
    const fa = c.getFixtureA(), fb = c.getFixtureB();
    const pb = drive.car.body;
    const mine = fa.getBody() === pb ? fa : fb.getBody() === pb ? fb : null;
    if (!mine) return;
    const other = mine === fa ? fb : fa;
    const n0 = c.getWorldManifold(null)?.normal;
    const vp = pb.getLinearVelocity();
    if (other.getFilterCategoryBits() === CAT_BUILDINGS) {
      const into = n0 ? Math.abs(vp.x * n0.x + vp.y * n0.y) : Math.hypot(vp.x, vp.y);
      const dv = Math.round(into * 10);
      if (dv >= rt.derby.dvMin) s.contactWall(dv);
      return;
    }
    const ud = other.getBody().getUserData() as { raceAi?: number; racePeer?: string } | null;
    if (!ud || (ud.raceAi === undefined && ud.racePeer === undefined)) return;
    const va = other.getBody().getLinearVelocity();
    // Normal from the player towards the driver.
    let nx = n0?.x ?? 0, ny = n0?.y ?? 0;
    if (mine !== fa) {
      nx = -nx;
      ny = -ny;
    }
    if (nx === 0 && ny === 0) {
      const d = other.getBody().getPosition(), p = pb.getPosition();
      const l = Math.hypot(d.x - p.x, d.y - p.y) || 1;
      nx = (d.x - p.x) / l;
      ny = (d.y - p.y) / l;
    }
    const intoP = vp.x * nx + vp.y * ny, intoA = -(va.x * nx + va.y * ny);
    const dv = Math.round(Math.max(0, intoP + intoA) * 10);
    if (dv <= 0) return;
    if (ud.racePeer !== undefined) s.contactPeer(ud.racePeer, dv, intoP >= intoA);
    else s.contactAi(ud.raceAi!, dv, intoP >= intoA);
  };
  drive.world.on('begin-contact', onContact);

  // ---------- moves of the car
  const place = (p: Pose): void => {
    drive.spawn(p.x, p.y, p.heading);
    env.police.clearRoadblock();
    env.onMoved();
  };
  const startTarget = (d: TrackDef): NavTarget => {
    const g0 = d.grid[0]!;
    const hit = city.graph.near(g0.x, g0.y, rt.viaSearchM).filter((e) => e.edge.kept).sort((a, b) => a.dist - b.dist)[0];
    return { id: `race:${d.id}`, name: t('raceNavStart'), edge: hit?.edge.index ?? 0, parkX: Math.round(g0.x * 10), parkY: Math.round(g0.y * 10) };
  };
  /** The staging cut (spec "Nájezd"): a card for travel.cut_s, the move under it (the race clock waits). */
  const cut = (p: Pose, then: () => void): void => {
    cutting = true;
    const release = overlays.open('travel');
    const card = h('div.travel-cut', {}, h('div.travel-cut-icon', {}, '⚑'), h('div.travel-cut-line', {}), h('div', {}, t('raceStaging')));
    document.body.append(card);
    place(p);
    setTimeout(() => {
      card.remove();
      release();
      cutting = false;
      then();
    }, tuning.travel.cutS * 1000);
  };

  // ---------- announce
  const busyReason = (): MessageKey | null => {
    if (host) return 'raceBusy';
    if (env.police.wantedLevel > 0) return 'raceWantedBlock';
    if (loop.busy || loop.inWorldGame) return 'raceBusy';
    return null;
  };

  const announce = (index: number, coll: boolean, opts: { debug?: boolean } = {}): boolean => {
    const d = tracks[index];
    if (!d) return false;
    const why = busyReason();
    if (why) {
      phone.toast(t(why));
      return false;
    }
    const room = roomRace();
    if (room) {
      // One race per room (spec v2): join the open one instead, or wait for it to end.
      if (room.phase === 'open') return join(room);
      phone.toast(t('raceBusy'));
      return false;
    }
    raceAudioWake();
    closeResults();
    lastCollisions = coll;
    const seed = (Math.random() * 0x100000000) >>> 0;
    const tier = raceTier(rt.license, licence());
    const c = spoluClient();
    const h0 = c ? newSpolu(c, d) : new LocalRaceHost(raceConfig(tuning, d.p0));
    h0.announce({ track: d.index, laps: d.laps, collisions: coll, fp: d.fp, tier, seed });
    if (h0.race.s.last !== 'ok') return false;
    setAiNames(seed, h0.race.s.entries.filter((e) => e.ai >= 0).map((e) => e.ai));
    begin(d, h0, coll, opts);
    return true;
  };

  /** The race state starts (own announce, or the field of a joined Spolu race names the player). */
  const begin = (d: TrackDef, h0: RaceHost, coll: boolean, opts: { debug?: boolean } = {}): void => {
    closeResults();
    closeOffer();
    def = d;
    collisions = coll;
    host = h0;
    meId = h0.me;
    const rec = racePart.records[d.id];
    session = new RaceSession(d, rt, h0, rec ? { ms: rec.ms } : null);
    clock = 0;
    env.trafficSwitch.suppressed = true;
    drive.onRail = (out) => {
      const dv = Math.round(out * 10);
      if (dv >= rt.derby.dvMin) session?.contactWall(dv);
    };
    phone.phone.close();
    phone.cancelNav();
    hud.say(`${title(d)} · ${t('raceTrackInfo', { km: (d.lengthM / 1000).toFixed(1), laps: d.laps })}`, tuning.nav.toastS);
    if (opts.debug) {
      // ?race / debug panel: straight onto the front grid slot (no staging).
      place(d.grid[0]!);
      return;
    }
    const ok = phone.navigateTo(startTarget(d), true);
    const far = !ok || phone.nav.remaining > rt.stageFarM;
    if (far) {
      phone.cancelNav();
      cut(d.staging, () => {
        if (session && !session.over) navOn = phone.navigateTo(startTarget(d), true);
      });
    } else navOn = true;
  };

  // ---------- Spolu (R4, spec v2 "Závod Spolu")
  let lostAt = -1;
  const ownRaces = new Set<number>();
  let lastResult: string[] | null = null;
  let lastBoard: CoopClient['board'] = null;
  /** A joined race waiting for the field that names the player. */
  let pending: { h: SpoluRaceHost; d: TrackDef; coll: boolean } | null = null;
  const offered = new Set<number>();
  let offerClose: (() => void) | null = null;
  let offerRace = 0;
  const closeOffer = (): void => {
    offerClose?.();
    offerClose = null;
    offerRace = 0;
  };
  const spoluClient = (): CoopClient | null => {
    const c = env.coop?.() ?? null;
    return c && c.racesOn ? c : null;
  };
  const newSpolu = (c: CoopClient, d: TrackDef): SpoluRaceHost => new SpoluRaceHost(
    raceConfig(tuning, d.p0),
    { serverNowMs: () => c.serverNowMs(), send: (m) => void c.sendRace(m) },
    hexId(c.identityId()),
    rt.derby.dmgRateS * 1000,
    rt.derby.hitEchoMs,
  );
  const openInfo = (v: NonNullable<CoopClient['raceOpen']>): RaceOpenInfo => ({
    race: v.race, track: v.track, startMs: Number(v.startMs), from: v.from, laps: v.laps, collisions: v.collisions, fp: v.fp,
    phase: PHASES[v.phase] ?? 'none', people: v.people,
  });
  /** The race of the room the player is not in (RaceOpen), or null. */
  const roomRace = (): RaceOpenInfo | null => {
    const c = spoluClient();
    if (!c || !c.raceOpen) return null;
    const o = openInfo(c.raceOpen);
    // Racers get no RaceOpen updates of their own race: a race the player was in is never offered,
    // and an open one past its entry time counts as running.
    if (o.phase === 'none' || o.phase === 'done' || ownRaces.has(o.race)) return null;
    if (o.phase === 'open' && c.serverNowMs() >= o.startMs - rt.gatherS * 1000) o.phase = 'gather';
    if (host instanceof SpoluRaceHost && host.id === o.race) return null;
    if (pending && pending.h.id === o.race) return null;
    return o;
  };
  const refuseKey = (r: number): 'busy' | 'full' | 'pack' | 'closed' => (r === 2 ? 'full' : r === 3 ? 'pack' : r === 4 ? 'closed' : 'busy');
  const refuseToast = (why: 'busy' | 'full' | 'pack' | 'closed'): void =>
    phone.toast(t(why === 'full' ? 'raceFull' : why === 'pack' ? 'raceUpdateCity' : 'raceBusy'));

  /** Joins the open race of the room (raceGo, the pill, the Races app). */
  const join = (o: RaceOpenInfo): boolean => {
    const c = spoluClient();
    const d = tracks[o.track];
    if (!c || o.phase !== 'open') return false;
    if (!d || d.fp !== o.fp) {
      phone.toast(t('raceUpdateCity'));
      return false;
    }
    const why = busyReason();
    if (why || pending) {
      phone.toast(t(why ?? 'raceBusy'));
      return false;
    }
    raceAudioWake();
    closeOffer();
    const h0 = newSpolu(c, d);
    h0.join(o, raceTier(rt.license, licence()));
    pending = { h: h0, d, coll: o.collisions };
    return true;
  };

  const recordToast = (r: RaceRecordInfo | null, h0: SpoluRaceHost): void => {
    const e = h0.race.s.entries.find((x) => x.id === h0.me && x.ai < 0);
    if (!r || !e || e.ms < 0) return;
    const all = !!r.all && r.all.id === h0.me && r.all.ms === e.ms;
    const day = !!r.day && r.day.id === h0.me && r.day.ms === e.ms;
    if (all) phone.toast(t('raceRecordAll'));
    else if (day) phone.toast(t('raceRecordDay'));
    // Record holder trophy (specs/racecups.md): a day with the record of the day counts once.
    if (all || day) api.noteDayRecord(utcDay(Date.now()));
  };

  const onRaceMsg = (m: RaceIn, c: CoopClient): void => {
    const own = host instanceof SpoluRaceHost ? host : null;
    const targets = [own, pending?.h ?? null].filter((x): x is SpoluRaceHost => x !== null);
    const fit = (race: number): SpoluRaceHost | null => targets.find((x) => x.id === race || x.id === 0) ?? null;
    switch (m.case) {
      case 'raceOpen': {
        const o = openInfo(m.value);
        const h0 = targets.find((x) => x.id === o.race) ?? (own && own.id === 0 && o.from === c.slot ? own : null);
        h0?.onOpen(o);
        if (!h0 && o.phase === 'none' && offerRace === o.race) closeOffer();
        break;
      }
      case 'raceRefuse': {
        const h0 = fit(m.value.race);
        if (!h0) break;
        const why = refuseKey(m.value.reason);
        h0.onRefuse(m.value.race, why);
        refuseToast(why);
        if (pending?.h === h0) pending = null;
        break;
      }
      case 'raceField': {
        const v = m.value;
        const h0 = fit(v.race);
        if (!h0) break;
        h0.onField({
          race: v.race, ai: v.ai, level: v.level, seed: v.seed, startMs: Number(v.startMs), laps: v.laps,
          racers: v.racers.map((r) => ({ id: hexId(r.id), slot: r.slot, tier: r.tier, grid: r.grid, name: r.name ? { adj: r.name.adj, noun: r.name.noun, num: r.name.num } : null })),
        });
        for (const r of h0.racers) if (r.name) humanNames.set(r.id, nameText(t, r.name));
        if (v.ai > 0) setAiNames(v.seed, Array.from({ length: v.ai }, (_, k) => k));
        if (pending?.h === h0 && h0.racers.some((r) => r.id === h0.me)) {
          const p = pending;
          pending = null;
          begin(p.d, p.h, p.coll);
        }
        break;
      }
      case 'raceState':
        if (own && own.id !== 0) own.onState(m.value.rows.map((r) => ({ i: r.i, lap: r.lap, cp: r.cp, cpMs: r.cpMs, ms: r.ms, best: r.best, out: OUTS[r.out] ?? '', hp: r.hp, td: r.td, wCps: r.wCps, wMs: r.wMs })));
        break;
      case 'raceHit':
        if (own && own.id === m.value.race) own.onHit(m.value.k, m.value.ms, m.value.dv, m.value.by);
        break;
      case 'raceEnd': {
        if (!own || own.id !== m.value.race) break;
        const rec = m.value.record;
        const info: RaceRecordInfo | null = rec ? {
          track: rec.track,
          day: rec.day ? { id: hexId(rec.day.id), name: rec.day.name ?? null, ms: rec.day.ms, lapMs: rec.day.lapMs } : null,
          all: rec.all ? { id: hexId(rec.all.id), name: rec.all.name ?? null, ms: rec.all.ms, lapMs: rec.all.lapMs } : null,
        } : null;
        own.onEnd({ race: m.value.race, order: m.value.order, record: info, endMs: Number(m.value.endMs) });
        recordToast(info, own);
        break;
      }
    }
  };

  /** Spolu each frame: messages, lost link, the offer card and the pill. */
  const spoluFrame = (): void => {
    const c = env.coop?.() ?? null;
    if (!c) return;
    for (const m of c.raceIn.splice(0)) onRaceMsg(m, c);
    if (host instanceof SpoluRaceHost && !host.lost) {
      // Link gone for longer than the server's away limit: finish locally (spec "Výpadek spojení").
      if (c.racesOn) lostAt = -1;
      else if (lostAt < 0) lostAt = performance.now();
      else if (performance.now() - lostAt > rt.awayS * 1000) host.lost = true;
    }
    if (c.board !== lastBoard) {
      lastBoard = c.board;
      appRefresh?.();
    }
    const o = session || pending ? null : roomRace();
    const left = o ? o.startMs - c.serverNowMs() : 0;
    pill.hidden = !o || o.phase !== 'open';
    if (o && o.phase === 'open') {
      const d = tracks[o.track];
      pill.textContent = t('racePill', { track: d ? title(d) : String(o.track), time: raceTime(Math.max(0, left)).replace(/\.\d$/, '') });
      const offersOn = (env.store?.getItem(RACE_OFFERS_KEY) ?? '1') !== '0';
      const calm = !loop.busy && !loop.inWorldGame && !phone.phone.isOpen && !overlays.paused;
      // An invitation card to this track is up (v3): no offer card over it.
      const invited = invitedTo !== null && invitedTo.track === o.track && performance.now() - invitedTo.at < tuning.coop.inviteShowS * 1000;
      if (invited) offered.add(o.race);
      if (offersOn && calm && d && !offered.has(o.race) && left > rt.gatherS * 1000) {
        offered.add(o.race);
        const card = h('div.coop-card.race-offer', {},
          h('div.coop-card-title', {}, t('raceOfferTitle', { track: title(d) }), o.collisions ? ` · ${t('raceCollisions')}` : ''),
          h('div', {}, t('raceOfferBody', { km: (d.lengthM / 1000).toFixed(1), laps: o.laps, time: raceTime(left).replace(/\.\d$/, '') })),
          h('div.coop-row', {},
            h('button.coop-btn.primary.race-go', { type: 'button', onclick: () => {
              closeOffer();
              join(o);
            } }, t('raceGo')),
            h('button.coop-btn.race-notnow', { type: 'button', onclick: () => closeOffer() }, t('raceNotNow'))));
        offerRace = o.race;
        offerClose = env.coopCard?.(card, Math.max(1, Math.floor((left - rt.gatherS * 1000) / 1000))) ?? null;
      }
    } else if (offerClose) closeOffer();
  };
  const pill = h('button.pill.race-room-pill', { type: 'button', hidden: true, onclick: () => {
    const o = roomRace();
    if (o) join(o);
  } });
  env.hud.append(pill);

  const closeResults = (): void => {
    results?.close();
    results = null;
    releaseResults?.();
    releaseResults = null;
  };

  /**
   * Debug (`?racepilot` with `?debug`): the bench autopilot (specs/bench.md) drives the race from
   * the grid slot over all laps, for checking whole races in the browser.
   */
  const startPilot = (): void => {
    const s = session, d = def;
    if (!s || !d) return;
    const g = d.geom, c = drive.car, pts: number[] = [c.x, c.y];
    const step = 4;
    for (let x = 0; x <= s.state.laps * g.length + 60; x += step) {
      const p = g.at(x);
      pts.push(p.x, p.y);
    }
    // Faster than the bench cruise, so the pilot can keep up with the computer drivers.
    const fast = Object.assign(Object.create(Object.getPrototypeOf(tuning) as object) as Tuning, tuning, {
      speedMps: { ...tuning.speedMps, cruise: tuning.speedMps.cruise * 2 },
      bench: { ...tuning.bench, cornerSpeedMps: tuning.bench.cornerSpeedMps * 1.4 },
    });
    const pilot = new Autopilot(new RoutePath(Float64Array.from(pts), 1), fast);
    drive.beforeStep = (dt) => {
      if (!session || session.over || (session.me?.ms ?? -1) >= 0) {
        drive.beforeStep = null;
        return;
      }
      pilot.step(drive, drive.input, dt);
      drive.input.boost = true;
    };
  };

  /** Ends the race state: the track opens, bodies go, the HUD hides. */
  const teardown = (): void => {
    if (env.params.has('racepilot')) drive.beforeStep = null;
    if (host instanceof SpoluRaceHost && host.id > 0) ownRaces.add(host.id);
    host?.close();
    host = null;
    session = null;
    env.trafficSwitch.suppressed = false;
    drive.onRail = null;
    drive.car.topScale = 1;
    dropBodies();
    ais.length = 0;
    ghosts.length = 0;
    coopView.update(ghosts, drive.car.layer);
    hud.hideAll();
    if (navOn) phone.cancelNav();
    navOn = false;
    trackBtn.hidden = true;
    giveUpBtn.hidden = true;
  };

  // ---------- results, rewards, save (spec "Výsledky a odměny")
  const finish = (rows: RaceRow[]): void => {
    const s = session, d = def;
    if (!s || !d) return teardown();
    // Refused or gone before the field (the toast said why): no results.
    if (s.host instanceof SpoluRaceHost && rows.length === 0 && (s.host.refused || !s.host.end)) return teardown();
    const me = s.host.me;
    const lines: Array<{ text: string; up?: boolean }> = [];
    const podium = rows.slice(0, 3).map((r) => (r.id === me ? tokens.colorRaceMe : tokens.colorRaceAi));
    if (rows.length > 0) {
      const o = raceOutcome(rows, me, d.id, collisions);
      const trophiesBefore = trophies.summary();
      const before = licence();
      const aw = raceAward(s.race.c, o.place, o.finished, before);
      const r = applyOutcome(racePart, o, aw.points, rt.derby.cleanMax);
      racePart = r.race;
      lines.push({ text: t('racePoints', { points: aw.points }) });
      lines.push({ text: t('raceLicense', { tier: tierName(aw.tier), pts: aw.pts }) });
      if (aw.up) lines.push({ text: `${t('raceLicenseUp', { tier: tierName(aw.tier) })} · ${t('raceLicenseUpBody')}`, up: true });
      // Money (economy v6 op race), the day state in localStorage.
      const st = env.store;
      let eco = readRace(null);
      try {
        eco = readRace(JSON.parse(st?.getItem(RACE_ECO_KEY) ?? 'null'));
      } catch {
        eco = readRace(null);
      }
      loop.book.eco = { ...loop.book.eco, race: eco };
      const last = loop.book.pay({ by: 'player', op: 'race', place: o.place, finished: o.finished, solo: !s.host.shared, takedowns: o.takedowns, day: utcDay(Date.now()) });
      try {
        st?.setItem(RACE_ECO_KEY, JSON.stringify(loop.book.eco.race));
      } catch {
        // Full storage: the cap only holds for this session.
      }
      if (last.amount > 0) lines.push({ text: t('raceReward', { cash: last.amount }) });
      if (r.record) lines.push({ text: t('racePersonalBest'), up: true });
      // Trophies (specs/racecups.md): new ones and the podium photo.
      lines.push(...trophies.newLines(trophiesBefore));
      if (o.finished && o.place <= 3) {
        trophies.addPhoto({ t: Math.floor(Date.now() / 1000), city: city.id, track: d.id, place: o.place, cars: podium });
        lines.push({ text: t('racePodiumPhoto') });
      }
      void loop.save();
    }
    lastResult = rows.map((r) => r.id);
    const rematch = d.index, coll = collisions;
    teardown();
    releaseResults = overlays.open('result');
    results = showResults(t, {
      title: title(d), rows, me, name: nameOf, collisions: coll, lines, podium, podiumS: rt.podiumS,
      onRematch: () => {
        closeResults();
        api.announce(rematch, coll);
      },
      onDone: () => closeResults(),
    });
  };

  // ---------- events of the session
  const onEvent = (e: RaceEvent): void => {
    const s = session!;
    switch (e.kind) {
      case 'place':
        place(e.pose);
        if (e.why === 'cut') hud.say(t('raceOffTrack'), tuning.nav.toastS);
        break;
      case 'grid':
        if (navOn) phone.cancelNav();
        navOn = false;
        hud.say(t('raceOnGrid'), tuning.nav.toastS);
        break;
      case 'light':
        raceTone(rt.beepHz, rt.beepMs);
        break;
      case 'go':
        raceTone(rt.goHz, rt.goMs);
        if (env.debug && env.params.has('racepilot')) startPilot();
        if (navOn) phone.cancelNav();
        navOn = false;
        break;
      case 'cp':
        if (e.split !== null) hud.say(t(e.vs === 'leader' ? 'raceSplitLeader' : 'raceSplitBest', { delta: gapText(e.split) }), tuning.nav.toastS);
        break;
      case 'lap':
        if (e.lap < s.state.laps) hud.say(`${t('raceLap', { lap: e.lap + 1, laps: s.state.laps })} · ${raceTime(e.lapMs)}`, tuning.nav.toastS);
        break;
      case 'fastest':
        if (s.state.phase === 'run') phone.toast(t('raceFastestLap', { name: nameOf(s.state.entries.find((x) => x.id === e.id) ?? { id: e.id, ai: -1 }), time: raceTime(e.ms) }));
        break;
      case 'finish':
        hud.say(t('raceFinish', { place: e.place }), tuning.nav.toastS * 2);
        break;
      case 'wrecked':
        hud.say(t('raceWrecked'), tuning.nav.toastS);
        break;
      case 'takedown':
        phone.toast(t('raceTakedown', { name: aiNames[e.k] ?? '' }));
        break;
      case 'over':
        finish(e.rows);
        break;
      default:
        break;
    }
  };

  // ---------- per frame
  const update = (stepDt: number, dt: number): void => {
    hud.tick(dt);
    spoluFrame();
    const s = session;
    if (!s) {
      // Start marker: the context action near a start line.
      markerTrack = -1;
      if (!loop.busy && !loop.inWorldGame && !phone.phone.isOpen && env.police.wantedLevel === 0) {
        const c = drive.car;
        for (const d of tracks) {
          const s0 = d.cps[0]!;
          if (layerGroup(c.layer) === layerGroup(s0.layer) && Math.hypot(c.x - s0.x, c.y - s0.y) <= rt.markerM) {
            markerTrack = d.index;
            break;
          }
        }
      }
      announceBtn.hidden = markerTrack < 0;
      if (markerTrack >= 0) announceBtn.textContent = `${t('raceAnnounce')} · ${title(tracks[markerTrack]!)}`;
      trackBtn.hidden = true;
      return;
    }
    announceBtn.hidden = true;
    const c = drive.car;
    if (!cutting) {
      s.step(stepDt * 1000, { x: c.x, y: c.y, heading: c.heading, speed: c.speed, layer: c.layer });
      clock += stepDt;
      for (const e of s.drain()) {
        onEvent(e);
        if (!session) return;
      }
    }
    const st = s.state;
    // Derby: slower with damage; bodies of the drivers in the player's layer after the grace.
    drive.car.topScale = s.topScale(rt.derby.hp, rt.derby.slowFrom, rt.derby.slowPm);
    ais.length = 0;
    ais.push(...s.aiPoses());
    const solid = collisions && st.phase === 'run' && s.ms >= rt.derby.graceS * 1000;
    for (const a of ais) {
      if (!collisions) break;
      const b = bodyOf(a.k);
      b.body.setTransform({ x: a.x, y: a.y }, a.heading);
      b.body.setLinearVelocity({ x: Math.cos(a.heading) * a.speed, y: Math.sin(a.heading) * a.speed });
      const on = solid && !a.hidden && a.layer === c.layer;
      b.fixture.setFilterData({ groupIndex: 0, categoryBits: CAT_TRAM, maskBits: on ? CAT_CAR : 0 });
    }
    // Derby between people: the other racers as bodies at their last pose, extrapolated a little;
    // a stale pose is a ghost (no teleport hits). Their own client counts their damage.
    const cl = env.coop?.() ?? null;
    if (collisions && cl && s.host instanceof SpoluRaceHost) {
      const ids = new Map(s.host.racers.map((r, i) => [r.id, i]));
      for (const p of cl.peers.values()) {
        const id = hexId(p.id), i = ids.get(id);
        const pose = p.track.latest;
        if (i === undefined || id === s.host.me || !pose) continue;
        const b = bodyOf(PEER_KEY + i);
        (b.body.getUserData() as { raceAi?: number; racePeer?: string }).racePeer = id;
        const age = cl.localMs - p.track.latestAt;
        const ex = Math.max(0, Math.min(age, rt.derby.extrapMs)) / 1000;
        const cx = Math.cos(pose.heading), cy = Math.sin(pose.heading);
        b.body.setTransform({ x: pose.x + cx * pose.speed * ex, y: pose.y + cy * pose.speed * ex }, pose.heading);
        b.body.setLinearVelocity({ x: cx * pose.speed, y: cy * pose.speed });
        const on = solid && age <= rt.derby.staleMs && pose.layer === c.layer;
        b.fixture.setFilterData({ groupIndex: 0, categoryBits: CAT_TRAM, maskBits: on ? CAT_CAR : 0 });
      }
    }
    // Ghosts: the computer drivers as cars of Spolu without a ring.
    ghosts.length = 0;
    for (const a of ais) {
      if (a.hidden) continue;
      ghosts.push({
        x: a.x, y: a.y, heading: a.heading, layer: a.layer, alpha: collisions ? 1 : rt.aiAlpha,
        car: (a.k * 3 + 1) % carIdValues.length, paint: (a.k % 6) + 1, wheels: 0, decal: 0, color: 0, party: false, braking: false, ring: false,
      });
    }
    coopView.night = false;
    coopView.sprites = view.sprites;
    coopView.ringsOnly = view.shapesOn;
    coopView.update(ghosts, c.layer);
    view.shapePeers = [...env.coopGhosts(), ...ghosts];
    // ---- HUD
    trackBtn.hidden = !(st.phase === 'run' && !s.over && (s.me?.ms ?? 0) < 0 && (s.me?.out ?? '') === '');
    giveUpBtn.hidden = s.over;
    const rows = s.rows;
    const me = s.host.me;
    if (st.phase === 'gather' || st.phase === 'open') {
      const left = st.t0 - rt.lightsS * 1000 - s.host.now();
      hud.pill(null, (s.me?.grid ?? -1) >= 0 ? t('raceOnGrid') : t('raceToGrid', { time: raceTime(Math.max(0, left)).replace(/\.\d$/, '') }));
      hud.towerView(null, me, nameOf, () => '');
    } else if (st.phase === 'lights') {
      hud.pill(null, t('raceOnGrid'));
    } else if (rows.length > 0) {
      const mine = rows.find((r) => r.id === me);
      const e = s.me;
      const win = s.windowLeft();
      let sub: { text: string; cls: string } | null = null;
      if (win >= 0 && e && e.ms < 0) sub = { text: t('raceFinishWindow', { time: raceTime(win) }), cls: 'behind' };
      hud.pill({
        pos: mine?.place ?? rows.length, total: rows.length, lap: e?.lap ?? 0, laps: st.laps, ms: e && e.ms >= 0 ? e.ms : s.ms, sub,
        damage: collisions ? (e?.hp ?? 0) / rt.derby.hp : null,
      });
      const portrait = window.innerHeight >= window.innerWidth;
      const leader = rows[0]!;
      hud.towerView(towerRows(rows, me, portrait, rt.towerRowsPortrait), me, nameOf, (r) => gapToLeader(r, leader, s.ncp, s.cpTimes, t));
    }
    const me0 = s.me, G = def?.geom;
    hud.turnView(def && G && st.phase === 'run' && s.proj && !s.over && !s.offTrack && !s.missed && me0 && me0.ms < 0 && me0.out === ''
      ? nextTurn(turns(def), G.length, s.proj.s, rt.turnShowM, trackLeft(st.laps, me0.lap, s.next, s.proj.s, G.length))
      : null);
    hud.setStatus(s.wrongWay ? t('raceWrongWay') : s.offTrack ? t('raceOffTrack') : s.missed ? t('raceMissedCp') : null);
  };

  // ---------- overlay drawing
  const draw = (ctx: CanvasRenderingContext2D, w: number, hgt: number): void => {
    const s = session, d = def;
    if (!s || !d) return;
    const f: DrawFrame = { ctx, w, h: hgt, rig: view.rig, tuning };
    const c = drive.car;
    const st = s.state;
    const from = st.phase === 'run' && s.proj ? s.proj.s : 0;
    drawTrackLine(f, d, from, c.layer);
    drawBarriers(f, turns(d), d.geom.length, from, c.layer);
    drawStart(f, d, s.lightsOn, c.layer);
    if (st.phase === 'run') {
      const nc = d.cps[s.next]!;
      if (layerGroup(nc.layer) === layerGroup(c.layer)) drawCpBar(f, nc, tokens.colorRaceCheckpoint);
      if (s.missed) drawPointer(f, c, nc, tokens.colorRaceLightOn);
      else if (s.offTrack && s.proj) drawPointer(f, c, s.proj, tokens.colorRaceLightOn);
      // Edge arrows to the nearest driver ahead and behind.
      const rows = s.rows, i = rows.findIndex((r) => r.id === s.host.me);
      for (const j of [i - 1, i + 1]) {
        const r = rows[j];
        if (!r || r.ai < 0) continue;
        const a = ais.find((x) => x.k === r.ai);
        if (a && !a.hidden) drawEdgeArrow(f, a.x, a.y, tokens.colorRaceAi);
      }
    }
    drawAiLabels(f, ais, aiNames, t('raceAiTag'), c);
    for (const a of ais) if (a.wrecked && !a.hidden) drawSmoke(f, a.x, a.y, clock);
    if (s.me?.out === 'wrecked') drawSmoke(f, c.x, c.y, clock);
    if (st.phase === 'lights' || (st.phase === 'run' && s.ms < 800)) drawLightsHud(f, st.phase === 'lights' ? s.lightsOn : 0);
  };

  // ---------- phone: the Races app, map outlines and starts, settings
  let appRefresh: (() => void) | null = null;
  /** The track record of all time from Board.races (Spolu), as a line. */
  const trackRecord = (track: number): HTMLElement | null => {
    const r = env.coop?.()?.board?.races.find((x) => x.track === track)?.all;
    return r ? h('div.race-muted', {}, t('raceRecordLine', { time: raceTime(r.ms), name: r.name ? nameText(t, r.name) : '' })) : null;
  };
  registerPhoneApp('races', (host0) => {
    env.coop?.()?.boardGet();
    const render = (): void => {
      const box = h('div.race-app', {});
      box.append(h('div.race-card', {}, h('div.race-title', {}, t('raceLicense', { tier: tierName(raceTier(rt.license, licence())), pts: licence() }))));
      if (tracks.length === 0) box.append(h('div.race-card', {}, t('raceNoTracks')));
      if (session && def) {
        box.append(h('div.race-card', {},
          h('div.race-title', {}, t('raceLive', { track: title(def) })),
          h('div.race-muted', {}, t('raceBusy')),
          h('button.round', { type: 'button', onclick: () => {
            phone.phone.close();
            api.giveUp();
          } }, t('raceGiveUp'))));
      } else if (roomRace()) {
        // One race per room: join the open one, or see it running (no announce).
        const o = roomRace()!;
        const d = tracks[o.track];
        box.append(h('div.race-card', {},
          h('div.race-title', {}, t('raceLive', { track: d ? title(d) : String(o.track) })),
          o.phase === 'open'
            ? h('button.round', { type: 'button', onclick: () => {
              phone.phone.close();
              join(o);
            } }, t('raceGo'))
            : h('div.race-muted', {}, t('raceBusy'))));
      } else if (tracks.length > 0) {
        const coll = h('input', { type: 'checkbox' });
        coll.checked = lastCollisions;
        coll.addEventListener('change', () => (lastCollisions = coll.checked));
        box.append(h('label.race-card', {}, h('span', {}, coll, ' ', t('raceCollisions')), h('span.race-muted', {}, t('raceCollisionsHint'))));
        for (const d of tracks) {
          const rec = racePart.records[d.id];
          const cup = racePart.cups[d.id];
          box.append(h('div.race-card', {},
            h('div.race-title', {}, title(d), cup ? h(`span.race-cup.c${cup}`, { title: t(cup === 1 ? 'raceCupGold' : cup === 2 ? 'raceCupSilver' : 'raceCupBronze') }) : null),
            h('div.race-muted', {}, `${t(`raceKind_${d.kind}` as MessageKey)} · ${t('raceTrackInfo', { km: (d.lengthM / 1000).toFixed(1), laps: d.laps })}`),
            rec ? h('div.race-muted', {}, t('raceBestLine', { time: raceTime(rec.ms), lap: raceTime(rec.lap) })) : null,
            trackRecord(d.index),
            h('button.round', { type: 'button', onclick: () => {
              api.announce(d.index, lastCollisions);
            } }, t('raceAnnounce'))));
        }
      }
      host0.replaceChildren(box);
    };
    render();
    appRefresh = render;
    return () => {
      appRefresh = null;
    };
  });
  phone.mapLines.push(() => tracks.map((d) => {
    const g = d.geom, pts: number[] = [];
    for (let i = 0; i <= g.n; i++) pts.push(g.x[i % g.n]!, g.y[i % g.n]!);
    return { pts, color: def === d ? tokens.colorRaceLine : tokens.colorRaceLineFar, widthPx: def === d ? 3 : 2 };
  }));
  phone.mapPoints.push(() => tracks.map((d) => ({ x: d.cps[0]!.x, y: d.cps[0]!.y, color: tokens.colorRaceLine, label: `${t('raceMapStart')} · ${title(d)}` })));
  phone.mapTaps.push((x, y, r) => {
    const lim = Math.max(r, rt.mapTapPx);
    const d = tracks.find((q) => Math.hypot(q.cps[0]!.x - x, q.cps[0]!.y - y) <= lim);
    if (!d || session) return false;
    phone.phone.close();
    phone.navigateTo(startTarget(d), false);
    return true;
  });

  /** The own race of the room while entries are open (announced or joined), its track; else -1. */
  let invitedTo: { track: number; at: number } | null = null;
  const ownOpenTrack = (): number => {
    if (pending) return pending.d.index;
    const h0 = host;
    return h0 instanceof SpoluRaceHost && h0.race.s.phase === 'open' && def ? def.index : -1;
  };
  const invite: RaceInvite = {
    on: () => spoluClient() !== null && tracks.length > 0,
    pick: () => {
      const own = ownOpenTrack();
      if (own >= 0) return own;
      const o = roomRace();
      if (o && o.phase === 'open' && tracks[o.track]) return o.track;
      const c = drive.car;
      let best: TrackDef | null = null, bd = Infinity;
      for (const d of tracks) {
        const s0 = d.cps[0]!, dd = Math.hypot(s0.x - c.x, s0.y - c.y);
        if (dd < bd) {
          bd = dd;
          best = d;
        }
      }
      return best ? best.index : null;
    },
    name: (i) => (tracks[i] ? title(tracks[i]) : null),
    shown: (i) => {
      invitedTo = { track: i, at: performance.now() };
    },
    send: (i) => ownOpenTrack() === i || announce(i, lastCollisions),
    go: (i) => {
      const o = roomRace();
      if (o && o.phase === 'open' && o.track === i) return join(o);
      if (ownOpenTrack() === i) return true;
      phone.toast(t('raceBusy'));
      const d = tracks[i];
      return !host && !pending && !!d && phone.navigateTo(startTarget(d), true);
    },
  };

  const api: RaceApi = {
    invite,
    tracks,
    get active() {
      return host !== null;
    },
    get session() {
      return session;
    },
    get lastResult() {
      return lastResult;
    },
    announce,
    update,
    brake() {
      if (session?.hold) drunkInput(drive.input, drive.car.forwardSpeed, tuning.drive.brakeMinMps);
    },
    draw,
    toTrack() {
      return session?.toTrack() ?? false;
    },
    rescue() {
      if (!session || !def) return false;
      if (session.toTrack('cut')) return true;
      if (session.state.phase === 'run') return true;
      place(def.staging);
      if (!session.hold) navOn = phone.navigateTo(startTarget(def), true);
      return true;
    },
    giveUp() {
      session?.giveUp();
      // The session ends on its next step; when paused, end now.
      const s = session;
      if (s) for (const e of s.drain()) onEvent(e);
      appRefresh?.();
    },
    settings() {
      const box = h('input.sound-on', { type: 'checkbox', 'aria-label': t('raceSettingOffers') });
      box.checked = (env.store?.getItem(RACE_OFFERS_KEY) ?? '1') !== '0';
      box.addEventListener('change', () => {
        try {
          env.store?.setItem(RACE_OFFERS_KEY, box.checked ? '1' : '0');
        } catch {
          // Private mode: the switch holds for this session.
        }
      });
      return h('div.sound-settings', {}, h('div.sound-row', {}, h('label.sound-label', {}, box, h('span', {}, t('raceSettingOffers')))));
    },
    debugEl() {
      return h('div.gp-debug', {}, ...tracks.map((d) => h('button.round', { type: 'button', onclick: () => {
        api.announce(d.index, false, { debug: true });
      } }, `${t('raceAnnounce')}: ${title(d)}`)));
    },
    passportPage: () => trophies.passportPage(),
    shelfSection: () => trophies.shelfSection(),
    noteDayRecord(day) {
      if (!trophies.noteDayRecord(day)) return;
      racePart = { ...racePart, held: racePart.held + 1 };
      void loop.save();
    },
  };

  // ?race=<id> (with ?debug): announce right away on the grid; &derby = with collisions.
  const q = env.params.get('race');
  if (q && env.debug) {
    const d = tracks.find((x) => x.id === q) ?? tracks[Number.parseInt(q, 10)];
    if (d) setTimeout(() => api.announce(d.index, env.params.has('derby'), { debug: true }), 0);
  }
  return api;
}
