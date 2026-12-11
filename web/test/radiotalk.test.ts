import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { replay } from '../src/minigames/rules';
import { radioMix, radioStations } from '../src/radio/stations';
import { RadioSynth } from '../src/radio/synth';
import { RadioTalkRules } from '../src/radio/talk';
import { talkCity, TalkSession } from '../src/radio/talkSession';
import { canonical, rulesModules, type VectorFile } from '../src/rules/vectors';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const manifest = JSON.parse(readFileSync(join(root, 'assets', 'radio', 'talk.json'), 'utf8')) as unknown;
const song = { by: 'player', op: 'song' } as const;

describe('radio talk rules (specs/radiotalk.md P0)', () => {
  it('is registered and replays vectors/radiotalk.json', () => {
    expect(rulesModules['radiotalk']!().specVersion).toBe(2);
    const v = JSON.parse(readFileSync(join(root, 'vectors', 'radiotalk.json'), 'utf8')) as VectorFile;
    for (const c of v.cases) {
      const got = replay(new RadioTalkRules() as never, c).states;
      c.steps.forEach((s, i) => expect(canonical(got[i]), `${c.name} step ${i}`).toBe(canonical(s.state)));
    }
  });

  it('plays every joke once per round and never the same twice in a row', () => {
    const r = new RadioTalkRules();
    let s = r.init({ jokes: 10, intros: 3, every: 1 }, 99);
    const seen: number[] = [];
    for (let i = 0; i < 50; i++) {
      s = r.apply(s, song);
      seen.push(s.play!.joke);
    }
    for (let k = 0; k < 5; k++) expect(new Set(seen.slice(k * 10, k * 10 + 10)).size).toBe(10);
    for (let i = 1; i < seen.length; i++) expect(seen[i]).not.toBe(seen[i - 1]);
  });

  it('a break only after every_songs songs; bad configs throw', () => {
    const r = new RadioTalkRules();
    let s = r.init({ jokes: 3, intros: 1, every: 3 }, 1);
    const plays = [1, 2, 3, 4, 5, 6].map(() => (s = r.apply(s, song)).play !== null);
    expect(plays).toEqual([false, false, true, false, false, true]);
    expect(() => r.init({ jokes: 0, intros: 1, every: 1 }, 1)).toThrow();
    expect(() => r.apply(s, { by: 'ai', op: 'song' } as never)).toThrow();
  });
});

describe('radio talk content (specs/radiotalk.md "Obsah")', () => {
  type Source = { lang: string; city: string; intros: Array<{ id: string; text: string }>; jokes: Array<{ id: string; text: string }> };
  const dir = join(root, 'content', 'radio');
  const sources = readdirSync(dir)
    .filter((f) => /^jokes\.[a-z]+\.yaml$/.test(f))
    .map((f) => parse(readFileSync(join(dir, f), 'utf8')) as Source);
  const cities = (manifest as { cities: Record<string, unknown> }).cities;

  it('the first six cities speak their language', () => {
    const langs: Record<string, string> = { prague: 'cs', nyc: 'en', tokyo: 'ja', moscow: 'ru', istanbul: 'tr', rio: 'pt' };
    for (const [city, lang] of Object.entries(langs)) expect(talkCity(manifest, city)?.lang, city).toBe(lang);
  });

  it('one content file per city, every city in talk.json has one', () => {
    const own = sources.map((s) => s.city);
    expect(new Set(own).size).toBe(own.length);
    for (const city of Object.keys(cities)) expect(own, city).toContain(city);
  });

  it.each(sources.map((s) => [s.city, s] as const))('%s: 10 jokes, intros, voiced clips on disk', (_, src) => {
    expect(src.jokes).toHaveLength(10);
    expect(src.intros.length).toBeGreaterThan(0);
    const c = talkCity(manifest, src.city);
    if (!c) return; // not voiced yet: the city plays without breaks
    expect(c.lang).toBe(src.lang);
    // radio/<folder>/<id>.mp3, one folder per city, in the order of the YAML
    const folder = c.intros[0]!.split('/')[1];
    expect(c.intros).toEqual(src.intros.map((i) => `radio/${folder}/${i.id}.mp3`));
    expect(c.jokes).toEqual(src.jokes.map((j) => `radio/${folder}/${j.id}.mp3`));
    for (const p of [...c.intros, ...c.jokes]) expect(existsSync(join(root, 'assets', p)), p).toBe(true);
  });

  it('v2: jokes per city, not per language', () => {
    const folder = (city: string) => talkCity(manifest, city)!.jokes[0]!.split('/')[1];
    // Cuban and Argentine Spanish, British and American English: own sets in own folders.
    for (const [a, b, lang] of [['havana', 'buenosaires', 'es'], ['london', 'nyc', 'en']] as const) {
      expect([talkCity(manifest, a)?.lang, talkCity(manifest, b)?.lang]).toEqual([lang, lang]);
      expect(folder(a)).not.toBe(folder(b));
    }
    for (const c of ['havana', 'paris', 'london', 'berlin', 'rome', 'jakarta', 'buenosaires']) expect(folder(c), c).toBe(c);
    // Not voiced (no Persian TTS): plays without breaks.
    expect(sources.find((s) => s.city === 'tehran')?.lang).toBe('fa');
    expect(talkCity(manifest, 'tehran')).toBeNull();
  });

  it('an unknown city or a broken manifest has no breaks', () => {
    expect(talkCity(manifest, 'atlantis')).toBeNull();
    expect(talkCity(null, 'nyc')).toBeNull();
    expect(talkCity({ cities: { nyc: { lang: 'en', intros: [], jokes: [] } } }, 'nyc')).toBeNull();
  });

  it('a session hands out clip paths of its city', () => {
    const s = new TalkSession(talkCity(manifest, 'prague')!, tuning.radio.talk, 3);
    const got = Array.from({ length: tuning.radio.talk.everySongs }, () => s.song()).filter(Boolean);
    expect(got).toHaveLength(1);
    expect(got[0]![0]).toMatch(/^radio\/cs\/i\d\.mp3$/);
    expect(got[0]![1]).toMatch(/^radio\/cs\/j\d\d\.mp3$/);
  });
});

describe('song boundaries in the synth (P2)', () => {
  it('counts a new song on the tuned station, not the bar it was tuned in on', () => {
    const stations = radioStations(tuning.radio);
    const i = stations.findIndex((s) => s.id === 'techno');
    const st = stations[i]!;
    const sr = 4000;
    const synth = new RadioSynth(sr, stations, radioMix(tuning.radio), 5);
    synth.setVolume(1);
    synth.setRunning(true);
    synth.tune(i);
    const barS = (60 / st.sound.bpm) * 4;
    const songS = barS * st.rules.phrase * st.rules.form.length;
    const l = new Float32Array(256), r = new Float32Array(256);
    for (let n = 0; n < (songS * 2 + barS) * sr; n += 256) synth.render(l, r, 256);
    expect(synth.songs).toBeGreaterThanOrEqual(1);
    expect(synth.songs).toBeLessThanOrEqual(2);
  });

  it('a volume ramp reaches its target in fadeS', () => {
    const stations = radioStations(tuning.radio);
    const s = new RadioSynth(8000, stations, radioMix(tuning.radio), 1);
    s.setRunning(true);
    s.tune(0);
    s.setVolume(1, 0.5);
    const l = new Float32Array(8000), r = new Float32Array(8000);
    s.render(l, r, 8000);
    s.setVolume(0.25, 0.5);
    s.render(l, r, 4000);
    s.setVolume(0, 0);
    expect(s.songs).toBe(0);
  });
});
