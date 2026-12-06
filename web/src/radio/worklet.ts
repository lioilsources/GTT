/**
 * The radio's AudioWorklet (specs/radio.md "Klienti", W): the sequencer rules and the synthesiser
 * run on the audio thread; the main thread only posts messages. Bundled on its own
 * (`?worker&url`), so it imports nothing from the DOM side.
 */
import { RadioSynth, type RadioMix, type RadioStation } from './synth';

export type RadioMessage =
  | { type: 'init'; stations: RadioStation[]; mix: RadioMix; seed: number }
  | { type: 'tune'; station: number }
  | { type: 'volume'; value: number; fadeS?: number }
  | { type: 'run'; on: boolean };

// Minimal typings of the AudioWorkletGlobalScope (not in lib.dom).
interface WorkletPort {
  onmessage: ((e: { data: RadioMessage }) => void) | null;
  postMessage(m: unknown): void;
}
declare const sampleRate: number;
declare function registerProcessor(name: string, ctor: new () => unknown): void;
declare class AudioWorkletProcessor {
  readonly port: WorkletPort;
}

class RadioProcessor extends AudioWorkletProcessor {
  private synth: RadioSynth | null = null;
  private songs = 0;
  /** Synthesis time against the sound made (specs/diag.md v2 "Klient W"): one report per second of sound. */
  private busyMs = 0;
  private soundS = 0;

  constructor() {
    super();
    this.port.onmessage = (e) => {
      const m = e.data;
      if (m.type === 'init') this.synth = new RadioSynth(sampleRate, m.stations, m.mix, m.seed);
      else if (!this.synth) return;
      else if (m.type === 'tune') this.synth.tune(m.station);
      else if (m.type === 'volume') this.synth.setVolume(m.value, m.fadeS ?? 0);
      else this.synth.setRunning(m.on);
    };
  }

  process(_in: Float32Array[][], out: Float32Array[][]): boolean {
    const o = out[0];
    const l = o?.[0];
    if (!l || !this.synth) return true;
    const r = o[1] ?? new Float32Array(l.length);
    const t0 = Date.now();
    this.synth.render(l, r, l.length);
    this.busyMs += Date.now() - t0;
    this.soundS += l.length / sampleRate;
    if (this.soundS >= 1) {
      this.port.postMessage({ type: 'load', value: this.busyMs / 1000 / this.soundS });
      this.busyMs = 0;
      this.soundS = 0;
    }
    // A new song started: the main thread decides on a host break (specs/radiotalk.md).
    if (this.synth.songs !== this.songs) {
      this.songs = this.synth.songs;
      this.port.postMessage({ type: 'song', songs: this.songs });
    }
    return true;
  }
}

registerProcessor('metropole-radio', RadioProcessor);
