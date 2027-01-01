import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { keepShortcut, localDay, pickShortcut, readShortcut, Shortcut, shortcutTime, type ShortcutPair } from '../src/phone/shortcut';
import { City } from '../src/world/model';

// The daily Shortcut (specs/artery.md v3).
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const t = tuning.route.shortcut;
const load = (dir: string, id: string): Promise<City> => City.load({ read: async (p) => new Uint8Array(readFileSync(join(root, 'build', dir, id, p))) });

const place = (id: string, x: number): { id: string; name: string; edge: number; parkX: number; parkY: number } => ({ id, name: id, edge: 0, parkX: x * 10, parkY: 0 });
const pair: ShortcutPair = { from: place('a', 0), to: place('b', 1000), key: 'a>b' };

describe('Shortcut', () => {
  it('the clock waits at the start, runs outside it and stops at the goal', () => {
    const s = new Shortcut(pair, t, tuning.traffic.teleportM);
    s.begin();
    expect(s.step(0.1, -200, 0)).toBeNull();
    expect(s.target.id).toBe('a');
    expect(s.step(0.1, -t.startM + 1, 0)).toBe('start');
    expect(s.target.id).toBe('b');
    for (let i = 0; i < 50; i++) s.step(0.1, 0, 0);
    expect(s.time).toBe(0);
    let ev: string | null = null, x = 0, n = 0;
    while (ev === null && n++ < 1000) ev = s.step(0.1, (x += 5), 0);
    expect(ev).toBe('done');
    // 41 m … 950 m at 50 m/s.
    expect(s.time).toBeGreaterThan(17.5);
    expect(s.time).toBeLessThan(19);
    expect(s.phase).toBe('idle');
  });

  it('a taxi or metro ride ends it', () => {
    const s = new Shortcut(pair, t, tuning.traffic.teleportM);
    s.begin();
    s.step(0.1, 0, 0);
    s.step(0.1, 50, 0);
    expect(s.step(0.1, 900, 0)).toBe('lost');
  });

  it('keeps the best time of each pair', () => {
    const m = new Map<string, string>();
    const store = { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v) };
    expect(keepShortcut(store, 'prague', 'a>b', 61_000)).toBe(true);
    expect(keepShortcut(store, 'prague', 'a>b', 62_000)).toBe(false);
    expect(keepShortcut(store, 'prague', 'a>c', 90_000)).toBe(true);
    expect(readShortcut(store, 'prague', 'a>b')).toBe(61_000);
    expect(readShortcut(store, 'tokyo', 'a>b')).toBeNull();
    expect(shortcutTime(61.27)).toBe('1:01.2');
  });

  it.skipIf(!existsSync(join(root, 'build/packs/prague/graph.pb')))('a city without islands has none', async () => {
    expect(pickShortcut(await load('packs', 'prague'), t, 20454)).toBeNull();
  });

  it.skipIf(!existsSync(join(root, 'build/packs-arteries/prague/graph.pb')))('the pair changes with the day and every one has a road', async () => {
    const city = await load('packs-arteries', 'prague');
    const keys = new Set<string>();
    for (let d = 0; d < 60; d++) keys.add(pickShortcut(city, t, localDay(new Date(2027, 0, 1)) + d)!.key);
    expect(keys.size).toBeGreaterThan(20);
  });
});
