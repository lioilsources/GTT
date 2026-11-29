import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { create, fromBinary, toBinary } from '@bufbuild/protobuf';
import { World } from 'planck';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { CoopClient, type OwnPose, type SocketLike } from '../src/coop/client';
import { citiesUrl, coopAllowed, readCoopOn, simCount, writeCoopOn, wsUrl, type KeyStore } from '../src/coop/config';
import { IDENTITY_KEY, IdentityStore, uniform, type RandomBytes } from '../src/coop/identity';
import { PeerTrack } from '../src/coop/interp';
import { nameText, nameWords } from '../src/coop/names';
import { cityOfDay, COOP_SPEC_VERSION, headingRad, headingUnits, unwrap16 } from '../src/coop/rules';
import { runScenario, SimPeers, type ScenarioInput } from '../src/coop/sim';
import { Car } from '../src/drive/car';
import { t as tr } from '../src/gen/i18n';
import { ClientMsgSchema, RefuseReason, ServerMsgSchema, Status } from '../src/gen/pb/coop_pb';
import { EdgeSchema, GraphSchema, NodeSchema, RoadClass } from '../src/gen/pb/citypack_pb';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { dodgeAll, type CarPose } from '../src/peds/pedestrians';
import { Traffic } from '../src/traffic/traffic';
import { City, RoadGraph } from '../src/world/model';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const ct = tuning.coop;
const t = (k: Parameters<typeof tr>[1], a?: Record<string, string | number>): string => tr('cs', k, a);

const memStore = (): KeyStore & { m: Map<string, string> } => {
  const m = new Map<string, string>();
  return { m, getItem: (k) => m.get(k) ?? null, setItem: (k, v) => void m.set(k, v) };
};
const throwing: KeyStore = {
  getItem: () => {
    throw new Error('blocked');
  },
  setItem: () => {
    throw new Error('blocked');
  },
};
/** Deterministic "random" bytes. */
const counter = (start = 1): RandomBytes => {
  let c = start;
  return (n) => Uint8Array.from({ length: n }, () => c++ & 255);
};
const words = { adjectives: 32, nouns: 32, numMax: ct.nameNumMax };

class FakeSocket implements SocketLike {
  binaryType = '';
  sent: Uint8Array[] = [];
  closed = false;
  onopen: (() => void) | null = null;
  onmessage: ((e: { data: unknown }) => void) | null = null;
  onclose: (() => void) | null = null;
  onerror: (() => void) | null = null;
  send(b: Uint8Array): void {
    this.sent.push(b);
  }
  close(): void {
    this.closed = true;
  }
  /** Client messages sent so far, decoded. */
  msgs() {
    return this.sent.map((b) => fromBinary(ClientMsgSchema, b).body);
  }
  serve(m: Parameters<typeof create<typeof ServerMsgSchema>>[1]): void {
    const b = toBinary(ServerMsgSchema, create(ServerMsgSchema, m));
    this.onmessage?.({ data: b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) });
  }
}

function setup() {
  const sockets: FakeSocket[] = [];
  const store = memStore();
  const identity = new IdentityStore(store, counter(), words);
  const client = new CoopClient({
    url: 'wss://example.test/v1/ws', tuning: ct, city: 1, identity, wall: () => 1_800_000_000_000,
    socket: () => {
      const s = new FakeSocket();
      sockets.push(s);
      return s;
    },
  });
  return { client, sockets, store, identity };
}

const own = (o: Partial<OwnPose> = {}): OwnPose => ({
  x: 10, y: 20, heading: Math.PI / 2, speed: 12, layer: 0, braking: false, lights: false, airborne: false, paused: false, minigame: -1, ...o,
});

/** Drives a client from Hello to Room with one peer in slot 3. */
function joined() {
  const s = setup();
  s.client.start(0);
  const sock = s.sockets[0]!;
  sock.onopen?.();
  sock.serve({ body: { case: 'welcome', value: { protocol: 1, serverMs: 1_800_000_005_000n, name: { adj: 2, noun: 3, num: 4 } } } });
  sock.serve({ body: { case: 'room', value: { city: 1, instance: 0, slot: 1, peers: [{ slot: 3, id: new Uint8Array(16).fill(7), name: { adj: 1, noun: 2, num: 9 }, color: 4 }] } } });
  return { ...s, sock };
}

describe('Spolu P0 helpers (specs/coop.md v2)', () => {
  // The implemented version must match the spec once parity says W is done (a shared PR may raise
  // the spec first, the web PR follows; DUALSTACK order shared → W → parity).
  const rows = parse(readFileSync(join(root, 'parity.yaml'), 'utf8')) as Array<{ id: string; spec: string; web: string }>;
  const f086 = rows.find((r) => r.id === 'F-086');
  it.skipIf(f086?.web !== 'done')('spec version (parity F-086 web done)', () => {
    const v = /\*\*version: (\d+)\*\*/.exec(readFileSync(join(root, 'specs', 'coop.md'), 'utf8'))![1];
    expect(COOP_SPEC_VERSION).toBe(Number(v));
    expect(f086!.spec).toBe(`specs/coop.md@${v}`);
  });
  it('unwraps the 16-bit sender clock', () => {
    expect(unwrap16(65500, 100)).toBe(65636);
    expect(unwrap16(65636, 65500)).toBe(65500);
    expect(unwrap16(0, 32768)).toBe(-32768);
    expect(unwrap16(0, 32767)).toBe(32767);
    expect(unwrap16(-100, 65535)).toBe(-1);
  });
  it('maps headings to 1024 units, north = 0, clockwise', () => {
    expect(headingUnits(Math.PI / 2)).toBe(0);
    expect(headingUnits(0)).toBe(256);
    expect(headingUnits(Math.PI)).toBe(768);
    expect(headingUnits(-Math.PI / 2)).toBe(512);
    for (let u = 0; u < 1024; u += 37) expect(headingUnits(headingRad(u))).toBe(u);
  });
  it('city of the day follows the UTC day', () => {
    expect(cityOfDay(0, 4)).toBe(0);
    expect(cityOfDay(86399, 4)).toBe(0);
    expect(cityOfDay(86400, 4)).toBe(1);
    expect(cityOfDay(-1, 4)).toBe(3);
  });
});

describe('Spolu config (specs/coop.md v2 "Kdy je Spolu zapnuté")', () => {
  it('needs a build address and none of the automated parameters', () => {
    expect(coopAllowed(new URLSearchParams(''), '', true)).toBe(false);
    expect(coopAllowed(new URLSearchParams(''), 'https://x.test', true)).toBe(true);
    expect(coopAllowed(new URLSearchParams(''), 'https://x.test', false)).toBe(false);
    for (const q of ['solo', 'bench', 'demo=roadster', 'gallery', 'mg=oko', 'skits', 'cars']) {
      expect(coopAllowed(new URLSearchParams(q), 'https://x.test', true), q).toBe(false);
    }
    expect(coopAllowed(new URLSearchParams('city=prague&debug'), 'https://x.test', true)).toBe(true);
  });
  it('derives the socket and cities addresses', () => {
    expect(wsUrl('https://coop.example.test')).toBe('wss://coop.example.test/v1/ws');
    expect(wsUrl('http://127.0.0.1:8080')).toBe('ws://127.0.0.1:8080/v1/ws');
    expect(citiesUrl('https://coop.example.test')).toBe('https://coop.example.test/v1/cities');
  });
  it('the settings switch defaults on and survives blocked storage', () => {
    const s = memStore();
    expect(readCoopOn(s)).toBe(true);
    writeCoopOn(s, false);
    expect(readCoopOn(s)).toBe(false);
    expect(readCoopOn(throwing)).toBe(true);
    expect(() => writeCoopOn(throwing, false)).not.toThrow();
    expect(readCoopOn(null)).toBe(true);
  });
  it('?coopsim only with ?bench or ?debug, capped by room_max', () => {
    expect(simCount(new URLSearchParams('coopsim=8'), ct.roomMax)).toBe(0);
    expect(simCount(new URLSearchParams('bench&coopsim=8'), ct.roomMax)).toBe(8);
    expect(simCount(new URLSearchParams('debug&coopsim=999'), ct.roomMax)).toBe(ct.roomMax);
  });
});

describe('Spolu identity (specs/coop.md "Totožnost")', () => {
  it('draws once and keeps it in storage', () => {
    const s = memStore();
    const a = new IdentityStore(s, counter(), words).get();
    expect(a.id.length).toBe(16);
    expect(a.key.length).toBe(32);
    expect(s.m.has(IDENTITY_KEY)).toBe(true);
    const b = new IdentityStore(s, counter(99), words).get();
    expect([...b.id]).toEqual([...a.id]);
    expect([...b.key]).toEqual([...a.key]);
    expect(b.name).toEqual(a.name);
  });
  it('a broken record or blocked storage gives a fresh identity, never an error', () => {
    const s = memStore();
    s.m.set(IDENTITY_KEY, '{"id":"AAA","key":"x","name":[999,0,1]}');
    expect(new IdentityStore(s, counter(), words).get().id.length).toBe(16);
    s.m.set(IDENTITY_KEY, 'not json');
    expect(new IdentityStore(s, counter(), words).get().key.length).toBe(32);
    const z = new IdentityStore(throwing, counter(), words);
    expect(z.get().id.length).toBe(16);
    z.setName({ adj: 1, noun: 1, num: 1 });
    expect(z.get().name).toEqual({ adj: 1, noun: 1, num: 1 });
  });
  it('names are uniform indices in range, words come from i18n', () => {
    const w = nameWords(ct.nameNumMax);
    expect(w.adjectives).toBe(32);
    expect(w.nouns).toBe(32);
    const rnd = counter(5);
    for (let i = 0; i < 200; i++) expect(uniform(rnd, 7)).toBeLessThan(7);
    expect(nameText(t, { adj: 0, noun: 0, num: 42 })).toBe(`${t('coopAdj_0' as never)} ${t('coopNoun_0' as never)} 42`);
  });
});

describe('Spolu client (specs/coop.md v2 "Spojení")', () => {
  it('opens no socket before the first frame', () => {
    const { client, sockets } = setup();
    client.update(0, 1 / 60, own());
    client.update(1000, 1 / 60, own());
    expect(sockets.length).toBe(0);
    client.start(1000);
    expect(sockets.length).toBe(1);
  });
  it('Hello → Join → Room, then poses at send_hz and idle_send_hz', () => {
    const { client, sock, identity } = joined();
    const m = sock.msgs();
    expect(m[0]!.case).toBe('hello');
    const hello = m[0]!.value as { protocol: number; id: Uint8Array };
    expect(hello.protocol).toBe(ct.protocol);
    expect(hello.id.length).toBe(16);
    expect(m[1]!.case).toBe('join');
    expect((m[1]!.value as { city: number }).city).toBe(1);
    expect(identity.get().name).toEqual({ adj: 2, noun: 3, num: 4 });
    expect(client.state).toBe('joined');
    expect(client.peers.get(3)?.color).toBe(4);
    expect(client.serverOffset).toBe(5000);
    // 2 s at 60 fps while driving → about send_hz poses a second.
    const before = sock.sent.length;
    for (let f = 0; f < 120; f++) client.update(1000 + (f * 1000) / 60, 1 / 60, own());
    const poses = sock.msgs().slice(before).filter((b) => b.case === 'pose');
    expect(poses.length).toBeGreaterThanOrEqual(2 * ct.sendHz - 1);
    expect(poses.length).toBeLessThanOrEqual(2 * ct.sendHz + 1);
    const p = poses[0]!.value as { xDm: number; yDm: number; heading: number; speedCms: number; status: Status };
    expect([p.xDm, p.yDm, p.heading, p.speedCms, p.status]).toEqual([100, 200, 0, 1200, Status.DRIVING]);
    // Standing: idle_send_hz.
    const b2 = sock.sent.length;
    for (let f = 0; f < 240; f++) client.update(3000 + (f * 1000) / 60, 1 / 60, own({ speed: 0 }));
    const idle = sock.msgs().slice(b2).filter((b) => b.case === 'pose');
    expect(idle.length).toBeLessThanOrEqual(4 * ct.idleSendHz + 1);
    expect((idle[0]!.value as { status: Status }).status).toBe(Status.STOPPED);
    // Paused (phone): status changes right away.
    client.update(8000, 1 / 60, own({ speed: 0, paused: true }));
    const last = sock.msgs().at(-1)!;
    expect(last.case).toBe('pose');
    expect((last.value as { status: Status }).status).toBe(Status.PHONE);
  });
  it('peer poses feed the track; PeerJoin updates, PeerLeave removes', () => {
    const { client, sock } = joined();
    for (let i = 0; i < 10; i++) {
      sock.serve({ body: { case: 'poses', value: { serverMs: 0n, poses: [{ slot: 3, pose: { tMs: 1000 + i * 125, xDm: i * 15, yDm: 0, heading: 256, speedCms: 1200 } }] } } });
      client.update(1000 + i * 125, 0.125, own());
    }
    const peer = client.peers.get(3)!;
    expect(peer.track.visible).toBe(true);
    expect(peer.track.x).toBeGreaterThan(0);
    sock.serve({ body: { case: 'peerJoin', value: { slot: 3, id: new Uint8Array(16).fill(7), name: { adj: 5, noun: 5, num: 5 }, color: 2 } } });
    expect(client.peers.get(3)).toBe(peer);
    expect(peer.name.adj).toBe(5);
    sock.serve({ body: { case: 'peerLeave', value: { slot: 3 } } });
    expect(client.peers.size).toBe(0);
  });
  it('reconnects with a doubling delay up to the max, reset by Room', () => {
    const { client, sockets } = setup();
    client.start(0);
    const delays: number[] = [];
    let now = 0;
    for (let k = 0; k < 9; k++) {
      sockets.at(-1)!.onclose?.();
      delays.push(client.retryInMs);
      const n = sockets.length;
      while (sockets.length === n) {
        now += 100;
        client.update(now, 0.1, null);
      }
    }
    expect(delays.slice(0, 4)).toEqual([1000, 2000, 4000, 8000].map((d) => d * ct.reconnectMinS));
    expect(Math.max(...delays)).toBe(ct.reconnectMaxS * 1000);
    expect(client.state).toBe('connecting');
    // A Room resets the delay.
    const s = sockets.at(-1)!;
    s.onopen?.();
    s.serve({ body: { case: 'welcome', value: { protocol: 1, serverMs: 1n } } });
    s.serve({ body: { case: 'room', value: { city: 1, slot: 1 } } });
    s.onclose?.();
    expect(client.retryInMs).toBe(ct.reconnectMinS * 1000);
  });
  it('network back: retries at once', () => {
    const { client, sockets } = setup();
    client.start(0);
    sockets[0]!.onclose?.();
    sockets[1 - 1]!.onclose?.();
    client.update(10, 0.01, null);
    expect(sockets.length).toBe(1);
    client.retryNow();
    client.update(20, 0.01, null);
    expect(sockets.length).toBe(2);
  });
  it('REFUSE_UPDATE turns Spolu off, REFUSE_BAD_KEY draws a new identity, REFUSE_RENAME only tells', () => {
    const a = joined();
    const events: string[] = [];
    a.client.listeners.push((e) => events.push(e));
    a.sock.serve({ body: { case: 'refused', value: { reason: RefuseReason.REFUSE_RENAME } } });
    expect(a.client.state).toBe('joined');
    a.sock.serve({ body: { case: 'refused', value: { reason: RefuseReason.REFUSE_UPDATE } } });
    expect(a.client.state).toBe('off');
    expect(events).toContain('renameLimit');
    expect(events).toContain('update');
    a.client.update(100_000, 0.1, own());
    expect(a.sockets.length).toBe(1);
    const b = joined();
    const old = [...b.identity.get().id];
    b.sock.serve({ body: { case: 'refused', value: { reason: RefuseReason.REFUSE_BAD_KEY } } });
    expect([...b.identity.get().id]).not.toEqual(old);
  });
  it('stop and resume (settings switch)', () => {
    const { client, sock, sockets } = joined();
    client.stop();
    expect(sock.closed).toBe(true);
    expect(client.peers.size).toBe(0);
    client.update(5000, 0.1, own());
    expect(sockets.length).toBe(1);
    client.resume(6000);
    expect(sockets.length).toBe(2);
  });
  it('a socket that throws on create waits like an outage', () => {
    const identity = new IdentityStore(null, counter(), words);
    const client = new CoopClient({
      url: 'wss://x', tuning: ct, city: 0, identity, wall: () => 0,
      socket: () => {
        throw new Error('blocked');
      },
    });
    client.start(0);
    expect(client.state).toBe('waiting');
  });
  it('garbage frames are dropped', () => {
    const { client } = joined();
    expect(() => client.receive(new Uint8Array([0xff, 0xff, 0xff]))).not.toThrow();
    expect(client.state).toBe('joined');
  });
});

describe('Spolu interpolation (specs/coop.md v2 "Prokládání", P1)', () => {
  const sc = JSON.parse(readFileSync(join(root, 'scenarios', 'coop', 'interp_jitter.json'), 'utf8')) as {
    inputs: ScenarioInput[];
    expect: Record<string, { value: number | null; tol: number }>;
  };
  const r = runScenario(sc.inputs, ct, ct.jumpM);
  it('budget: at most one jump over jump_m a minute at 150 ms jitter and 5 % loss', () => {
    expect(sc.inputs[0]!.jitter_ms).toBe(150);
    expect(sc.inputs[0]!.loss).toBe(0.05);
    expect(r.lost / r.sent).toBeGreaterThan(0.03);
    expect(r.jumps_per_min).toBeLessThanOrEqual(1);
  });
  it('scenario metrics within tolerance (scenarios/coop/interp_jitter.json)', () => {
    for (const [k, e] of Object.entries(sc.expect)) {
      if (e.value === null) continue;
      expect(Math.abs((r as unknown as Record<string, number>)[k]! - e.value), k).toBeLessThanOrEqual(e.tol);
    }
  });
  it('extrapolates a short gap, fades a longer one, hides after fade_after_ms', () => {
    const tr = new PeerTrack(ct);
    for (let i = 0; i <= 8; i++) tr.push({ x: i * 1.25, y: 0, heading: 0, speed: 10, layer: 0, t: i * 125 }, 100 + i * 125);
    // Drawn interp_ms behind the newest arrival (offset = 100 ms of delay).
    tr.sample(100 + 8 * 125, 1 / 60);
    expect(tr.alpha).toBe(1);
    expect(tr.x).toBeCloseTo((8 * 125 - ct.interpMs) / 100, 1);
    // Silence: dead reckoning up to extrapolate_ms, then faded, then gone.
    const lastAt = 100 + 8 * 125;
    tr.sample(lastAt + ct.interpMs + ct.extrapolateMs / 2, 1 / 60);
    expect(tr.alpha).toBe(1);
    tr.sample(lastAt + ct.interpMs + ct.extrapolateMs + 100, 1 / 60);
    expect(tr.alpha).toBe(ct.fadedAlpha);
    tr.sample(lastAt + ct.interpMs + ct.fadeAfterMs + 1, 1 / 60);
    expect(tr.visible).toBe(false);
  });
  it('a far peer at far_hz (1 Hz) stays opaque between its poses (v3)', () => {
    const tr = new PeerTrack(ct);
    let hidden = 0, faded = 0;
    for (let ms = 0; ms < 20_000; ms += 1000 / 60) {
      const k = Math.floor(ms / 1000);
      if (ms - k * 1000 < 1000 / 60) tr.push({ x: k * 10, y: 0, heading: 0, speed: 10, layer: 0, t: (k * 1000) % 65536 }, ms + 80);
      tr.sample(ms, 1 / 60);
      if (ms > 3000 && !tr.visible) hidden++;
      if (ms > 3000 && tr.alpha === ct.fadedAlpha) faded++;
    }
    expect(hidden).toBe(0);
    expect(faded).toBe(0);
  });
  it('a move far away is not smoothed (snap_m)', () => {
    const tr = new PeerTrack(ct);
    for (let i = 0; i < 4; i++) tr.push({ x: 0, y: 0, heading: 0, speed: 0, layer: 0, t: i * 125 }, i * 125);
    for (let i = 4; i < 8; i++) tr.push({ x: 500, y: 0, heading: 0, speed: 0, layer: 0, t: i * 125 }, i * 125);
    tr.sample(3 * 125 + ct.interpMs, 1 / 60);
    expect(tr.x).toBeCloseTo(0, 5);
    tr.sample(7 * 125 + ct.interpMs, 1 / 60);
    expect(tr.x).toBeCloseTo(500, 5);
  });
  it('?coopsim cars circle and stay visible', () => {
    const sim = new SimPeers(8, 0, 0, ct.simRadiusM, ct, ct.sendHz);
    for (let f = 0; f < 600; f++) sim.update(f * (1000 / 60), 1 / 60);
    expect(sim.tracks.filter((x) => x.visible).length).toBe(8);
    for (const x of sim.tracks) expect(Math.abs(Math.hypot(x.x, x.y) - ct.simRadiusM)).toBeLessThan(5);
  });
});

describe('peer ghosts in traffic and for pedestrians (specs/traffic.md v4, specs/pedestrians.md v2)', () => {
  const spec = JSON.parse(readFileSync(join(root, 'content', 'cars', 'm0_coupe.json'), 'utf8')) as CarSpec;
  const dt = 1 / tuning.drive.stepHz;
  it('a traffic car waits behind a peer ghost standing in its lane, then drives on', () => {
    const world = new World({ gravity: { x: 0, y: 0 } });
    const node = (x: number, y: number) => create(NodeSchema, { x: x * 10, y: y * 10 });
    const graph = RoadGraph.fromPb(create(GraphSchema, {
      names: [''],
      nodes: [node(0, 0), node(400, 0)],
      edges: [create(EdgeSchema, { from: 0, to: 1, points: [0, 0, 4000, 0], class: RoadClass.RESIDENTIAL, lanes: 2, oneway: 0, kept: true, widthM: 26 })],
    }));
    const city = { graph, manifest: { driveSide: 'right' } } as unknown as City;
    const traffic = new Traffic(world, city, tuning);
    traffic.solid = false;
    const player = new Car(world, spec, tuning.drive, 200, 120, 0, tuning.carScale);
    const tt = tuning.traffic;
    // A peer standing across the lane, heading north (any direction counts).
    const ghost = { x: 150, y: 0, heading: Math.PI / 2, layer: 0, halfLength: (tt.carLengthM * tuning.carScale) / 2, halfWidth: (tt.carWidthM * tuning.carScale) / 2 };
    traffic.peers = [ghost];
    const c = traffic.addCar(0, 1, 10, 0)!;
    const step = (): void => {
      traffic.preStep(dt, player);
      world.step(dt, tuning.drive.velocityIterations, tuning.drive.positionIterations);
      traffic.postStep(player);
    };
    for (let i = 0; i < 20 / dt; i++) {
      step();
      expect(c.x + c.halfLength).toBeLessThan(ghost.x - ghost.halfWidth + 0.5);
    }
    expect(c.speed).toBeLessThan(0.1);
    // A ghost in another layer (a bridge above) is no obstacle; nor is no ghost.
    traffic.peers = [{ ...ghost, layer: 1 }];
    let maxX = c.x;
    for (let i = 0; i < 10 / dt; i++) {
      step();
      maxX = Math.max(maxX, c.x);
    }
    expect(maxX).toBeGreaterThan(ghost.x + 10);
    expect(traffic.hits).toBe(0);
  });
  it('a pedestrian leaps away from a peer car (second in the list)', () => {
    const player: CarPose = { x: -500, y: 0, heading: 0, halfLength: 2, halfWidth: 1, vx: 0, vy: 0 };
    const peer: CarPose = { x: 0, y: 0, heading: 0, halfLength: 2.2, halfWidth: 1, vx: 15, vy: 0 };
    const d = dodgeAll(20, 0.3, tuning.pedestrians.radiusM * tuning.carScale, [player, peer], tuning.pedestrians);
    expect(d).not.toBeNull();
    expect(Math.abs(d!.dy)).toBeGreaterThan(0);
  });
});
