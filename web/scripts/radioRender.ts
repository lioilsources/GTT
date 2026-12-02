// Offline render of every radio station (specs/radio.md "Hlasitost", "Testy"):
//   npx tsx scripts/radioRender.ts <outDir> [seconds=20]
// Writes <outDir>/NN_<id>.wav (48 kHz, 16 bit stereo) and, when ffmpeg is on PATH, prints the
// EBU R128 loudness and true peak of each file; `gain_db` of a station = −16 − measured LUFS
// (render 180 s for the calibration).
import { spawnSync } from 'node:child_process';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import { radioMix, radioStations } from '../src/radio/stations';
import { RadioSynth } from '../src/radio/synth';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const [outDir, secsArg] = process.argv.slice(2);
if (!outDir) throw new Error('usage: radioRender <outDir> [seconds]');
mkdirSync(outDir, { recursive: true });
const sr = 48000;
const secs = Number(secsArg ?? 20);
const stations = radioStations(tuning.radio);

function wav(l: Float32Array, r: Float32Array): Buffer {
  const n = l.length;
  const b = Buffer.alloc(44 + n * 4);
  b.write('RIFF', 0);
  b.writeUInt32LE(36 + n * 4, 4);
  b.write('WAVEfmt ', 8);
  b.writeUInt32LE(16, 16);
  b.writeUInt16LE(1, 20);
  b.writeUInt16LE(2, 22);
  b.writeUInt32LE(sr, 24);
  b.writeUInt32LE(sr * 4, 28);
  b.writeUInt16LE(4, 32);
  b.writeUInt16LE(16, 34);
  b.write('data', 36);
  b.writeUInt32LE(n * 4, 40);
  for (let k = 0; k < n; k++) {
    b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, l[k]!)) * 32767), 44 + k * 4);
    b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, r[k]!)) * 32767), 46 + k * 4);
  }
  return b;
}

stations.forEach((st, i) => {
  const synth = new RadioSynth(sr, stations, radioMix(tuning.radio), 12345 + i);
  synth.setVolume(1);
  synth.setRunning(true);
  synth.tune(i);
  const n = Math.round(secs * sr);
  const l = new Float32Array(n);
  const r = new Float32Array(n);
  const t0 = performance.now();
  for (let o = 0; o < n; o += 128) synth.render(l, r, Math.min(128, n - o), o);
  const ms = performance.now() - t0;
  const file = join(outDir, `${String(i + 1).padStart(2, '0')}_${st.id}.wav`);
  writeFileSync(file, wav(l, r));
  // ffmpeg prints the ebur128 summary on stderr; no ffmpeg = no numbers.
  const loud = spawnSync('ffmpeg', ['-hide_banner', '-nostats', '-i', file, '-af', 'ebur128=peak=true', '-f', 'null', '-'], {
    encoding: 'utf8',
  }).stderr ?? '';
  const lufs = [...loud.matchAll(/I:\s+(-?[\d.]+) LUFS/g)].pop()?.[1];
  const tp = [...loud.matchAll(/Peak:\s+(-?[\d.]+) dBFS/g)].pop()?.[1];
  console.log(`${st.id}: ${(secs / (ms / 1000)).toFixed(0)}× real time, ${lufs ?? '?'} LUFS, true peak ${tp ?? '?'} dBTP`);
});
