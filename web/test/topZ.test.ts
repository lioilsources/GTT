import { describe, expect, it } from 'vitest';

import { Terrain } from '../src/world/terrain';

/** specs/traffic.md v11 (F-244): vehicles are drawn on the upper of overlapping ground roads. */
interface FakeEdge { z: number; dist: number; width?: number; kept?: boolean; bridge?: boolean; layer?: number }

function terrain(edges: FakeEdge[]): Terrain {
  const t = Object.create(Terrain.prototype) as Terrain;
  Object.assign(t, {
    enabled: true,
    graph: {
      near: () => edges.map((e) => ({
        dist: e.dist, t: 0.5,
        edge: { width: e.width ?? 10, kept: e.kept ?? true, bridge: e.bridge ?? false, tunnel: false, z: [e.z], length: 10, layerAt: () => e.layer ?? 0, zAt: () => e.z },
      })),
    },
  });
  return t;
}

describe('topZ', () => {
  it('takes the higher road, not the lower one', () => {
    expect(terrain([{ z: 10, dist: 0 }, { z: 10.7, dist: 1 }]).topZ(0, 0, 10, 0)).toBeCloseTo(10.7, 9);
    expect(terrain([{ z: 9, dist: 0 }]).topZ(0, 0, 10, 0)).toBe(10);
  });
  it('the lift grows over the first 1.5 m inside the road and ends at its edge', () => {
    expect(terrain([{ z: 11, dist: 4.25 }]).topZ(0, 0, 10, 0)).toBeCloseTo(10.5, 9);
    expect(terrain([{ z: 11, dist: 5 }]).topZ(0, 0, 10, 0)).toBe(10);
  });
  it('leaves terraces, bridges, side ways and other layers alone', () => {
    expect(terrain([{ z: 11.6, dist: 0 }]).topZ(0, 0, 10, 0)).toBe(10);
    expect(terrain([{ z: 11, dist: 0, bridge: true }, { z: 11, dist: 0, kept: false }, { z: 11, dist: 0, layer: 1 }]).topZ(0, 0, 10, 0)).toBe(10);
    expect(terrain([{ z: 11, dist: 0 }]).topZ(0, 0, 10, 1)).toBe(10);
  });
});
