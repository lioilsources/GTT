import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { cityIdValues } from '../src/gen/ids';
import { Tuning } from '../src/gen/tuning';
import { shadowLength } from '../src/render/geometry';
import { litWindows } from '../src/render/textures';
import { cityPalette, dayPalette, horizonColor, litRoof, litWall, nightPalette, neonOf, rgba, withAir, withNight } from '../src/render/palette';

/** specs/citylook.md v1 (F-238): air and light per city. */
const load = (): Tuning => Tuning.fromJson(parse(readFileSync(join(__dirname, '..', '..', 'content', 'tuning.yaml'), 'utf8')));
const tuning = load();
const pal = (c: string): ReturnType<typeof withAir> => withAir(cityPalette(c), c, tuning.look);

describe('city air', () => {
  it('every city has its own sky, haze and light', () => {
    const seen = new Set<string>();
    for (const c of cityIdValues) {
      const p = pal(c);
      expect(p.air, c).toBeDefined();
      expect(p.air!.start, c).toBeLessThan(p.air!.end);
      expect(horizonColor(p)).toBe(p.air!.haze);
      seen.add(JSON.stringify([p.air!.zenith, p.air!.horizon, p.air!.haze]));
    }
    expect(seen.size).toBe(cityIdValues.length);
  });
  it('the ramp goes from the shared fog to the near haze by haze_k', () => {
    const a = tuning.look.air, h = a.hazeK.get('cairo')!, p = pal('cairo').air!;
    expect(p.start).toBeCloseTo(500 + (a.nearStartM - 500) * h, 9);
    expect(p.end).toBeCloseTo(1500 + (a.nearEndM - 1500) * h, 9);
    expect(p.tint + p.veil).toBeCloseTo((a.tint + a.veil) * h, 9);
  });
  it('off: the switches, night and an unknown city keep the palette as it is', () => {
    const t = load();
    t.look.air.enabled = false;
    expect(withAir(cityPalette('rio'), 'rio', t.look)).toBe(cityPalette('rio'));
    t.look.air.enabled = true;
    t.look.enabled = false;
    expect(withAir(cityPalette('rio'), 'rio', t.look)).toBe(cityPalette('rio'));
    expect(withAir(nightPalette, 'rio', tuning.look)).toBe(nightPalette);
    expect(withAir(dayPalette, 'atlantis', tuning.look)).toBe(dayPalette);
  });
  it('the sun colours only the sunlit part of a wall, and roofs', () => {
    const p = pal('cairo'), c = rgba('#808080'), sun = p.sun!;
    const l = Math.hypot(p.sunX, p.sunY);
    const shade = litWall(c, p, -p.sunX / l, -p.sunY / l), lit = litWall(c, p, p.sunX / l, p.sunY / l);
    expect(shade[0]).toBeCloseTo(shade[2], 9);
    expect(shade[0]).toBeCloseTo(c[0] * p.ambient, 9);
    expect(lit[2]).toBeCloseTo(c[2] * (p.ambient + (1 - p.ambient) * l * sun[2]), 9);
    expect(litRoof(c, p)[2]).toBeCloseTo(c[2] * sun[2], 9);
    expect(litRoof(c, dayPalette)).toEqual([c[0], c[1], c[2], 1]);
  });
  it('shadows have the length of the city', () => {
    expect(shadowLength(10, tuning, pal('jakarta'))).toBeCloseTo(2.5, 9);
    expect(shadowLength(10, tuning, pal('moscow'))).toBeCloseTo(9, 9);
    expect(shadowLength(10, tuning, dayPalette)).toBeCloseTo(10 * tuning.style.shadowRatio, 9);
  });
});

describe('city night', () => {
  const night = (c: string): ReturnType<typeof withNight> => withNight(nightPalette, c, tuning.look);
  it('every city has its own night; off or by day nothing changes', () => {
    for (const c of cityIdValues) expect(night(c).nightLook, c).toBeDefined();
    expect(night('havana').land).not.toEqual(night('sydney').land);
    expect(withNight(dayPalette, 'rio', tuning.look)).toBe(dayPalette);
    const t = load();
    t.look.night.enabled = false;
    expect(withNight(nightPalette, 'rio', t.look)).toBe(nightPalette);
  });
  it('Havana has the fewest glowing windows; the first window stays dark', () => {
    const n = (c: string): number => litWindows(tuning.look.night.lit.get(c)!, () => 0.3).filter(Boolean).length;
    for (const c of cityIdValues) expect(n(c), c).toBeGreaterThanOrEqual(n('havana'));
    expect(n('hongkong')).toBe(10);
    expect(litWindows(0.9, () => 0.7)[0]).toBe(false);
  });
  it('neon: the share of low buildings by the seed, never towers and landmarks', () => {
    const p = night('hongkong');
    let k = 0;
    for (let i = 0; i < 256; i++) if (neonOf(p, { seed: (i << 24) >>> 0, height: 20, landmark: 0 })) k++;
    expect(k / 256).toBeCloseTo(tuning.look.night.neonShare.get('hongkong')!, 1);
    expect(neonOf(p, { seed: 0, height: 80, landmark: 0 })).toBeNull();
    expect(neonOf(p, { seed: 0, height: 20, landmark: 3 })).toBeNull();
    expect(neonOf(night('havana'), { seed: 0, height: 20, landmark: 0 })).toBeNull();
  });
});
