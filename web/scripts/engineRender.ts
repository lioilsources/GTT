// Offline render of the engine and tyre sound (specs/audio.md "Testy"): for every class profile and
// every car override a drive of 8 s (idle, full-throttle launch through the gears with the P0
// rules, cruise, braking, a drift with squeal, stop) as <outDir>/<id>.wav (48 kHz, 16 bit mono).
// With ffmpeg on PATH it prints the integrated loudness. Usage: npx tsx scripts/engineRender.ts <outDir>
import { spawnSync } from 'node:child_process';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { audioConfig, AudioRules, engineProfile, type AudioState, type EngineProfile } from '../src/audio/rules';
import { EngineSynth } from '../src/audio/synth';

const out = process.argv[2];
if (!out) throw new Error('usage: engineRender.ts <outDir>');
mkdirSync(out, { recursive: true });
const root = join(import.meta.dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const e = tuning.engineAudio;
const RATE = 48000, HZ = tuning.drive.stepHz;

function wav(x: Float32Array): Buffer {
  const b = Buffer.alloc(44 + x.length * 2);
  b.write('RIFF', 0);
  b.writeUInt32LE(36 + x.length * 2, 4);
  b.write('WAVEfmt ', 8);
  b.writeUInt32LE(16, 16);
  b.writeUInt16LE(1, 20);
  b.writeUInt16LE(1, 22);
  b.writeUInt32LE(RATE, 24);
  b.writeUInt32LE(RATE * 2, 28);
  b.writeUInt16LE(2, 32);
  b.writeUInt16LE(16, 34);
  b.write('data', 36);
  b.writeUInt32LE(x.length * 2, 40);
  for (let i = 0; i < x.length; i++) b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, x[i] as number)) * 32767), 44 + 2 * i);
  return b;
}

/** Speed (m/s), throttle (promille), rear slip (m/s), braking, by time in s. */
function script(t: number, top: number): [number, number, number, boolean] {
  if (t < 1) return [0, 0, 0, false];
  if (t < 4.5) return [Math.min(top * 0.9, (t - 1) * top * 0.28), 1000, 0, false];
  if (t < 5.5) return [top * 0.9 - (t - 4.5) * top * 0.4, 0, 0, true];
  if (t < 6.8) return [top * 0.5, 600, 4 + 3 * Math.sin((t - 5.5) * 2.4), false];
  if (t < 7.6) return [Math.max(0, top * 0.5 - (t - 6.8) * top * 0.6), 0, 0, true];
  return [0, 0, 0, false];
}

function drive(p: EngineProfile, top: number): Float32Array {
  const rules = new AudioRules();
  let s: AudioState = rules.init(audioConfig(tuning, p, top), 0);
  const syn = new EngineSynth(RATE, p, { master: e.master, smoothS: e.smoothS });
  syn.setVolumes(e.engineVolume, e.tyresVolume);
  const x = new Float32Array(RATE * 8);
  const block = RATE / HZ;
  for (let i = 0, k = 0; i < x.length; i += block, k++) {
    const [v, th, slip, brake] = script(k / HZ, top);
    s = rules.apply(s, { by: 'player', op: 'step', speedCms: Math.floor(v * 100), throttlePm: th, slipCms: Math.floor(slip * 100), brake, surface: k / HZ >= 6.2 && k / HZ < 6.8 ? 'grass' : 'asphalt' });
    syn.set(s);
    syn.render(x.subarray(i, i + block), Math.min(block, x.length - i));
  }
  return x;
}

const classes = Object.keys(e.classes.toJson()), cars = Object.keys(e.cars.toJson());
for (const [kind, id] of [...classes.map((c) => ['class', c] as const), ...cars.map((c) => ['car', c] as const)]) {
  let top = 35, cls: string = id;
  if (kind === 'car') {
    const car = JSON.parse(readFileSync(join(root, 'content', 'cars', `${id}.json`), 'utf8')) as { class: string; top_speed: number };
    top = car.top_speed;
    cls = car.class;
  }
  const file = join(out, `${kind}_${id}.wav`);
  writeFileSync(file, wav(drive(engineProfile(tuning, kind === 'car' ? id : '', cls), top)));
  const r = spawnSync('ffmpeg', ['-hide_banner', '-nostats', '-i', file, '-af', 'ebur128', '-f', 'null', '-'], { encoding: 'utf8' });
  const lufs = [...String(r.stderr ?? '').matchAll(/I:\s+(-?[\d.]+) LUFS/g)].at(-1)?.[1] ?? '';
  console.log(`${kind} ${id}: ${lufs ? `${lufs} LUFS` : 'written'}`);
}
