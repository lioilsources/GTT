import { describe, expect, it } from 'vitest';
import { Matrix } from '@babylonjs/core/Maths/math.vector';

import { RamArc } from '../src/drive/ramState';
import { faceLight, QUAD_STRIDE, QuadBuffer, shapeWorld, type CarMesh, type ShapeCar } from '../src/render/carShapes';

/** Roof (near) over a floor (far), 2 m tall, in the file format. */
const MESH: CarMesh = {
  far: 1, h: 2000,
  q: [
    -1000, -1000, 0, 1000, -1000, 0, 1000, 1000, 0, -1000, 1000, 0, 0, 0, -100, 1,
    -1000, -1000, 2000, 1000, -1000, 2000, 1000, 1000, 2000, -1000, 1000, 2000, 0, 0, 100, 0,
  ],
};
const car = (o: Partial<ShapeCar> = {}): ShapeCar => ({
  mesh: MESH, hl: 5, hw: 2, paint: [1, 0.5, 0.25, 1], detail: true, braking: false, night: false, lamp: -1, alpha: 1, ...o,
});
const place = (heading: number, arc: RamArc | null): Matrix => {
  const m = Matrix.Identity();
  shapeWorld(m, Matrix.Identity(), 100, 7, 50, heading, arc, 5, 2, 2);
  return m;
};

describe('3D car shapes (specs/cars3d.md)', () => {
  it('puts the corners on the collision box turned by the heading, the height up', () => {
    const b = new QuadBuffer(['paint', 'tail']);
    b.add(car(), place(Math.PI / 2, null).m, 1, 0);
    expect(b.quads).toBe(2);
    // Roof corner front left (x 5, y 2) of a car heading north: east −2, north +5.
    const i = 12 + 6;
    expect([...b.pos.slice(i, i + 3)].map((v) => Math.round(v * 100) / 100)).toEqual([98, 9, 55]);
    // The roof in the paint, lit from above.
    expect(b.col[16]).toBeCloseTo(1.08);
    expect(b.col[17]).toBeCloseTo(0.54);
  });

  it('draws only the far quads beyond the detail distance and grows past its first buffer', () => {
    const b = new QuadBuffer(['paint', 'tail']);
    const m = place(0, null).m;
    for (let k = 0; k < 2000; k++) b.add(car({ detail: false }), m, 1, 0);
    expect(b.quads).toBe(2000);
    expect(b.pos[12 * 1999]).toBeCloseTo(95);
    expect(MESH.q.length / QUAD_STRIDE).toBe(2);
  });

  it('brakes and night light the tail', () => {
    const red = (o: Partial<ShapeCar>): number => {
      const b = new QuadBuffer(['paint', 'tail']);
      b.add(car(o), place(0, null).m, 1, 0);
      return b.col[0]!;
    };
    expect(red({ braking: true })).toBeGreaterThan(red({}));
    expect(red({ night: true })).toBe(red({ braking: true }));
  });

  it('a car thrown by the tank never sinks into the ground and turns upside down', () => {
    for (const [roll, pitch] of [[Math.PI, 0], [0, Math.PI], [1.2, 0.4], [-2.5, 0.9]] as const) {
      const a = new RamArc();
      a.roll = roll;
      a.pitch = pitch;
      const b = new QuadBuffer(['paint', 'tail']);
      b.add(car(), place(0.6, a).m, 1, 0);
      const ys = Array.from({ length: 8 }, (_, k) => b.pos[3 * k + 1]!);
      expect(Math.min(...ys)).toBeGreaterThan(7 - 1e-3);
      if (Math.cos(roll) * Math.cos(pitch) < -0.99) expect(b.pos[1]).toBeGreaterThan(b.pos[13]!);
    }
  });

  it('lights walls by the sun and tops evenly', () => {
    expect(faceLight(1, 0, 0, 1, 0)).toBeCloseTo(1);
    expect(faceLight(-1, 0, 0, 1, 0)).toBeCloseTo(0.48);
    expect(faceLight(0, 0, 1, 1, 0)).toBeCloseTo(1.08);
  });
});
