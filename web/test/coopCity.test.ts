import { create, fromBinary, toBinary } from '@bufbuild/protobuf';
import { describe, expect, it } from 'vitest';

import { ago, noteKey, noteThing, NOTE_KINDS, pickChallenges, thankTarget, TracePlayer, TraceRecorder, type TracePartOut } from '../src/coop/city';
import { CoopClient, type SocketLike } from '../src/coop/client';
import { IdentityStore, type RandomBytes } from '../src/coop/identity';
import { beats, decodeTrace, encodeTrace, headingRad, TRACE_STRIDE } from '../src/coop/rules';
import { hex, type ThingWorld } from '../src/coop/social';
import { ClientMsgSchema, NoteKind, ServerMsgSchema, ThingKind, type Board, type ClientMsg, type Note, type ServerMsg } from '../src/gen/pb/coop_pb';
import { Tuning } from '../src/gen/tuning';
import type { MessageInitShape } from '@bufbuild/protobuf';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { parse } from 'yaml';

const root = join(__dirname, '..', '..');
const ct = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'))).coop;

/** Checks a part against the server bounds of specs/coop.md v5 "Stopy". */
function serverAccepts(p: TracePartOut): boolean {
  const n = 1 + p.d.length / TRACE_STRIDE;
  if (p.heading > 1023 || n > ct.tracePartMax || !Number.isInteger(n)) return false;
  const ss = decodeTrace(p.xDm, p.yDm, p.heading, p.layer, p.d);
  if (!ss) return false;
  for (let i = 1; i < ss.length; i++) {
    const dt = ss[i]!.t - ss[i - 1]!.t, dh = p.d[(i - 1) * TRACE_STRIDE + 3]!;
    if (dt < 1 || dt > ct.traceGapS * 10 || dh < -512 || dh > 511) return false;
    if (Math.hypot(ss[i]!.x - ss[i - 1]!.x, ss[i]!.y - ss[i - 1]!.y) / 10 > ct.maxSpeedMps * dt / 10 + 5) return false;
  }
  return p.gapDs >= 0 && p.gapDs <= ct.traceGapS * 10;
}

describe('Spolu S3 helpers (specs/coop.md v5)', () => {
  it('says the age in minutes, hours and days, down', () => {
    expect(ago(59)).toEqual({ key: 'coopAgoNow', args: {} });
    expect(ago(60)).toEqual({ key: 'coopAgoMin', args: { minutes: 1 } });
    expect(ago(3 * 3600 + 3599)).toEqual({ key: 'coopAgoH', args: { hours: 3 } });
    expect(ago(86400 * 2 + 5)).toEqual({ key: 'coopAgoD', args: { days: 2 } });
  });
  it('orders records: stars, score, shorter time, a tie does not beat', () => {
    expect(beats({ stars: 2, score: 1, ms: 9 }, { stars: 1, score: 999, ms: 1 })).toBe(true);
    expect(beats({ stars: 2, score: 5, ms: 9 }, { stars: 2, score: 5, ms: 10 })).toBe(true);
    expect(beats({ stars: 2, score: 5, ms: 10 }, { stars: 2, score: 5, ms: 10 })).toBe(false);
  });
  it('encodes and decodes trace samples', () => {
    const s = [{ t: 0, x: 10, y: -20, heading: 1020, layer: 0 }, { t: 5, x: 40, y: -19, heading: 4, layer: 0 }, { t: 60, x: -300, y: 400, heading: 512, layer: -1 }];
    const e = encodeTrace(s);
    expect(e.d).toEqual([5, 30, 1, 8, 0, 55, -340, 419, 508, -1]);
    expect(decodeTrace(e.xDm, e.yDm, e.heading, e.layer, e.d)).toEqual(s);
    expect(decodeTrace(0, 0, 0, 0, [1, 2])).toBeNull();
  });
  it('every sign template has a text and things only where it needs one', () => {
    for (const k of NOTE_KINDS) expect(noteKey(k)).toMatch(/^coopNote_/);
    const w: ThingWorld = { spots: [{ minigame: 'bowling', kind: 'bar', x: 10, y: 0 }, { minigame: '', kind: 'photo', x: 0, y: 30 }], landmarks: [{ x: 500, y: 0 }], districts: [], meet: null, ownDistrict: null };
    expect(noteThing(NoteKind.NOTE_GAME, w, 0, 0, 100)).toEqual({ kind: ThingKind.THING_SPOT, index: 0 });
    expect(noteThing(NoteKind.NOTE_PHOTO, w, 0, 0, 100)).toEqual({ kind: ThingKind.THING_SPOT, index: 1 });
    expect(noteThing(NoteKind.NOTE_LANDMARK, w, 0, 0, 100)).toBeNull();
    expect(noteThing(NoteKind.NOTE_TRAM, w, 0, 0, 100)).toBeNull();
  });
});

describe('Spolu trace recorder (specs/coop.md v5 "Stopy")', () => {
  const drive = (rec: TraceRecorder, fromMs: number, toMs: number, path: (ms: number) => { x: number; y: number; heading: number; speed: number; layer?: number } | null): TracePartOut[] => {
    const out: TracePartOut[] = [];
    for (let ms = fromMs; ms <= toMs; ms += 1000 / 60) {
      const p = path(ms);
      const part = rec.update(ms, p ? { layer: 0, ...p } : null);
      if (part) out.push(part);
    }
    return out;
  };
  it('cuts parts the server accepts, 2 samples a second, one part per 15 s, one trace', () => {
    const rec = new TraceRecorder(ct);
    const parts = drive(rec, 0, 62_500, (ms) => ({ x: (ms / 1000) * 12, y: Math.sin(ms / 5000) * 20, heading: 0.3, speed: 12 }));
    expect(parts.length).toBe(4);
    for (const p of parts) {
      expect(serverAccepts(p)).toBe(true);
      expect(toBinary(ClientMsgSchema, create(ClientMsgSchema, { body: { case: 'tracePart', value: p } })).length).toBeLessThan(ct.maxMsgBytes);
    }
    expect(parts[0]!.gapDs).toBe(0);
    for (const p of parts.slice(1)) expect(p.gapDs).toBeGreaterThanOrEqual(4);
    const samples = parts.reduce((n, p) => n + 1 + p.d.length / TRACE_STRIDE, 0);
    expect(samples).toBeGreaterThanOrEqual(120);
    expect(samples).toBeLessThanOrEqual(124);
  });
  it('a stop longer than trace_gap_s or a jump starts a new trace', () => {
    const rec = new TraceRecorder(ct);
    const stopAt = 8000, goAt = stopAt + ct.traceGapS * 1000 + 2000;
    const parts = drive(rec, 0, goAt + 20_000, (ms) =>
      ms < stopAt ? { x: ms / 100, y: 0, heading: 0, speed: 10 } : ms < goAt ? { x: 80, y: 0, heading: 0, speed: 0 } : { x: 80 + (ms - goAt) / 100, y: 0, heading: 0, speed: 10 });
    expect(parts[0]!.gapDs).toBe(0); // the first trace, flushed after the stop
    expect(parts[1]!.gapDs).toBe(0); // a new trace after the stop
    const jump = drive(new TraceRecorder(ct), 0, 24_000, (ms) => ({ x: ms < 6000 ? ms / 100 : 3000 + ms / 100, y: 0, heading: 0, speed: 10 }));
    expect(jump[0]!.gapDs).toBe(0);
    expect(jump[1]!.gapDs).toBe(0);
    for (const p of [...parts, ...jump]) expect(serverAccepts(p)).toBe(true);
  });
  it('nothing while paused or slower than moving_mps', () => {
    const rec = new TraceRecorder(ct);
    expect(drive(rec, 0, 30_000, () => null)).toEqual([]);
    expect(drive(rec, 0, 30_000, () => ({ x: 0, y: 0, heading: 0, speed: ct.movingMps / 2 }))).toEqual([]);
  });
});

describe('Spolu trace player', () => {
  const trace = (d: number[]) => ({ $typeName: 'coop.Trace', id: new Uint8Array(16), xDm: 0, yDm: 0, heading: 256, layer: 0, d, ageS: 10800 }) as never;
  it('drives the samples, waits trace_pause_s at the end, then again', () => {
    const p = new TracePlayer(trace([10, 100, 0, 0, 0, 10, 100, 0, 0, 0]), 1000, 3);
    expect(p.durationMs).toBe(2000);
    expect(p.at(1000)).toMatchObject({ x: 0, y: 0 });
    expect(p.at(1500)!.x).toBeCloseTo(5);
    expect(p.at(2500)!.x).toBeCloseTo(15);
    expect(p.at(2500)!.speed).toBeCloseTo(10);
    expect(p.at(1000 + 2000 + 2999)).toMatchObject({ x: 20, speed: 0 });
    expect(p.at(1000 + 5000 + 500)!.x).toBeCloseTo(5);
    expect(p.at(1000)!.heading).toBeCloseTo(headingRad(256));
  });
});

describe('Spolu challenge cards', () => {
  const id = (n: number): Uint8Array => new Uint8Array(16).fill(n);
  const board = {
    challenges: [
      { spot: 1, best: { id: id(1), stars: 3, score: 200, ms: 1 }, seed: 5, ageS: 60 },
      { spot: 1, best: { id: id(2), stars: 2, score: 100, ms: 1 }, seed: 6, ageS: 60 },
      { spot: 2, best: { id: id(3), stars: 1, score: 10, ms: 1 }, seed: 7, ageS: 60 },
      { spot: 3, best: { id: id(4), stars: 1, score: 10, ms: 1 }, seed: 8, ageS: 60 },
    ],
  } as unknown as Board;
  const pos = (i: number) => ({ x: i * 100, y: 0 });
  it('skips own and blocked, the best per spot, contacts first, then the nearest spot', () => {
    const me = hex(id(1));
    const got = pickChallenges(board, me, (x) => x === hex(id(3)), (x) => x === hex(id(4)), pos, 0, 0, 2, hex);
    expect(got.map((c) => [c.spot, c.seed, c.contact])).toEqual([[3, 8, true], [1, 6, false]]);
    expect(pickChallenges(null, me, () => false, () => false, pos, 0, 0, 2, hex)).toEqual([]);
  });
  it('thanks the nearest sign of someone else not thanked yet', () => {
    const n = (note: number, who: number, x: number, thanked = false) => ({ note, id: id(who), xDm: x * 10, yDm: 0, thanked }) as unknown as Note;
    const notes = [n(1, 1, 5), n(2, 2, 30, true), n(3, 2, 40), n(4, 2, 200)];
    expect(thankTarget(notes, hex(id(1)), 0, 0, ct.noteThankM, hex, new Set())?.note).toBe(3);
    expect(thankTarget(notes, hex(id(1)), 0, 0, ct.noteThankM, hex, new Set([3]))).toBeNull();
  });
});

describe('Spolu client S3 messages', () => {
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
  const rnd: RandomBytes = (n) => new Uint8Array(n).fill(3);
  it('sends the S3 requests and keeps the answers', () => {
    const sock = new FakeSocket();
    const c = new CoopClient({ url: 'ws://x', tuning: ct, city: 0, identity: new IdentityStore(null, rnd, { adjectives: 32, nouns: 32, numMax: 99 }), socket: () => sock, wall: () => 0 });
    const events: string[] = [];
    c.listeners.push((e) => events.push(e));
    c.start(0);
    sock.onopen?.();
    sock.serve({ body: { case: 'welcome', value: { protocol: 3, serverMs: 0n } } });
    sock.serve({ body: { case: 'room', value: { city: 0, slot: 1 } } });
    expect(c.result(4, 3, 187, 95000.4, 4000000000)).toBe(true);
    c.notePut(NoteKind.NOTE_GAME, { kind: ThingKind.THING_SPOT, index: 2 }, 1.04, -2);
    c.noteThank(9);
    c.tracePart({ gapDs: 0, xDm: 1, yDm: 2, heading: 3, layer: 0, d: [5, 1, 1, 0, 0] });
    c.boardGet();
    c.notesGet();
    c.tracesGet();
    c.traceClear();
    c.noteDel(9);
    const cases = sock.sent.map((m) => m.body.case);
    expect(cases.slice(-9)).toEqual(['result', 'notePut', 'noteThank', 'tracePart', 'boardGet', 'notesGet', 'tracesGet', 'traceClear', 'noteDel']);
    const r = sock.sent.find((m) => m.body.case === 'result')!.body.value as { ms: number; seed: number };
    expect([r.ms, r.seed]).toEqual([95000, 4000000000]);
    const np = sock.sent.find((m) => m.body.case === 'notePut')!.body.value as { xDm: number; yDm: number };
    expect([np.xDm, np.yDm]).toEqual([10, -20]);
    sock.serve({ body: { case: 'board', value: { city: 0, challenges: [{ spot: 4, seed: 1 }] } } });
    sock.serve({ body: { case: 'notes', value: { list: [{ note: 9, kind: NoteKind.NOTE_TRAM }] } } });
    sock.serve({ body: { case: 'thanks', value: { list: [{ note: 9, given: true }] } } });
    sock.serve({ body: { case: 'traces', value: { list: [{ xDm: 5 }] } } });
    expect(events.filter((e) => ['board', 'notes', 'thanks', 'traces'].includes(e))).toEqual(['board', 'notes', 'thanks', 'traces']);
    expect(c.board?.challenges[0]?.spot).toBe(4);
    expect(c.notes?.[0]?.kind).toBe(NoteKind.NOTE_TRAM);
    expect(c.thanks.length).toBe(1);
    expect(c.traces[0]?.xDm).toBe(5);
    const m: ServerMsg | null = null;
    expect(m).toBeNull();
  });
});
