// Light beeps and the start tone (specs/raceworld.md "Zvuk", P2): a sine with a short attack and
// release, synthesised, no recordings. The context is made on the announce tap (a user gesture).
let ac: AudioContext | null = null;

/** Opens (or resumes) the audio context; call from a tap. */
export function raceAudioWake(): void {
  try {
    const Ctor = window.AudioContext ?? (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
    if (!ac && Ctor) ac = new Ctor();
    void ac?.resume();
  } catch {
    ac = null;
  }
}

/** One tone of hz for ms. */
export function raceTone(hz: number, ms: number, volume = 0.18): void {
  if (!ac) return;
  try {
    const t0 = ac.currentTime, d = ms / 1000;
    const o = ac.createOscillator(), g = ac.createGain();
    o.type = 'sine';
    o.frequency.value = hz;
    g.gain.setValueAtTime(0, t0);
    g.gain.linearRampToValueAtTime(volume, t0 + 0.01);
    g.gain.setValueAtTime(volume, t0 + Math.max(0.01, d - 0.04));
    g.gain.linearRampToValueAtTime(0, t0 + d);
    o.connect(g).connect(ac.destination);
    o.start(t0);
    o.stop(t0 + d + 0.02);
  } catch {
    // Audio is decoration only.
  }
}
