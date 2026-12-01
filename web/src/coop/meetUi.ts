import type { DriveWorld } from '../drive/driveWorld';
import { messages, type MessageKey } from '../gen/i18n';
import { cityIdNames, cityIdValues, type CityId } from '../gen/ids';
import { tokens } from '../gen/tokens';
import type { Tuning } from '../gen/tuning';
import { h } from '../minigames/dom';
import { postcardTitleKey } from '../passport/tracker';
import type { PhoneApi } from '../phone';
import type { GroupShot } from '../photo';
import type { CoopClient } from './client';
import type { KeyStore } from './config';
import type { Name } from './identity';
import { carsInShot, clock, daysLeft, idName, km, MeetNotice, MeetStore, meetView, type CoopCard, type Pt } from './meet';
import { meetAt, weekOf, type Meet } from './rules';
import { hex } from './social';
import type { SocialApi } from './socialUi';

/**
 * Spolu S5 in client W (specs/coop.md v7 "Srazy"): the meetup on the hour (notice with Jedu and
 * navigation, also to another city through Trips; HUD pill, edge arrow and map point), the group
 * photo for everyone at once (MeetShot → MeetShotGo, the Camera view, a postcard in the Passport with
 * the date and the number of cars, economy v5) and the crew goal for the week (PartyWeek from the
 * server, a postcard when it is reached). Photos stay in the device.
 */

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

/** Per city of GET /v1/cities (specs/cities.md v4). */
export interface CityMeet {
  meet: string;
  startS: number;
  phase: string;
}

export interface CitiesInfo {
  counts: Record<string, number>;
  cityOfDay: string;
  meets: Record<string, CityMeet>;
}

export interface MeetEnv {
  client: CoopClient;
  social: SocialApi;
  tuning: Tuning;
  t: T;
  cityId: CityId;
  drive: DriveWorld;
  phone: PhoneApi;
  store: KeyStore | null;
  params: URLSearchParams;
  /** HUD layer for the pill and the photo button, or null. */
  hud: HTMLElement | null;
  playing: () => boolean;
  inMatch: () => boolean;
  /** The group photo view (photo feature), null without photo. */
  group: ((x: number, y: number, viewWidth: number, hint: string) => GroupShot | null) | null;
  /** A JPEG of the screen (world and overlay) this many pixels wide, or null. */
  snapshot: ((px: number) => Promise<string | null>) | null;
  toScreen: (x: number, y: number, w: number, h: number) => { x: number; y: number };
  screen: () => { w: number; h: number };
  cities: () => Promise<CitiesInfo | null>;
  nameOf: (n: Name) => string;
}

export interface MeetApi {
  update(nowMs: number, dt: number): void;
  draw(ctx: CanvasRenderingContext2D, w: number, h: number): void;
  /** The meetup of the own city now (meetshift applied), or null without candidates. */
  meet(): Meet | null;
  /** The landmark index (landmarks.yaml) of the meetup when it runs or is near, else null. */
  meetIndex(): number | null;
  /** The intro card line (specs/firstrun.md v3), or null. */
  introLine(): string | null;
  /** The Passport section of the postcards. */
  section(): HTMLElement;
  /** Debug and tests: press the photo button (false when it is not offered). */
  shoot(): boolean;
  /** Debug (only with ?debug): the meetup clock shift in seconds (?meetshift). */
  setShift(s: number): void;
  readonly stats: { notices: number; shotsIn: number; photos: number; lastCars: number; lastPaid: number; weekCards: number };
  readonly store: MeetStore;
}

export function installMeet(env: MeetEnv): MeetApi {
  const { client, social, tuning, t, drive, phone } = env;
  const ct = tuning.coop, city = drive.city;
  const heroes = city.landmarks.items.map((l, i) => ({ l, i })).filter((x) => x.l.hero);
  const store = new MeetStore(env.store, ct.meetPhotosMax);
  const stats = { notices: 0, shotsIn: 0, photos: 0, lastCars: 0, lastPaid: 0, weekCards: 0 };
  // ?meetshift=<s> (only with ?debug): the meetup clock runs this far ahead (tests without waiting).
  const debug = env.params.has('debug');
  let shift = debug ? Number.parseInt(env.params.get('meetshift') ?? '0', 10) || 0 : 0;
  const locale = document.documentElement.lang || 'cs';
  const hasKey = (k: string): k is MessageKey => k in messages.en;
  const lmTitle = (id: string, name?: string): string => {
    const k = postcardTitleKey(id);
    return hasKey(k) ? t(k) : name || idName(id);
  };

  const nowS = (): number => client.nowS() + shift;
  const meet = (): Meet | null => (heroes.length ? meetAt(env.cityId, nowS(), heroes.length, ct.meetMin, ct.meetNoticeMin) : null);
  const meetLm = (m: Meet | null): { l: (typeof heroes)[number]['l']; i: number } | null => (m ? heroes[m.pick] ?? null : null);
  const minutesTo = (s: number): number => Math.max(1, Math.ceil((s - nowS()) / 60));

  // ---------- HUD: pill and photo button
  const pill = h('button.pill.coop-meet-pill', { type: 'button', hidden: true, onclick: () => {
    const lm = meetLm(meet());
    if (lm) social.goLandmark(lm.i);
  } });
  const photoBtn = h('button.round.coop-meet-photo', { type: 'button', hidden: true, onclick: () => void press() }, t('coopMeetPhoto'));
  env.hud?.append(pill, photoBtn);

  // ---------- notice card (once per hour), elsewhere through Trips
  const notice = new MeetNotice();
  let pending: { kind: 'soon' | 'now'; m: Meet } | null = null;
  const showNotice = (kind: 'soon' | 'now', m: Meet): void => {
    const lm = meetLm(m);
    if (!lm) return;
    stats.notices++;
    const landmark = lmTitle(lm.l.id, lm.l.name);
    const text = kind === 'soon' ? t('coopMeetSoon', { minutes: minutesTo(m.startS), landmark }) : t('coopMeetNow', { landmark });
    let close = (): void => {};
    const row = h('div.coop-row', {},
      h('button.coop-btn.primary.coop-go', { type: 'button', onclick: () => {
        social.goLandmark(lm.i);
        close();
      } }, t('coopGo')),
      h('button.coop-btn.coop-notnow', { type: 'button', onclick: () => close() }, t('coopNotNow')));
    const el = h('div.coop-card.coop-meet-card', {}, h('div.coop-card-title', {}, text), row);
    close = social.card(el, ct.inviteShowS);
    // Another city where more people drive and whose meetup is near too (specs/coop.md v7).
    void env.cities().then((r) => {
      if (!r || !el.isConnected) return;
      const here = client.peers.size + 1;
      let best: string | null = null, bn = here;
      for (const id of cityIdValues) {
        const n = r.counts[id] ?? 0, cm = r.meets[id];
        if (id !== env.cityId && n > bn && cm && (cm.phase === 'on' || cm.phase === 'soon')) {
          best = id;
          bn = n;
        }
      }
      if (!best) return;
      row.append(h('button.coop-btn.coop-elsewhere', { type: 'button', onclick: () => {
        close();
        phone.phone.launch('travel');
      } }, t('coopMeetElsewhere', { city: cityIdNames[best as CityId], count: bn })));
    });
  };

  // ---------- the group photo
  let shooting: { at: number; shot: GroupShot; from: string; lm: number; taken: boolean } | null = null;
  const lmPos = (i: number): Pt | null => {
    const l = city.landmarks.items[i];
    return l ? { x: l.x / 10, y: l.y / 10 } : null;
  };
  const visibleAround = (p: Pt, r: number): Pt[] => {
    const out: Pt[] = [];
    for (const q of client.peers.values()) {
      if (q.track.visible && Math.hypot(q.track.x - p.x, q.track.y - p.y) <= r) out.push({ x: q.track.x, y: q.track.y });
    }
    return out;
  };
  const canShoot = (): number | null => {
    if (client.state !== 'joined' || env.playing() || env.inMatch() || shooting || !env.group) return null;
    const m = meet();
    const lm = meetLm(m);
    if (!m || m.phase !== 'on' || !lm) return null;
    const p = lmPos(lm.i)!, c = drive.car;
    if (Math.hypot(c.x - p.x, c.y - p.y) > ct.meetPhotoM || Math.abs(c.speed) >= ct.meetPhotoSpeedMps) return null;
    return visibleAround(p, ct.meetPhotoM).length > 0 ? lm.i : null;
  };
  const press = (): boolean => {
    const i = canShoot();
    if (i === null) return false;
    if (!client.meetShot(i)) {
      phone.toast(t('coopOffline'));
      return false;
    }
    return true;
  };
  const onShot = (): void => {
    for (const s of client.meetShots.splice(0)) {
      stats.shotsIn++;
      if (shooting || env.playing() || env.inMatch() || !env.group) continue;
      const p = lmPos(s.landmark);
      const c = drive.car;
      if (!p || Math.hypot(c.x - p.x, c.y - p.y) > ct.meetPhotoM * 1.5) continue;
      const { w, h: hh } = env.screen();
      const v = meetView([p, { x: c.x, y: c.y }, ...visibleAround(p, ct.meetPhotoM)], ct.meetPhotoMarginM, tuning.viewWidthM.slow, ct.meetPhotoViewMaxM, w / Math.max(1, hh));
      const from = s.from === client.slot ? env.nameOf(client.name) : (() => {
        const q = client.peers.get(s.from);
        return q ? env.nameOf(q.name) : '…';
      })();
      const shot = env.group(v.x, v.y, v.viewWidth, t('coopMeetShotIn', { name: from, seconds: Math.ceil(ct.meetShotLeadMs / 1000) }));
      if (!shot) continue;
      shooting = { at: performance.now() + (s.atMs - client.serverNowMs()), shot, from, lm: s.landmark, taken: false };
    }
  };
  const take = (sh: NonNullable<typeof shooting>): void => {
    sh.taken = true;
    const { w, h: hh } = env.screen();
    const c = drive.car;
    const pts = [env.toScreen(c.x, c.y, w, hh)];
    for (const q of client.peers.values()) if (q.track.visible) pts.push(env.toScreen(q.track.x, q.track.y, w, hh));
    const cars = carsInShot(pts, w, hh);
    const done = (img: string | null): void => {
      sh.shot.flash();
      stats.lastCars = cars;
      const m = meet();
      if (cars < 2) phone.toast(t('coopMeetPhotoAlone'));
      else {
        const l = city.landmarks.items[sh.lm];
        store.add({ kind: 'meet', t: client.nowS(), city: env.cityId, landmark: l?.id ?? '', cars, img });
        stats.photos++;
        // The first photo of a running meetup hour at its landmark pays (economy v5).
        const lm = meetLm(m);
        const paid = m && m.phase === 'on' && lm?.i === sh.lm && store.payOnce(m.hour) ? social.payMeet(m.hour, cars) : 0;
        stats.lastPaid = paid;
        phone.toast(paid > 0 ? t('coopMeetPhotoSavedPaid', { cars, amount: paid }) : t('coopMeetPhotoSaved', { cars }));
      }
      setTimeout(() => {
        sh.shot.close();
        if (shooting === sh) shooting = null;
      }, 700);
    };
    if (env.snapshot) void env.snapshot(ct.meetPhotoPx).then(done, () => done(null));
    else done(null);
  };

  // ---------- the crew week
  const crewHex = (): string => hex(client.roomParty);
  const weekLine = (): HTMLElement | null => {
    const w = client.partyWeek;
    if (!w || client.roomParty.length === 0) return null;
    const { endS } = weekOf(client.nowS());
    const pct = Math.min(100, Math.round((100 * w.dm) / Math.max(1, w.goalDm)));
    return h('div.coop-week', {},
      h('p.coop-week-text', {}, t('coopPartyWeek', { km: km(w.dm, locale), goal: km(w.goalDm, locale), days: daysLeft(client.nowS(), endS) })),
      h('div.coop-week-bar', {}, h('span', { style: { width: `${pct}%` } })));
  };
  social.crewExtra.push(weekLine);
  const onWeek = (): void => {
    const w = client.partyWeek;
    social.refreshSettings();
    if (!w || w.dm < w.goalDm || client.roomParty.length === 0) return;
    if (!store.weekOnce(crewHex(), w.week)) return;
    store.add({ kind: 'week', t: client.nowS(), week: w.week, km: Math.floor(w.dm / 1000) / 10 });
    stats.weekCards++;
    phone.toast(t('coopPartyWeekDone', { km: km(w.dm, locale) }));
  };

  client.listeners.push((e) => {
    if (e === 'meetShot') onShot();
    else if (e === 'partyWeek') onWeek();
  });

  // ---------- map point
  phone.mapPoints.push(() => {
    const m = meet(), lm = meetLm(m);
    if (!m || !lm || m.phase === 'off') return [];
    return [{ x: lm.l.x / 10, y: lm.l.y / 10, color: tokens.colorCoopMeet, label: t('coopMeetMap', { time: clock(m.startS) }) }];
  });

  let tick = 0;
  const update = (nowMs: number, dt: number): void => {
    if (shooting) {
      const left = shooting.at - nowMs;
      if (!shooting.taken) {
        if (left <= 0) take(shooting);
        else shooting.shot.hint(t('coopMeetShotIn', { name: shooting.from, seconds: Math.ceil(left / 1000) }));
      }
    }
    if ((tick -= dt) > 0) return;
    tick = 0.25;
    const m = client.state === 'joined' ? meet() : null;
    const lm = meetLm(m);
    if (!m || !lm || m.phase === 'off') {
      pill.hidden = true;
      photoBtn.hidden = true;
      return;
    }
    const c = drive.car;
    const d = Math.hypot(c.x - lm.l.x / 10, c.y - lm.l.y / 10);
    const when = m.phase === 'on' ? t('coopMeetLeft', { minutes: minutesTo(m.startS + ct.meetMin * 60) }) : t('coopMeetIn', { minutes: minutesTo(m.startS) });
    pill.textContent = t('coopMeetPill', { landmark: lmTitle(lm.l.id, lm.l.name), when, meters: Math.round(d / 10) * 10 });
    pill.hidden = false;
    photoBtn.hidden = canShoot() === null;
    const k = notice.next(m.phase, m.hour);
    if (k) pending = { kind: k, m };
    if (pending && !env.playing() && !env.inMatch() && !shooting) {
      showNotice(pending.kind, pending.m);
      pending = null;
    }
  };

  // ---------- edge arrow to the meetup and the photo zone on the ground
  const draw = (ctx: CanvasRenderingContext2D, w: number, hgt: number): void => {
    if (client.state !== 'joined') return;
    const m = meet(), lm = meetLm(m);
    if (!m || !lm || m.phase === 'off') return;
    const x = lm.l.x / 10, y = lm.l.y / 10;
    const q = env.toScreen(x, y, w, hgt);
    const onScreen = Number.isFinite(q.x) && q.x >= 0 && q.y >= 0 && q.x <= w && q.y <= hgt;
    ctx.save();
    if (onScreen && m.phase === 'on') {
      const r = Math.hypot(env.toScreen(x + ct.meetPhotoM, y, w, hgt).x - q.x, env.toScreen(x + ct.meetPhotoM, y, w, hgt).y - q.y);
      ctx.strokeStyle = tokens.colorCoopMeet;
      ctx.lineWidth = 3;
      ctx.setLineDash([10, 8]);
      ctx.beginPath();
      ctx.arc(q.x, q.y, r, 0, 2 * Math.PI);
      ctx.stroke();
      ctx.setLineDash([]);
    }
    if (!onScreen && !shooting) {
      const cx = w * tuning.carAnchor.x, cy = hgt * tuning.carAnchor.y, mg = ct.arrowMarginPx, ap = ct.arrowPx * 1.2;
      const a = Math.atan2(q.y - cy, q.x - cx);
      const ux = Math.cos(a), uy = Math.sin(a);
      const sx = ux > 0 ? (w - mg - cx) / ux : ux < 0 ? (mg - cx) / ux : Infinity;
      const sy = uy > 0 ? (hgt - mg - cy) / uy : uy < 0 ? (mg - cy) / uy : Infinity;
      const s = Math.max(0, Math.min(sx, sy));
      ctx.translate(cx + ux * s, cy + uy * s);
      ctx.rotate(a);
      ctx.fillStyle = tokens.colorCoopMeet;
      ctx.strokeStyle = tokens.colorCoopMeetInk;
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.moveTo(ap, 0);
      ctx.lineTo(-ap * 0.7, ap * 0.75);
      ctx.lineTo(-ap * 0.35, 0);
      ctx.lineTo(-ap * 0.7, -ap * 0.75);
      ctx.closePath();
      ctx.stroke();
      ctx.fill();
    }
    ctx.restore();
  };

  // ---------- Passport: postcards of Spolu
  const weekImage = (c: Extract<CoopCard, { kind: 'week' }>): HTMLCanvasElement => {
    const cv = document.createElement('canvas');
    cv.width = 300;
    cv.height = 200;
    const g = cv.getContext('2d');
    if (!g) return cv;
    g.fillStyle = tokens.colorPassportSky;
    g.fillRect(0, 0, 300, 200);
    g.fillStyle = tokens.colorPassportSkyline;
    for (let i = 0; i < 6; i++) g.fillRect(6 + 50 * i, 90 - ((c.week >> i) & 3) * 12, 44, 40 + ((c.week >> i) & 3) * 12);
    g.fillStyle = tokens.colorPassportGround;
    g.fillRect(0, 130, 300, 70);
    g.fillStyle = tokens.colorPassportTower;
    g.fillRect(0, 150, 300, 30);
    const n = 4;
    for (let i = 0; i < n; i++) {
      g.fillStyle = tokens.colorCoopRings[(c.week + i) % tokens.colorCoopRings.length] ?? tokens.colorCoopParty;
      g.beginPath();
      g.roundRect(30 + i * 62, 155, 44, 20, 6);
      g.fill();
    }
    return cv;
  };
  const date = (s: number): string => {
    try {
      return new Date(s * 1000).toLocaleDateString(locale);
    } catch {
      return new Date(s * 1000).toISOString().slice(0, 10);
    }
  };
  const section = (): HTMLElement => {
    const cards = store.cards.map((c) => {
      if (c.kind === 'meet') {
        const img = c.img ? h('img.coop-postcard-img', { src: c.img, alt: '' }) : h('div.coop-postcard-img.empty', {}, '📷');
        return h('figure.coop-postcard', {}, img, h('figcaption', {}, t('coopCardMeet', { landmark: lmTitle(c.landmark, c.city === env.cityId ? city.landmarks.items.find((l) => l.id === c.landmark)?.name : undefined), date: date(c.t), cars: c.cars })));
      }
      const { startS, endS } = { startS: (7 * c.week - 3) * 86400, endS: (7 * c.week + 4) * 86400 };
      const cv = weekImage(c);
      cv.className = 'coop-postcard-img';
      return h('figure.coop-postcard', {}, cv, h('figcaption', {}, t('coopCardWeek', { from: date(startS), to: date(endS - 1), km: c.km.toLocaleString(locale, { minimumFractionDigits: 1, maximumFractionDigits: 1 }) })));
    });
    return h('section.pp-section.coop-cards', {},
      h('h2', {}, t('coopCardsTitle'), h('span.pp-count', {}, String(store.cards.length))),
      cards.length ? h('div.coop-postcards', {}, ...cards) : h('p.pp-muted', {}, t('coopCardsNone')));
  };

  return {
    update,
    draw,
    meet,
    meetIndex: () => {
      const m = meet();
      return m && m.phase !== 'off' ? (meetLm(m)?.i ?? null) : null;
    },
    introLine: () => {
      const m = meet(), lm = meetLm(m);
      return m && lm ? t('coopMeetIntro', { time: clock(m.startS), landmark: lmTitle(lm.l.id, lm.l.name) }) : null;
    },
    section,
    shoot: press,
    setShift: (s) => {
      if (debug) shift = Math.round(s);
    },
    stats,
    store,
  };
}
