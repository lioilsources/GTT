import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { gzipSync } from 'node:zlib';

import { create, toBinary, type DescMessage, type MessageShape } from '@bufbuild/protobuf';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { DriveWorld } from '../src/drive/driveWorld';
import { drawStyle, RAM_FLY, RAM_NONE, RamArc, ramSeed, styleWeights, tramSway } from '../src/drive/ram';
import {
  EdgeSchema, GraphSchema, LandmarksSchema, ManifestSchema, NodeSchema, RoadClass, SpawnSchema, SpotsSchema, TramEdgeSchema, TramGraphSchema,
} from '../src/gen/pb/citypack_pb';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { carPose, overlapsBox, PedestrianWorld, type CarPose } from '../src/peds/pedestrians';
import { Police } from '../src/police/police';
import { replayers } from '../src/rules/vectors';
import { RamBench } from '../src/drive/ramBench';
import { resolveRoute } from '../src/drive/route';
import type { BenchRoute } from '../src/gen/schema';
import { chunkPath } from '../src/world/citypack';
import { prepareChunk } from '../src/world/chunk';
import { EngineSynth } from '../src/audio/synth';
import { engineProfile } from '../src/audio/rules';
import type { TrafficCar } from '../src/traffic/traffic';
import type { BuildingData } from '../src/world/chunk';
import { City } from '../src/world/model';

/**
 * Tank (specs/ram.md v1, F-167…F-169): style draw vectors, the arc, the wake probe and the
 * scenarios of scenarios/ram on the synthetic track of specs/flow.md (shared with
 * packages/drive_core/test/ram_test.dart). RAM_RECORD=1 prints the metrics as JSON.
 */

const root = join(__dirname, '..', '..');
const rawTuning = (): Record<string, any> => parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8'));
const tuning = Tuning.fromJson(rawTuning());
const sedan = JSON.parse(readFileSync(join(root, 'content', 'cars', 'sedan_regent.json'), 'utf8')) as CarSpec;
const r = tuning.ram;
const dt = 1 / tuning.drive.stepHz;

describe('style draw (specs/ram.md, vectors/ram.json)', () => {
  const v = JSON.parse(readFileSync(join(root, 'vectors', 'ram.json'), 'utf8')) as {
    specVersion: number;
    cases: Array<{ name: string; config: { weights: [number, number, number] }; seed: number; steps: Array<{ action: { id: number; tick: number }; state: unknown }> }>;
  };
  it('spec version 1', () => expect(v.specVersion).toBe(1));
  for (const c of v.cases) {
    it(c.name, () => {
      expect(ramSeed(c.steps[0]!.action.id, c.steps[0]!.action.tick)).toBe(c.seed);
      for (const s of c.steps) expect(drawStyle(ramSeed(s.action.id, s.action.tick), c.config.weights)).toEqual(s.state);
      // The vector replayer gives the same states.
      const states = replayers['ram']!(c as never);
      c.steps.forEach((s, i) => expect(states[i]).toEqual(s.state));
    });
  }
  it('tuning weights, zero weights fail', () => {
    expect(styleWeights(r)).toEqual([50, 30, 20]);
    expect(() => drawStyle(1, [0, 0, 0])).toThrow();
  });
});

describe('arc (specs/ram.md "Podívaná", P2)', () => {
  const fly = (style: 'ball' | 'barrel' | 'flip', speed = 28): { arc: RamArc; wheels: number; maxZ: number; roofSeen: boolean } => {
    const a = new RamArc();
    a.start({ style, turns: 2, dir: 0 }, speed, r, dt);
    let wheels = -1, maxZ = 0, roofSeen = false;
    for (let i = 0; i < 10 / dt; i++) {
      a.step(dt, r);
      maxZ = Math.max(maxZ, a.z);
      if (a.upsideDown) roofSeen = true;
      if (wheels < 0 && a.onWheels) wheels = (i + 1) * dt;
    }
    return { arc: a, wheels, maxZ, roofSeen };
  };
  it('barrel rolls turns × 2π and lands on its wheels', () => {
    const f = fly('barrel');
    expect(f.arc.roll).toBe(0);
    expect(f.maxZ).toBeGreaterThan(0.5);
    expect(f.roofSeen).toBe(true);
    expect(f.wheels).toBeGreaterThan(0);
    expect(f.wheels).toBeLessThan(2);
  });
  it('flip lands on the roof, rocks back after roof_s + flip_back_s', () => {
    const a = new RamArc();
    a.start({ style: 'flip', turns: 1, dir: 1 }, 28, r, dt);
    let landedAt = -1;
    for (let i = 0; i < 6 / dt; i++) {
      a.step(dt, r);
      if (landedAt < 0 && a.landed) {
        landedAt = (i + 1) * dt;
        expect(Math.abs(a.pitch)).toBeCloseTo(Math.PI, 6);
        expect(a.upsideDown).toBe(true);
      }
    }
    const f = fly('flip');
    expect(f.wheels).toBeGreaterThan(r.roofS + r.flipBackS);
    expect(f.wheels).toBeLessThan(landedAt + r.roofS + r.flipBackS + 0.1);
    expect(f.arc.pitch).toBe(0);
  });
  it('ball barely leaves the ground; a weak hit tumbles as a ball', () => {
    const f = fly('ball');
    expect(f.maxZ).toBeLessThan(0.5);
    expect(f.roofSeen).toBe(false);
    const a = new RamArc();
    a.start({ style: 'flip', turns: 1, dir: 0 }, 0.1, r, dt);
    expect(a.style).toBe('ball');
  });
  it('tram sway decays to 0', () => {
    expect(tramSway(-1, r)).toBe(0);
    expect(Math.abs(tramSway(0.15, r))).toBeGreaterThan(0);
    expect(tramSway(r.tramSwayS, r)).toBe(0);
  });
});

// ---------- synthetic track (specs/flow.md v2 "Scénáře")

const gz = <D extends DescMessage>(schema: D, m: MessageShape<D>): Uint8Array => new Uint8Array(gzipSync(toBinary(schema, m)));

function flowGraph() {
  const n = (x: number, y: number) => create(NodeSchema, { x: x * 10, y: y * 10 });
  const e = (from: number, to: number, pts: number[]) =>
    create(EdgeSchema, { from, to, points: pts.map((v) => v * 10), class: RoadClass.PRIMARY, lanes: 2, oneway: 0, kept: true, widthM: 20 });
  return create(GraphSchema, { names: [''], nodes: [n(-200, 0), n(0, 0), n(200, 0)], edges: [e(0, 1, [-200, 0, 0, 0]), e(1, 2, [0, 0, 200, 0])] });
}

/** The flow track; with `tram` a straight two-way track along y = 12 from x −300 to 300. */
async function ramCity(tram = false): Promise<City> {
  const files: Record<string, Uint8Array> = {
    'manifest.pb': gz(ManifestSchema, create(ManifestSchema, {
      formatVersion: 1, cityId: 'test', chunkM: 256, driveSide: 'right', units: 'metric',
      start: create(SpawnSchema, { x: -1500, y: 0, headingRad: 0 }),
    })),
    'graph.pb': gz(GraphSchema, flowGraph()),
    'landmarks.pb': gz(LandmarksSchema, create(LandmarksSchema, {})),
    'spots.pb': gz(SpotsSchema, create(SpotsSchema, {})),
  };
  if (tram) {
    files['trams.pb'] = gz(TramGraphSchema, create(TramGraphSchema, {
      nodes: [create(NodeSchema, { x: -3000, y: 120 }), create(NodeSchema, { x: 3000, y: 120 })],
      edges: [create(TramEdgeSchema, { from: 0, to: 1, points: [-3000, 120, 0, 120, 3000, 120] })],
    }));
  }
  return City.load({ read: async (p) => files[p] ?? Promise.reject(new Error(p)) });
}

function box(x0: number, y0: number, x1: number, y1: number): BuildingData {
  const xy = Float32Array.from([x0, y0, x1, y0, x1, y1, x0, y1]);
  const cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
  return {
    xy, ringEnds: Int32Array.from([4]), roof: new Uint16Array(), height: 10, minHeight: 0, landmark: 0, collide: true, seed: 0,
    cx, cy, radius: Math.hypot(x1 - cx, y1 - cy), wallU: new Float32Array(4),
  };
}

const BUILDINGS = [box(-100, 40, 60, 60), box(60, 15, 80, 60)];

/** Scenario tuning: no spawned traffic (only the scenario's cars), one tram at most. */
function scenarioTuning(): Tuning {
  const raw = rawTuning();
  raw.traffic.density = 0;
  raw.trams.max_trams = 1;
  return Tuning.fromJson(raw);
}

interface Scenario {
  inputs: Array<{ t: number; throttle?: number; steer?: number; brake?: number; boost?: number }>;
  expect: Record<string, { value: number | null; tol: number }>;
}

const scenarioFile = (name: string): Scenario => JSON.parse(readFileSync(join(root, 'scenarios', 'ram', `${name}.json`), 'utf8')) as Scenario;

async function setup(tram = false): Promise<DriveWorld> {
  const tu = scenarioTuning();
  const d = new DriveWorld(await ramCity(tram), sedan, tu);
  d.addChunk({ x: 0, y: 0, buildings: BUILDINGS, ground: [], barriers: [] });
  d.addChunk({ x: -1, y: 0, buildings: [], ground: [], barriers: [] });
  d.props.clear();
  return d;
}

/** A standing car of the scenario: addCar + setPose + blocking (specs/ram.md "Scénáře"). */
function standing(d: DriveWorld, x: number, y: number, heading = 0, police = false): TrafficCar {
  const tr = d.traffic!;
  const c = (x < 0 ? tr.addCar(0, 1, x + 200, 0) : tr.addCar(1, 1, x, 0))!;
  tr.setPose(c, x, y, heading);
  c.blocking = true;
  c.police = police;
  return c;
}

function start(d: DriveWorld, x: number, y: number, deg: number, v: number): void {
  const h = (deg * Math.PI) / 180;
  d.spawn(x, y, h);
  d.car.body.setLinearVelocity({ x: v * Math.cos(h), y: v * Math.sin(h) });
}

function input(d: DriveWorld, inputs: Scenario['inputs']): void {
  let k = 0;
  while (k + 1 < inputs.length && inputs[k + 1]!.t <= d.time + 1e-9) k++;
  const inp = inputs[k]!;
  d.input.reset();
  d.input.throttle = inp.throttle ?? 0;
  d.input.steer = inp.steer ?? 0;
  d.input.brake = inp.brake ?? 0;
  d.input.boost = (inp.boost ?? 0) > 0;
}

const speed = (d: DriveWorld): number => {
  const v = d.car.body.getLinearVelocity();
  return Math.hypot(v.x, v.y);
};

const round = (v: number): number => Math.round(v * 1000) / 1000;

/** Contact tracking: the first step any listed car touches the player, and the speed before it. */
class Contact {
  at = -1;
  before = 0;
  minAfter = Infinity;
  private last = 0;
  constructor(readonly cars: TrafficCar[]) {}
  pre(d: DriveWorld): void {
    this.last = speed(d);
  }
  post(d: DriveWorld, window = 0.5): void {
    if (this.at < 0 && this.cars.some((c) => c.ram.touching || c.ram.mode === RAM_FLY)) {
      this.at = d.time;
      this.before = this.last;
    }
    if (this.at >= 0 && d.time <= this.at + window + 1e-9) this.minAfter = Math.min(this.minAfter, speed(d));
  }
}

/** Runs one scenario; returns its metrics (specs/ram.md "Scénáře"). */
async function run(name: string): Promise<Record<string, number>> {
  const sc = scenarioFile(name);
  const m: Record<string, number> = {};
  if (name === 'ram_car_20' || name === 'ram_police_20') {
    const d = await setup();
    const c = standing(d, -150, -2, 0, name === 'ram_police_20');
    const c0 = { x: c.x, y: c.y };
    start(d, -190, -2.5, 0, 20);
    const ct = new Contact([c]);
    let clear = NaN, rest = NaN;
    // 4 s, longer while the car still flies (rest_m is read when its flight ends).
    for (let i = 0; i < 10 / dt && (i < 4 / dt || Number.isNaN(rest)); i++) {
      input(d, sc.inputs);
      ct.pre(d);
      d.update(dt);
      ct.post(d);
      if (ct.at >= 0 && Number.isNaN(clear) && d.time >= ct.at + 1 - 1e-9) clear = Math.abs(c.y + 2.5) - (d.car.halfWidth + c.halfWidth);
      if (c.ram.launchTick >= 0 && Number.isNaN(rest) && c.ram.mode !== RAM_FLY) rest = Math.hypot(c.x - c.ram.launchX, c.y - c.ram.launchY);
    }
    m['keep_ratio'] = round(ct.minAfter / ct.before);
    m['clear_1s_m'] = round(clear);
    if (name === 'ram_car_20') m['rest_m'] = round(rest);
    else m['moved_m'] = round(Number.isNaN(rest) ? Math.hypot(c.x - c0.x, c.y - c0.y) : Math.hypot(c.x - c0.x, c.y - c0.y));
  } else if (name === 'ram_row_5') {
    Object.assign(m, (await row5(sc, false)).m);
  } else if (name === 'ram_tram') {
    const d = await setup(true);
    const trams = d.trams!;
    // One tram whose tail is at x = −165, heading +x, standing.
    let tr = trams.addTram(0, 1, 300)!;
    const tail = (): number => Math.min(...tr.cars.map((c) => c.x - c.halfLength));
    const head = (): number => Math.max(...tr.cars.map((c) => c.x + c.halfLength));
    const shift = -165 - tail();
    trams.reset();
    tr = trams.addTram(0, 1, 300 + shift)!;
    start(d, -175, -2, 20, 20);
    const ct = { at: -1, before: 0, minAfter: Infinity };
    let last = 0, passed = 0, off = 0;
    for (let i = 0; i < 6 / dt; i++) {
      input(d, sc.inputs);
      tr.hitTimer = Math.max(tr.hitTimer, 1);
      tr.speed = 0;
      last = speed(d);
      d.update(dt);
      if (ct.at < 0 && tr.touching) {
        ct.at = d.time;
        ct.before = last;
      }
      if (ct.at >= 0 && d.time <= ct.at + 1 + 1e-9) ct.minAfter = Math.min(ct.minAfter, speed(d));
      if (d.car.x - d.car.halfLength > head()) passed = 1;
      for (const c of tr.cars) off = Math.max(off, Math.abs(c.y - 12));
    }
    m['keep_ratio'] = round(ct.minAfter / ct.before);
    m['passed'] = passed;
    m['tram_offset_m'] = round(off);
  } else if (name === 'ram_tap_2') {
    const d = await setup();
    const c = standing(d, -150, -2);
    const c0 = { x: c.x, y: c.y };
    start(d, -165, -2.5, 0, 2);
    for (let i = 0; i < 3 / dt; i++) {
      input(d, sc.inputs);
      d.update(dt);
    }
    m['launched'] = d.ram.launches;
    m['flying_max'] = d.ram.flyingMax;
    m['pushed_m'] = round(Math.hypot(c.x - c0.x, c.y - c0.y));
  } else if (name === 'ram_10s') {
    const d = await setup();
    const cars = [standing(d, -160, -2), standing(d, -120, -2), standing(d, -80, -3), standing(d, -140, 2.5, Math.PI)];
    start(d, -200, -2.5, 0, 20);
    // Each launched car is checked 10 s after its own launch (launches spread over ~3 s).
    const tr = d.traffic!;
    const launched = new Map<TrafficCar, number>();
    const checked = new Set<TrafficCar>();
    let inBuilding = 0, stray = 0;
    for (let i = 0; i < 20 / dt; i++) {
      input(d, sc.inputs);
      d.update(dt);
      for (const c of tr.cars) {
        if (c.ram.launchTick >= 0 && !launched.has(c)) launched.set(c, d.time);
        if (c.ram.airborne && d.ram.inBuilding(c.x, c.y)) inBuilding++;
      }
      for (const [c, t0] of launched) {
        if (checked.has(c) || d.time < t0 + 10 - 1e-9) continue;
        checked.add(c);
        if (!tr.cars.includes(c)) continue;
        const back = c.ram.mode === RAM_NONE && !c.loose && Math.abs(tr.edgeDistance(c) - 2.5) < 1;
        if (!back) stray++;
      }
      if (launched.size > 0 && checked.size === launched.size && d.time > 13) break;
    }
    m['launched'] = launched.size;
    m['stray_10s'] = stray;
    m['in_building'] = inBuilding;
    void cars;
  }
  return m;
}

/** The row of five (optionally with pedestrians, ram_peds). */
async function row5(sc: Scenario, peds: boolean): Promise<{ m: Record<string, number>; d: DriveWorld }> {
  const d = await setup();
  const cars = [-160, -145, -130, -115, -100].map((x, i) => standing(d, x, i % 2 === 0 ? -2 : -3));
  start(d, -200, -2.5, 0, 20);
  const ct = new Contact(cars);
  let endRatio = NaN;
  const ped = peds ? new PedestrianWorld(d.city, d.tuning) : null;
  const pc: CarPose[] = [];
  let hits = 0, near = 0;
  // 7 s: from −200 the player needs ~6 s to reach x = −60 (the spec's 5 s is too short).
  for (let i = 0; i < 7 / dt; i++) {
    input(d, sc.inputs);
    ct.pre(d);
    d.update(dt);
    ct.post(d);
    if (Number.isNaN(endRatio) && d.car.x >= -60) endRatio = speed(d) / ct.before;
    if (ped) {
      pc.length = 0;
      pc.push(carPose(d.car));
      d.ram.pedCars(pc, d.traffic);
      ped.update(dt, pc, 40, false);
      if (ct.at >= 0 && near === 0) near = ped.peds.filter((p) => Math.hypot(p.x + 130, p.y) <= 60).length;
      for (const p of ped.peds) if (pc.some((c) => overlapsBox(p.x, p.y, ped.radius, c))) hits++;
    }
  }
  const m: Record<string, number> = {
    keep_end_ratio: round(endRatio), chain: d.ram.chains, flying_max: d.ram.flyingMax,
  };
  if (ped) {
    m['ped_hits'] = hits;
    m['ped_dodges'] = ped.stats.dodges;
    m['peds_near'] = near;
  }
  return { m, d };
}

const ACCEPT: Record<string, (m: Record<string, number>) => void> = {
  ram_car_20: (m) => {
    expect(m['keep_ratio']).toBeGreaterThanOrEqual(0.95);
    expect(m['clear_1s_m']).toBeGreaterThan(0);
    expect(m['rest_m']).toBeGreaterThanOrEqual(15);
  },
  ram_row_5: (m) => {
    expect(m['keep_end_ratio']).toBeGreaterThanOrEqual(0.85);
    expect(m['chain']).toBeGreaterThanOrEqual(2);
  },
  ram_police_20: (m) => {
    expect(m['keep_ratio']).toBeGreaterThanOrEqual(0.8);
    expect(m['moved_m']).toBeGreaterThanOrEqual(3);
    expect(m['clear_1s_m']).toBeGreaterThan(0);
  },
  ram_tram: (m) => {
    expect(m['keep_ratio']).toBeGreaterThanOrEqual(0.8);
    expect(m['passed']).toBe(1);
    expect(m['tram_offset_m']).toBeLessThan(1e-6);
  },
  ram_tap_2: (m) => {
    expect(m['launched']).toBe(0);
    expect(m['flying_max']).toBe(0);
    expect(m['pushed_m']).toBeGreaterThan(0);
  },
  ram_10s: (m) => {
    expect(m['launched']).toBeGreaterThan(0);
    expect(m['stray_10s']).toBe(0);
    expect(m['in_building']).toBe(0);
  },
};

describe('scenarios on the synthetic track (scenarios/ram)', () => {
  for (const name of Object.keys(ACCEPT)) {
    it(name, async () => {
      const m = await run(name);
      if (process.env['RAM_RECORD']) process.stderr.write(`\nRAM ${name} ${JSON.stringify(m)}\n`);
      ACCEPT[name]!(m);
      for (const [k, e] of Object.entries(scenarioFile(name).expect)) {
        if (e.value === null) continue;
        expect(m[k], k).toBeDefined();
        expect(Math.abs(m[k]! - e.value), k).toBeLessThanOrEqual(Math.abs(e.value) * e.tol + 1e-9);
      }
    }, 30000);
  }

  it('ram_peds: no pedestrian is ever inside the player or a flying car', async () => {
    const { m } = await row5(scenarioFile('ram_row_5'), true);
    if (process.env['RAM_RECORD']) process.stderr.write(`\nRAM ram_peds ${JSON.stringify(m)}\n`);
    expect(m['peds_near']).toBeGreaterThanOrEqual(8);
    expect(m['ped_hits']).toBe(0);
    expect(m['ped_dodges']).toBeGreaterThanOrEqual(1);
  }, 30000);
});

describe('wake before contact (specs/ram.md 1)', () => {
  /** Player at 20 m/s into a standing car: speed right after contact. */
  const probe = async (tank: boolean): Promise<number> => {
    const d = await setup();
    if (!tank) {
      // Without the tank and with a negative hit margin the car stays kinematic until real contact.
      (d.tuning.ram as { launchMinMps: number }).launchMinMps = 1e9;
      (d.tuning.traffic as { hitMarginM: number }).hitMarginM = -0.8;
    }
    const c = standing(d, -150, -2);
    start(d, -190, -2.5, 0, 20);
    let first = -1, after = 0;
    for (let i = 0; i < 3 / dt && first < 0; i++) {
      d.input.reset();
      d.input.boost = true;
      const before = speed(d);
      d.update(dt);
      if (c.touching || c.ram.touching || d.car.body.getLinearVelocity().x < before - 1) {
        first = i;
        after = d.car.body.getLinearVelocity().x / before;
      }
    }
    return after;
  };
  it('a kinematic car stops the player, a woken one does not', async () => {
    expect(await probe(false)).toBeLessThan(0.6);
    expect(await probe(true)).toBeGreaterThanOrEqual(0.95);
  });

  it('a car that is not ahead or too slow a closing speed stays kinematic', async () => {
    const d = await setup();
    const c = standing(d, -150, 12);
    start(d, -190, -2.5, 0, 20);
    for (let i = 0; i < 2 / dt; i++) {
      d.input.reset();
      d.input.boost = true;
      d.update(dt);
      expect(c.ram.mode).toBe(RAM_NONE);
    }
    expect(c.body.isKinematic()).toBe(true);
  });
});

describe('max_flying (specs/ram.md 2)', () => {
  it('beyond the cap a hit is pushed as today', async () => {
    const d = await setup();
    (d.tuning.ram as { maxFlying: number }).maxFlying = 1;
    const cars = [standing(d, -150, -2), standing(d, -120, -2.5)];
    start(d, -190, -2.5, 0, 20);
    for (let i = 0; i < 2.5 / dt; i++) {
      d.input.reset();
      d.input.boost = true;
      d.update(dt);
      expect(d.ram.flying).toBeLessThanOrEqual(1);
    }
    expect(d.ram.flyingMax).toBe(1);
    void cars;
  });
});

describe('ram_chase (specs/ram.md "Scénáře", police)', () => {
  it('a patrol can be flung, the crash raises the level, the stopped player is busted', async () => {
    const d = await setup();
    const p = new Police(d, d.tuning, null);
    (p as unknown as { state: { level: number } }).state = { ...(p as unknown as { state: object }).state, level: 1 } as { level: number };
    const cop = standing(d, -150, -2, 0, true);
    cop.blocking = false;
    cop.hitTimer = 100; // stands (until the tank takes it over)
    start(d, -190, -2.5, 0, 20);
    const levels: number[] = [];
    let fined = 0;
    p.onWantedChanged((w) => levels.push(w.level));
    p.onFined(() => fined++);
    let launchedPolice = 0;
    for (let i = 0; i < 3 / dt; i++) {
      d.input.reset();
      d.input.boost = true;
      d.update(dt);
      p.update(dt);
      if (cop.ram.launchTick >= 0) launchedPolice = 1;
    }
    const wantedUp = levels.some((l) => l >= 2) ? 1 : 0;
    for (let i = 0; i < 25 / dt && fined === 0; i++) {
      d.input.reset();
      d.input.handbrake = true;
      d.update(dt);
      p.update(dt);
    }
    const m = { launched_police: launchedPolice, wanted_up: wantedUp, caught: fined > 0 ? 1 : 0 };
    if (process.env['RAM_RECORD']) process.stderr.write(`\nRAM ram_chase ${JSON.stringify(m)}\n`);
    expect(m.launched_police).toBe(1);
    expect(m.wanted_up).toBe(1);
    expect(m.caught).toBe(1);
  }, 60000);
});

describe('pedestrian list (specs/pedestrians.md v3)', () => {
  it('flying cars are in the dodge list, others are not', async () => {
    const d = await setup();
    standing(d, -150, -2);
    start(d, -190, -2.5, 0, 20);
    let most = 0;
    for (let i = 0; i < 2 / dt; i++) {
      d.input.reset();
      d.input.boost = true;
      d.update(dt);
      const out: CarPose[] = [];
      d.ram.pedCars(out, d.traffic);
      most = Math.max(most, out.length);
    }
    expect(most).toBe(1);
  });
});

const nycPack = join(root, 'build', 'packs', 'nyc');

describe.skipIf(!existsSync(nycPack))('bench scene Tank (specs/bench.md v4), simulation only', () => {
  it('the block of max_flying + 3 cars is plowed: max_flying cars fly at once, the player gets through', async () => {
    const source = { read: async (p: string) => new Uint8Array(readFileSync(join(nycPack, p))) };
    const city = await City.load(source);
    const route = resolveRoute(city.graph, JSON.parse(readFileSync(join(root, 'content', 'bench', 'nyc.json'), 'utf8')) as BenchRoute);
    const d = new DriveWorld(city, sedan, tuning);
    const a = route.at(0), cm = city.chunkM;
    for (const c of city.manifest.chunks) {
      if (Math.abs((c.x + 0.5) * cm - a.x) > 2 * cm || Math.abs((c.y + 0.5) * cm - a.y) > 2 * cm) continue;
      d.addChunk(await prepareChunk(await source.read(chunkPath(c.x, c.y)), { chunkM: cm, version: city.manifest.natureVersion }));
    }
    const b = new RamBench(route, tuning);
    b.start(d);
    d.beforeStep = (step) => b.step(d, d.input, step);
    let most = 0;
    for (let i = 0; i < 20 / dt && !b.finished; i++) {
      d.update(dt);
      most = Math.max(most, d.ram.flying);
    }
    if (process.env['RAM_RECORD']) process.stderr.write(`\nRAM bench ${JSON.stringify({ placed: b.placed, flying_max: most, launches: d.ram.launches, chains: d.ram.chains })}\n`);
    expect(b.placed).toBe(r.maxFlying + 3);
    expect(b.finished).toBe(true);
    expect(most).toBeLessThanOrEqual(r.maxFlying);
    expect(most).toBeGreaterThanOrEqual(r.maxFlying - 4);
  }, 60000);
});

describe('thump (specs/audio.md "Rána")', () => {
  it('a thump sounds on the tyre branch, never clips, is silent with tyres at 0', () => {
    const prof = engineProfile(tuning, 'sedan_regent', 'sedan');
    const run = (tyres: number): number => {
      const s = new EngineSynth(48000, prof, { master: tuning.engineAudio.master, smoothS: tuning.engineAudio.smoothS });
      s.setVolumes(0, tyres);
      const warm = new Float32Array(48000);
      s.render(warm, warm.length);
      s.thump(1);
      const out = new Float32Array(48000 / 4);
      s.render(out, out.length);
      let peak = 0;
      for (const v of out) peak = Math.max(peak, Math.abs(v));
      return peak;
    };
    const loud = run(1);
    expect(loud).toBeGreaterThan(0.05);
    expect(loud).toBeLessThanOrEqual(1);
    expect(run(0)).toBe(0);
  });
});
