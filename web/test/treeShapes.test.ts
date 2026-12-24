import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { cityIdValues } from '../src/gen/ids';
import { Tuning } from '../src/gen/tuning';
import { crownRim, paleTrunk, TREE_KINDS, treeKind, treeLook } from '../src/render/treeShapes';

/** specs/citylook.md v4 "Zeleň" (F-242); the same examples as packages/world_engine/test/tree_shapes_test.dart. */
const load = (): Tuning => Tuning.fromJson(parse(readFileSync(join(__dirname, '..', '..', 'content', 'tuning.yaml'), 'utf8')));
const look = load().look;

describe('tree shapes', () => {
  it('every city: shares add up to 100, at most 20 % blossom and only with a colour', () => {
    for (const c of cityIdValues) {
      const l = treeLook(c, look)!;
      expect(l.shares.length, c).toBe(7);
      expect(l.shares.reduce((a, b) => a + b, 0), c).toBe(100);
      expect(l.shares[6], c).toBeLessThanOrEqual(20);
      expect(l.blossom !== null, c).toBe(l.shares[6]! > 0);
    }
  });
  it('the kind is drawn from the jitter and size, in the shares of the city', () => {
    const m = treeLook('miami', look);
    expect([0, 1, 2, 3, 4, 5].map((j) => treeKind(m, j, 1))).toEqual(['round', 'palm', 'palm', 'wide', 'palm', 'round']);
    const n = Object.fromEntries(TREE_KINDS.map((k) => [k, 0])) as Record<string, number>;
    for (let j = 0; j < 64; j++) n[treeKind(m, j, 0)]!++;
    expect(n['palm']! / 64).toBeCloseTo(0.6, 1);
    expect(treeKind(null, 5, 2)).toBe('round');
    const off = load().look;
    off.trees.enabled = false;
    expect(treeLook('miami', off)).toBeNull();
  });
  it('pale trunks: all in Sydney, a quarter in Moscow, none elsewhere', () => {
    const n = (c: string): number => Array.from({ length: 64 }, (_, j) => j).filter((j) => paleTrunk(treeLook(c, look), j)).length;
    expect([n('sydney'), n('moscow'), n('paris')]).toEqual([64, 16, 0]);
  });
  it('rims: a palm has seven hanging leaves, a column is slim', () => {
    const p = crownRim('palm', 6, 6);
    expect(p).toHaveLength(14);
    expect(p[0]!.r).toBeCloseTo(5.1, 9);
    expect(p[0]!.z).toBeLessThan(p[1]!.z);
    expect(crownRim('column', 6, 6).every((q) => Math.abs(q.r - 2.28) < 1e-9)).toBe(true);
    expect(crownRim('round', 6, 9)).toHaveLength(9);
  });
});
