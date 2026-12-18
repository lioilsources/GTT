import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { carIdValues, cityIdValues } from '../src/gen/ids';
import type { Save } from '../src/gen/schema';
import { Tuning } from '../src/gen/tuning';
import { composeSave, normalizeSave, saveConfig } from '../src/loop/save';
import { MemorySaveStore } from '../src/loop/store';
import {
  cityPassportPercent,
  cityUrl,
  LAST_CITY_KEY,
  passportPercent,
  pickStartCity,
  readLastCity,
  switchCity,
  writeLastCity,
  type KeyValue,
} from '../src/travel/cities';
import { City } from '../src/world/model';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));

class FakeStorage implements KeyValue {
  readonly data = new Map<string, string>();
  getItem(k: string): string | null {
    return this.data.get(k) ?? null;
  }
  setItem(k: string, v: string): void {
    this.data.set(k, v);
  }
}

describe('start city (specs/cities.md "Výchozí město")', () => {
  const known = ['nyc', 'prague'] as const;

  it('?city wins when known', () => {
    expect(pickStartCity('prague', 'nyc', known)).toBe('prague');
    expect(pickStartCity('nyc', 'prague', known)).toBe('nyc');
  });

  it('falls back to the last city, then the first bundled one', () => {
    expect(pickStartCity(null, 'prague', known)).toBe('prague');
    expect(pickStartCity('atlantis', 'prague', known)).toBe('prague');
    expect(pickStartCity('', null, known)).toBe('nyc');
    expect(pickStartCity('atlantis', 'gotham', known)).toBe('nyc');
    expect(pickStartCity(undefined, undefined, known)).toBe('nyc');
  });

  it('first bundled city is nyc', () => {
    expect(pickStartCity(null, null, cityIdValues)).toBe('nyc');
  });

  it('every generated city is selectable by ?city (Tokyo since M4, Moscow since M6, Istanbul since M9, Hong Kong since M11)', () => {
    for (const id of cityIdValues) expect(pickStartCity(id, null, cityIdValues)).toBe(id);
    expect(cityIdValues as readonly string[]).toContain('tokyo');
    expect(cityIdValues as readonly string[]).toContain('moscow');
    expect(pickStartCity('moscow', 'tokyo', cityIdValues)).toBe('moscow');
    expect(new URL(cityUrl('https://example.test/?city=nyc', 'moscow')).searchParams.get('city')).toBe('moscow');
    expect(cityIdValues as readonly string[]).toContain('istanbul');
    // Cities follow their milestones; later cities (Rio M10, Hong Kong M11) come after Istanbul.
    expect(cityIdValues.indexOf('istanbul')).toBeGreaterThan(cityIdValues.indexOf('moscow'));
    expect(pickStartCity('istanbul', 'moscow', cityIdValues)).toBe('istanbul');
    // Rio since M10.
    expect(cityIdValues as readonly string[]).toContain('rio');
    expect(cityIdValues.indexOf('rio')).toBeGreaterThan(cityIdValues.indexOf('istanbul'));
    expect(pickStartCity('rio', 'istanbul', cityIdValues)).toBe('rio');
    expect(new URL(cityUrl('https://example.test/?city=nyc', 'rio')).searchParams.get('city')).toBe('rio');
    expect(cityIdValues as readonly string[]).toContain('hongkong');
    expect(cityIdValues.indexOf('hongkong')).toBeGreaterThan(cityIdValues.indexOf('istanbul'));
    expect(pickStartCity('hongkong', 'istanbul', cityIdValues)).toBe('hongkong');
    expect(new URL(cityUrl('https://example.test/?city=nyc', 'hongkong')).searchParams.get('city')).toBe('hongkong');
  });

  it.skipIf(!existsSync(join(root, 'build', 'packs', 'moscow', 'manifest.pb')))('moscow pack: own cityId, right-hand traffic (manifest.driveSide)', async () => {
    const dir = join(root, 'build', 'packs', 'moscow');
    const city = await City.load({ read: async (p) => new Uint8Array(readFileSync(join(dir, p))) });
    expect(city.manifest.cityId).toBe('moscow');
    expect(city.manifest.driveSide).toBe('right');
    expect(city.graphPb.nodes.length).toBeGreaterThan(0);
  });

  it.skipIf(!existsSync(join(root, 'build', 'packs', 'istanbul', 'manifest.pb')))('istanbul pack: own cityId, right-hand traffic, Bosphorus Bridge on a structure, sea named', async () => {
    const dir = join(root, 'build', 'packs', 'istanbul');
    const city = await City.load({ read: async (p) => new Uint8Array(readFileSync(join(dir, p))) });
    expect(city.manifest.cityId).toBe('istanbul');
    expect(city.manifest.driveSide).toBe('right');
    expect(city.graphPb.nodes.length).toBeGreaterThan(0);
    const names = city.graphPb.names;
    const bridge = city.graphPb.edges.filter((e) => /^15 Temmuz/.test(names[e.name] ?? '') && e.bridge);
    expect(bridge.length).toBeGreaterThan(0);
  });

  it.skipIf(!existsSync(join(root, 'build', 'packs', 'rio', 'manifest.pb')))('rio pack: own cityId, right-hand traffic, terrain ×2, tunnels on their layer, Atlantic and bay named', async () => {
    const dir = join(root, 'build', 'packs', 'rio');
    const city = await City.load({ read: async (p) => new Uint8Array(readFileSync(join(dir, p))) });
    expect(city.manifest.cityId).toBe('rio');
    expect(city.manifest.driveSide).toBe('right');
    expect(city.manifest.terrainVersion).toBeGreaterThan(0);
    expect(city.manifest.exaggeration).toBe(2);
    const names = city.graphPb.names;
    for (const t of ['Túnel Novo', 'Túnel Santa Bárbara', 'Túnel André Rebouças']) {
      expect(city.graphPb.edges.some((e) => names[e.name] === t && e.tunnel), t).toBe(true);
    }
    // No stairs on kept roads: every main road of the city is drivable (grade_passes, docs/citypack.md).
    expect(city.graph.edges.filter((e) => e.kept && e.stairs).map((e) => e.name)).toEqual([]);
    // The summit road ends at the Corcovado landmark (X7, plans/M10_RIO.md).
    expect(city.graph.edges.some((e) => e.kept && e.name === 'Estrada do Corcovado')).toBe(true);
  });

  it('M13–M20 cities follow Hong Kong in CityId order: Havana, Paris, London, Berlin, Rome, Tehran, Jakarta, Buenos Aires', () => {
    const order = ['hongkong', 'havana', 'paris', 'london', 'berlin', 'rome', 'tehran', 'jakarta', 'buenosaires'].map((id) => cityIdValues.indexOf(id as never));
    expect(order.every((x) => x >= 0)).toBe(true);
    expect([...order].sort((a, b) => a - b)).toEqual(order);
    for (const id of ['havana', 'paris', 'london', 'berlin', 'rome', 'tehran', 'jakarta', 'buenosaires']) {
      expect(pickStartCity(id, 'hongkong', cityIdValues)).toBe(id);
      expect(new URL(cityUrl('https://example.test/?city=nyc', id)).searchParams.get('city')).toBe(id);
    }
  });

  it('M21–M27 cities follow Buenos Aires in CityId order (plans/M21_BOMBAJ.md … M27_BANGKOK.md)', () => {
    const order = ['buenosaires', 'mexicocity', 'bangkok', 'mumbai', 'sydney', 'miami', 'cairo', 'seoul'].map((id) => cityIdValues.indexOf(id as never));
    expect(order.every((x) => x >= 0)).toBe(true);
    expect([...order].sort((a, b) => a - b)).toEqual(order);
    for (const id of ['mexicocity', 'bangkok', 'mumbai', 'sydney', 'miami', 'cairo', 'seoul']) {
      expect(pickStartCity(id, 'buenosaires', cityIdValues)).toBe(id);
      expect(new URL(cityUrl('https://example.test/?city=nyc', id)).searchParams.get('city')).toBe(id);
    }
  });

  for (const [id, side] of [['havana', 'right'], ['paris', 'right'], ['london', 'left'], ['berlin', 'right'], ['rome', 'right'], ['tehran', 'right'], ['jakarta', 'left'], ['buenosaires', 'right'], ['mexicocity', 'right'], ['bangkok', 'left'], ['mumbai', 'left'], ['sydney', 'left'], ['miami', 'right'], ['cairo', 'right'], ['seoul', 'right']] as const) {
    it.skipIf(!existsSync(join(root, 'build', 'packs', id, 'manifest.pb')))(`${id} pack: own cityId, ${side}-hand traffic, garage and spots`, async () => {
      const dir = join(root, 'build', 'packs', id);
      const city = await City.load({ read: async (p) => new Uint8Array(readFileSync(join(dir, p))) });
      expect(city.manifest.cityId).toBe(id);
      expect(city.manifest.driveSide).toBe(side);
      // Miami (M23) drives in miles and mph like New York, London in mph too; the others are metric.
      expect(city.imperial).toBe(id === 'miami' || id === 'london');
      expect(city.spots.items.length).toBeGreaterThan(30);
      expect(city.spots.items.some((s) => s.kind === 'garage')).toBe(true);
    });
  }

  it.skipIf(!existsSync(join(root, 'build', 'packs', 'hongkong', 'manifest.pb')))('hongkong pack: own cityId, left-hand traffic, real heights, Cross-Harbour Tunnel to Kowloon, harbour piers', async () => {
    const dir = join(root, 'build', 'packs', 'hongkong');
    const city = await City.load({ read: async (p) => new Uint8Array(readFileSync(join(dir, p))) });
    expect(city.manifest.cityId).toBe('hongkong');
    expect(city.manifest.driveSide).toBe('left');
    // Real heights (city.yaml terrain_exaggeration 1.0): the HUD altitude is the game height.
    expect(city.manifest.exaggeration).toBe(1);
    const names = city.graphPb.names;
    const tunnel = city.graphPb.edges.filter((e) => names[e.name] === 'Cross-Harbour Tunnel' && e.tunnel);
    expect(tunnel.length).toBeGreaterThan(0);
    expect(tunnel.every((e) => e.kept)).toBe(true);
    // The tunnel runs under the harbour: from the island (south of the origin) to Hung Hom (north).
    const ys = tunnel.flatMap((e) => [city.graphPb.nodes[e.from]!.y, city.graphPb.nodes[e.to]!.y]);
    expect(Math.max(...ys) - Math.min(...ys)).toBeGreaterThan(10000); // over 1 km in decimetres
    const piers = city.spots.items.filter((s) => s.kind === 'ferry').map((s) => s.id);
    expect(piers.sort()).toEqual(['ferry_central', 'ferry_tsim_sha_tsui', 'ferry_wan_chai']);
    expect(city.spots.items.filter((s) => s.kind === 'subway')).toHaveLength(12);
  });

  it('last city round trip through storage', () => {
    const s = new FakeStorage();
    expect(readLastCity(s)).toBeNull();
    writeLastCity('prague', s);
    expect(s.data.get(LAST_CITY_KEY)).toBe('prague');
    expect(readLastCity(s)).toBe('prague');
    s.setItem(LAST_CITY_KEY, 'gotham');
    expect(readLastCity(s)).toBeNull();
    expect(readLastCity(null)).toBeNull();
    const broken: KeyValue = {
      getItem: () => {
        throw new Error('blocked');
      },
      setItem: () => {
        throw new Error('blocked');
      },
    };
    expect(readLastCity(broken)).toBeNull();
    expect(() => writeLastCity('nyc', broken)).not.toThrow();
  });
});

describe('Travel URL', () => {
  it('replaces city and keeps the other parameters', () => {
    const u = new URL(cityUrl('https://example.test/game/?city=nyc&scheme=b&debug', 'prague'));
    expect(u.pathname).toBe('/game/');
    expect(u.searchParams.get('city')).toBe('prague');
    expect(u.searchParams.get('scheme')).toBe('b');
    expect(u.searchParams.has('debug')).toBe(true);
    expect(new URL(cityUrl('https://example.test/?lang=cs', 'nyc')).searchParams.get('city')).toBe('nyc');
  });
});

describe('switch NYC → Prague → NYC keeps both saves', () => {
  it('round trip', async () => {
    const store = new MemorySaveStore();
    const storage = new FakeStorage();
    let href = 'https://example.test/?scheme=a';

    // One "page load": pick the city, load its save, remember it as the last city.
    const boot = async (): Promise<{ cityId: string; save: Save }> => {
      const cityId = pickStartCity(new URL(href).searchParams.get('city'), readLastCity(storage), cityIdValues);
      const save = normalizeSave(saveConfig(tuning, cityId, carIdValues), await store.read(cityId));
      writeLastCity(cityId, storage);
      return { cityId, save };
    };
    const travel = async (from: { cityId: string; save: Save }, to: string): Promise<void> => {
      await switchCity(to, {
        save: () => store.write(from.cityId, from.save),
        navigate: (url) => (href = url),
        href,
      });
    };
    const play = (s: { cityId: string; save: Save }, cash: number, stamps: string[]): { cityId: string; save: Save } => ({
      cityId: s.cityId,
      save: composeSave(saveConfig(tuning, s.cityId, carIdValues), { ...s.save, stamps: [...s.save.stamps, ...stamps], cash }),
    });

    let game = await boot();
    expect(game.cityId).toBe('nyc');
    game = play(game, 1234, ['district:soho']);
    await travel(game, 'prague');

    game = await boot();
    expect(game.cityId).toBe('prague');
    expect(game.save.cash).toBe(tuning.cars.startCash);
    expect(game.save.stamps).toEqual([]);
    game = play(game, 777, ['district:zizkov']);
    await travel(game, 'nyc');

    game = await boot();
    expect(game.cityId).toBe('nyc');
    expect(game.save.cash).toBe(1234);
    expect(game.save.stamps).toEqual(['district:soho']);
    expect(new URL(href).searchParams.get('scheme')).toBe('a');

    const prague = normalizeSave(saveConfig(tuning, 'prague', carIdValues), await store.read('prague'));
    expect(prague.cash).toBe(777);
    expect(prague.stamps).toEqual(['district:zizkov']);
    expect(readLastCity(storage)).toBe('nyc');
  });

  it('navigates even when the save fails', async () => {
    let url = '';
    await switchCity('prague', { save: () => Promise.reject(new Error('full')), navigate: (u) => (url = u), href: 'https://example.test/' });
    expect(new URL(url).searchParams.get('city')).toBe('prague');
  });
});

describe('Travel passport percent', () => {
  it('uses the passport rules on that city catalog', () => {
    const city = { landmarks: [], districts: ['Žižkov', 'Malá Strana'], spotMinigames: [] };
    expect(passportPercent(city, tuning.passport, [])).toBe(0);
    expect(passportPercent(city, tuning.passport, ['district:zizkov'])).toBe(50);
    expect(passportPercent(city, tuning.passport, ['district:zizkov', 'district:mala_strana'])).toBe(100);
    expect(passportPercent(city, tuning.passport, ['district:soho'])).toBe(0);
  });

  it('a city without a save is 0 % and downloads nothing', async () => {
    let opened = 0;
    const pct = await cityPassportPercent('prague', tuning, new MemorySaveStore(), () => {
      opened++;
      return Promise.reject(new Error('no pack'));
    });
    expect(pct).toBe(0);
    expect(opened).toBe(0);
  });
});
