import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { create, fromBinary, toBinary, type MessageInitShape } from '@bufbuild/protobuf';
import { parse } from 'yaml';
import { describe, expect, it } from 'vitest';

import { CoopClient, type SocketLike } from '../src/coop/client';
import { IdentityStore, type RandomBytes } from '../src/coop/identity';
import { carsInShot, CARDS_KEY, clock, daysLeft, idName, km, MeetNotice, MeetStore, meetView } from '../src/coop/meet';
import { meetAt, weekOf } from '../src/coop/rules';
import { economyConfig, EconomyRules } from '../src/loop/economy';
import { ClientMsgSchema, ServerMsgSchema, type ClientMsg } from '../src/gen/pb/coop_pb';
import { cityIdValues } from '../src/gen/ids';
import { Tuning } from '../src/gen/tuning';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const ct = tuning.coop;

class MemStore {
  m = new Map<string, string>();
  full = false;
  getItem(k: string): string | null {
    return this.m.get(k) ?? null;
  }
  setItem(k: string, v: string): void {
    if (this.full && v.length > 200) throw new Error('QuotaExceededError');
    this.m.set(k, v);
  }
}

describe('Spolu S5 meetups (specs/coop.md v7)', () => {
  it('two clients compute the same meetup landmark for the same hour (vector-backed P0)', () => {
    const v = JSON.parse(readFileSync(join(root, 'vectors', 'coop.json'), 'utf8')) as { cases: Array<{ name: string; config: Record<string, unknown>; steps: Array<{ action: Record<string, unknown>; state: Record<string, unknown> }> }> };
    const cases = v.cases.filter((c) => c.name.startsWith('meetups of 2026-12-01'));
    expect(cases.length).toBe(cityIdValues.length); // one case per city (server/coop/cmd/coopvectors)
    for (const c of cases) {
      const lms = c.config['landmarks'] as string[];
      for (const s of c.steps) {
        const a = meetAt(c.config['city'] as string, s.action['t'] as number, lms.length, ct.meetMin, ct.meetNoticeMin);
        const b = meetAt(c.config['city'] as string, s.action['t'] as number, lms.length, ct.meetMin, ct.meetNoticeMin);
        expect(lms[a.pick]).toBe(s.state['landmark']);
        expect(a).toEqual(b);
      }
    }
  });

  it('the crew week starts on Monday 00:00 UTC', () => {
    const mon = Date.UTC(2026, 10, 30) / 1000;
    expect(weekOf(mon - 1).week + 1).toBe(weekOf(mon).week);
    expect(weekOf(mon + 3600).startS).toBe(mon);
    expect(weekOf(mon).endS - weekOf(mon).startS).toBe(7 * 86400);
    expect(daysLeft(mon + 3600, weekOf(mon).endS)).toBe(7);
    expect(daysLeft(weekOf(mon).endS - 10, weekOf(mon).endS)).toBe(1);
  });

  it('the photo view holds the landmark and the cars, within its bounds', () => {
    const pts = [{ x: 0, y: 0 }, { x: 40, y: 0 }, { x: 0, y: -60 }];
    const v = meetView(pts, ct.meetPhotoMarginM, tuning.viewWidthM.slow, ct.meetPhotoViewMaxM, 412 / 915);
    expect(v.x).toBe(20);
    expect(v.y).toBe(-30);
    const r = Math.hypot(20, 30);
    expect(v.viewWidth).toBeCloseTo(Math.min(ct.meetPhotoViewMaxM, Math.max(tuning.viewWidthM.slow, 2 * (r + ct.meetPhotoMarginM))));
    // far cars do not make the view wider than the cap
    expect(meetView([{ x: 0, y: 0 }, { x: 5000, y: 0 }], 30, 100, ct.meetPhotoViewMaxM, 0.5).viewWidth).toBe(ct.meetPhotoViewMaxM);
    // a wide screen: the height is the short side
    expect(meetView([{ x: 0, y: 0 }, { x: 50, y: 0 }], 0, 1, 1e6, 2).viewWidth).toBe(2 * 25 * 2);
    expect(carsInShot([{ x: 1, y: 1 }, { x: 411, y: 914 }, { x: -1, y: 5 }, { x: 5, y: 916 }, { x: Number.NaN, y: 0 }], 412, 915)).toBe(2);
  });

  it('the notice comes once per meetup hour', () => {
    const n = new MeetNotice();
    expect(n.next('off', 10)).toBeNull();
    expect(n.next('soon', 10)).toBe('soon');
    expect(n.next('soon', 10)).toBeNull();
    expect(n.next('on', 10)).toBeNull();
    expect(n.next('on', 11)).toBe('now');
    expect(n.next('soon', 12)).toBe('soon');
  });

  it('postcards stay in the device: newest first, the oldest photos go, no room = no image', () => {
    const st = new MemStore();
    const s = new MeetStore(st, 2);
    s.add({ kind: 'week', t: 1, week: 2970, km: 31.2 });
    for (let i = 0; i < 3; i++) s.add({ kind: 'meet', t: 10 + i, city: 'prague', landmark: 'vysehrad', cars: 2 + i, img: 'data:image/jpeg;base64,AA' });
    expect(s.cards.map((c) => c.t)).toEqual([12, 11, 1]);
    const again = new MeetStore(st, 2);
    expect(again.cards.map((c) => c.kind)).toEqual(['meet', 'meet', 'week']);
    st.full = true;
    s.add({ kind: 'meet', t: 20, city: 'prague', landmark: 'vysehrad', cars: 4, img: 'x'.repeat(500) });
    expect(s.cards[0]!.kind === 'meet' && s.cards[0]!.img).toBe(null);
    // garbage in storage reads as nothing
    st.full = false;
    st.setItem(CARDS_KEY, '[{"kind":"meet"},5,null]');
    expect(new MeetStore(st, 2).cards).toEqual([]);
  });

  it('a meetup hour pays once, a crew week gives one postcard', () => {
    const s = new MeetStore(new MemStore(), 12);
    expect(s.payOnce(498921)).toBe(true);
    expect(s.payOnce(498921)).toBe(false);
    expect(s.payOnce(498922)).toBe(true);
    expect(s.weekOnce('aabb', 2970)).toBe(true);
    expect(s.weekOnce('aabb', 2970)).toBe(false);
    expect(s.weekOnce('ccdd', 2970)).toBe(true);
  });

  it('the reward grows with the cars and stops at the cap (economy v5)', () => {
    const r = new EconomyRules();
    let s = r.init(economyConfig(tuning, 0));
    const pay = (cars: number, hour: number): number => {
      s = r.apply(s, { by: 'player', op: 'coop', kind: 'meet', peer: `meet:${hour}`, day: 20788, cars });
      return s.last.amount;
    };
    expect(pay(1, 1)).toBe(0);
    expect(pay(4, 2)).toBe(3 * tuning.economy.coopMeetPerCar);
    expect(pay(24, 3)).toBe(tuning.economy.coopMeetCap);
    expect(() => r.apply(s, { by: 'player', op: 'coop', kind: 'meet', peer: 'meet:9', day: 20788, cars: 0 })).toThrow();
  });

  it('texts: clock, km and names', () => {
    expect(clock(0)).toMatch(/^\d\d:\d\d$/);
    expect(km(123456, 'en')).toBe('12.3');
    expect(km(123456, 'cs')).toBe('12,3');
    expect(idName('old_town_square')).toBe('old town square');
  });
});

describe('Spolu client S5 messages', () => {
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
  const rnd: RandomBytes = (n) => new Uint8Array(n).fill(5);
  it('sends MeetShot and keeps MeetShotGo and PartyWeek', () => {
    const sock = new FakeSocket();
    const c = new CoopClient({ url: 'ws://x', tuning: ct, city: 1, identity: new IdentityStore(null, rnd, { adjectives: 32, nouns: 32, numMax: 99 }), socket: () => sock, wall: () => 0 });
    const events: string[] = [];
    c.listeners.push((e) => events.push(e));
    c.start(0);
    expect(c.meetShot(3)).toBe(false);
    sock.onopen?.();
    expect((sock.sent[0]!.body.value as { protocol: number }).protocol).toBe(ct.protocol);
    sock.serve({ body: { case: 'welcome', value: { protocol: 5, serverMs: 0n } } });
    sock.serve({ body: { case: 'room', value: { city: 1, slot: 2, party: new Uint8Array(6).fill(1) } } });
    expect(c.meetShot(3)).toBe(true);
    expect(sock.sent.at(-1)!.body.case).toBe('meetShot');
    expect((sock.sent.at(-1)!.body.value as { landmark: number }).landmark).toBe(3);
    sock.serve({ body: { case: 'meetShotGo', value: { from: 2, landmark: 3, atMs: 1796115603000n } } });
    sock.serve({ body: { case: 'partyWeek', value: { week: 2970, dm: 123456n, goalDm: 300000n } } });
    expect(events.filter((e) => e === 'meetShot' || e === 'partyWeek')).toEqual(['meetShot', 'partyWeek']);
    expect(c.meetShots).toEqual([{ from: 2, landmark: 3, atMs: 1796115603000 }]);
    expect(c.partyWeek).toEqual({ week: 2970, dm: 123456, goalDm: 300000 });
    // leaving the crew forgets its week; a Room without a crew too
    c.partyLeave();
    expect(c.partyWeek).toBeNull();
    sock.serve({ body: { case: 'partyWeek', value: { week: 2970, dm: 1n, goalDm: 300000n } } });
    sock.serve({ body: { case: 'room', value: { city: 1, slot: 2 } } });
    expect(c.partyWeek).toBeNull();
  });
});
