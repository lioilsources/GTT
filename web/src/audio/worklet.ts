/**
 * The engine and tyre sound's AudioWorklet (specs/audio.md "Výkon", W): the synthesiser runs on the
 * audio thread; the main thread posts the controls once per frame. Bundled on its own
 * (`?worker&url`), so it imports nothing from the DOM side.
 */
import type { EngineProfile } from './rules';
import { EngineSynth, type SynthControl, type SynthMix } from './synth';

export type EngineMessage =
  | { type: 'init'; profile: EngineProfile; mix: SynthMix }
  | { type: 'profile'; profile: EngineProfile }
  | ({ type: 'control' } & SynthControl)
  | { type: 'volumes'; engine: number; tyres: number }
  | { type: 'run'; on: boolean; fadeS: number }
  | { type: 'thump'; a: number };

// Minimal typings of the AudioWorkletGlobalScope (not in lib.dom).
interface WorkletPort {
  onmessage: ((e: { data: EngineMessage }) => void) | null;
  postMessage(m: unknown): void;
}
declare const sampleRate: number;
declare function registerProcessor(name: string, ctor: new () => unknown): void;
declare class AudioWorkletProcessor {
  readonly port: WorkletPort;
}

class EngineProcessor extends AudioWorkletProcessor {
  private synth: EngineSynth | null = null;
  private busyMs = 0;
  private soundS = 0;

  constructor() {
    super();
    this.port.onmessage = (e) => {
      const m = e.data;
      if (m.type === 'init') this.synth = new EngineSynth(sampleRate, m.profile, m.mix);
      else if (!this.synth) return;
      else if (m.type === 'profile') this.synth.setProfile(m.profile);
      else if (m.type === 'control') this.synth.set(m);
      else if (m.type === 'volumes') this.synth.setVolumes(m.engine, m.tyres);
      else if (m.type === 'thump') this.synth.thump(m.a);
      else this.synth.setRunning(m.on, m.fadeS);
    };
  }

  process(_in: Float32Array[][], out: Float32Array[][]): boolean {
    const o = out[0];
    const l = o?.[0];
    if (!l || !this.synth) return true;
    if (this.synth.silent) {
      l.fill(0);
      o[1]?.fill(0);
      return true;
    }
    const t0 = Date.now();
    this.synth.render(l, l.length);
    o[1]?.set(l);
    this.busyMs += Date.now() - t0;
    this.soundS += l.length / sampleRate;
    if (this.soundS >= 1) {
      this.port.postMessage({ type: 'load', value: this.busyMs / 1000 / this.soundS });
      this.busyMs = 0;
      this.soundS = 0;
    }
    return true;
  }
}

registerProcessor('metropole-engine', EngineProcessor);
