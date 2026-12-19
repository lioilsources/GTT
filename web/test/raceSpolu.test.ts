import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { create, fromBinary, toBinary, type MessageInitShape } from '@bufbuild/protobuf';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { CoopClient, type SocketLike } from '../src/coop/client';
import { IdentityStore } from '../src/coop/identity';
import { ClientMsgSchema, ServerMsgSchema, type ClientMsg } from '../src/gen/pb/coop_pb';
import { Tuning } from '../src/gen/tuning';
import { SpoluRaceHost, type RaceFieldInfo, type RaceRowInfo, type RaceSend } from '../src/race/spolu';
import { raceConfig, trackFromLine, type TrackDef } from '../src/race/track';

/** specs/raceworld.md v2 "Závod Spolu" (F-230): the Spolu host mirrors the server's race. */
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const sc = JSON.parse(readFileSync(join(root, 'scenarios', 'race', 'grid_hold.json'), 'utf8')) as { inputs: Array<Record<string, unknown>> };
const i0 = sc.inputs[0]!;
const track: TrackDef = trackFromLine('t', i0['track_m'] as number[], i0['cps_m'] as number[], i0['grid_m'] as number[][],
  i0['staging_m'] as number[], i0['half_width_m'] as number, 2);
const A = 'a'.repeat(32), B = 'b'.repeat(32);
const rt = tuning.race;

function host(me: string): { h: SpoluRaceHost; sent: RaceSend[]; clock: { now: number } } {
  const sent: RaceSend[] = [], clock = { now: 1_000_000 };
  const h = new SpoluRaceHost(raceConfig(tuning, track.p0), { serverNowMs: () => clock.now, send: (m) => sent.push(m) }, me, rt.derby.dmgRateS * 1000, rt.derby.hitEchoMs);
  return { h, sent, clock };
}

const T0 = 1_000_000 + rt.offerS * 1000;
const open = { race: 5, track: 0, startMs: T0, from: 1, laps: 2, collisions: true, fp: 0, phase: 'open' as const, people: 1 };
const field = (ai: number): RaceFieldInfo => ({
  race: 5, ai, level: 2, seed: 99, startMs: T0, laps: 2,
  racers: [{ id: A, slot: 1, tier: 1, grid: 0, name: null }, { id: B, slot: 2, tier: 1, grid: 1, name: null }],
});
const row = (i: number, lap: number, cp: number, cpMs: number, ms = -1): RaceRowInfo => ({ i, lap, cp, cpMs, ms, best: -1, out: '', hp: 0, td: 0, wCps: 0, wMs: 0 });

describe('Spolu race host (specs/raceworld.md v2)', () => {
  it('announces through the server with the P0 track size', () => {
    const { h, sent } = host(A);
    h.announce({ track: 0, laps: 2, collisions: true, fp: 0, tier: 1, seed: 1 });
    expect(sent[0]).toEqual({ case: 'raceNew', value: { track: 0, laps: 2, collisions: true, fp: 0, tier: 1, ncp: h.race.ncp, lenDm: h.race.lenDm } });
    expect(h.race.s.phase).toBe('open');
    h.onOpen(open);
    expect(h.id).toBe(5);
    expect(h.race.s.t0).toBe(T0);
    expect(h.shared).toBe(true);
  });

  it('builds the field: people in racer order, then the computer drivers', () => {
    const { h } = host(B);
    h.join(open, 1);
    h.onField(field(4));
    const e = h.race.s.entries;
    expect(e.map((x) => [x.id, x.ai, x.grid])).toEqual([[A, -1, 0], [B, -1, 1], ['ai0', 0, 2], ['ai1', 1, 3], ['ai2', 2, 4], ['ai3', 3, 5]]);
    expect(e[2]!.tier).toBe(1);
    expect(h.race.s.phase).toBe('gather');
    expect(h.race.s.slots).toBe(2);
  });

  it('applies own checkpoints at once and keeps them over an older server row', () => {
    const { h, sent, clock } = host(A);
    h.join(open, 1);
    h.onField(field(4));
    clock.now = T0 + 1000;
    h.advance();
    expect(h.race.s.phase).toBe('run');
    const st = h.cp(0, 1, 15000);
    expect(st.last).toBe('ok');
    expect(sent.at(-1)).toEqual({ case: 'raceCp', value: { race: 5, lap: 0, cp: 1, ms: 15000 } });
    h.onState([row(0, 0, 0, 0), row(1, 0, 2, 20000)]);
    const me = h.race.s.entries.find((x) => x.id === A)!, b = h.race.s.entries.find((x) => x.id === B)!;
    expect([me.lap, me.cp]).toEqual([0, 1]);
    expect([b.cp, b.cpMs]).toEqual([2, 20000]);
  });

  it('ends only with RaceEnd and both mirrors give the same order at end_ms', () => {
    const a = host(A), b = host(B);
    for (const x of [a, b]) {
      x.h.join(open, 1);
      x.h.onField(field(4));
    }
    const end = T0 + rt.timeCapS * 1000 + 5000;
    for (const x of [a, b]) {
      x.clock.now = end;
      x.h.advance();
      expect(x.h.race.s.phase).toBe('run');
      x.h.onState([row(0, 1, 3, 90000), row(1, 1, 2, 88000)]);
      x.h.onEnd({ race: 5, order: [0, 1], record: null, endMs: end - 1000 });
      x.h.advance();
      expect(x.h.race.s.phase).toBe('done');
      expect(x.h.endAt()).toBe(end - 1000);
    }
    const ra = a.h.race.standings(end - 1000).map((r) => r.id), rb = b.h.race.standings(end - 1000).map((r) => r.id);
    expect(ra).toEqual(rb);
    expect(ra.indexOf(A)).toBeLessThan(ra.indexOf(B));
  });

  it('ranks wrecked people by the server\'s wreck progress in every mirror', () => {
    const a = host(A), b = host(B);
    const end = T0 + 60_000;
    for (const x of [a, b]) {
      x.h.join(open, 1);
      x.h.onField(field(4));
      x.clock.now = T0 + 30_000;
      x.h.advance();
    }
    // A wrecks itself locally (its own clock), the server saw it later and B earlier.
    a.h.damage(rt.derby.hp, 'wall', '');
    const wrecked = (i: number, wMs: number): RaceRowInfo => ({ ...row(i, 0, 1, 15000), out: 'wrecked', hp: rt.derby.hp, wCps: 1, wMs });
    for (const x of [a, b]) {
      x.clock.now = end;
      x.h.onState([wrecked(0, 31000), wrecked(1, 30500)]);
      x.h.onEnd({ race: 5, order: [0, 1], record: null, endMs: end });
      x.h.advance();
    }
    const ids = (x: typeof a): string[] => x.h.race.standings(end).filter((r) => r.ai < 0).map((r) => r.id);
    expect(ids(a)).toEqual(ids(b));
    expect(ids(a)).toEqual([A, B]);
  });

  it('sends damage at most once per dmg_rate_s and does not double its own hit', () => {
    const { h, sent, clock } = host(A);
    h.join(open, 1);
    h.onField(field(4));
    clock.now = T0 + rt.derby.graceS * 1000 + 1000;
    h.advance();
    h.damage(60, 'wall', '');
    h.damage(60, 'wall', '');
    expect(sent.filter((m) => m.case === 'raceDmg')).toHaveLength(1);
    clock.now += rt.derby.dmgRateS * 1000;
    h.advance();
    const dm = sent.filter((m) => m.case === 'raceDmg');
    expect(dm).toHaveLength(2);
    const hp = h.race.s.entries.find((x) => x.id === A)!.hp;
    expect(dm[1]!.value).toEqual({ race: 5, hp });
    const ms = clock.now - T0;
    h.hit(0, ms, 50, A);
    expect(sent.at(-1)).toEqual({ case: 'raceHit', value: { race: 5, k: 0, ms, dv: 50, by: 1 } });
    h.hit(2, ms, 30, '');
    expect(sent.at(-1)!.value).toMatchObject({ k: 2, by: 0 });
    // B's hit came to the server first, then the echo of A's: the server's order, own pending last.
    h.onHit(1, ms, 40, 2);
    expect(h.race.s.hits).toEqual([{ k: 1, ms, dv: 40, by: B }, { k: 0, ms, dv: 50, by: A }, { k: 2, ms, dv: 30, by: '' }]);
    h.onHit(0, ms, 50, 1);
    h.onHit(0, ms, 50, 1); // resent after a reconnect
    expect(h.race.s.hits).toEqual([{ k: 1, ms, dv: 40, by: B }, { k: 0, ms, dv: 50, by: A }, { k: 2, ms, dv: 30, by: '' }]);
    // No echo for k 2 within hit_echo_ms: the server refused it.
    clock.now += rt.derby.hitEchoMs + 1;
    h.advance();
    expect(h.race.s.hits).toEqual([{ k: 1, ms, dv: 40, by: B }, { k: 0, ms, dv: 50, by: A }]);
  });

  it('a refusal or a vanished race ends the mirror', () => {
    const { h } = host(A);
    h.announce({ track: 0, laps: 2, collisions: false, fp: 0, tier: 1, seed: 1 });
    h.onRefuse(0, 'busy');
    h.advance();
    expect(h.race.s.phase).toBe('none');
    const j = host(B);
    j.h.join(open, 1);
    j.h.onOpen({ ...open, phase: 'none' });
    j.h.advance();
    expect(j.h.refused).toBe('closed');
    expect(j.h.race.s.phase).toBe('none');
  });

  it('finishes locally once the link is lost', () => {
    const { h, clock } = host(A);
    h.join(open, 1);
    h.onField(field(0));
    h.lost = true;
    expect(h.shared).toBe(false);
    clock.now = T0 + rt.timeCapS * 1000 + 1000;
    h.advance();
    expect(h.race.s.phase).toBe('done');
  });
});

describe('Spolu client race messages (protocol 6)', () => {
  class FakeSocket implements SocketLike {
    binaryType = '';
    sent: ClientMsg[] = [];
    onopen: (() => void) | null = null;
    onmessage: ((e: { data: unknown }) => void) | null = null;
    onclose: (() => void) | null = null;
    onerror: (() => void) | null = null;
    send(b: Uint8Array): void {
      this.sent.push(fromBinary(ClientMsgSchema, b));
    }
    close(): void {}
    serve(m: MessageInitShape<typeof ServerMsgSchema>): void {
      this.onmessage?.({ data: toBinary(ServerMsgSchema, create(ServerMsgSchema, m)).buffer });
    }
  }
  const make = (protocol: number): { c: CoopClient; sock: FakeSocket } => {
    const sock = new FakeSocket();
    const c = new CoopClient({ url: 'ws://x', tuning: tuning.coop, city: 1, identity: new IdentityStore(null, (n) => new Uint8Array(n).fill(5), { adjectives: 32, nouns: 32, numMax: 99 }), socket: () => sock, wall: () => 0 });
    c.start(0);
    sock.onopen?.();
    sock.serve({ body: { case: 'welcome', value: { protocol, serverMs: 0n } } });
    sock.serve({ body: { case: 'room', value: { city: 1, slot: 2 } } });
    return { c, sock };
  };

  it('queues race messages and keeps the room race', () => {
    const { c, sock } = make(6);
    expect(c.racesOn).toBe(true);
    expect(c.sendRace({ case: 'raceReady', value: { race: 3 } })).toBe(true);
    expect(sock.sent.at(-1)!.body.case).toBe('raceReady');
    sock.serve({ body: { case: 'raceOpen', value: { race: 3, track: 1, startMs: 5000n, from: 4, laps: 2, phase: 1, people: 1 } } });
    sock.serve({ body: { case: 'raceState', value: { race: 3, rows: [{ i: 0, lap: 1, ms: -1, best: -1 }] } } });
    expect(c.raceOpen?.race).toBe(3);
    expect(c.raceIn.map((m) => m.case)).toEqual(['raceOpen', 'raceState']);
    sock.serve({ body: { case: 'raceOpen', value: { race: 3, phase: 0 } } });
    expect(c.raceOpen).toBeNull();
  });

  it('keeps races local on an older server', () => {
    const { c, sock } = make(5);
    expect(c.racesOn).toBe(false);
    const n = sock.sent.length;
    expect(c.sendRace({ case: 'raceReady', value: { race: 3 } })).toBe(false);
    expect(sock.sent).toHaveLength(n);
  });
});
