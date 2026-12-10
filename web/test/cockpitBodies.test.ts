import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { parse } from 'yaml';
import { describe, expect, it } from 'vitest';
import { Matrix, Vector3 } from '@babylonjs/core/Maths/math.vector';

import { Tuning } from '../src/gen/tuning';
import { CHASE_BODY_M, cockpitFov, cockpitPose, cockpitShift } from '../src/render/chase';
import {
  bodyColours, collectBodyBoxes, writeBoxMatrix, type BodyBox, type BodySources, type ParkedBody, type TrafficBody, type TramBody,
} from '../src/render/cockpitBodies';
import { baseHeight, Z } from '../src/render/geometry';
import { Prng } from '../src/rules/prng';

const tuning = Tuning.fromJson(parse(readFileSync(join(__dirname, '..', '..', 'content', 'tuning.yaml'), 'utf8')));
const cp = tuning.camera.cockpit;
const lift = tuning.layers.deckLiftM;
const heightOf = (x: number, y: number, layer: number, z: number | null): number => baseHeight(null, x, y, layer, lift, z);

/** Screens of plan 09 G1 (iPhone portrait and landscape) and a desktop window. */
const SCREENS: Array<[number, number]> = [[393, 852], [852, 393], [375, 667], [667, 375], [1920, 1080]];

interface Body { kind: 'traffic' | 'police' | 'tram' | 'parked'; x: number; y: number; heading: number; hl: number; hw: number; layer: number }

/** Bodies scattered round a player at the origin heading east (+x), some in a tunnel. */
function scene(seed: number): { src: BodySources; bodies: Body[] } {
  const rng = new Prng(seed);
  const r = (a: number, b: number): number => a + ((b - a) * rng.nextInt(10000)) / 10000;
  const traffic: TrafficBody[] = [], trams: TramBody[] = [], parked: ParkedBody[] = [], bodies: Body[] = [];
  const thl = (tuning.traffic.carLengthM * tuning.carScale) / 2, thw = (tuning.traffic.carWidthM * tuning.carScale) / 2;
  for (let i = 0; i < 400; i++) {
    // Mostly ahead, out to past near_world_m, many right at the bumper and beside the cabin.
    const x = i < 150 ? r(2, 30) : r(-20, cp.nearWorldM + 20), y = i < 150 ? r(-15, 15) : r(-120, 120);
    const heading = r(-Math.PI, Math.PI), layer = i % 9 === 0 ? -1 : i % 11 === 0 ? 1 : 0;
    const k = i % 4;
    if (k === 0 || k === 1) {
      const police = k === 1;
      traffic.push({ x, y, heading, layer, z: 0, halfLength: thl, halfWidth: thw, colour: i, police });
      bodies.push({ kind: police ? 'police' : 'traffic', x, y, heading, hl: thl, hw: thw, layer });
    } else if (k === 2) {
      const hl = tuning.trams.carLengthM / 2, hw = tuning.trams.carWidthM / 2;
      trams.push({ x, y, heading, layer, halfLength: hl, halfWidth: hw });
      bodies.push({ kind: 'tram', x, y, heading, hl, hw, layer });
    } else {
      const hl = r(3, 7), hw = r(1.5, 3);
      parked.push({ carId: 'none', x, y, heading, hl, hw });
      bodies.push({ kind: 'parked', x, y, heading, hl, hw, layer: 0 });
    }
  }
  return { src: { traffic, trams, parked, specs: null }, bodies };
}

function corners(b: { x: number; y: number; heading: number; hl: number; hw: number }): Array<[number, number]> {
  const c = Math.cos(b.heading), s = Math.sin(b.heading);
  return [[1, 1], [1, -1], [-1, -1], [-1, 1]].map(([a, d]) => [b.x + c * b.hl * a! - s * b.hw * d!, b.y + s * b.hl * a! + c * b.hw * d!]);
}

/** Points of the footprint outline (corners and edge samples). */
function outline(b: Body): Array<[number, number]> {
  const k = corners(b), out: Array<[number, number]> = [];
  for (let i = 0; i < 4; i++) {
    const [ax, ay] = k[i]!, [bx, by] = k[(i + 1) % 4]!;
    for (let j = 0; j < 16; j++) out.push([ax + ((bx - ax) * j) / 16, ay + ((by - ay) * j) / 16]);
  }
  return out;
}

/**
 * Cockpit camera of W (worldView.updateChase): eye from cockpitPose, horizontal fov, level view,
 * clip y shifted by cockpitShift. Returns NDC of a world point (x east, y north, z up) or null
 * behind the near plane.
 */
function camera(w: number, h: number, lower: number, zCar: number) {
  const eye = cockpitPose(0, 0, zCar, 0, cp).eye;
  const tanX = Math.tan(cockpitFov(cp, w, h) / 2), tanY = (tanX * h) / w, shift = cockpitShift(cp, lower);
  return {
    eye, tanY,
    ndc(x: number, y: number, z: number): [number, number] | null {
      const f = x - eye.x, right = -(y - eye.y), up = z - eye.z;
      if (f < cp.nearM) return null;
      return [right / f / tanX, up / f / tanY + shift];
    },
  };
}

describe('cockpit draws every collision body in view (plan 09 D4)', () => {
  it('every body ahead within near_world_m that the cockpit frames is a drawn box at least a pixel tall', () => {
    let checked = 0;
    for (const seed of [1, 2, 3]) {
      const { src, bodies } = scene(seed);
      for (const playerLayer of [0, -1]) {
        const out: BodyBox[] = [];
        const n = collectBodyBoxes(src, playerLayer, 0, 0, cp.nearWorldM + cp.forwardM, heightOf, bodyColours(false), out);
        const drawn = out.slice(0, n);
        const zCar = heightOf(0, 0, playerLayer, null);
        for (const [w, h] of SCREENS) {
          for (const lower of [0, tuning.gamepad.look.horizonShift, -tuning.gamepad.look.horizonShift]) {
            const cam = camera(w, h, lower, zCar);
            for (const b of bodies) {
              // Drawn bodies are the ones that collide: the same layer as the player (tunnel or not).
              if (b.kind === 'parked' ? playerLayer !== 0 : b.layer !== playerLayer) continue;
              // In front of the eye within near_world_m and horizontally in the frame.
              const pts = outline(b).filter(([x, y]) => {
                const d = Math.hypot(x - cam.eye.x, y - cam.eye.y);
                const p = cam.ndc(x, y, cam.eye.z);
                return d <= cp.nearWorldM && p !== null && Math.abs(p[0]) <= 1;
              });
              if (pts.length === 0) continue;
              checked++;
              const box = drawn.find((d) => d.x === b.x && d.y === b.y && d.heading === b.heading && d.hl === b.hl && d.hw === b.hw);
              expect(box, `${b.kind} at ${b.x.toFixed(1)}, ${b.y.toFixed(1)} is drawn`).toBeDefined();
              // The box's vertical edge at the nearest framed point covers at least a pixel on screen.
              let best = 0;
              for (const [x, y] of pts) {
                const lo = cam.ndc(x, y, box!.base)!, hi = cam.ndc(x, y, box!.base + CHASE_BODY_M)!;
                const a = Math.max(-1, Math.min(lo[1], hi[1])), c = Math.min(1, Math.max(lo[1], hi[1]));
                best = Math.max(best, ((c - a) / 2) * h);
              }
              expect(best, `${b.kind} at ${b.x.toFixed(1)}, ${b.y.toFixed(1)} on ${w}×${h}`).toBeGreaterThanOrEqual(1);
            }
          }
        }
      }
    }
    expect(checked).toBeGreaterThan(1000);
  });

  it('the flat drawing of a car at the edge of the near world is under a pixel (the bug), its box is not', () => {
    const [w, h] = [852, 393];
    const cam = camera(w, h, 0, 0);
    const hl = (tuning.traffic.carLengthM * tuning.carScale) / 2;
    const x = cp.nearWorldM - hl;
    const flat = (cam.ndc(x - hl, 0, Z.car)![1] - cam.ndc(x + hl, 0, Z.car)![1]) * (h / 2);
    const box = (cam.ndc(x - hl, 0, CHASE_BODY_M)![1] - cam.ndc(x - hl, 0, 0)![1]) * (h / 2);
    expect(Math.abs(flat)).toBeLessThan(0.5);
    expect(box).toBeGreaterThanOrEqual(1);
  });

  it('tunnel bodies only in a tunnel, surface bodies and parked cars only outside; reach limits', () => {
    const src: BodySources = {
      traffic: [
        { x: 10, y: 0, heading: 0, layer: -1, z: 0, halfLength: 5, halfWidth: 2, colour: 0, police: false },
        { x: 20, y: 0, heading: 0, layer: 1, z: 0, halfLength: 5, halfWidth: 2, colour: 1, police: true },
        { x: 1000, y: 0, heading: 0, layer: 0, z: 0, halfLength: 5, halfWidth: 2, colour: 1, police: false },
      ],
      trams: [{ x: 30, y: 0, heading: 0, layer: 0, halfLength: 7, halfWidth: 1.5 }],
      parked: [{ carId: 'x', x: 40, y: 5, heading: 0, hl: 5, hw: 2 }, { carId: 'y', x: 50, y: 5, heading: 0 }],
      specs: null,
    };
    const out: BodyBox[] = [];
    const surface = collectBodyBoxes(src, 0, 0, 0, cp.nearWorldM, heightOf, bodyColours(false), out);
    expect(out.slice(0, surface).map((b) => b.x)).toEqual([20, 30, 40]);
    expect(out[0]!.base).toBeCloseTo(lift);
    const tunnel = collectBodyBoxes(src, -1, 0, 0, cp.nearWorldM, heightOf, bodyColours(false), out);
    expect(out.slice(0, tunnel).map((b) => b.x)).toEqual([10]);
  });

  it('the instance matrix puts the unit box on the footprint, from the ride surface CHASE_BODY_M up', () => {
    const b: BodyBox = { x: 12, y: -7, heading: 0.7, hl: 5.75, hw: 2.375, base: 3.2, col: [1, 1, 1, 1] };
    const buf = new Float32Array(16);
    writeBoxMatrix(buf, 0, b);
    const m = Matrix.FromArray(buf);
    const want = corners(b);
    const unit: Array<[number, number]> = [[1, 1], [1, -1], [-1, -1], [-1, 1]];
    unit.forEach(([u, v], i) => {
      for (const [yy, z] of [[0, b.base], [1, b.base + CHASE_BODY_M]] as const) {
        // Unit box: x along the heading, y up, z across (Babylon y-up, world y north = Babylon z).
        const p = Vector3.TransformCoordinates(new Vector3(u, yy, v), m);
        expect(p.x).toBeCloseTo(want[i]![0]);
        expect(p.z).toBeCloseTo(want[i]![1]);
        expect(p.y).toBeCloseTo(z);
      }
    });
  });
});
