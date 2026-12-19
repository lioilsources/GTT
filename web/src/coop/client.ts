import { create, fromBinary, toBinary, type MessageInitShape } from '@bufbuild/protobuf';

import {
  ClientMsgSchema, MatchMode, RefuseReason, ServerMsgSchema, Status, PoseFlag, type Board, type ContactInfo, type Look, type Match,
  type MatchEnd, type MatchPeer, type Note, type NoteKind, type ServerMsg, type SignalKind, type Thank, type ThingKind, type Trace,
  type TracePart,
} from '../gen/pb/coop_pb';
import type { TuningCoop } from '../gen/tuning';
import type { Identity, IdentityStore, Name } from './identity';
import { PeerTrack } from './interp';
import { headingRad, headingUnits } from './rules';

/**
 * The Spolu connection of one client (specs/coop.md v4 "Klient", S2 signals, crew and contacts): one WebSocket opened only
 * after the first frame, reconnect with a doubling delay, Hello → Join → Room, own poses at
 * send_hz / idle_send_hz, peers with interpolated tracks. Pure apart from the injected socket
 * and clocks: no timers, everything advances in update(); errors never reach the console.
 */

/** The part of WebSocket the client uses (a fake in tests). */
export interface SocketLike {
  binaryType: string;
  send(b: Uint8Array): void;
  close(): void;
  onopen: (() => void) | null;
  onmessage: ((e: { data: unknown }) => void) | null;
  onclose: (() => void) | null;
  onerror: (() => void) | null;
}

export type CoopState = 'idle' | 'connecting' | 'joined' | 'waiting' | 'off';

export type LookIdx = Pick<Look, 'car' | 'paint' | 'wheels' | 'decal'>;

/** Own car for the pose (game units). */
export interface OwnPose {
  x: number;
  y: number;
  heading: number;
  /** Signed speed along the heading, m/s. */
  speed: number;
  layer: number;
  braking: boolean;
  lights: boolean;
  airborne: boolean;
  paused: boolean;
  /** Catalog index of the minigame being played, or -1. */
  minigame: number;
  /** Honking (POSE_FLAG_HORN, specs/coop.md v4 "Klakson"). */
  horn?: boolean;
}

/** An incoming signal (SignalIn), with the local time it came. */
export interface Incoming {
  from: number;
  kind: SignalKind;
  thing: { kind: ThingKind; index: number } | null;
  to: number;
  at: number;
  /** v6: how to play together (INVITE_GAME). */
  mode: MatchMode;
}

export interface Peer {
  slot: number;
  id: Uint8Array;
  name: Name;
  look: LookIdx;
  color: number;
  party: boolean;
  status: Status;
  minigame: number;
  track: PeerTrack;
  /** Last map dot (metres) and when it came (local ms), or null. */
  dot: { x: number; y: number; at: number } | null;
  /** Local ms of the last pose with POSE_FLAG_HORN (−∞ = never). */
  hornAt: number;
}

export interface CoopClientEnv {
  url: string;
  tuning: TuningCoop;
  /** City index in CityId order. */
  city: number;
  identity: IdentityStore;
  socket: (url: string) => SocketLike;
  /** Wall clock, ms since 1970 (server offset, city of the day). */
  wall: () => number;
  /** The crew code sent in every Join (S2), or null. */
  party?: () => Uint8Array | null;
  /** Blocked ids, sent again after every Room (the server does not store blocks). */
  blocked?: () => readonly Uint8Array[];
}

export type CoopEvent =
  | 'update' | 'renameLimit' | 'name' | 'peers' | 'signal' | 'offer' | 'contacts' | 'partyCode' | 'room' | 'partyBad'
  | 'board' | 'notes' | 'thanks' | 'traces'
  | 'match' | 'matchPeer' | 'matchGo' | 'moveIn' | 'matchEnd' | 'matchLost'
  | 'meetShot' | 'partyWeek' | 'race';

/** Race messages of protocol 6 (specs/coop.md v8 "Závody"), queued for the race UI. */
export type RaceIn = Extract<ServerMsg['body'], { case: 'raceOpen' | 'raceRefuse' | 'raceField' | 'raceState' | 'raceHit' | 'raceEnd' }>;

export class CoopClient {
  state: CoopState = 'idle';
  readonly peers = new Map<number, Peer>();
  /** Own slot in the room (0 = none). */
  slot = 0;
  /** Server minus wall clock (ms) once known. */
  serverOffset: number | null = null;
  /** Counters for the data budget (payload bytes, without WebSocket and TLS framing). */
  readonly stats = { msgsIn: 0, msgsOut: 0, bytesIn: 0, bytesOut: 0, connects: 0 };
  readonly listeners: Array<(e: CoopEvent) => void> = [];
  /** Signals not yet shown (the UI drains it on 'signal'). */
  readonly inbox: Incoming[] = [];
  /** Contact offers not yet shown (slot, id). */
  readonly offers: Array<{ from: number; id: Uint8Array }> = [];
  /** The last contact list (null = not asked yet). */
  contacts: ContactInfo[] | null = null;
  /** The crew code from PartyCode (a new crew). */
  partyCode: Uint8Array | null = null;
  /** The crew in effect from Room.party (empty = none). */
  roomParty: Uint8Array = new Uint8Array();
  /** S3: records and challenges of the city (null = not asked yet). */
  board: Board | null = null;
  /** S3: signs around the own car (null = not asked yet). */
  notes: Note[] | null = null;
  /** S3: thanks not yet shown (the UI drains it on 'thanks'). */
  readonly thanks: Thank[] = [];
  /** S3: traces of other people near the own car. */
  traces: Trace[] = [];
  /** S4: the match this player is in (Match, kept up to date by MatchGo), or null. */
  match: Match | null = null;
  /** S4: what came for the match, drained by the UI on its event. */
  readonly matchPeers: MatchPeer[] = [];
  readonly moveIns: Array<{ match: number; ply: number; a: number[] }> = [];
  readonly matchEnds: MatchEnd[] = [];
  /** S5: group photos announced by the server (MeetShotGo), drained by the UI on 'meetShot'. */
  readonly meetShots: Array<{ from: number; landmark: number; atMs: number }> = [];
  /** S5: the own crew's week (PartyWeek), null = none yet or no crew. */
  partyWeek: { week: number; dm: number; goalDm: number } | null = null;
  /** v8: protocol of the server (Welcome), 0 until known. */
  serverProtocol = 0;
  /** v8: the race of the room (last RaceOpen; null = none or RACE_NONE). */
  raceOpen: Extract<ServerMsg['body'], { case: 'raceOpen' }>['value'] | null = null;
  /** v8: race messages not yet taken by the race UI (drained on 'race'). */
  readonly raceIn: RaceIn[] = [];
  /** Local ms until which the match must come again after Room (else it ended: server restart). */
  private matchCheck = -1;
  private lastSignal = -Infinity;
  private district = -1;

  private ws: SocketLike | null = null;
  private attempt = 0;
  private nextTry = 0;
  private now = 0;
  private seq = 0;
  private lastPose = -Infinity;
  private lastPing = 0;
  private lastStatus: Status | null = null;
  private look: LookIdx = { car: 0, paint: 0, wheels: 0, decal: 0 };
  private sentLook = '';
  private me: Identity | null = null;

  constructor(private readonly env: CoopClientEnv) {}

  private emit(e: CoopEvent): void {
    for (const l of this.listeners) l(e);
  }

  /** Local ms of the last update (the clock of peer arrivals, PeerTrack.latestAt). */
  get localMs(): number {
    return this.now;
  }

  /** Allowed to connect from now on (after the first frame). */
  start(nowMs: number): void {
    if (this.state !== 'idle') return;
    this.now = nowMs;
    this.open();
  }

  /** Stops for good (settings switch off, REFUSE_UPDATE). */
  stop(): void {
    this.state = 'off';
    this.drop();
  }

  /** Back on after stop() (settings switch on). */
  resume(nowMs: number): void {
    if (this.state !== 'off') return;
    this.state = 'idle';
    this.attempt = 0;
    this.start(nowMs);
  }

  /** Network or tab came back: try now instead of waiting. */
  retryNow(): void {
    if (this.state === 'waiting') this.nextTry = this.now;
  }

  setLook(l: LookIdx): void {
    this.look = { car: l.car, paint: l.paint, wheels: l.wheels, decal: l.decal };
  }

  /** Asks for a new drawn name (Rename). */
  rename(): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'rename', value: { name: this.env.identity.drawName() } } });
    return true;
  }

  /** Wall-clock seconds, from the server clock once known (city of the day, meetups). */
  nowS(): number {
    return Math.floor((this.env.wall() + (this.serverOffset ?? 0)) / 1000);
  }

  /** One frame: reconnects, sends the own pose and pings, samples peer tracks. */
  update(nowMs: number, dt: number, own: OwnPose | null): void {
    this.now = nowMs;
    const t = this.env.tuning;
    if (this.state === 'waiting' && nowMs >= this.nextTry) this.open();
    if (this.state === 'joined') {
      if (own) this.sendPose(own, nowMs);
      if (nowMs - this.lastPing >= t.pingS * 1000) {
        this.lastPing = nowMs;
        this.send({ body: { case: 'ping', value: { tMs: Math.round(nowMs) % 65536 } } });
      }
    }
    for (const p of this.peers.values()) p.track.sample(nowMs, dt);
    if (this.matchCheck >= 0 && nowMs > this.matchCheck) {
      this.matchCheck = -1;
      if (this.match) {
        this.match = null;
        this.emit('matchLost');
      }
    }
  }

  private sendPose(o: OwnPose, nowMs: number): void {
    const t = this.env.tuning;
    const moving = Math.abs(o.speed) >= t.movingMps;
    const status = o.paused ? Status.PHONE : o.minigame >= 0 ? Status.MINIGAME : moving ? Status.DRIVING : Status.STOPPED;
    const changed = status !== this.lastStatus;
    const every = 1000 / (moving ? t.sendHz : t.idleSendHz);
    const lookKey = `${this.look.car},${this.look.paint},${this.look.wheels},${this.look.decal}`;
    if (lookKey !== this.sentLook) {
      this.sentLook = lookKey;
      this.send({ body: { case: 'look', value: this.look } });
    }
    // A little slack so a 60 fps loop keeps send_hz (125 ms is 7.5 frames).
    if (!changed && nowMs - this.lastPose < every - 4) return;
    this.lastPose = nowMs;
    this.lastStatus = status;
    this.seq = (this.seq + 1) >>> 0;
    let flags = 0;
    if (o.braking) flags |= PoseFlag.BRAKE;
    if (o.lights) flags |= PoseFlag.LIGHTS;
    if (o.airborne) flags |= PoseFlag.JUMP;
    if (o.horn) flags |= PoseFlag.HORN;
    this.send({
      body: {
        case: 'pose',
        value: {
          seq: this.seq, tMs: Math.round(nowMs) % 65536, xDm: Math.round(o.x * 10), yDm: Math.round(o.y * 10),
          heading: headingUnits(o.heading), speedCms: Math.round(o.speed * 100), layer: o.layer, flags, status,
          minigame: status === Status.MINIGAME ? o.minigame : 0,
        },
      },
    });
  }

  private open(): void {
    this.drop();
    this.state = 'connecting';
    this.stats.connects++;
    let ws: SocketLike;
    try {
      ws = this.env.socket(this.env.url);
    } catch {
      this.lost();
      return;
    }
    this.ws = ws;
    ws.binaryType = 'arraybuffer';
    ws.onopen = () => {
      if (this.ws !== ws) return;
      const me = (this.me = this.env.identity.get());
      this.send({ body: { case: 'hello', value: { protocol: this.env.tuning.protocol, id: me.id, key: me.key, name: me.name, look: this.look } } });
      this.sentLook = `${this.look.car},${this.look.paint},${this.look.wheels},${this.look.decal}`;
    };
    ws.onmessage = (e) => {
      if (this.ws !== ws) return;
      if (e.data instanceof ArrayBuffer) this.receive(new Uint8Array(e.data));
      else if (e.data instanceof Uint8Array) this.receive(e.data);
    };
    ws.onerror = () => {
      // The browser logs the failed connection itself; onclose follows.
    };
    ws.onclose = () => {
      if (this.ws !== ws) return;
      this.ws = null;
      this.lost();
    };
  }

  /** Closes the socket without scheduling anything. */
  private drop(): void {
    const ws = this.ws;
    this.ws = null;
    if (ws) {
      ws.onopen = ws.onmessage = ws.onclose = ws.onerror = null;
      try {
        ws.close();
      } catch {
        // already closed
      }
    }
    this.slot = 0;
    if (this.peers.size > 0) {
      this.peers.clear();
      this.emit('peers');
    }
  }

  /** The socket went away: wait min · 2^k (up to max) unless stopped. */
  private lost(): void {
    this.slot = 0;
    if (this.peers.size > 0) {
      this.peers.clear();
      this.emit('peers');
    }
    if (this.state === 'off') return;
    const t = this.env.tuning;
    const delay = Math.min(t.reconnectMinS * 2 ** this.attempt, t.reconnectMaxS) * 1000;
    this.attempt = Math.min(this.attempt + 1, 30);
    this.nextTry = this.now + delay;
    this.state = 'waiting';
  }

  /** Delay of the next attempt in ms (tests, settings line). */
  get retryInMs(): number {
    return this.state === 'waiting' ? Math.max(0, this.nextTry - this.now) : 0;
  }

  private send(m: MessageInitShape<typeof ClientMsgSchema>): void {
    const ws = this.ws;
    if (!ws) return;
    const b = toBinary(ClientMsgSchema, create(ClientMsgSchema, m));
    try {
      ws.send(b);
    } catch {
      return;
    }
    this.stats.msgsOut++;
    this.stats.bytesOut += b.length;
  }

  /** One server frame. Unreadable frames are dropped silently. */
  receive(b: Uint8Array): void {
    let m: ServerMsg;
    try {
      m = fromBinary(ServerMsgSchema, b);
    } catch {
      return;
    }
    this.stats.msgsIn++;
    this.stats.bytesIn += b.length;
    const body = m.body;
    switch (body.case) {
      case 'welcome': {
        this.serverOffset = Number(body.value.serverMs) - this.env.wall();
        this.serverProtocol = body.value.protocol;
        if (body.value.name) {
          this.env.identity.setName(body.value.name);
          this.emit('name');
        }
        const party = this.env.party?.() ?? null;
        this.sentParty = party;
        this.send({ body: { case: 'join', value: { city: this.env.city, ...(party ? { party } : {}) } } });
        break;
      }
      case 'room': {
        this.peers.clear();
        this.notes = null;
        this.raceOpen = null; // a race of this room comes again as RaceOpen
        this.traces = [];
        this.slot = body.value.slot;
        for (const p of body.value.peers) this.upsert(p);
        this.state = 'joined';
        this.attempt = 0;
        this.lastPose = -Infinity;
        this.lastStatus = null;
        this.roomParty = body.value.party;
        if (body.value.party.length === 0) this.partyWeek = null;
        this.district = -1;
        // S4: a match of this player comes again right after Room; if not, the server forgot it.
        this.matchCheck = this.match ? this.now + 2000 : -1;
        for (const id of this.env.blocked?.() ?? []) this.send({ body: { case: 'block', value: { id, on: true } } });
        this.emit('peers');
        this.emit('room');
        if (this.sentParty && this.sentParty.length > 0 && body.value.party.length === 0) this.emit('partyBad');
        break;
      }
      case 'signal': {
        const sg = body.value.signal;
        if (!sg) break;
        const th = sg.thing;
        this.inbox.push({ from: body.value.from, kind: sg.kind, to: sg.to, thing: th && th.kind ? { kind: th.kind, index: th.index } : null, at: this.now, mode: sg.mode });
        if (this.inbox.length > 16) this.inbox.shift();
        this.emit('signal');
        break;
      }
      case 'contactOffer':
        this.offers.push({ from: body.value.from, id: body.value.id });
        if (this.offers.length > 8) this.offers.shift();
        this.emit('offer');
        break;
      case 'contacts':
        this.contacts = body.value.list;
        this.emit('contacts');
        break;
      case 'partyCode':
        this.partyCode = body.value.code;
        this.roomParty = body.value.code;
        this.emit('partyCode');
        break;
      case 'peerJoin':
        this.upsert(body.value);
        this.emit('peers');
        break;
      case 'peerLeave':
        if (this.peers.delete(body.value.slot)) this.emit('peers');
        break;
      case 'poses':
        for (const pp of body.value.poses) {
          const peer = this.peers.get(pp.slot), p = pp.pose;
          if (!peer || !p) continue;
          peer.status = p.status;
          peer.minigame = p.minigame;
          if (p.flags & PoseFlag.HORN) peer.hornAt = this.now;
          peer.track.push({ x: p.xDm / 10, y: p.yDm / 10, heading: headingRad(p.heading), speed: p.speedCms / 100, layer: p.layer, t: p.tMs }, this.now);
        }
        break;
      case 'dots':
        for (const d of body.value.dots) {
          const peer = this.peers.get(d.slot);
          if (peer) peer.dot = { x: d.xDm / 10, y: d.yDm / 10, at: this.now };
        }
        break;
      case 'pong':
        this.serverOffset = Number(body.value.serverMs) - this.env.wall();
        break;
      case 'nameSet':
        if (body.value.name) {
          this.env.identity.setName(body.value.name);
          this.emit('name');
        }
        break;
      case 'refused':
        this.refused(body.value.reason);
        break;
      case 'board':
        this.board = body.value;
        this.emit('board');
        break;
      case 'notes':
        this.notes = body.value.list;
        this.emit('notes');
        break;
      case 'thanks':
        this.thanks.push(...body.value.list);
        if (this.thanks.length > 32) this.thanks.splice(0, this.thanks.length - 32);
        this.emit('thanks');
        break;
      case 'traces':
        this.traces = body.value.list;
        this.emit('traces');
        break;
      case 'match':
        this.match = body.value;
        this.matchCheck = -1;
        this.emit('match');
        break;
      case 'matchPeer':
        if (this.match?.match !== body.value.match) break;
        if (body.value.state === 1) this.match.peerReady = true;
        this.matchPeers.push(body.value);
        if (this.matchPeers.length > 16) this.matchPeers.shift();
        this.emit('matchPeer');
        break;
      case 'matchGo':
        if (this.match?.match !== body.value.match) break;
        this.match.startMs = body.value.startMs;
        this.emit('matchGo');
        break;
      case 'moveIn':
        if (this.match?.match !== body.value.match) break;
        this.moveIns.push({ match: body.value.match, ply: body.value.ply, a: [...body.value.a] });
        this.emit('moveIn');
        break;
      case 'matchEnd':
        if (this.match?.match === body.value.match) this.match = null;
        this.matchEnds.push(body.value);
        this.emit('matchEnd');
        break;
      case 'meetShotGo':
        this.meetShots.push({ from: body.value.from, landmark: body.value.landmark, atMs: Number(body.value.atMs) });
        if (this.meetShots.length > 4) this.meetShots.shift();
        this.emit('meetShot');
        break;
      case 'partyWeek':
        this.partyWeek = { week: body.value.week, dm: Number(body.value.dm), goalDm: Number(body.value.goalDm) };
        this.emit('partyWeek');
        break;
      case 'raceOpen':
      case 'raceRefuse':
      case 'raceField':
      case 'raceState':
      case 'raceHit':
      case 'raceEnd':
        if (body.case === 'raceOpen') this.raceOpen = body.value.phase === 0 ? null : body.value;
        this.raceIn.push(body);
        if (this.raceIn.length > 64) this.raceIn.shift();
        this.emit('race');
        break;
      default:
        break;
    }
  }

  private refused(r: RefuseReason): void {
    switch (r) {
      case RefuseReason.REFUSE_UPDATE:
        this.stop();
        this.emit('update');
        break;
      case RefuseReason.REFUSE_BAD_KEY:
        this.env.identity.fresh();
        this.attempt = 0;
        break;
      case RefuseReason.REFUSE_RENAME:
        this.emit('renameLimit');
        break;
      default:
        break; // FULL, RATE, BAD_HELLO: the server closes, onclose waits as for an outage
    }
  }

  private upsert(p: { slot: number; id: Uint8Array; name?: Name; look?: LookIdx; color: number; party: boolean }): void {
    const old = this.peers.get(p.slot);
    const look = p.look ?? { car: 0, paint: 0, wheels: 0, decal: 0 };
    const name = p.name ?? { adj: 0, noun: 0, num: 1 };
    if (old && old.id.length === p.id.length && old.id.every((x, i) => x === p.id[i])) {
      old.name = { adj: name.adj, noun: name.noun, num: name.num };
      old.look = { car: look.car, paint: look.paint, wheels: look.wheels, decal: look.decal };
      old.color = p.color;
      old.party = p.party;
      return;
    }
    this.peers.set(p.slot, {
      slot: p.slot, id: p.id, name: { adj: name.adj, noun: name.noun, num: name.num },
      look: { car: look.car, paint: look.paint, wheels: look.wheels, decal: look.decal },
      color: p.color, party: p.party, status: Status.DRIVING, minigame: 0, track: new PeerTrack(this.env.tuning), dot: null,
      hornAt: -Infinity,
    });
  }

  // ---------- S2 (protocol 2)

  /**
   * Sends a template signal (to = slot, 0 = everyone around). false when not joined or within
   * signal_min_ms of the last one (the server would drop it).
   */
  signal(kind: SignalKind, to: number, thing: { kind: ThingKind; index: number } | null, mode: MatchMode = MatchMode.MATCH_VERSUS): boolean {
    if (this.state !== 'joined' || this.now - this.lastSignal < this.env.tuning.signalMinMs) return false;
    this.lastSignal = this.now;
    this.send({ body: { case: 'signal', value: { kind, to, ...(thing ? { thing } : {}), mode } } });
    return true;
  }

  // ---------- S4 (protocol 4, specs/coop.md v6 "Společné minihry")

  /** Server ms now (local wall clock with the server offset). */
  serverNowMs(): number {
    return this.env.wall() + (this.serverOffset ?? 0);
  }

  matchNew(to: number, mode: MatchMode, spot: number, level: number): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'matchNew', value: { to, mode, spot, level } } });
    return true;
  }

  matchReady(match: number, fp: number): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'matchReady', value: { match, fp: fp >>> 0 } } });
    return true;
  }

  matchProgress(match: number, step: number, score: number): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'matchProgress', value: { match, step: Math.max(0, Math.round(step)), score: Math.round(score) } } });
    return true;
  }

  matchDone(match: number, r: { stars: number; score: number; ms: number; aborted: boolean }): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'matchDone', value: { match, stars: r.stars, score: Math.round(r.score), ms: Math.max(0, Math.round(r.ms)), aborted: r.aborted } } });
    return true;
  }

  matchLeave(match: number): void {
    if (this.match?.match === match) this.match = null;
    if (this.state === 'joined') this.send({ body: { case: 'matchLeave', value: { match } } });
  }

  move(match: number, ply: number, a: readonly number[], fp: number, next: number): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'move', value: { match, ply, a: [...a], fp: fp >>> 0, next } } });
    return true;
  }

  moveAck(match: number, ply: number, fp: number, next: number): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'moveAck', value: { match, ply, fp: fp >>> 0, next } } });
    return true;
  }

  /** Debug and the smoke test: drops the socket as an outage would (reconnect follows). */
  dropForTest(): void {
    const ws = this.ws;
    if (!ws) return;
    this.ws = null;
    ws.onopen = ws.onmessage = ws.onclose = ws.onerror = null;
    try {
      ws.close();
    } catch {
      // already closed
    }
    this.lost();
  }

  /** ms until the next signal may go (0 = now). */
  get signalWaitMs(): number {
    return Math.max(0, this.env.tuning.signalMinMs - (this.now - this.lastSignal));
  }

  contact(id: Uint8Array, on: boolean): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'contact', value: { id, on } } });
    return true;
  }

  contactsGet(): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'contactsGet', value: {} } });
    return true;
  }

  partyNew(): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'partyNew', value: {} } });
    return true;
  }

  partyLeave(): void {
    this.partyCode = null;
    this.partyWeek = null;
    this.roomParty = new Uint8Array();
    this.sentParty = null;
    if (this.state === 'joined') this.send({ body: { case: 'partyLeave', value: {} } });
  }

  block(id: Uint8Array, on: boolean): void {
    if (this.state === 'joined') this.send({ body: { case: 'block', value: { id, on } } });
  }

  /** The own district (index + 1, 0 = none); sent only when it changes. */
  where(district: number): void {
    if (this.state !== 'joined' || district === this.district) return;
    this.district = district;
    this.send({ body: { case: 'where', value: { district } } });
  }

  private sentParty: Uint8Array | null = null;

  // ---------- S5 (protocol 5, specs/coop.md v7 "Srazy")

  /** The group photo at the meetup landmark (index in landmarks.yaml order). */
  meetShot(landmark: number): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'meetShot', value: { landmark } } });
    return true;
  }

  // ---------- S3 (protocol 3, specs/coop.md v5)

  /** A finished minigame at a spot (index in spots.yaml order). */
  result(spot: number, stars: number, score: number, ms: number, seed: number): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'result', value: { spot, stars, score, ms: Math.max(1, Math.round(ms)), seed: seed >>> 0 } } });
    return true;
  }

  boardGet(): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'boardGet', value: {} } });
    return true;
  }

  notePut(kind: NoteKind, thing: { kind: ThingKind; index: number } | null, x: number, y: number): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'notePut', value: { kind, ...(thing ? { thing } : {}), xDm: Math.round(x * 10), yDm: Math.round(y * 10) } } });
    return true;
  }

  notesGet(): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'notesGet', value: {} } });
    return true;
  }

  noteThank(note: number): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'noteThank', value: { note } } });
    return true;
  }

  noteDel(note: number): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'noteDel', value: { note } } });
    return true;
  }

  tracePart(p: Pick<TracePart, 'gapDs' | 'xDm' | 'yDm' | 'heading' | 'layer' | 'd'>): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'tracePart', value: p } });
    return true;
  }

  tracesGet(): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'tracesGet', value: {} } });
    return true;
  }

  traceClear(): boolean {
    if (this.state !== 'joined') return false;
    this.send({ body: { case: 'traceClear', value: {} } });
    return true;
  }

  // ---------- races (protocol 6, specs/coop.md v8 "Závody")

  /** True when races go through the server: joined and the server speaks protocol 6. */
  get racesOn(): boolean {
    return this.state === 'joined' && this.serverProtocol >= 6 && this.env.tuning.protocol >= 6;
  }

  /** Sends one race message (dropped when races are off). */
  sendRace(m: MessageInitShape<typeof ClientMsgSchema>['body']): boolean {
    if (!this.racesOn || !m) return false;
    this.send({ body: m });
    return true;
  }

  /** The own id (16 bytes). */
  identityId(): Uint8Array {
    return (this.me ?? this.env.identity.get()).id;
  }

  /** The own identity's current name. */
  get name(): Name {
    return (this.me ?? this.env.identity.get()).name;
  }
}
