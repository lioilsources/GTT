import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { World } from 'planck';
import { parse } from 'yaml';
import { describe, expect, it } from 'vitest';

import { Car } from '../src/drive/car';
import { ControlInput } from '../src/drive/controls';
import { UturnRules } from '../src/drive/uturn';
import type { CarSpec } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';

// Donut (specs/drive.md v5 step 3c, gate v5); same cases as packages/drive_core/test/donut_test.dart.
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const spec = (id: string): CarSpec => JSON.parse(readFileSync(join(root, 'content', 'cars', `${id}.json`), 'utf8')) as CarSpec;
const t = tuning.drive, dt = 1 / t.stepHz;

function rolling(id: string, v: number): { w: World; c: Car; inp: ControlInput } {
  const w = new World({ x: 0, y: 0 });
  const c = new Car(w, spec(id), t, 0, 0, 0, tuning.carScale);
  c.body.setLinearVelocity({ x: v, y: 0 });
  return { w, c, inp: new ControlInput() };
}
const step = (w: World, c: Car, inp: ControlInput): void => {
  c.drive(inp, dt, tuning.speedMps.cruise, tuning.speedMps.topDefault);
  w.step(dt, t.velocityIterations, t.positionIterations);
};
const forward = (c: Car): number => {
  const v = c.body.getLinearVelocity();
  return v.x * Math.cos(c.heading) + v.y * Math.sin(c.heading);
};

describe('donut (specs/drive.md v5 step 3c)', () => {
  it('gate spec version 7', () => expect(new UturnRules().specVersion).toBe(7));

  for (const steer of [1, -1]) {
    it(`from a standstill, handbrake + full ${steer > 0 ? 'right' : 'left'} lock spins on the spot round the front`, () => {
      const { w, c, inp } = rolling('m0_coupe', 0);
      inp.handbrake = true;
      inp.steer = steer;
      let maxRear = 0, maxFront = 0, maxR = 0, toast = false;
      const lapS = (2 * Math.PI) / t.donut.yawRadS;
      for (let i = 0; i < Math.ceil((2.2 * lapS) / dt); i++) {
        step(w, c, inp);
        expect(c.uturn.phase).toBe('donut');
        maxRear = Math.max(maxRear, c.rearSlip);
        maxFront = Math.max(maxFront, c.frontSlip);
        maxR = Math.max(maxR, Math.hypot(c.x, c.y));
        if (c.uturn.last === 'lap' && c.uturn.lap === 1) toast = true;
      }
      expect(c.uturn.donuts).toBe(1);
      expect(c.uturn.laps).toBe(2);
      expect(toast).toBe(true);
      // Right lock spins clockwise (negative angular velocity), like the handbrake.
      expect(Math.sign(c.body.getAngularVelocity())).toBe(-steer);
      // On the spot: the centre stays within about a car length; the tail draws the big arc.
      expect(maxR).toBeLessThan(2 * c.halfLength + 2);
      expect(maxRear).toBeGreaterThan(maxFront * 1.5);
      // Let go of the handbrake: grips and drives where it points.
      inp.handbrake = false;
      step(w, c, inp);
      expect(c.uturn.last).toBe('donutEnd');
      expect(c.uturn.phase).toBe('drive');
      expect(Math.abs(c.body.getAngularVelocity())).toBeLessThan(0.5);
      expect(forward(c)).toBeGreaterThan(t.donut.exitMps * 0.8);
      inp.reset();
      for (let i = 0; i < t.stepHz; i++) step(w, c, inp);
      expect(forward(c)).toBeGreaterThan(t.donut.exitMps);
    });
  }

  it('boost spins faster; a steer flip turns the donut the other way', () => {
    const rot = (boost: boolean): number => {
      const { w, c, inp } = rolling('m0_coupe', 2);
      inp.handbrake = true;
      inp.steer = 1;
      inp.boost = boost;
      let a = 0, prev = c.heading;
      for (let i = 0; i < 3 * t.stepHz; i++) {
        step(w, c, inp);
        a += Math.abs(Math.atan2(Math.sin(c.heading - prev), Math.cos(c.heading - prev)));
        prev = c.heading;
      }
      return a;
    };
    expect(rot(true)).toBeGreaterThan(rot(false) * 1.2);
    const { w, c, inp } = rolling('m0_coupe', 0);
    inp.handbrake = true;
    inp.steer = 1;
    for (let i = 0; i < t.stepHz; i++) step(w, c, inp);
    expect(c.body.getAngularVelocity()).toBeLessThan(0);
    inp.steer = -1;
    for (let i = 0; i < t.stepHz; i++) step(w, c, inp);
    expect(c.uturn.phase).toBe('donut');
    expect(c.body.getAngularVelocity()).toBeGreaterThan(0);
  });

  it('too fast for a donut: over donut.max_mps the handbrake + lock is no donut', () => {
    const { w, c, inp } = rolling('m0_coupe', t.donut.maxMps + 1);
    inp.handbrake = true;
    inp.steer = 1;
    step(w, c, inp);
    expect(c.uturn.phase).not.toBe('donut');
  });

  it('half lock is a plain handbrake turn; micro vehicles never donut', () => {
    const a = rolling('m0_coupe', 0);
    a.inp.handbrake = true;
    a.inp.steer = t.donut.minSteer - 0.1;
    for (let i = 0; i < 30; i++) step(a.w, a.c, a.inp);
    expect(a.c.uturn.donuts).toBe(0);
    const b = rolling('kolo', 0);
    b.inp.handbrake = true;
    b.inp.steer = 1;
    for (let i = 0; i < 30; i++) step(b.w, b.c, b.inp);
    expect(b.c.uturn.donuts).toBe(0);
  });
});
