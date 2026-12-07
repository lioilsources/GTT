import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { parse } from 'yaml';
import { describe, expect, it } from 'vitest';

import { Tuning } from '../src/gen/tuning';
import { tramDecker } from '../src/render/tramView';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));

describe('double-decker tram look (specs/trams.md v4)', () => {
  it('only cities listed with true draw double-deckers', () => {
    expect(tramDecker(tuning, 'hongkong')).toBe(true);
    expect(tramDecker(tuning, 'prague')).toBe(false);
    expect(tramDecker(tuning, '')).toBe(false);
    expect(tramDecker(tuning, 'toString')).toBe(false);
  });

  it('the drawn car is narrower than its body, never wider', () => {
    expect(tuning.trams.deckerWidthFrac).toBeGreaterThan(0);
    expect(tuning.trams.deckerWidthFrac).toBeLessThanOrEqual(1);
  });
});
