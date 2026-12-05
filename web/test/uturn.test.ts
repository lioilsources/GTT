import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { Box, World } from 'planck';
import { parse } from 'yaml';
import { describe, expect, it } from 'vitest';

import { Car } from '../src/drive/car';
import { ControlInput } from '../src/drive/controls';
import { UturnRules, uturnConfig } from '../src/drive/uturn';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const spec = (id: string): CarSpec => JSON.parse(readFileSync(join(root, 'content', 'cars', `${id}.json`), 'utf8')) as CarSpec;
const t = tuning.drive, dt = 1 / t.stepHz;

/** A car on an empty world rolling east at [v] m/s. */
function rolling(id: string, v: number, world = new World({ x: 0, y: 0 })): { w: World; c: Car; inp: ControlInput } {
  const c = new Car(world, spec(id), t, 0, 0, 0, tuning.carScale);
  c.body.setLinearVelocity({ x: v, y: 0 });
  return { w: world, c, inp: new ControlInput() };
}
const step = (w: World, c: Car, inp: ControlInput): void => {
  c.drive(inp, dt, tuning.speedMps.cruise, tuning.speedMps.topDefault);
  w.step(dt, t.velocityIterations, t.positionIterations);
};
const forward = (c: Car): number => {
  const v = c.body.getLinearVelocity();
  return v.x * Math.cos(c.heading) + v.y * Math.sin(c.heading);
};

describe('quick 180 (specs/drive.md v4 step 3b)', () => {
  it('config from tuning: seconds become fixed steps', () => {
    const c = uturnConfig(t);
    expect(c.minSpeedCms).toBe(Math.round(t.uturn.minMps * 100));
    expect(c.windowSteps).toBe(Math.round(t.uturn.windowS * t.stepHz));
    expect(c.maxSteps).toBe(Math.round(t.uturn.maxS * t.stepHz));
    expect(new UturnRules().specVersion).toBe(7);
  });

  for (const steer of [1, -1]) {
    it(`handbrake + full steer ${steer > 0 ? 'right' : 'left'} at 20 m/s: half a turn, then on the other way`, () => {
      const { w, c, inp } = rolling('m0_coupe', 20);
      let turnAt = -1, starts = 0;
      for (let i = 0; i < 3 * t.stepHz && turnAt < 0; i++) {
        inp.handbrake = true;
        inp.steer = steer;
        step(w, c, inp);
        if (c.uturn.last === 'start') starts++;
        if (c.uturn.last === 'turn') turnAt = i;
      }
      expect(starts).toBe(1);
      // Rotation takes time_s (v6: × the drivetrain's uturn_time), the gate reports it one step later.
      const time = t.uturn.timeS * (c.drivetrain?.uturnTime ?? 1);
      expect(turnAt * dt).toBeGreaterThan(time - 0.05);
      expect(turnAt * dt).toBeLessThan(time + 0.1);
      // Facing west, spun the way the steer asks (right = clockwise = negative angle).
      expect(Math.cos(c.heading)).toBeLessThan(-0.99);
      expect(Math.sign(c.heading)).toBe(-steer);
      // Nose first with keep × entry speed, then the auto-throttle carries on.
      expect(forward(c)).toBeGreaterThan(t.uturn.keep * 20 * 0.95);
      expect(c.body.getLinearVelocity().x).toBeLessThan(0);
      inp.reset();
      for (let i = 0; i < 2 * t.stepHz; i++) step(w, c, inp);
      expect(forward(c)).toBeGreaterThan(t.uturn.keep * 20);
      expect(Math.cos(c.heading)).toBeLessThan(-0.95);
      expect(c.uturn.turns).toBe(1);
    });
  }

  it('under uturn.min_mps: a plain handbrake drift, no turn (later, slow enough, a donut)', () => {
    const { w, c, inp } = rolling('m0_coupe', t.uturn.minMps - 1.5);
    for (let i = 0; i < 2 * t.stepHz; i++) {
      inp.handbrake = true;
      inp.steer = 1;
      step(w, c, inp);
      expect(c.uturn.phase).not.toBe('spin');
    }
  });

  it('v4: city cruise without boost is enough when min_mps is under it', () => {
    const { w, c, inp } = rolling('m0_coupe', Math.max(tuning.speedMps.cruise, t.uturn.minMps + 0.5));
    inp.steer = 1;
    step(w, c, inp);
    inp.handbrake = true;
    step(w, c, inp);
    expect(c.uturn.phase).toBe('spin');
  });

  it('v4: handbrake first, the steer inside the window starts; after it, a plain drift', () => {
    const win = Math.round(t.uturn.windowS * t.stepHz);
    for (const late of [win - 1, win + 2]) {
      const { w, c, inp } = rolling('m0_coupe', 22);
      inp.handbrake = true;
      for (let i = 0; i < late; i++) step(w, c, inp);
      inp.steer = -1;
      step(w, c, inp);
      expect(c.uturn.phase).toBe(late <= win ? 'spin' : 'drive');
    }
  });

  it('v4: the car turns round a pivot at the front – halfway the tail leads in the direction of travel', () => {
    const { w, c, inp } = rolling('m0_coupe', 20);
    inp.handbrake = true;
    inp.steer = 1;
    const nose = (): { x: number; y: number } => ({ x: c.x + Math.cos(c.heading) * c.halfLength, y: c.y + Math.sin(c.heading) * c.halfLength });
    const tail = (): { x: number; y: number } => ({ x: c.x - Math.cos(c.heading) * c.halfLength, y: c.y - Math.sin(c.heading) * c.halfLength });
    const n0 = nose();
    let maxRear = 0, maxFront = 0, ahead = false, frontOff = 0;
    for (let i = 0; i < 3 * t.stepHz && c.uturn.last !== 'turn'; i++) {
      step(w, c, inp);
      if (c.uturn.phase !== 'spin') continue;
      maxRear = Math.max(maxRear, c.rearSlip);
      maxFront = Math.max(maxFront, c.frontSlip);
      // The front stays near the old axis (y = 0); the tail swings out sideways.
      const pv = c.halfLength * t.uturn.pivot;
      frontOff = Math.max(frontOff, Math.abs(c.y + Math.sin(c.heading) * pv - n0.y));
      // Past a quarter turn the tail is further along the travel direction (east) than the nose.
      if (Math.cos(c.heading) < -0.2 && tail().x > nose().x) ahead = true;
    }
    expect(c.uturn.turns).toBe(1);
    expect(ahead).toBe(true);
    expect(frontOff).toBeLessThan(0.6);
    expect(maxRear).toBeGreaterThan(maxFront * 1.5);
  });

  it('micro vehicles never spin', () => {
    const { w, c, inp } = rolling('kolo', 20);
    for (let i = 0; i < t.stepHz; i++) {
      inp.handbrake = true;
      inp.steer = 1;
      step(w, c, inp);
      expect(c.uturn.phase).toBe('drive');
    }
  });

  it('a wall in the slide calls the spin off', () => {
    const world = new World({ x: 0, y: 0 });
    const wall = world.createBody({ type: 'static', position: { x: 10, y: 0 } });
    wall.createFixture({ shape: new Box(1, 20), filterCategoryBits: 1, filterMaskBits: 0xffff });
    const { w, c, inp } = rolling('m0_coupe', 20, world);
    let aborted = false;
    for (let i = 0; i < 2 * t.stepHz && !aborted; i++) {
      inp.handbrake = true;
      inp.steer = 1;
      step(w, c, inp);
      aborted = c.uturn.last === 'abort';
    }
    expect(aborted).toBe(true);
    expect(c.uturn.turns).toBe(0);
  });
});
