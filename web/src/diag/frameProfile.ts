/** Parts of a game frame (specs/diag.md v2 "Rozpis snímku"), in the order of the spec table. */
export const FRAME_SECTIONS = [
  'input', 'box2d', 'traffic', 'trams', 'drive', 'police', 'hooks', 'coop', 'camera', 'stream', 'peds', 'hud',
  'world2d', 'world3d', 'overlays',
] as const;
export type FrameSection = (typeof FRAME_SECTIONS)[number];

const N = FRAME_SECTIONS.length;
const INDEX: Record<FrameSection, number> = Object.fromEntries(FRAME_SECTIONS.map((s, i) => [s, i])) as Record<FrameSection, number>;

/**
 * Main thread time per frame by section (client W: `performance.now()`, ms): a moving average (EMA)
 * and the maximum of the last window. Nothing is allocated per frame.
 */
export class FrameProfile {
  private readonly cur = new Float64Array(N);
  /** EMA and window max in ms, per section (index = FRAME_SECTIONS). */
  readonly avgMs = new Float64Array(N);
  readonly maxMs = new Float64Array(N);
  private readonly winMax = new Float64Array(N);
  /** The real frame interval (dt before any cut), ms. */
  frameAvgMs = 0;
  frameMaxMs = 0;
  private frameWin = 0;
  /** Fixed physics steps per frame and the sub-steps of the quality level. */
  stepsAvg = 0;
  stepsMax = 0;
  private stepsWin = 0;
  substeps = 0;
  /** Share of one core the radio synthesis takes (0..1), null = not running. */
  radioLoad: number | null = null;
  private clock = 0;
  private first = true;

  constructor(public ema = 0.05, public windowS = 2, private readonly clockMs: () => number = () => performance.now()) {}

  now(): number {
    return this.clockMs();
  }

  /** Adds [ms] to [s] in the current frame. */
  add(s: FrameSection, ms: number): void {
    const i = INDEX[s];
    this.cur[i] = this.cur[i]! + ms;
  }

  /** Adds the time since [since] (a value of [now]) to [s] and returns the new now. */
  lap(s: FrameSection, since: number): number {
    const t = this.clockMs();
    const i = INDEX[s];
    this.cur[i] = this.cur[i]! + t - since;
    return t;
  }

  avg(s: FrameSection): number {
    return this.avgMs[INDEX[s]]!;
  }

  max(s: FrameSection): number {
    return this.maxMs[INDEX[s]]!;
  }

  /** Closes a frame: [dtS] the real interval, [steps] the physics steps it ran. */
  endFrame(dtS: number, steps: number, substeps: number): void {
    const a = this.first ? 1 : this.ema;
    this.first = false;
    for (let i = 0; i < N; i++) {
      const ms = this.cur[i]!;
      this.avgMs[i] = this.avgMs[i]! + (ms - this.avgMs[i]!) * a;
      if (ms > this.winMax[i]!) this.winMax[i] = ms;
      this.cur[i] = 0;
    }
    const fms = dtS * 1000;
    this.frameAvgMs += (fms - this.frameAvgMs) * a;
    this.frameWin = Math.max(this.frameWin, fms);
    this.stepsAvg += (steps - this.stepsAvg) * a;
    this.stepsWin = Math.max(this.stepsWin, steps);
    this.substeps = substeps;
    this.clock += dtS;
    if (this.clock >= this.windowS) this.roll();
  }

  /** Drops the frame being measured (a paused frame). */
  discard(): void {
    this.cur.fill(0);
  }

  private roll(): void {
    this.clock = 0;
    for (let i = 0; i < N; i++) {
      this.maxMs[i] = this.winMax[i]!;
      this.winMax[i] = 0;
    }
    this.frameMaxMs = this.frameWin;
    this.stepsMax = this.stepsWin;
    this.frameWin = 0;
    this.stepsWin = 0;
  }

  /** Sections by average, most expensive first. */
  ranked(): FrameSection[] {
    return [...FRAME_SECTIONS].sort((a, b) => this.avgMs[INDEX[b]]! - this.avgMs[INDEX[a]]!);
  }
}
