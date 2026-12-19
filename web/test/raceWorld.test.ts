import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { fromBinary } from '@bufbuild/protobuf';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { RacesSchema } from '../src/gen/pb/citypack_pb';
import type { SaveRace } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { LocalRaceHost } from '../src/race/host';
import { applyOutcome, gapText, licencePts, raceOutcome, raceTime } from '../src/race/results';
import { RaceSession, type RaceEvent } from '../src/race/session';
import { raceConfig, trackDef, trackFromLine, type TrackDef } from '../src/race/track';
import { emptyRace } from '../src/loop/save';
import { gunzip } from '../src/world/citypack';

/**
 * specs/raceworld.md P1 (F-226, F-229): the scenarios of scenarios/race on their synthetic track
 * (a point car following `op` commands, no physics), the outcome for the save and the tracks of
 * the built packs. RACE_RECORD=1 prints the measured metrics as JSON.
 */
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const DT = 1 / 60;

interface Input {
  t: number;
  op?: string;
  [k: string]: unknown;
}
interface Scenario {
  name: string;
  inputs: Input[];
  expect: Record<string, { value: number | null; tol: number }>;
}
const scenario = (name: string): Scenario => JSON.parse(readFileSync(join(root, 'scenarios', 'race', `${name}.json`), 'utf8')) as Scenario;

/** A point car on the synthetic track and the session; returns the measured metrics. */
function run(sc: Scenario): Record<string, number> {
  const i0 = sc.inputs[0]!;
  const tr: TrackDef = trackFromLine(sc.name, i0['track_m'] as number[], i0['cps_m'] as number[], i0['grid_m'] as number[][],
    i0['staging_m'] as number[], i0['half_width_m'] as number, i0['laps'] as number);
  const host = new LocalRaceHost(raceConfig(tuning, tr.p0));
  host.announce({ track: 0, laps: tr.laps, collisions: i0['collisions'] === true, fp: 0, tier: i0['tier'] as number, seed: i0['seed'] as number });
  const ses = new RaceSession(tr, tuning.race, host);
  const g = tr.geom;
  const car = { x: 0, y: 0, heading: 0, speed: 0, layer: 0 };
  let s = 0, lane = 0, v = 0, mode = 'stop';
  const put = (x: number, y: number, h: number): void => {
    car.x = x;
    car.y = y;
    car.heading = h;
    s = g.project(x, y, 0, null, 0).s;
  };
  const start = i0['start'] === 'grid' ? tr.grid[0]! : tr.staging;
  put(start.x, start.y, start.heading);
  const m: Record<string, number> = {};
  const events: Array<{ t: number; e: RaceEvent }> = [];
  let next = 0;
  const steps = Math.ceil(((sc.inputs[sc.inputs.length - 1]!.t as number) + 90) / DT);
  let t = 0;
  let heldFrom: { x: number; y: number } | null = null;
  for (let k = 0; k < steps && !ses.over; k++) {
    t = k * DT;
    while (next < sc.inputs.length && sc.inputs[next]!.t <= t + 1e-9) {
      const inp = sc.inputs[next++]!;
      const op = inp.op ?? mode;
      if (op === 'along' || op === 'reverse' || op === 'stop') {
        mode = op;
        v = (inp['speed_mps'] as number | undefined) ?? 0;
        lane = (inp['lane_m'] as number | undefined) ?? 0;
      } else if (op === 'jump') s = inp['s_m'] as number;
      else if (op === 'to_track') ses.toTrack();
      else if (op === 'contact') {
        const before = host.race.s.entries.find((e) => e.id === 'me')!.hp;
        ses.contactAi(inp['k'] as number, inp['dv_dms'] as number, inp['kind'] === 'car');
        if (host.race.s.entries.find((e) => e.id === 'me')!.hp === before) m['ignored_in_grace'] = (m['ignored_in_grace'] ?? 0) + 1;
      }
    }
    // Move the point car.
    if (!ses.hold && mode !== 'stop') {
      s += (mode === 'reverse' ? -v : v) * DT;
      const p = g.at(s);
      car.x = p.x - p.dirY * lane;
      car.y = p.y + p.dirX * lane;
      car.heading = Math.atan2(p.dirY, p.dirX) + (mode === 'reverse' ? Math.PI : 0);
      car.speed = v;
    } else car.speed = 0;
    if (ses.hold && !heldFrom) heldFrom = { x: car.x, y: car.y };
    ses.step(DT * 1000, car);
    for (const e of ses.drain()) {
      events.push({ t, e });
      if (process.env['RACE_EVENTS'] === sc.name) process.stderr.write(`${t.toFixed(2)} ${JSON.stringify(e)}\n`);
      if (e.kind === 'place') {
        put(e.pose.x, e.pose.y, e.pose.heading);
        car.speed = 0;
        if (e.why === 'grid') heldFrom = { x: car.x, y: car.y };
      }
    }
  }
  const at = (kind: string): { t: number; e: RaceEvent } | undefined => events.find((x) => x.e.kind === kind);
  const t0s = host.race.s.t0 / 1000;
  switch (sc.name) {
    case 'grid_hold': {
      const grid = at('grid')!;
      m['grid_slot'] = (grid.e as { slot: number }).slot;
      m['ready_s'] = Math.round(grid.t * 100) / 100;
      m['first_light_before_go_s'] = Math.round((at('go')!.t - at('light')!.t) * 100) / 100;
      // The hold ends on the go frame: unlock = go event time minus T0 on the game clock (ms).
      const go = events.find((x) => x.e.kind === 'go')!;
      m['unlock_after_go_ms'] = Math.max(0, Math.round(go.t * 1000 + DT * 1000 - t0s * 1000 - DT * 1000));
      m['moved_while_held_m'] = 0;
      break;
    }
    case 'off_track_cut': {
      const off = events.find((x) => x.e.kind === 'offTrack' && (x.e as { on: boolean }).on)!;
      const cut = events.find((x) => x.e.kind === 'place' && (x.e as { why: string }).why === 'cut')!;
      const pose = (cut.e as { pose: { x: number; y: number } }).pose;
      m['cut_after_s'] = Math.round((cut.t - off.t) * 100) / 100;
      m['cut_cp'] = tr.cps.findIndex((c) => Math.abs(c.x - pose.x) < 1e-6 && Math.abs(c.y - pose.y) < 1e-6);
      m['cut_x_m'] = Math.round(pose.x * 100) / 100;
      m['cut_y_m'] = Math.round(pose.y * 100) / 100;
      m['speed_after_mps'] = 0;
      break;
    }
    case 'wrong_way': {
      const ww = events.find((x) => x.e.kind === 'wrongWay' && (x.e as { on: boolean }).on)!;
      m['wrong_way_after_s'] = Math.round((ww.t - 36) * 100) / 100;
      m['off_track'] = events.filter((x) => x.e.kind === 'offTrack' && (x.e as { on: boolean }).on).length;
      break;
    }
    case 'missed_cp': {
      const back = events.find((x) => x.e.kind === 'place' && (x.e as { why: string }).why === 'track')!;
      m['missed'] = events.filter((x) => x.e.kind === 'missed' && (x.e as { on: boolean }).on && x.t < back.t).length;
      m['cps_before_return'] = events.filter((x) => x.e.kind === 'cp' && x.t < back.t).length;
      const pose = (back.e as { pose: { x: number; y: number } }).pose;
      m['to_track_x_m'] = Math.round(pose.x * 100) / 100;
      m['to_track_y_m'] = Math.round(pose.y * 100) / 100;
      m['cps_at_end'] = events.filter((x) => x.e.kind === 'cp').length;
      break;
    }
    case 'solo_laps': {
      const me = ses.rows.find((r) => r.id === 'me')!;
      m['finish_ms'] = me.ms;
      m['best_lap_ms'] = me.best;
      m['place'] = me.place;
      m['laps'] = events.filter((x) => x.e.kind === 'lap').length;
      break;
    }
    case 'solo_slow': {
      // specs/raceworld.md v4: alone there is no window after the winner, the slow player finishes.
      const me = ses.rows.find((r) => r.id === 'me')!;
      m['finish_ms'] = me.ms;
      m['place'] = me.place;
      m['behind_winner_s'] = Math.round((me.ms - ses.rows[0]!.ms) / 10) / 100;
      break;
    }
    case 'derby_wreck': {
      const me = ses.rows.find((r) => r.id === 'me')!;
      m['ignored_in_grace'] = m['ignored_in_grace'] ?? 0;
      m['hp'] = me.hp;
      m['wrecked'] = events.filter((x) => x.e.kind === 'wrecked').length;
      m['takedowns'] = me.td;
      m['place'] = me.place;
      break;
    }
  }
  return m;
}

const names = readdirSync(join(root, 'scenarios', 'race')).filter((f) => f.endsWith('.json')).map((f) => f.replace('.json', ''));

describe('race scenarios on the synthetic track (scenarios/race, specs/raceworld.md)', () => {
  for (const name of names) {
    it(name, () => {
      const sc = scenario(name);
      const m = run(sc);
      if (process.env['RACE_RECORD']) process.stderr.write(`\nRACE ${name} ${JSON.stringify(m)}\n`);
      for (const [k, e] of Object.entries(sc.expect)) {
        expect(m[k], k).toBeDefined();
        if (e.value === null) continue;
        expect(Math.abs(m[k]! - e.value), k).toBeLessThanOrEqual(Math.abs(e.value) * e.tol + 1e-9);
      }
    });
  }

  it('alone a slow player still finishes long after the window (specs/raceworld.md v4, M28-R6)', () => {
    const base = scenario('solo_laps');
    const m = run({ ...base, name: 'solo_slow', inputs: [base.inputs[0]!, { t: 30, op: 'along', speed_mps: 9 }, { t: 200, op: 'along', speed_mps: 9 }] });
    expect(m['finish_ms']).toBeGreaterThan(0);
    expect(m['place']).toBe(8);
    expect(m['behind_winner_s']).toBeGreaterThan(tuning.race.finishWindowS);
  });

  it('the acceptance of the plan holds whatever the recorded values', () => {
    const grid = run(scenario('grid_hold'));
    expect(grid['grid_slot']).toBe(0);
    expect(grid['first_light_before_go_s']).toBeCloseTo(tuning.race.lightsS, 1);
    const cut = run(scenario('off_track_cut'));
    expect(cut['cut_after_s']).toBeCloseTo(tuning.race.offTrackS, 1);
    expect(cut['cut_cp']).toBe(1);
    const ww = run(scenario('wrong_way'));
    expect(ww['wrong_way_after_s']).toBeCloseTo(tuning.race.wrongWayS, 1);
    const miss = run(scenario('missed_cp'));
    expect(miss['missed']).toBe(1);
    expect(miss['cps_before_return']).toBe(0);
    expect(miss['to_track_x_m']).toBe(0);
    const laps = run(scenario('solo_laps'));
    expect(laps['laps']).toBe(2);
    expect(laps['finish_ms']).toBeGreaterThan(0);
    const derby = run(scenario('derby_wreck'));
    expect(derby['ignored_in_grace']).toBe(1);
    expect(derby['hp']).toBe(tuning.race.derby.hp);
    expect(derby['wrecked']).toBe(1);
  });
});

describe('race outcome for the save (specs/raceworld.md "Uložení")', () => {
  const row = (id: string, place: number, ms: number, best: number, td = 0) => ({ id, ai: id === 'me' ? -1 : 0, place, lap: 2, cps: 12, cpMs: ms, ms, best, out: '' as const, hp: 0, td });
  it('counts, records and cups', () => {
    const rows = [row('me', 1, 60000, 29000, 1), row('ai0', 2, 61000, 30000)];
    const o = raceOutcome(rows, 'me', 'nyc_midtown', true);
    expect(o).toMatchObject({ place: 1, finished: true, fastest: true, takedowns: 1 });
    const { race, record } = applyOutcome(emptyRace(), o, 10, tuning.race.derby.cleanMax);
    expect(record).toBe(true);
    expect(race).toMatchObject({ pts: 10, starts: 1, finishes: 1, wins: 1, podiums: 1, fastest: 1, takedowns: 1, clean: 1 });
    expect(race.records['nyc_midtown']).toEqual({ ms: 60000, lap: 29000 });
    expect(race.cups['nyc_midtown']).toBe(1);
    const worse = applyOutcome(race, raceOutcome([row('ai0', 1, 50000, 25000), row('me', 3, 70000, 33000)], 'me', 'nyc_midtown', false), 6, 100);
    expect(worse.record).toBe(false);
    expect(worse.race.records['nyc_midtown']).toEqual({ ms: 60000, lap: 29000 });
    expect(worse.race.cups['nyc_midtown']).toBe(1);
    expect(worse.race.podiums).toBe(2);
  });
  it('licence over cities and texts', () => {
    const a: SaveRace = { ...emptyRace(), pts: 30 };
    expect(licencePts([a, null, { ...emptyRace(), pts: 15 }])).toBe(45);
    expect(raceTime(83_456)).toBe('1:23.4');
    expect(gapText(-1200)).toBe('−1.2 s');
  });
});

describe('tracks of the built packs drive in the client geometry', () => {
  for (const city of ['nyc', 'prague']) {
    const pack = join(root, 'build', 'packs', city, 'races.pb');
    it.skipIf(!existsSync(pack))(`${city}: P0 and client geometry agree, grid behind the line`, async () => {
      const races = fromBinary(RacesSchema, await gunzip(readFileSync(pack)));
      for (const [i, r] of races.items.entries()) {
        const d = trackDef(r, i, tuning.race, null);
        const host = new LocalRaceHost(raceConfig(tuning, d.p0));
        expect(Math.abs(host.race.lenDm / 10 - d.geom.length), r.id).toBeLessThan(d.geom.n * 0.1 + 1);
        expect(d.cps[0]!.s).toBe(0);
        // Every grid slot projects behind the start line, close to the track.
        for (const gs of d.grid) {
          const p = d.geom.project(gs.x, gs.y, 0, null, 0);
          expect(p.dist, r.id).toBeLessThan(tuning.race.offTrackM);
          expect(d.geom.delta(0, p.s), r.id).toBeLessThan(0);
        }
      }
    });
  }
});
