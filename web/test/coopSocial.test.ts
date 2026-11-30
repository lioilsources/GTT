import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { create, fromBinary, toBinary } from '@bufbuild/protobuf';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { CoopClient, type SocketLike } from '../src/coop/client';
import type { KeyStore } from '../src/coop/config';
import { IdentityStore, type RandomBytes } from '../src/coop/identity';
import { formatBits, penalty, qrEncode, rsRemainder } from '../src/coop/qr';
import {
  badges, DeviceLists, Encounters, hex, partyBytes, partyCode, partyFromUrl, partyLink, pickThing, signalKey, unhex,
  type ThingWorld,
} from '../src/coop/social';
import { t as tr, type MessageKey } from '../src/gen/i18n';
import { ClientMsgSchema, ServerMsgSchema, SignalKind, ThingKind } from '../src/gen/pb/coop_pb';
import { Tuning } from '../src/gen/tuning';
import { economyConfig, EconomyRules, readCoop, type EconomyState } from '../src/loop/economy';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const ct = tuning.coop;

const memStore = (): KeyStore & { m: Map<string, string> } => {
  const m = new Map<string, string>();
  return { m, getItem: (k) => m.get(k) ?? null, setItem: (k, v) => void m.set(k, v) };
};

describe('Spolu S2 signals (specs/coop.md v4)', () => {
  it('every signal kind has a text in both languages', () => {
    for (const v of Object.values(SignalKind)) {
      if (typeof v !== 'number' || v === SignalKind.SIGNAL_NONE) continue;
      const k = signalKey(v);
      expect(tr('cs', k as MessageKey, { game: 'g', place: 'p', landmark: 'l', district: 'd' })).not.toBe(k);
      expect(tr('en', k as MessageKey, { game: 'g', place: 'p', landmark: 'l', district: 'd' })).not.toBe(k);
    }
    expect(signalKey(SignalKind.SIGNAL_FOLLOW_ME)).toBe('coopSig_followMe');
    expect(signalKey(SignalKind.SIGNAL_INVITE_GAME)).toBe('coopSig_inviteGame');
  });

  const w: ThingWorld = {
    spots: [
      { minigame: '', kind: 'plaza', x: 0, y: 0 },
      { minigame: 'dama', kind: 'park', x: 300, y: 0 },
      { minigame: 'sipky', kind: 'bar', x: 100, y: 0 },
      { minigame: '', kind: 'photo', x: 50, y: 50 },
    ],
    landmarks: [{ x: 2000, y: 0 }, { x: 40, y: 0 }],
    districts: [{ x: 0, y: 0 }, { x: 500, y: 0 }],
    meet: null,
    ownDistrict: 0,
  };
  it('an invitation points at the nearest thing of its kind in range', () => {
    expect(pickThing(SignalKind.SIGNAL_INVITE_GAME, w, 0, 0, 1500)).toEqual({ kind: ThingKind.THING_SPOT, index: 2 });
    expect(pickThing(SignalKind.SIGNAL_INVITE_PHOTO, w, 0, 0, 1500)).toEqual({ kind: ThingKind.THING_SPOT, index: 3 });
    expect(pickThing(SignalKind.SIGNAL_INVITE_RACE, w, 0, 0, 1500)).toEqual({ kind: ThingKind.THING_LANDMARK, index: 1 });
    expect(pickThing(SignalKind.SIGNAL_INVITE_MEET, { ...w, meet: 0 }, 0, 0, 1500)).toEqual({ kind: ThingKind.THING_LANDMARK, index: 0 });
    // another district than the own one; the own one only when there is no other
    expect(pickThing(SignalKind.SIGNAL_INVITE_CONVOY, w, 0, 0, 1500)).toEqual({ kind: ThingKind.THING_DISTRICT, index: 1 });
    expect(pickThing(SignalKind.SIGNAL_INVITE_CONVOY, { ...w, districts: [{ x: 0, y: 0 }] }, 0, 0, 1500)).toEqual({ kind: ThingKind.THING_DISTRICT, index: 0 });
    expect(pickThing(SignalKind.SIGNAL_INVITE_GAME, w, 0, 0, 50)).toBeNull();
    expect(pickThing(SignalKind.SIGNAL_HELLO, w, 0, 0, 1500)).toBeNull();
  });
});

describe('Spolu crew link (P0 partyCode, specs/coop.md v4)', () => {
  it('base32 both ways, canonical only', () => {
    const b = unhex('0102030405fe')!;
    expect(partyCode(b)).toBe('AEBAGBAF7Y');
    expect(hex(partyBytes('aebagbaf7y', 6)!)).toBe('0102030405fe');
    expect(hex(partyBytes('AEBAGBAF7Y======', 6)!)).toBe('0102030405fe');
    expect(partyBytes('AEBAGBAF7Z', 6)).toBeNull();
    expect(partyBytes('AEBAGBAF7', 6)).toBeNull();
    expect(partyBytes('', 6)).toBeNull();
    expect(partyBytes('AEBAGBAF71', 6)).toBeNull();
  });
  it('the link is this page with ?party= (no domain in code)', () => {
    const b = unhex('0102030405fe')!;
    expect(partyLink({ origin: 'https://x.example', pathname: '/GTT/' }, b)).toBe('https://x.example/GTT/?party=AEBAGBAF7Y');
    expect(hex(partyFromUrl(new URLSearchParams('city=prague&party=aebagbaf7y'), 6)!)).toBe('0102030405fe');
    expect(partyFromUrl(new URLSearchParams('party=nope'), 6)).toBeNull();
  });
  it('People badges 1/5/25', () => {
    expect(badges(0, ct.peopleBadges)).toEqual({ badges: 0, next: 1 });
    expect(badges(5, ct.peopleBadges)).toEqual({ badges: 2, next: 25 });
    expect(badges(30, ct.peopleBadges)).toEqual({ badges: 3, next: 0 });
  });
});

describe('Spolu high five and convoy (specs/coop.md v4)', () => {
  it('a close pass at speed is one high five per cooldown', () => {
    const e = new Encounters(ct);
    const own = { x: 0, y: 0, vx: 10, vy: 0, layer: 0 };
    const peer = (x: number) => [{ key: 'a', x, y: 0, vx: -10, vy: 0, layer: 0 }];
    expect(e.update(0, 0.1, own, peer(50))).toEqual([]);
    expect(e.update(1, 0.1, own, peer(ct.highfiveM - 1))).toEqual([{ kind: 'highfive', key: 'a' }]);
    expect(e.update(1.1, 0.1, own, peer(1))).toEqual([]);
    expect(e.update(1 + ct.highfiveCooldownS, 0.1, own, peer(1))).toEqual([{ kind: 'highfive', key: 'a' }]);
    // other layer (bridge over a street): nothing
    expect(new Encounters(ct).update(0, 0.1, own, [{ key: 'b', x: 1, y: 0, vx: -10, vy: 0, layer: 1 }])).toEqual([]);
  });
  it('driving together pays every convoy tick, a break resets', () => {
    const e = new Encounters(ct);
    const own = { x: 0, y: 0, vx: ct.convoyMinMps + 1, vy: 0, layer: 0 };
    const p = [{ key: 'a', x: ct.convoyM - 5, y: 0, vx: ct.convoyMinMps + 1, vy: 0, layer: 0 }];
    let n = 0;
    for (let i = 0; i < Math.round((ct.convoyTickS * 2.5) / 0.1); i++) n += e.update(i * 0.1, 0.1, own, p).filter((x) => x.kind === 'convoy').length;
    expect(n).toBe(2);
    e.update(100, 0.1, own, []); // gone: reset
    let m = 0;
    for (let i = 0; i < Math.round((ct.convoyTickS * 0.9) / 0.1); i++) m += e.update(200 + i * 0.1, 0.1, own, p).length;
    expect(m).toBe(0);
  });
});

describe('Spolu rewards with caps (economy.md v2, C10)', () => {
  const rules = new EconomyRules();
  const pay = (s: EconomyState, kind: 'highfive' | 'convoy' | 'duo', peer: string, day: number): EconomyState =>
    rules.apply(s, { by: 'player', op: 'coop', kind, peer, day });
  it('caps per person and per day hold with tuning numbers, a new day resets', () => {
    const e = tuning.economy;
    let s = rules.init(economyConfig(tuning, 0));
    for (let i = 0; i < 100; i++) s = pay(s, 'highfive', 'aa', 7);
    expect(s.coop.pairs['aa']).toBe(e.coopPairCap);
    for (let p = 0; p < 50; p++) for (let i = 0; i < 20; i++) s = pay(s, 'convoy', `p${p}`, 7);
    expect(s.coop.total).toBe(e.coopDayCap);
    expect(s.cash).toBe(e.coopDayCap);
    s = pay(s, 'duo', 'bb', 8);
    expect(s.coop).toEqual({ day: 8, total: e.coopDuo, pairs: { bb: e.coopDuo }, duo: true });
    s = pay(s, 'duo', 'cc', 8);
    expect(s.last.amount).toBe(0);
  });
  it('farming in two windows stays under the day cap (saved state)', () => {
    const saved = memStore();
    let total = 0;
    for (let w = 0; w < 2; w++) {
      // each "window" starts from what the device saved
      let s = rules.init(economyConfig(tuning, 0, readCoop(JSON.parse(saved.getItem('eco') ?? 'null'))));
      for (let p = 0; p < 30; p++) for (let i = 0; i < 10; i++) s = pay(s, 'highfive', `p${p}`, 3);
      total += s.cash;
      saved.setItem('eco', JSON.stringify(s.coop));
    }
    expect(total).toBe(tuning.economy.coopDayCap);
  });
  it('illegal coop actions', () => {
    const s = rules.init(economyConfig(tuning, 0));
    expect(() => rules.apply(s, { by: 'player', op: 'coop', kind: 'x' as 'duo', peer: 'a', day: 1 })).toThrow();
    expect(() => rules.apply(s, { by: 'player', op: 'coop', kind: 'duo', peer: '', day: 1 })).toThrow();
    expect(() => rules.apply(s, { by: 'player', op: 'coop', kind: 'duo', peer: 'a', day: -1 })).toThrow();
    expect(readCoop({ day: 'x' })).toEqual({ day: -1, total: 0, pairs: {}, duo: false });
  });
});

describe('Spolu device lists', () => {
  it('muted, blocked, people and the crew survive a reload; blocked storage does not throw', () => {
    const st = memStore();
    const a = new DeviceLists(st, 6);
    a.setMuted('aa', [1, 2, 3], true);
    a.setBlocked('00112233445566778899aabbccddeeff', [1, 2, 3], true);
    expect(a.meet('cc', [1, 2, 3], 5)).toBe(true);
    expect(a.meet('cc', [1, 2, 3], 6)).toBe(false);
    a.setParty(unhex('0102030405fe'));
    const b = new DeviceLists(st, 6);
    expect(b.isMuted('aa') && b.isBlocked('00112233445566778899aabbccddeeff')).toBe(true);
    expect(b.blockedIds().map(hex)).toEqual(['00112233445566778899aabbccddeeff']);
    expect(b.people).toEqual([{ id: 'cc', name: [1, 2, 3], day: 5 }]);
    expect(hex(b.party()!)).toBe('0102030405fe');
    const bad: KeyStore = { getItem: () => { throw new Error('x'); }, setItem: () => { throw new Error('x'); } };
    const c = new DeviceLists(bad, 6);
    c.setBlocked('aa', [0, 0, 1], true);
    expect(c.isBlocked('aa')).toBe(true);
    expect(c.party()).toBeNull();
  });
});

class FakeSocket implements SocketLike {
  binaryType = '';
  sent: Uint8Array[] = [];
  onopen: (() => void) | null = null;
  onmessage: ((e: { data: unknown }) => void) | null = null;
  onclose: (() => void) | null = null;
  onerror: (() => void) | null = null;
  send(b: Uint8Array): void {
    this.sent.push(b);
  }
  close(): void {}
  msgs() {
    return this.sent.map((b) => fromBinary(ClientMsgSchema, b).body);
  }
  serve(m: Parameters<typeof create<typeof ServerMsgSchema>>[1]): void {
    const b = toBinary(ServerMsgSchema, create(ServerMsgSchema, m));
    this.onmessage?.({ data: b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) });
  }
}

describe('Spolu client protocol 2', () => {
  const counter = (): RandomBytes => {
    let c = 1;
    return (n) => Uint8Array.from({ length: n }, () => c++ & 255);
  };
  const setup = (party: Uint8Array | null, blocked: Uint8Array[]) => {
    const sock = new FakeSocket();
    const client = new CoopClient({
      url: 'wss://example.test/v1/ws', tuning: ct, city: 1, identity: new IdentityStore(memStore(), counter(), { adjectives: 32, nouns: 32, numMax: 99 }),
      wall: () => 1_800_000_000_000, socket: () => sock, party: () => party, blocked: () => blocked,
    });
    client.start(0);
    sock.onopen?.();
    return { client, sock };
  };
  it('Join carries the crew, Room re-sends blocks and reports a bad code', () => {
    const party = unhex('0102030405fe')!, blocked = [new Uint8Array(16).fill(9)];
    const { client, sock } = setup(party, blocked);
    const events: string[] = [];
    client.listeners.push((e) => events.push(e));
    sock.serve({ body: { case: 'welcome', value: { protocol: 2, serverMs: 1n } } });
    const join = sock.msgs().find((m) => m.case === 'join');
    expect(join?.case === 'join' && hex(join.value.party)).toBe('0102030405fe');
    sock.serve({ body: { case: 'room', value: { city: 1, slot: 1 } } });
    const block = sock.msgs().find((m) => m.case === 'block');
    expect(block?.case === 'block' && block.value.on && hex(block.value.id)).toBe(hex(blocked[0]!));
    expect(events).toContain('partyBad');
  });
  it('signals keep signal_min_ms, contacts and offers arrive, where only on change', () => {
    const { client, sock } = setup(null, []);
    sock.serve({ body: { case: 'welcome', value: { protocol: 2, serverMs: 1n } } });
    sock.serve({ body: { case: 'room', value: { city: 1, slot: 1, party: unhex('0102030405fe')! } } });
    expect(hex(client.roomParty)).toBe('0102030405fe');
    client.update(1000, 0.016, null);
    expect(client.signal(SignalKind.SIGNAL_HELLO, 0, null)).toBe(true);
    client.update(1000 + ct.signalMinMs - 1, 0.016, null);
    expect(client.signal(SignalKind.SIGNAL_THANKS, 3, null)).toBe(false);
    client.update(1000 + ct.signalMinMs, 0.016, null);
    expect(client.signal(SignalKind.SIGNAL_INVITE_GAME, 3, { kind: ThingKind.THING_SPOT, index: 4 })).toBe(true);
    const sigs = sock.msgs().filter((m) => m.case === 'signal');
    expect(sigs.length).toBe(2);
    client.where(3);
    client.where(3);
    client.where(0);
    expect(sock.msgs().filter((m) => m.case === 'where').map((m) => m.case === 'where' && m.value.district)).toEqual([3, 0]);
    sock.serve({ body: { case: 'signal', value: { from: 3, signal: { kind: SignalKind.SIGNAL_INVITE_MEET, thing: { kind: ThingKind.THING_LANDMARK, index: 2 } } } } });
    expect(client.inbox[0]).toMatchObject({ from: 3, kind: SignalKind.SIGNAL_INVITE_MEET, thing: { kind: ThingKind.THING_LANDMARK, index: 2 } });
    sock.serve({ body: { case: 'contactOffer', value: { from: 3, id: new Uint8Array(16).fill(3) } } });
    expect(client.offers.length).toBe(1);
    sock.serve({ body: { case: 'contacts', value: { list: [{ id: new Uint8Array(16).fill(3), online: true, city: 1, district: 2, xDm: 10, yDm: -20 }] } } });
    expect(client.contacts?.[0]?.xDm).toBe(10);
    client.partyLeave();
    expect(sock.msgs().some((m) => m.case === 'partyLeave')).toBe(true);
    expect(client.roomParty.length).toBe(0);
  });
});

describe('QR code of the crew link', () => {
  it('Reed–Solomon matches the standard example (1-M, HELLO WORLD)', () => {
    const data = [32, 91, 11, 120, 209, 114, 220, 77, 67, 64, 236, 17, 236, 17, 236, 17];
    expect(rsRemainder(data, 10)).toEqual([196, 35, 39, 119, 235, 215, 231, 226, 93, 23]);
  });
  it('format bits of level M', () => {
    expect(formatBits(0)).toBe(0b101010000010010);
    expect(formatBits(5)).toBe(0b100000011001110);
  });
  it('a crew link fits a small symbol with finder patterns in the corners', () => {
    const m = qrEncode('https://lioilsources.github.io/GTT/?party=AEBAGBAF7Y')!;
    expect(m.length).toBe(33); // version 4
    for (const [x0, y0] of [[0, 0], [m.length - 7, 0], [0, m.length - 7]] as const) {
      for (let i = 0; i < 7; i++) {
        expect(m[y0]![x0 + i]).toBe(true);
        expect(m[y0 + 6]![x0 + i]).toBe(true);
      }
      expect(m[y0 + 1]![x0 + 1]).toBe(false);
      expect(m[y0 + 3]![x0 + 3]).toBe(true);
    }
    expect(penalty(m)).toBeGreaterThan(0);
    expect(qrEncode('x'.repeat(300))).toBeNull();
  });
});

describe('Spolu track after a long absence (specs/coop.md v4 "Hodiny odesílatele")', () => {
  it('a peer back after more than half the 16-bit clock is drawn again', async () => {
    const { PeerTrack } = await import('../src/coop/interp');
    for (const gap of [40_000, 50_000, 60_000, 100_000]) {
      const tr = new PeerTrack(ct);
      let now = 1000, st = 5000;
      for (let i = 0; i < 20; i++, now += 125, st += 125) {
        tr.push({ x: i, y: 0, heading: 0, speed: 8, layer: 0, t: st % 65536 }, now);
        tr.sample(now, 0.016);
      }
      expect(tr.visible).toBe(true);
      now += gap;
      st += gap;
      tr.sample(now, 0.016);
      expect(tr.visible).toBe(false);
      for (let i = 0; i < 12; i++, now += 125, st += 125) {
        tr.push({ x: 500 + i, y: 0, heading: 0, speed: 8, layer: 0, t: st % 65536 }, now);
        tr.sample(now, 0.016);
      }
      expect(tr.visible, `gap ${gap}`).toBe(true);
      expect(Math.abs(tr.x - 508)).toBeLessThan(5);
    }
  });
});
