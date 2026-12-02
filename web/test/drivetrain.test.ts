import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { World } from 'planck';
import { parse } from 'yaml';
import { describe, expect, it } from 'vitest';

import { Car } from '../src/drive/car';
import { ControlInput } from '../src/drive/controls';
import { axleGrips, drivetrainOf } from '../src/drive/drivetrain';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';

// Drivetrain (specs/drive.md v6 "Pohon"); same cases as packages/drive_core/test/drivetrain_test.dart.
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const spec = (id: string): CarSpec => JSON.parse(readFileSync(join(root, 'content', 'cars', `${id}.json`), 'utf8')) as CarSpec;
const ids = readdirSync(join(root, 'content', 'cars')).filter((f) => f.endsWith('.json')).map((f) => f.slice(0, -5)).sort();
const t = tuning.drive, dt = 1 / t.stepHz;

/** m0_coupe with the drivetrain swapped: the same car, only the drive differs. */
const coupe = (d: CarSpec['drivetrain']): CarSpec => ({ ...spec('m0_coupe'), drivetrain: d });

type Phase = { s: number; steer?: number; boost?: boolean; hb?: boolean; brake?: number };
interface Run { maxSlip: number; driftS: number; spinS: number; turnDeg: number; laps: number; turns: number; turnS: number; phase: string }

/** Drives [phases] from [v0] m/s on open ground; slip = |β| of the centre's velocity (rad). */
function run(s: CarSpec, v0: number, phases: Phase[]): Run {
  const w = new World({ x: 0, y: 0 });
  const c = new Car(w, s, t, 0, 0, 0, tuning.carScale);
  c.body.setLinearVelocity({ x: v0, y: 0 });
  const inp = new ControlInput();
  const r: Run = { maxSlip: 0, driftS: 0, spinS: 0, turnDeg: 0, laps: 0, turns: 0, turnS: 0, phase: '' };
  let prev = 0, time = 0, start = -1;
  for (const p of phases) {
    for (let i = 0; i < Math.round(p.s / dt); i++) {
      inp.steer = p.steer ?? 0;
      inp.boost = !!p.boost;
      inp.handbrake = !!p.hb;
      inp.brake = p.brake ?? 0;
      c.drive(inp, dt, tuning.speedMps.cruise, tuning.speedMps.topDefault);
      w.step(dt, t.velocityIterations, t.positionIterations);
      time += dt;
      const v = c.body.getLinearVelocity(), h = c.heading;
      const sp = Math.hypot(v.x, v.y);
      const f = v.x * Math.cos(h) + v.y * Math.sin(h), l = -v.x * Math.sin(h) + v.y * Math.cos(h);
      const b = sp > 3 ? Math.abs(Math.atan2(l, Math.abs(f))) : 0;
      r.maxSlip = Math.max(r.maxSlip, b);
      if (b > 0.25 && sp > 4) r.driftS += dt;
      if (b > 1.2 && c.uturn.phase === 'drive') r.spinS += dt;
      r.turnDeg += (Math.abs(Math.atan2(Math.sin(h - prev), Math.cos(h - prev))) * 180) / Math.PI;
      prev = h;
      if (c.uturn.last === 'start') start = time;
      if (c.uturn.last === 'turn') { r.turns++; r.turnS = time - start; }
      if (c.uturn.last === 'lap') r.laps++;
    }
  }
  r.phase = c.uturn.phase;
  return r;
}

const powerCorner: Phase[] = [{ s: 2.5, steer: 0.6, boost: true }, { s: 1.5 }];
const cityCorner: Phase[] = [{ s: 2.5, steer: 1 }, { s: 1.5 }];
const cityBrake: Phase[] = [{ s: 0.8, steer: 0.8 }, { s: 0.6, steer: 0.8, brake: 1 }, { s: 1.5 }];
const hbBoost: Phase[] = [{ s: 0.4, steer: 0.45, hb: true }, { s: 2.5, steer: 0.45, boost: true }];
const uturn: Phase[] = [{ s: 1.6, steer: 1, hb: true }, { s: 1 }];
const donut: Phase[] = [{ s: 3, steer: 1, hb: true }];
const donutHold: Phase[] = [{ s: 1.5, steer: 1, hb: true }, { s: 1.5, steer: 1, boost: true }];

describe('drivetrain (specs/drive.md v6 "Pohon")', () => {
  it('every car but the micro vehicles has a drivetrain', () => {
    for (const id of ids) {
      const s = spec(id);
      expect(s.drivetrain === undefined, id).toBe(s.class === 'micro');
    }
    expect(drivetrainOf(t, undefined)).toBeNull();
  });

  it('friction circle: full throttle takes lateral grip from the driven axle, braking moves load forward', () => {
    const out = { front: 0, rear: 0 }, p = 10;
    axleGrips(t, t.drivetrain.rwd, p, p, true, 20, 20, out);
    expect(out.rear).toBeLessThan(out.front);
    expect(out.rear).toBeGreaterThanOrEqual(20 * t.drivetrain.minLateral);
    axleGrips(t, t.drivetrain.fwd, p, p, true, 20, 20, out);
    expect(out.front).toBeLessThan(out.rear);
    axleGrips(t, t.drivetrain.awd, p, p, true, 20, 20, out);
    expect(Math.abs(out.front - out.rear)).toBeLessThan(4);
    // Auto-throttle uses only cruise_use of the circle: almost the v5 grip.
    axleGrips(t, t.drivetrain.rwd, p, p, false, 20, 20, out);
    expect(out.rear).toBeGreaterThan(18);
    axleGrips(t, t.drivetrain.rwd, -15, p, true, 20, 20, out);
    expect(out.front).toBeGreaterThan(20);
    expect(out.rear).toBeLessThan(20);
  });

  it('city tempo without throttle: no car spins, slip stays small in a full-lock corner and when braking in it', () => {
    for (const id of ids) {
      const a = run(spec(id), 14, cityCorner), b = run(spec(id), 14, cityBrake);
      expect(a.maxSlip, id).toBeLessThan(0.45);
      expect(b.maxSlip, id).toBeLessThan(0.65);
      expect(a.spinS + b.spinS, id).toBe(0);
    }
  });

  it('RWD power oversteer: throttle in a corner holds a drift without spinning; FWD runs wide, AWD stays neutral', () => {
    const r = run(coupe('rwd'), 14, powerCorner), f = run(coupe('fwd'), 14, powerCorner), a = run(coupe('awd'), 14, powerCorner);
    expect(r.maxSlip).toBeGreaterThan(0.45);
    expect(r.driftS).toBeGreaterThan(1);
    expect(r.spinS).toBe(0);
    expect(f.maxSlip).toBeLessThan(0.25);
    expect(a.maxSlip).toBeLessThan(0.25);
    // FWD turns least under throttle (understeer), the tail-happy RWD most.
    expect(f.turnDeg).toBeLessThan(a.turnDeg);
    expect(a.turnDeg).toBeLessThan(r.turnDeg);
  });

  it('handbrake then throttle: RWD keeps sliding, FWD and AWD straighten up', () => {
    const r = run(coupe('rwd'), 20, hbBoost), f = run(coupe('fwd'), 20, hbBoost), a = run(coupe('awd'), 20, hbBoost);
    expect(r.driftS).toBeGreaterThan(0.8);
    expect(r.spinS).toBe(0);
    expect(f.driftS).toBe(0);
    expect(a.driftS).toBe(0);
  });

  it('U-turn works for all three, RWD quickest, FWD slowest', () => {
    const r = run(coupe('rwd'), 14, uturn), f = run(coupe('fwd'), 14, uturn), a = run(coupe('awd'), 14, uturn);
    for (const x of [r, f, a]) expect(x.turns).toBe(1);
    expect(r.turnS).toBeLessThan(a.turnS);
    expect(a.turnS).toBeLessThan(f.turnS);
  });

  it('donut: RWD spins fastest and holds it on the throttle without the handbrake; FWD only with the handbrake', () => {
    const r = run(coupe('rwd'), 0, donut), f = run(coupe('fwd'), 0, donut), a = run(coupe('awd'), 0, donut);
    expect(r.turnDeg).toBeGreaterThan(a.turnDeg);
    expect(a.turnDeg).toBeGreaterThan(f.turnDeg);
    expect(f.laps).toBeGreaterThanOrEqual(1);
    expect(run(coupe('rwd'), 0, donutHold).phase).toBe('donut');
    expect(run(coupe('fwd'), 0, donutHold).phase).toBe('drive');
    expect(run(coupe('awd'), 0, donutHold).phase).toBe('drive');
  });
});
