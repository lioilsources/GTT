import { create, fromBinary, toBinary, type MessageInitShape } from '@bufbuild/protobuf';

import {
  ClientMsgSchema, RefuseReason, ServerMsgSchema, Status, PoseFlag, type Look, type ServerMsg,
} from '../gen/pb/coop_pb';
import type { TuningCoop } from '../gen/tuning';
import type { Identity, IdentityStore, Name } from './identity';
import { PeerTrack } from './interp';
import { headingRad, headingUnits } from './rules';

/**
 * The Spolu connection of one client (specs/coop.md v2 "Klient"): one WebSocket opened only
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
}

export type CoopEvent = 'update' | 'renameLimit' | 'name' | 'peers';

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
        if (body.value.name) {
          this.env.identity.setName(body.value.name);
          this.emit('name');
        }
        this.send({ body: { case: 'join', value: { city: this.env.city } } });
        break;
      }
      case 'room': {
        this.peers.clear();
        this.slot = body.value.slot;
        for (const p of body.value.peers) this.upsert(p);
        this.state = 'joined';
        this.attempt = 0;
        this.lastPose = -Infinity;
        this.lastStatus = null;
        this.emit('peers');
        break;
      }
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
    });
  }

  /** The own identity's current name. */
  get name(): Name {
    return (this.me ?? this.env.identity.get()).name;
  }
}
