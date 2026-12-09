/**
 * Controller source of client W (specs/gamepad.md v1 "Ve hře (P1)"): `navigator.getGamepads()` once
 * per frame of the game loop (the browser returns a snapshot, not a live object), the first
 * connected pad with `mapping === "standard"`; others are ignored. Values go out in per mille with
 * the Y axes turned up-positive, buttons 0..15 (16 = Home is never read).
 */

/** The slice of the W3C Gamepad the source reads (a fake in tests). */
export interface PadLike {
  readonly id: string;
  readonly connected: boolean;
  readonly mapping: string;
  readonly axes: readonly number[];
  readonly buttons: readonly { readonly value: number; readonly pressed: boolean }[];
}

/** One frame of the controller in module units. */
export interface RawPad {
  id: string;
  /** lx, ly, rx, ry in −1000..1000, right and up positive. */
  axes: number[];
  /** b0..b15 in 0..1000. */
  buttons: number[];
}

export type PadEvent = 'connected' | 'disconnected' | null;

/** v (−1..1) → per mille, rounded and clamped; never −0. */
export function perMille(v: number | undefined, lo = -1000): number {
  if (v === undefined || !Number.isFinite(v)) return 0;
  const r = Math.round(v * 1000);
  return Math.min(1000, Math.max(lo, r)) || 0;
}

/** Module input of one standard pad (Y axes inverted: W3C has up negative). */
export function readPad(p: PadLike): RawPad {
  const a = p.axes;
  const buttons: number[] = [];
  for (let i = 0; i < 16; i++) {
    const b = p.buttons[i];
    const v = b ? perMille(b.value, 0) : 0;
    // A digital button may report pressed with value 0 on some drivers.
    buttons.push(b && b.pressed && v === 0 ? 1000 : v);
  }
  return { id: p.id, axes: [perMille(a[0]), perMille(-(a[1] ?? 0)), perMille(a[2]), perMille(-(a[3] ?? 0))], buttons };
}

/** The first connected pad with the standard mapping, or null. */
export function pickPad(pads: readonly (PadLike | null | undefined)[] | null | undefined): PadLike | null {
  if (!pads) return null;
  for (const p of pads) if (p && p.connected && p.mapping === 'standard') return p;
  return null;
}

/** A frame of zeros (the step sent when the pad is gone, specs/gamepad.md "Hraniční případy"). */
export function idlePad(): RawPad {
  return { id: '', axes: [0, 0, 0, 0], buttons: new Array<number>(16).fill(0) };
}

/**
 * Polls the pads; keeps the connected state with the grace for short drop-outs
 * (`gamepad.disconnect_grace_s`): `connected` once a pad shows up, `disconnected` after it has been
 * gone for longer than the grace. During the grace `poll` returns null (the module steps with zeros).
 */
export class GamepadSource {
  /** A pad is (or within the grace was) connected. */
  connected = false;
  /** Id of the pad last read. */
  id = '';
  private goneS = 0;

  constructor(
    private readonly getPads: () => readonly (PadLike | null | undefined)[] | null | undefined,
    private readonly graceS: number,
  ) {}

  /** The browser source; null without the Gamepad API. */
  static browser(graceS: number): GamepadSource | null {
    if (typeof navigator === 'undefined' || typeof navigator.getGamepads !== 'function') return null;
    return new GamepadSource(() => {
      try {
        return navigator.getGamepads() as unknown as readonly (PadLike | null)[];
      } catch {
        return null;
      }
    }, graceS);
  }

  /** Once per frame with the real frame time (s). */
  poll(dt: number): { pad: RawPad | null; event: PadEvent } {
    const p = pickPad(this.getPads());
    if (p) {
      this.goneS = 0;
      this.id = p.id;
      const event: PadEvent = this.connected ? null : 'connected';
      this.connected = true;
      return { pad: readPad(p), event };
    }
    if (!this.connected) return { pad: null, event: null };
    this.goneS += dt;
    if (this.goneS > this.graceS) {
      this.connected = false;
      this.goneS = 0;
      return { pad: null, event: 'disconnected' };
    }
    return { pad: null, event: null };
  }
}
