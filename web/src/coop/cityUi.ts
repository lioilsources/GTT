import type { DriveWorld } from '../drive/driveWorld';
import type { MessageKey } from '../gen/i18n';
import { NoteKind, ThingKind, type Note } from '../gen/pb/coop_pb';
import { tokens } from '../gen/tokens';
import type { Tuning } from '../gen/tuning';
import { readCoop } from '../loop/economy';
import { h } from '../minigames/dom';
import type { PhoneApi } from '../phone';
import type { CoopClient } from './client';
import { ago, NOTE_KINDS, noteKey, noteNeedsThing, noteThing, pickChallenges, thankTarget, TracePlayer, TraceRecorder } from './city';
import type { KeyStore } from './config';
import type { Name } from './identity';
import { beats } from './rules';
import { DeviceLists, hex, ringCentre, type Thing, type ThingWorld } from './social';
import type { SocialApi, SocialLoop } from './socialUi';

/**
 * Spolu S3 in client W (specs/coop.md v5 "Město žije i o samotě"): records after a game, challenge
 * cards over the feed (same seed), signs from the wheel drawn by the road with thanks by honking,
 * the own trace uploaded in parts and other people's traces replayed as translucent cars.
 */

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

export const TRACES_KEY = 'metropole:coopTraces';

export function readTracesOn(store: KeyStore | null): boolean {
  try {
    return store?.getItem(TRACES_KEY) !== '0';
  } catch {
    return true;
  }
}

function writeTracesOn(store: KeyStore | null, on: boolean): void {
  try {
    store?.setItem(TRACES_KEY, on ? '1' : '0');
  } catch {
    // blocked storage: the switch holds until reload
  }
}

export interface CityEnv {
  client: CoopClient;
  lists: DeviceLists;
  social: SocialApi;
  tuning: Tuning;
  t: T;
  drive: DriveWorld;
  phone: PhoneApi;
  store: KeyStore | null;
  loop: SocialLoop | null;
  nameOf: (n: Name) => string;
  paused: () => boolean;
  playing: () => boolean;
  /** Projection to the overlay canvas (CSS px). */
  toScreen: (x: number, y: number, w: number, hgt: number) => { x: number; y: number };
  meet: () => number | null;
}

/** A trace car of this frame (drawn like a peer, without a ring). */
export interface TraceGhost {
  x: number;
  y: number;
  heading: number;
  layer: number;
  look: { car: number; paint: number; wheels: number; decal: number };
  name: Name;
  ageS: number;
}

export interface CityApi {
  update(nowMs: number, dt: number): void;
  /** Trace cars of this frame. */
  readonly traceGhosts: readonly TraceGhost[];
  /** Signs and trace tags on the overlay canvas. */
  draw(ctx: CanvasRenderingContext2D, w: number, hgt: number): void;
  /** Challenge cards for the feed (may be empty). */
  feedCards(): HTMLElement[];
  /** Traces switch and own signs in Settings. */
  settings(host: HTMLElement): () => void;
  readonly tracesOn: boolean;
  /** Debug and tests: the recorder's parts sent, bytes of S3 traffic are in client.stats. */
  readonly stats: { partsSent: number; notesDrawn: number; tracesShown: number };
}

export function installCity(env: CityEnv): CityApi {
  const { client, lists, social, tuning, t, drive, phone } = env;
  const ct = tuning.coop;
  const city = drive.city;
  const spots = city.spots.items;
  const me = (): string => hex(client.identityId());
  let tracesOn = readTracesOn(env.store);
  const recorder = new TraceRecorder(ct);
  const players = new Map<string, TracePlayer>();
  const traceGhosts: TraceGhost[] = [];
  const stats = { partsSent: 0, notesDrawn: 0, tracesShown: 0 };
  let now = 0;
  let notesAt = -Infinity, tracesAt = -Infinity, boardAt = -Infinity;
  const thanked = new Set<number>();
  /** The challenge accepted from the feed: its spot gets the challenge's seed. */
  let pending: { spot: number; spotId: string; seed: number; name: Name; best: { stars: number; score: number; ms: number } } | null = null;
  /** The last own result, to say "record of the day" when the Board comes back. */
  let mine: { spot: number; stars: number; score: number; ms: number } | null = null;

  const districtCentres = city.districts.map((d) => ringCentre(d.ring));
  const world = (): ThingWorld => {
    const d = city.districtAt(drive.car.x, drive.car.y);
    const own = d ? city.districts.findIndex((x) => x.name === d) : -1;
    return {
      spots: spots.map((s) => ({ minigame: s.minigame, kind: s.kind, x: s.x / 10, y: s.y / 10 })),
      landmarks: city.landmarks.items.map((l) => ({ x: l.x / 10, y: l.y / 10 })),
      districts: districtCentres,
      meet: env.meet(),
      ownDistrict: own >= 0 ? own : null,
    };
  };
  const thingName = (th: Thing | null): string => {
    if (!th) return '…';
    if (th.kind === ThingKind.THING_SPOT) return spots[th.index]?.name ?? '…';
    if (th.kind === ThingKind.THING_LANDMARK) return city.landmarks.items[th.index]?.name ?? '…';
    return city.districts[th.index]?.name ?? '…';
  };
  const noteText = (k: NoteKind, th: Thing | null): string => {
    const key = noteKey(k);
    if (!key) return '';
    const spot = th && th.kind === ThingKind.THING_SPOT ? spots[th.index] : undefined;
    const game = spot?.minigame ? t(`mg_${spot.minigame}` as MessageKey) : '…';
    const place = thingName(th);
    return t(key, { game, place, landmark: place });
  };
  const noteThingOf = (n: Note): Thing | null => (n.thing && n.thing.kind ? { kind: n.thing.kind, index: n.thing.index } : null);
  const agoText = (s: number): string => {
    const a = ago(s);
    return t(a.key, a.args);
  };

  // ---------- rewards (economy.md v3, kind thanks)
  const loop = env.loop;
  const payThanks = (peer: Uint8Array): number => {
    if (!loop) return 0;
    loop.book.eco = { ...loop.book.eco, coop: readCoop(lists.readEco()) };
    const last = loop.book.pay({ by: 'player', op: 'coop', kind: 'thanks', peer: hex(peer), day: Math.floor(client.nowS() / 86400) });
    lists.writeEco(loop.book.eco.coop);
    if (last.amount > 0) void loop.save();
    return last.amount;
  };

  client.listeners.push((e) => {
    switch (e) {
      case 'room':
        notesAt = tracesAt = boardAt = -Infinity;
        players.clear();
        break;
      case 'traces': {
        const keep = new Map(players);
        players.clear();
        if (!tracesOn) break;
        for (const tr of client.traces) {
          const id = hex(tr.id);
          if (lists.isBlocked(id)) continue;
          const old = keep.get(id);
          players.set(id, old && old.trace.d.length === tr.d.length && old.trace.xDm === tr.xDm ? old : new TracePlayer(tr, now, ct.tracePauseS));
        }
        break;
      }
      case 'thanks':
        for (const th of client.thanks.splice(0)) {
          const amount = payThanks(th.id);
          const name = env.nameOf(th.name ?? { adj: 0, noun: 0, num: 1 });
          if (th.given) {
            thanked.add(th.note);
            phone.toast(t('coopNoteThanked', { name, amount }));
          } else {
            phone.toast(t('coopNoteThanksGot', { name, text: noteText(th.kind, null), amount }));
          }
        }
        notesAt = -Infinity;
        break;
      case 'board': {
        const m = mine;
        mine = null;
        const r = m ? client.board?.records.find((x) => x.spot === m.spot) : undefined;
        if (!m || !r) break;
        const isMe = (b: { id: Uint8Array; stars: number; score: number; ms: number } | undefined): boolean =>
          !!b && hex(b.id) === me() && b.stars === m.stars && b.score === m.score && b.ms === m.ms;
        const place = spots[m.spot]?.name ?? '';
        if (isMe(r.all)) phone.toast(t('coopRecordAll', { place }));
        else if (isMe(r.day)) phone.toast(t('coopRecordDay', { place }));
        break;
      }
      default:
        break;
    }
  });

  // ---------- results → records and challenges
  loop?.onOutcome.push((o) => {
    const i = spots.findIndex((s) => s.id === o.spot);
    const spot = spots[i];
    const ch = pending && pending.spotId === o.spot ? pending : null;
    pending = null;
    if (o.aborted || !spot || spot.minigame !== o.minigame || client.state !== 'joined') return;
    const ms = Math.max(1, Math.round(o.playedMs ?? 1));
    if (ch) {
      const name = env.nameOf(ch.name);
      phone.toast(beats({ stars: o.stars, score: o.score, ms }, ch.best) ? t('coopChallengeBeaten', { name }) : t('coopChallengeMissed', { name }));
    }
    mine = { spot: i, stars: o.stars, score: o.score, ms };
    client.result(i, o.stars, o.score, ms, o.seed ?? 0);
  });
  if (loop) loop.seedFor = (spotId) => (pending && pending.spotId === spotId ? pending.seed : null);

  // ---------- signs: the wheel group, thanks by honking
  social.wheelExtra.push((close) => {
    const w = world(), car = drive.car;
    const buttons = NOTE_KINDS.map((k) => {
      const th = noteNeedsThing(k) ? noteThing(k, w, car.x, car.y, ct.noteThingM) : null;
      const b = h('button.coop-btn.coop-note-btn', {
        type: 'button', disabled: noteNeedsThing(k) && !th, onclick: () => {
          if (!client.notePut(k, th, car.x, car.y)) phone.toast(t('coopOffline'));
          else phone.toast(t('coopNotePlaced', { text: noteText(k, th) }));
          close();
        },
      }, noteText(k, th));
      b.dataset['note'] = String(k);
      return b;
    });
    return [h('div.coop-group-title', {}, t('coopWheelNotes')), h('div.coop-grid', {}, ...buttons)];
  });
  social.onHonk.push(() => {
    if (client.state !== 'joined') return;
    const n = thankTarget(client.notes, me(), drive.car.x, drive.car.y, ct.noteThankM, hex, thanked);
    if (n && !lists.isBlocked(hex(n.id)) && client.noteThank(n.note)) thanked.add(n.note);
  });

  // ---------- per frame
  const update = (nowMs: number, _dt: number): void => {
    now = nowMs;
    traceGhosts.length = 0;
    if (client.state !== 'joined') return;
    const car = drive.car;
    const live = tracesOn && !env.paused() && !env.playing();
    const part = recorder.update(nowMs, live ? { x: car.x, y: car.y, heading: car.heading, layer: car.layer, speed: car.forwardSpeed } : null);
    if (part && tracesOn && client.tracePart(part)) stats.partsSent++;
    if (boardAt === -Infinity) {
      boardAt = nowMs;
      client.boardGet();
    }
    if (nowMs - notesAt >= ct.notesRefreshS * 1000) {
      notesAt = nowMs;
      client.notesGet();
    }
    if (tracesOn && nowMs - tracesAt >= ct.tracesRefreshS * 1000) {
      tracesAt = nowMs;
      client.tracesGet();
    }
    for (const p of players.values()) {
      const q = p.at(nowMs);
      const tr = p.trace;
      if (!q) continue;
      const l = tr.look;
      traceGhosts.push({
        x: q.x, y: q.y, heading: q.heading, layer: q.layer, look: { car: l?.car ?? 0, paint: l?.paint ?? 0, wheels: l?.wheels ?? 0, decal: l?.decal ?? 0 },
        name: tr.name ?? { adj: 0, noun: 0, num: 1 }, ageS: tr.ageS,
      });
    }
    stats.tracesShown = traceGhosts.length;
  };

  // ---------- overlay: signs by the road, trace tags
  const draw = (ctx: CanvasRenderingContext2D, w: number, hgt: number): void => {
    stats.notesDrawn = 0;
    if (client.state !== 'joined') return;
    const car = drive.car, px = ct.notePx;
    const near = (client.notes ?? [])
      .filter((n) => !lists.isBlocked(hex(n.id)))
      .map((n) => ({ n, d: Math.hypot(n.xDm / 10 - car.x, n.yDm / 10 - car.y) }))
      .filter((x) => x.d <= ct.noteShowM)
      .sort((a, b) => a.d - b.d)
      .slice(0, ct.notesShownMax);
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    const myId = me();
    for (const { n, d } of near) {
      const q = env.toScreen(n.xDm / 10, n.yDm / 10, w, hgt);
      if (!Number.isFinite(q.x) || q.x < -80 || q.y < -40 || q.x > w + 80 || q.y > hgt + 40) continue;
      stats.notesDrawn++;
      const text = noteText(n.kind, noteThingOf(n));
      const by = t('coopNoteBy', { name: env.nameOf(n.name ?? { adj: 0, noun: 0, num: 1 }), ago: agoText(n.ageS) });
      const canThank = hex(n.id) !== myId && !n.thanked && !thanked.has(n.note) && d <= ct.noteThankM;
      const hint = canThank ? t('coopNoteThankHint') : n.thanks > 0 ? `♥ ${n.thanks}` : '';
      ctx.font = `800 ${px}px system-ui, sans-serif`;
      const w1 = ctx.measureText(text).width;
      ctx.font = `500 ${Math.round(px * 0.82)}px system-ui, sans-serif`;
      const w2 = Math.max(ctx.measureText(by).width, ctx.measureText(hint).width);
      const bw = Math.max(w1, w2) + px * 1.2, bh = px * (hint ? 3.6 : 2.7);
      const top = q.y - bh - px * 1.4;
      // post
      ctx.fillStyle = tokens.colorCoopNoteInk;
      ctx.fillRect(q.x - 1.5, top + bh, 3, px * 1.4);
      ctx.fillStyle = tokens.colorCoopNote;
      ctx.strokeStyle = tokens.colorCoopNoteInk;
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.roundRect(q.x - bw / 2, top, bw, bh, px * 0.35);
      ctx.fill();
      ctx.stroke();
      ctx.fillStyle = tokens.colorCoopNoteInk;
      ctx.font = `800 ${px}px system-ui, sans-serif`;
      ctx.fillText(text, q.x, top + px * 0.9);
      ctx.font = `500 ${Math.round(px * 0.82)}px system-ui, sans-serif`;
      ctx.globalAlpha = 0.75;
      ctx.fillText(by, q.x, top + px * 1.95);
      if (hint) ctx.fillText(hint, q.x, top + px * 2.95);
      ctx.globalAlpha = 1;
    }
    // trace tags: name and "trace · 3 h ago", always marked
    const tagPx = ct.tagPx;
    for (const g of traceGhosts) {
      if (Math.hypot(g.x - car.x, g.y - car.y) > ct.tagRangeM || (g.layer < 0) !== (car.layer < 0)) continue;
      const q = env.toScreen(g.x, g.y, w, hgt);
      if (!Number.isFinite(q.x) || q.x < 0 || q.y < 0 || q.x > w || q.y > hgt) continue;
      const name = env.nameOf(g.name), st = t('coopTraceTag', { ago: agoText(g.ageS) });
      const y = q.y - ct.tagLiftPx;
      ctx.font = `700 ${tagPx}px system-ui, sans-serif`;
      const bw = Math.max(ctx.measureText(name).width, ctx.measureText(st).width) + tagPx, bh = tagPx * 2.6;
      ctx.globalAlpha = 0.7;
      ctx.fillStyle = tokens.colorCoopTagBg;
      ctx.beginPath();
      ctx.roundRect(q.x - bw / 2, y - bh / 2, bw, bh, tagPx * 0.6);
      ctx.fill();
      ctx.fillStyle = tokens.colorCoopTagInk;
      ctx.fillText(name, q.x, y - tagPx * 0.55);
      ctx.fillStyle = tokens.colorCoopTagMuted;
      ctx.font = `500 ${Math.round(tagPx * 0.85)}px system-ui, sans-serif`;
      ctx.fillText(st, q.x, y + tagPx * 0.6);
      ctx.globalAlpha = 1;
    }
  };

  // ---------- feed: challenge cards hosted by people
  const feedCards = (): HTMLElement[] => {
    if (client.state !== 'joined') return [];
    if (now - boardAt >= ct.boardRefreshS * 1000) {
      boardAt = now;
      client.boardGet();
    }
    const car = drive.car;
    const cards = pickChallenges(client.board, me(), lists.isBlocked, (id) => social.isContact(id),
      (i) => (spots[i] ? { x: spots[i]!.x / 10, y: spots[i]!.y / 10 } : null), car.x, car.y, ct.challengeCards, hex);
    return cards.map((c) => {
      const spot = spots[c.spot]!;
      const name = env.nameOf(c.best.name ?? { adj: 0, noun: 0, num: 1 });
      const game = spot.minigame ? t(`mg_${spot.minigame}` as MessageKey) : '';
      const colour = tokens.colorCoopRings[(c.best.id[0] ?? 0) % tokens.colorCoopRings.length] ?? tokens.colorCoopParty;
      const host = h('span.coop-host', {}, (name[0] ?? '?').toUpperCase());
      host.style.background = colour;
      return h('div.coop-feed-card.coop-challenge', {},
        host,
        h('span.coop-feed-text', {},
          h('span.coop-feed-label', {}, t('coopChallengeLabel')),
          c.contact ? h('span.coop-feed-label.contact', {}, t('coopChallengeContact')) : null,
          ' ', t('coopChallenge', { name, game, score: c.best.score }),
          h('span.coop-muted', {}, ` · ${spot.name} · ${agoText(c.ageS)}`)),
        h('button.coop-btn.primary.coop-challenge-go', { type: 'button', onclick: () => {
          pending = { spot: c.spot, spotId: spot.id, seed: c.seed, name: c.best.name ?? { adj: 0, noun: 0, num: 1 }, best: { stars: c.best.stars, score: c.best.score, ms: c.best.ms } };
          if (social.goSpot(c.spot)) phone.phone.close();
        } }, t('coopGo')));
    });
  };

  // ---------- Settings: traces switch and own signs
  const settings = (host: HTMLElement): (() => void) => {
    const box = h('div.taxi-app.coop-city', {});
    const render = (): void => {
      const tick = h('span.travel-name', {}, `${tracesOn ? '✓ ' : ''}${t('coopSettingTraces')}`);
      const toggle = h('button.travel-row.coop-traces', { type: 'button', onclick: () => {
        tracesOn = !tracesOn;
        writeTracesOn(env.store, tracesOn);
        if (!tracesOn) {
          recorder.end();
          players.clear();
          client.traceClear();
        } else tracesAt = -Infinity;
        render();
      } }, tick);
      const myId = me();
      const own = (client.notes ?? []).filter((n) => hex(n.id) === myId);
      const rows = own.map((n) => h('div.coop-row.coop-note-own', {},
        h('span.travel-name', {}, `${noteText(n.kind, noteThingOf(n))} · ${agoText(n.ageS)}${n.thanks ? ` · ♥ ${n.thanks}` : ''}`),
        h('button.coop-btn', { type: 'button', onclick: () => {
          client.noteDel(n.note);
        } }, t('coopNoteRemove'))));
      box.replaceChildren(toggle, h('p.coop-muted', {}, t('coopTracesHint')),
        h('h3', {}, t('coopNotesMine')), ...(rows.length ? rows : [h('p.coop-muted', {}, t('coopNotesNone'))]),
        h('p.coop-muted', {}, t('coopNotesHint', { count: ct.notesMax })));
    };
    render();
    const onNotes = (e: string): void => {
      if (e === 'notes') render();
    };
    client.listeners.push(onNotes);
    host.append(box);
    return () => {
      const i = client.listeners.indexOf(onNotes);
      if (i >= 0) client.listeners.splice(i, 1);
      box.remove();
    };
  };

  return {
    update, draw, feedCards, settings, stats,
    get traceGhosts() {
      return traceGhosts;
    },
    get tracesOn() {
      return tracesOn;
    },
  };
}
