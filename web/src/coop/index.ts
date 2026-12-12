import type { DriveWorld } from '../drive/driveWorld';
import type { MessageKey } from '../gen/i18n';
import { carIdValues, cityIdValues, minigameIdValues, type CityId, type MinigameId } from '../gen/ids';
import { Status } from '../gen/pb/coop_pb';
import type { CarSpec } from '../gen/schema';
import { tokens } from '../gen/tokens';
import type { Tuning } from '../gen/tuning';
import type { CarPose } from '../peds/pedestrians';
import type { PhoneApi } from '../phone';
import { h } from '../minigames/dom';
import { CoopView, type GhostCar } from '../render/coopView';
import type { WorldView } from '../render/worldView';
import type { TramObstacle } from '../traffic/traffic';
import { CoopClient, type Peer } from './client';
import { buildServer, citiesUrl, coopAllowed, readCoopOn, simCount, writeCoopOn, wsUrl, type KeyStore } from './config';
import { cryptoBytes, IdentityStore, type Name } from './identity';
import { nameText, nameWords } from './names';
import type { PeerTrack } from './interp';
import { cityOfDay } from './rules';
import { SimPeers } from './sim';
import { DeviceLists, hex } from './social';
import { installSocial, type SocialApi, type SocialLoop } from './socialUi';
import { installCity, type CityApi } from './cityUi';
import { TracePlayer } from './city';
import { installDuo, type DuoApi } from './duoUi';
import { installMeet, type CitiesInfo, type MeetApi } from './meetUi';
import type { GroupShot } from '../photo';
import { encodeTrace, headingUnits } from './rules';

/**
 * Spolu in client W (specs/coop.md v2 "Klient", M8-S1): wires the connection, the peer ghosts
 * (rings, sprites, name tags, edge arrows, map dots), traffic and pedestrians (C5), the intro
 * card data and the Settings section into the game. Off (no address, ?solo, ?bench, …) it does
 * nothing at all: no socket, no fetch, no drawing.
 */

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

export interface CoopEnv {
  params: URLSearchParams;
  tuning: Tuning;
  t: T;
  cityId: CityId;
  drive: DriveWorld;
  view: WorldView;
  phone: PhoneApi;
  specs: ReadonlyMap<string, CarSpec>;
  store: KeyStore | null;
  /** Overlay pause (specs/pause.md) → status "v telefonu". */
  paused: () => boolean;
  /** The minigame being played, or null. */
  playing: () => MinigameId | null;
  night: () => boolean;
  /** Garage looks of the driven car (specs/garage.md). */
  look: () => { paint?: number; wheels?: number; decal?: number } | null;
  /** S2: HUD layer (horn button), the loop (rewards, the game together). */
  buttons?: HTMLElement | null;
  loop?: SocialLoop | null;
  /** S5: the group photo view of the photo feature and a JPEG of the screen (specs/coop.md v7). */
  group?: ((x: number, y: number, viewWidth: number, hint: string) => GroupShot | null) | null;
  snapshot?: ((px: number) => Promise<string | null>) | null;
  screen?: () => { w: number; h: number };
}

export interface IntroCoop {
  line: string;
  cityOfDay: string;
  dayLabel: string;
  countLabel: (n: number) => string;
  /** S5: the next meetup of this city (specs/firstrun.md v3), or null. */
  meetLine: string | null;
  /** The card hands over its fill; counts (and the city of the day by server time) come after the first frame, or never. */
  onCounts: (fill: (counts: Record<string, number>, cityOfDay: string) => void) => void;
}

export interface CoopApi {
  /** Spolu may run on this page (build address, not ?solo …); the settings switch is on top. */
  readonly allowed: boolean;
  readonly client: CoopClient | null;
  /** Call once the first frame is on screen: only then the socket and /v1/cities go out. */
  firstFrame(nowMs: number): void;
  /** Every frame (also during minigames): network, tracks, traffic obstacles, ghosts. */
  update(nowMs: number, dt: number): void;
  /** Peer cars pedestrians dodge (specs/pedestrians.md v2), appended after the player. */
  pedCars(out: CarPose[]): void;
  /** Name tags and edge arrows on the overlay canvas. */
  draw(ctx: CanvasRenderingContext2D, w: number, h: number): void;
  /** Data for the intro card, or null without Spolu. */
  intro(): IntroCoop | null;
  /** The Spolu block of the Settings app, or null without Spolu; returns its cleanup. */
  settings(host: HTMLElement): () => void;
  /** Ghost cars of this frame (debug, tests). */
  readonly ghosts: readonly GhostCar[];
  /**
   * The `coop` switch of specs/diag.md v2: off disconnects and draws nothing, without touching the
   * Spolu choice of the Settings app; on again reconnects when that choice is on.
   */
  setSuspended(off: boolean): void;
  /** S2: a tap on the game canvas (CSS px); true = it opened a peer card (the controls skip it). */
  tap(x: number, y: number): boolean;
  /** S2: people per city and the city of the day for Trips (specs/cities.md v3), or null. */
  cityCounts(): Promise<CitiesInfo | null>;
  /** S2: the People section of the Passport, or null without Spolu. */
  peopleSection(): HTMLElement | null;
  /** S2: the Spolu card over the feed, or null. */
  feedCard(): HTMLElement | null;
  /** S2 UI (debug, tests), null without Spolu. */
  readonly social: SocialApi | null;
  /** S3 UI (records, signs, traces; debug, tests), null without Spolu. */
  readonly city: CityApi | null;
  /** S4 games together (debug, tests), null without Spolu. */
  readonly duo: DuoApi | null;
  /** S5 meetups (debug, tests), null without Spolu. */
  readonly meet: MeetApi | null;
  /** S5: the postcards section of the Passport, or null without Spolu. */
  cardsSection(): HTMLElement | null;
}

/** A made-up peer of ?coopsim (same drawing path as real ones). */
interface Shown {
  name: Name;
  color: number;
  party: boolean;
  look: { car: number; paint: number; wheels: number; decal: number };
  status: Status;
  minigame: number;
  track: PeerTrack;
}

export function installCoop(env: CoopEnv): CoopApi {
  const { params, tuning, t, drive, view, phone } = env;
  const ct = tuning.coop;
  const server = buildServer();
  const sims = simCount(params, ct.roomMax);
  const allowed = sims === 0 && coopAllowed(params, server, ct.enabled);
  const ghosts: GhostCar[] = [];
  const peerObs: TramObstacle[] = [];
  const shown: Shown[] = [];
  const cityIndex = cityIdValues.indexOf(env.cityId);
  const words = nameWords(ct.nameNumMax);

  if (!allowed && sims === 0) {
    return {
      allowed: false, client: null, ghosts, social: null, city: null, duo: null, meet: null, cardsSection: () => null,
      firstFrame: () => {}, update: () => {}, pedCars: () => {}, draw: () => {}, intro: () => null, settings: () => () => {},
      tap: () => false, cityCounts: () => Promise.resolve(null), peopleSection: () => null, feedCard: () => null,
      setSuspended: () => {},
    };
  }

  const coopView = new CoopView(view.scene, tuning, env.specs);
  coopView.terrain = env.drive.city.terrain;
  let on = readCoopOn(env.store);
  let suspended = false;
  let lock: 'pending' | 'held' | 'other' = 'pending';
  let started = false;
  let firstAt = -1;
  let sim: SimPeers | null = null;
  // ?coopsim=N&simtraces=K: K made-up traces circling the start as well (frame time with traces, S3).
  const simTraceN = sims > 0 ? Math.max(0, Math.min(ct.tracesMax, Number.parseInt(params.get('simtraces') ?? '0', 10) || 0)) : 0;
  const simTraces: TracePlayer[] = [];

  const identity = new IdentityStore(env.store, cryptoBytes, words);
  const lists = new DeviceLists(env.store, ct.partyCodeBytes);
  const client = allowed
    ? new CoopClient({
      url: wsUrl(server), tuning: ct, city: Math.max(0, cityIndex), identity,
      socket: (u) => new WebSocket(u) as unknown as import('./client').SocketLike,
      wall: () => Date.now(),
      party: () => lists.party(),
      blocked: () => lists.blockedIds(),
    })
    : null;
  // The meetup landmark (index in the pack's landmarks) while it runs or is near (S2 invitations, S5).
  let meetS5: MeetApi | null = null;
  const meetIndex = (): number | null => meetS5?.meetIndex() ?? null;
  const social = client
    ? installSocial({
      client, lists, tuning, t, cityIndex: Math.max(0, cityIndex), drive, phone, params, buttons: env.buttons ?? null,
      loop: env.loop ?? null, nameOf: (n) => nameText(t, n), meet: meetIndex, paused: env.paused,
    })
    : null;

  const cityS3 = client && social
    ? installCity({
      client, lists, social, tuning, t, drive, phone, store: env.store, loop: env.loop ?? null, nameOf: (n) => nameText(t, n),
      paused: env.paused, playing: () => env.playing() !== null, meet: meetIndex,
      toScreen: (x, y, w, hgt) => view.rig.toScreen(x, y, w, hgt, tuning),
    })
    : null;

  // S4 games together (after cityUi: the match seed wraps the challenge seed).
  const duo = client && social
    ? installDuo({ client, social, tuning, t, drive, phone, loop: env.loop ?? null, nameOf: (n) => nameText(t, n) })
    : null;

  // S5 meetups: notice, pill, group photo, crew week, postcards (specs/coop.md v7 "Srazy").
  meetS5 = client && social
    ? installMeet({
      client, social, tuning, t, cityId: env.cityId, drive, phone, store: env.store, params, hud: env.buttons ?? null,
      playing: () => env.playing() !== null, inMatch: () => !!client.match, group: env.group ?? null, snapshot: env.snapshot ?? null,
      toScreen: (x, y, w, hgt) => view.rig.toScreen(x, y, w, hgt, tuning),
      screen: env.screen ?? (() => ({ w: window.innerWidth, h: window.innerHeight })),
      cities: () => cityCounts(), nameOf: (n) => nameText(t, n),
    })
    : null;

  // One tab per device holds Spolu (specs/coop.md "Kdy je Spolu zapnuté").
  if (client) {
    const locks = (navigator as Navigator & { locks?: LockManager }).locks;
    if (!locks) lock = 'held';
    else {
      void locks.request('metropole-coop', { ifAvailable: true }, (l) => {
        if (!l) {
          lock = 'other';
          return null;
        }
        lock = 'held';
        maybeStart();
        return new Promise<void>(() => {}); // held for the life of the page
      }).catch(() => {
        lock = 'held';
        maybeStart();
      });
    }
    client.listeners.push((e) => {
      if (e === 'update') phone.toast(t('coopUpdate'));
      if (e === 'renameLimit') phone.toast(t('coopRenameLimit'));
      refreshSettings();
    });
    window.addEventListener('online', () => client.retryNow());
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'visible') client.retryNow();
    });
  }

  function maybeStart(): void {
    if (!client || started || !on || suspended || lock !== 'held' || firstAt < 0) return;
    started = true;
    client.start(firstAt);
  }

  // ---------- intro card counts (after the first frame, specs/firstrun.md v2)
  type CitiesJson = { serverMs?: number; cities?: Array<{ id: string; online: number; meet?: string; meetStartS?: number; meetPhase?: string }> };
  const citiesInfo = (j: CitiesJson | null): CitiesInfo | null => (j?.cities ? {
    counts: Object.fromEntries(j.cities.map((c) => [c.id, c.online])),
    cityOfDay: dayOf(typeof j.serverMs === 'number' ? j.serverMs : Date.now()),
    meets: Object.fromEntries(j.cities.filter((c) => c.meet).map((c) => [c.id, { meet: c.meet!, startS: c.meetStartS ?? 0, phase: c.meetPhase ?? 'off' }])),
  } : null);
  let fillCounts: ((c: Record<string, number>, day: string) => void) | null = null;
  let counts: Record<string, number> | null = null;
  let dayCity = '';
  const dayOf = (ms: number): string => cityIdValues[cityOfDay(Math.floor(ms / 1000), cityIdValues.length)]!;
  const fetchCounts = (): void => {
    if (!client || !on) return;
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), ct.citiesTimeoutS * 1000);
    fetch(citiesUrl(server), { signal: ctl.signal, cache: 'no-store' })
      .then((r) => (r.ok ? (r.json() as Promise<{ serverMs?: number; cities?: Array<{ id: string; online: number }> }>) : null))
      .then((j) => {
        if (!j?.cities) return;
        counts = Object.fromEntries(j.cities.map((c) => [c.id, c.online]));
        dayCity = dayOf(typeof j.serverMs === 'number' ? j.serverMs : Date.now());
        fillCounts?.(counts, dayCity);
      })
      .catch(() => {
        // no server: the card stays without counts, nothing in the console
      })
      .finally(() => clearTimeout(timer));
  };

  // ---------- ?coopsim: made-up cars around the start (measurement, specs/coop.md)
  const simLook = (i: number): Shown['look'] => ({ car: carIdValues.indexOf(drive.car.spec.id as (typeof carIdValues)[number]) >= 0 ? carIdValues.indexOf(drive.car.spec.id as (typeof carIdValues)[number]) : 0, paint: (i % 6) + 1, wheels: 0, decal: 0 });

  // ---------- per frame
  const own = { x: 0, y: 0, heading: 0, speed: 0, layer: 0, braking: false, lights: false, airborne: false, paused: false, minigame: -1, horn: false };
  let lastLook = '';
  const update = (nowMs: number, dt: number): void => {
    const c = drive.car;
    if (suspended) {
      ghosts.length = 0;
      peerObs.length = 0;
      if (drive.traffic) drive.traffic.peers = peerObs;
      coopView.update(ghosts, c.layer);
      return;
    }
    if (sims > 0 && !sim && firstAt >= 0) {
      sim = new SimPeers(sims, c.x, c.y, ct.simRadiusM, ct, ct.sendHz);
      sim.tracks.forEach((track, i) => shown.push({
        name: { adj: (i * 7) % Math.max(1, words.adjectives), noun: (i * 5) % Math.max(1, words.nouns), num: i + 1 },
        color: i % 8, party: i === 0, look: simLook(i), status: Status.DRIVING, minigame: 0, track,
      }));
    }
    sim?.update(nowMs, dt);
    if (simTraceN > 0 && simTraces.length === 0 && firstAt >= 0) {
      for (let k = 0; k < simTraceN; k++) {
        const r = ct.simRadiusM * (0.6 + 0.2 * k), samples = [];
        for (let i = 0; i <= ct.traceS * ct.traceHz; i++) {
          const a = (i / (ct.traceS * ct.traceHz)) * 2 * Math.PI * 3 + k;
          samples.push({ t: i * (10 / ct.traceHz), x: Math.round((c.x + Math.cos(a) * r) * 10), y: Math.round((c.y + Math.sin(a) * r) * 10), heading: headingUnits(a + Math.PI / 2), layer: 0 });
        }
        const e = encodeTrace(samples);
        simTraces.push(new TracePlayer({ id: new Uint8Array(16), ageS: 3600 * (k + 1), ...e, look: { car: simLook(k).car, paint: k + 2, wheels: 0, decal: 0 } } as never, nowMs, ct.tracePauseS));
      }
    }
    if (client && started) {
      own.x = c.x;
      own.y = c.y;
      own.heading = c.heading;
      own.speed = c.forwardSpeed;
      own.layer = c.layer;
      own.braking = c.braking;
      own.lights = env.night();
      own.airborne = drive.hop.airborne || drive.jump.airborne;
      own.paused = env.paused();
      const mg = env.playing();
      own.minigame = mg ? minigameIdValues.indexOf(mg) : -1;
      own.horn = social?.horn(nowMs) ?? false;
      const lk = env.look();
      const look = { car: Math.max(0, carIdValues.indexOf(c.spec.id as (typeof carIdValues)[number])), paint: lk?.paint ?? 0, wheels: lk?.wheels ?? 0, decal: lk?.decal ?? 0 };
      const key = `${look.car},${look.paint},${look.wheels},${look.decal}`;
      if (key !== lastLook) {
        lastLook = key;
        client.setLook(look);
      }
      client.update(nowMs, dt, own);
      social?.update(nowMs, dt);
      cityS3?.update(nowMs, dt);
      duo?.update(nowMs, dt);
      meetS5?.update(nowMs, dt);
      shown.length = 0;
      // A blocked person disappears everywhere, also from the map (specs/coop.md v4).
      for (const p of client.peers.values()) if (!lists.isBlocked(hex(p.id))) shown.push(p);
    }
    // Ghosts and traffic obstacles from the drawn tracks.
    ghosts.length = 0;
    peerObs.length = 0;
    for (const p of shown) {
      const tr = p.track;
      if (!tr.visible) continue;
      const spec = env.specs.get(carIdValues[p.look.car] ?? '');
      const hl = ((spec?.length_m ?? tuning.traffic.carLengthM) * tuning.carScale) / 2;
      const hw = ((spec?.width_m ?? tuning.traffic.carWidthM) * tuning.carScale) / 2;
      ghosts.push({
        x: tr.x, y: tr.y, heading: tr.heading, layer: tr.layer, alpha: tr.alpha, car: p.look.car, paint: p.look.paint,
        wheels: p.look.wheels, decal: p.look.decal, color: p.color, party: p.party, braking: false,
      });
      peerObs.push({ x: tr.x, y: tr.y, heading: tr.heading, layer: tr.layer, halfLength: hl, halfWidth: hw });
    }
    for (const p of simTraces) {
      const q = p.at(nowMs), l = p.trace.look!;
      if (q) ghosts.push({ x: q.x, y: q.y, heading: q.heading, layer: q.layer, alpha: ct.traceAlpha, car: l.car, paint: l.paint, wheels: 0, decal: 0, color: 0, party: false, braking: false, ring: false });
    }
    // S3 traces: translucent cars without a ring, no obstacle for traffic or pedestrians.
    for (const g of cityS3 && client && started ? cityS3.traceGhosts : []) {
      ghosts.push({
        x: g.x, y: g.y, heading: g.heading, layer: g.layer, alpha: ct.traceAlpha, car: g.look.car, paint: g.look.paint,
        wheels: g.look.wheels, decal: g.look.decal, color: 0, party: false, braking: false, ring: false,
      });
    }
    if (drive.traffic) drive.traffic.peers = peerObs;
    coopView.night = env.night();
    view.shapePeers = ghosts;
    coopView.ringsOnly = view.shapesOn;
    coopView.sprites = view.sprites;
    coopView.update(ghosts, c.layer);
  };

  const pedCars = (out: CarPose[]): void => {
    if (suspended) return;
    const c = drive.car, r2 = ct.pedRangeM * ct.pedRangeM;
    for (const p of shown) {
      const tr = p.track;
      if (!tr.visible || tr.layer !== 0) continue;
      const dx = tr.x - c.x, dy = tr.y - c.y;
      if (dx * dx + dy * dy > r2) continue;
      const spec = env.specs.get(carIdValues[p.look.car] ?? '');
      out.push({
        x: tr.x, y: tr.y, heading: tr.heading,
        halfLength: ((spec?.length_m ?? tuning.traffic.carLengthM) * tuning.carScale) / 2,
        halfWidth: ((spec?.width_m ?? tuning.traffic.carWidthM) * tuning.carScale) / 2,
        vx: Math.cos(tr.heading) * tr.speed, vy: Math.sin(tr.heading) * tr.speed,
      });
    }
  };

  // ---------- overlay: name tags and edge arrows
  const statusText = (p: Shown): string => {
    switch (p.status) {
      case Status.STOPPED:
        return t('coopStatusStopped');
      case Status.PHONE:
        return t('coopStatusPhone');
      case Status.MINIGAME: {
        const id = minigameIdValues[p.minigame];
        return t('coopStatusPlaying', { game: id ? t(`mg_${id}` as MessageKey) : '' });
      }
      default:
        return t('coopStatusDriving');
    }
  };
  /** Where a peer is: the drawn track, else its map dot while fresh (three map periods). */
  const where = (p: Shown, now: number): { x: number; y: number } | null => {
    const tr = p.track;
    if (tr.visible) return { x: tr.x, y: tr.y };
    const dot = (p as Partial<Peer>).dot;
    return dot && now - dot.at < ct.mapEveryS * 3000 ? dot : null;
  };
  const ringColour = (p: Shown): string => (p.party ? tokens.colorCoopParty : (tokens.colorCoopRings[p.color % tokens.colorCoopRings.length] ?? tokens.colorCoopRings[0]!));

  const draw = (ctx: CanvasRenderingContext2D, w: number, hgt: number): void => {
    social?.tagRects.clear();
    if (suspended) return;
    cityS3?.draw(ctx, w, hgt);
    meetS5?.draw(ctx, w, hgt);
    if (shown.length === 0) return;
    const rig = view.rig, c = drive.car;
    // A peer out of the pose area (aoi_m) is only a map dot: its arrow points at the dot.
    const now = performance.now();
    const order: Array<{ p: Shown; d: number; x: number; y: number }> = [];
    for (const p of shown) {
      const pos = where(p, now);
      if (pos) order.push({ p, x: pos.x, y: pos.y, d: Math.hypot(pos.x - c.x, pos.y - c.y) });
    }
    order.sort((a, b) => a.d - b.d);
    const tagPx = ct.tagPx;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    let tags = 0;
    const arrows: Array<{ p: Shown; d: number; x: number; y: number }> = [];
    for (const o of order) {
      const { p, d } = o, tr = p.track;
      const q = rig.toScreen(o.x, o.y, w, hgt, tuning);
      const onScreen = q.x >= 0 && q.y >= 0 && q.x <= w && q.y <= hgt && Number.isFinite(q.x);
      if (!onScreen) {
        if (d <= ct.arrowsRangeM) arrows.push(o);
        continue;
      }
      if (!tr.visible || tags >= ct.tagsMax || d > ct.tagRangeM || (tr.layer < 0) !== (c.layer < 0)) continue;
      tags++;
      const slot = (p as Partial<Peer>).slot ?? 0;
      const name = nameText(t, p.name) + (slot && social?.honking(slot, now) ? ' 📯' : ''), st = statusText(p);
      const y = q.y - ct.tagLiftPx;
      ctx.font = `700 ${tagPx}px system-ui, sans-serif`;
      const w1 = ctx.measureText(name).width;
      ctx.font = `500 ${Math.round(tagPx * 0.85)}px system-ui, sans-serif`;
      const w2 = ctx.measureText(st).width;
      const bw = Math.max(w1, w2) + tagPx, bh = tagPx * 2.6;
      ctx.globalAlpha = tr.alpha;
      ctx.fillStyle = tokens.colorCoopTagBg;
      ctx.beginPath();
      ctx.roundRect(q.x - bw / 2, y - bh / 2, bw, bh, tagPx * 0.6);
      ctx.fill();
      ctx.fillStyle = ringColour(p);
      ctx.fillRect(q.x - bw / 2 + tagPx * 0.3, y - bh / 2 + bh * 0.2, 3, bh * 0.6);
      ctx.fillStyle = tokens.colorCoopTagInk;
      ctx.font = `700 ${tagPx}px system-ui, sans-serif`;
      ctx.fillText(name, q.x, y - tagPx * 0.55);
      ctx.fillStyle = tokens.colorCoopTagMuted;
      ctx.font = `500 ${Math.round(tagPx * 0.85)}px system-ui, sans-serif`;
      ctx.fillText(st, q.x, y + tagPx * 0.6);
      ctx.globalAlpha = 1;
      if (slot && social) {
        social.tagRects.set(slot, { x: q.x - bw / 2, y: y - bh / 2, w: bw, h: bh });
        const bub = social.bubble(slot, now);
        if (bub) {
          ctx.font = `700 ${tagPx}px system-ui, sans-serif`;
          const ww = ctx.measureText(bub).width + tagPx;
          const by = y + bh / 2 + tagPx * 1.1;
          ctx.fillStyle = tokens.colorCoopInvite;
          ctx.beginPath();
          ctx.roundRect(q.x - ww / 2, by - tagPx * 0.8, ww, tagPx * 1.6, tagPx * 0.6);
          ctx.fill();
          ctx.fillStyle = tokens.colorCoopNoteInk;
          ctx.fillText(bub, q.x, by);
        }
      }
    }
    // Edge arrows: party first, then by distance (specs/coop.md "Šipky").
    arrows.sort((a, b) => Number(b.p.party) - Number(a.p.party) || a.d - b.d);
    const cx = w * tuning.carAnchor.x, cy = hgt * tuning.carAnchor.y, m = ct.arrowMarginPx, ap = ct.arrowPx;
    for (const { p, d, x: px, y: py } of arrows.slice(0, ct.arrowsMax)) {
      const a = rig.screenAngle(Math.atan2(py - c.y, px - c.x));
      const ux = Math.cos(a), uy = Math.sin(a);
      // Ray from the car anchor to the inset screen border.
      const sx = ux > 0 ? (w - m - cx) / ux : ux < 0 ? (m - cx) / ux : Infinity;
      const sy = uy > 0 ? (hgt - m - cy) / uy : uy < 0 ? (m - cy) / uy : Infinity;
      const s = Math.max(0, Math.min(sx, sy));
      const x = cx + ux * s, y = cy + uy * s;
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(a);
      ctx.fillStyle = ringColour(p);
      ctx.strokeStyle = tokens.colorCoopTagBg;
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.moveTo(ap, 0);
      ctx.lineTo(-ap * 0.7, ap * 0.75);
      ctx.lineTo(-ap * 0.35, 0);
      ctx.lineTo(-ap * 0.7, -ap * 0.75);
      ctx.closePath();
      ctx.stroke();
      ctx.fill();
      ctx.restore();
      const label = t('coopMeters', { meters: Math.round(d / 10) * 10 });
      ctx.font = `700 ${Math.round(tagPx * 0.9)}px system-ui, sans-serif`;
      const lx = x - ux * ap * 2.2, ly = y - uy * ap * 2.2;
      const lw = ctx.measureText(label).width + 8;
      ctx.fillStyle = tokens.colorCoopTagBg;
      ctx.beginPath();
      ctx.roundRect(lx - lw / 2, ly - tagPx * 0.7, lw, tagPx * 1.4, tagPx * 0.5);
      ctx.fill();
      ctx.fillStyle = tokens.colorCoopArrow;
      ctx.fillText(label, lx, ly + 0.5);
    }
  };

  // ---------- map dots with names (phone Map app)
  phone.mapPoints.push(() => {
    const out: Array<{ x: number; y: number; color: string; label?: string }> = [];
    const now = performance.now();
    for (const p of shown) {
      const pos = where(p, now);
      if (pos) out.push({ x: pos.x, y: pos.y, color: ringColour(p), label: nameText(t, p.name) });
    }
    return out;
  });

  // ---------- settings
  let refreshSettings = (): void => {};
  const settings = (host: HTMLElement): (() => void) => {
    if (!client) return () => {};
    const tick = h('span.travel-name', {});
    const status = h('p.coop-status', {});
    const nameEl = h('p.coop-name', {});
    const toggle = h('button.travel-row', { type: 'button', onclick: () => {
      on = !on;
      writeCoopOn(env.store, on);
      if (on) {
        // The perf switch (specs/diag.md v2) holds Spolu off; the choice applies when it is on again.
        if (started && !suspended) client.resume(performance.now());
        else maybeStart();
        if (!counts) fetchCounts();
      } else client.stop();
      refresh();
    } }, tick);
    const rename = h('button.travel-row', { type: 'button', onclick: () => {
      if (!client.rename()) phone.toast(t('coopOffline'));
    } }, h('span.travel-name', {}, t('coopNewName')));
    const refresh = (): void => {
      tick.textContent = `${on ? '✓ ' : ''}${t('coopSetting')}`;
      status.textContent = !on ? t('coopOff') : lock === 'other' ? t('coopOtherTab')
        : client.state === 'joined' ? t('coopConnected', { count: client.peers.size + 1 })
          : client.state === 'waiting' || client.state === 'off' ? t('coopOffline') : t('coopConnecting');
      nameEl.textContent = t('coopYourName', { name: nameText(t, client.name) });
      rename.hidden = !on;
    };
    refresh();
    refreshSettings = refresh;
    const timer = setInterval(refresh, 1000);
    const box = h('div.taxi-app.coop-settings', {}, h('h3', {}, t('coopTitle')), toggle, status, nameEl, rename);
    host.append(box);
    const unSocial = social?.settings(host) ?? (() => {});
    const unCity = cityS3?.settings(host) ?? (() => {});
    return () => {
      clearInterval(timer);
      refreshSettings = () => {};
      box.remove();
      unSocial();
      unCity();
    };
  };

  // Trips: people per city (specs/cities.md v3), at most once per map_every_s.
  let countsAt = -Infinity;
  let countsP: Promise<CitiesInfo | null> = Promise.resolve(null);
  const cityCounts = (): Promise<CitiesInfo | null> => {
    if (!client || !on) return Promise.resolve(null);
    const nowMs = performance.now();
    if (nowMs - countsAt < ct.mapEveryS * 1000) return countsP;
    countsAt = nowMs;
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), ct.citiesTimeoutS * 1000);
    countsP = fetch(citiesUrl(server), { signal: ctl.signal, cache: 'no-store' })
      .then((r) => (r.ok ? (r.json() as Promise<CitiesJson>) : null))
      .then(citiesInfo)
      .catch(() => null)
      .finally(() => clearTimeout(timer));
    return countsP;
  };

  return {
    allowed, client, ghosts, social, city: cityS3, duo, meet: meetS5,
    setSuspended(off) {
      if (off === suspended) return;
      suspended = off;
      if (off) {
        if (client && started) client.stop();
      } else if (on) {
        if (client && started) client.resume(performance.now());
        else maybeStart();
      }
    },
    cardsSection: () => meetS5?.section() ?? null,
    tap: (x, y) => social?.tap(x, y) ?? false,
    cityCounts,
    peopleSection: () => social?.peopleSection() ?? null,
    feedCard: () => {
      if (!on) return null;
      // The Spolu card and the challenge cards (specs/phone.md v7) in one stack over the deck.
      const cards = [social?.feedCard() ?? null, ...(cityS3?.feedCards() ?? [])].filter((x): x is HTMLElement => !!x);
      return cards.length ? h('div.coop-feed-stack', {}, ...cards) : null;
    },
    firstFrame(nowMs) {
      if (firstAt >= 0) return;
      firstAt = nowMs;
      maybeStart();
      fetchCounts();
    },
    update,
    pedCars,
    draw,
    intro: () => {
      if (!client || !on) return null;
      return {
        line: t('coopFirstRun'),
        cityOfDay: dayOf(Date.now()),
        dayLabel: t('coopCityOfDay'),
        countLabel: (k) => t('coopOnline', { count: k }),
        meetLine: meetS5?.introLine() ?? null,
        onCounts: (fill) => {
          fillCounts = fill;
          if (counts) fill(counts, dayCity);
        },
      };
    },
    settings,
  };
}
