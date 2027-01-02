import type { TuningQuality } from '../gen/tuning';

/** What one picture quality level allows (specs/quality.md "Úrovně"; v2 also the CPU items). */
export interface QualityLevel {
  readonly risograph: boolean;
  readonly castShadow: boolean;
  readonly surface: boolean;
  readonly haze: boolean;
  /** Life in the air and street details (specs/citylook.md v6, v7). */
  readonly life: boolean;
  readonly details: boolean;
  /** Ignored by client W (specs/quality.md "Klient W"). */
  readonly msaa: boolean;
  readonly dpr3d: number;
  readonly peds: number;
  readonly traffic: number;
  readonly trees: number;
  readonly maxSteps: number;
  readonly substeps: number;
  readonly pedsEvery: number;
}

/** The CPU guard (level −1), then levels 0–2. */
export function qualityLevels(q: TuningQuality): QualityLevel[] {
  return [q.guard, q.low, q.medium, q.full].map((l) => ({
    risograph: l.risograph, castShadow: l.castShadow, surface: l.surface, haze: l.haze, life: l.life, details: l.details, msaa: l.msaa, dpr3d: l.dpr3d,
    peds: l.peds, traffic: l.traffic, trees: l.trees, maxSteps: l.maxSteps, substeps: l.substeps, pedsEvery: l.pedsEvery,
  }));
}

/**
 * planck.js has no sub-steps (specs/quality.md "Klient W"): the velocity iterations scale with
 * `substeps / drive.substeps`, rounded, at least 1.
 */
export function velocityIterations(base: number, substeps: number, driveSubsteps: number): number {
  if (driveSubsteps <= 0) return base;
  return Math.max(1, Math.round((base * substeps) / driveSubsteps));
}

export const QUALITY_MAX = 2;
/** The CPU guard (specs/quality.md v2): below level 0, entered only automatically. */
export const QUALITY_GUARD = -1;

/** Adaptive picture quality (specs/quality.md): FPS windows of the game loop pick the level. */
export class Quality {
  private readonly levels: QualityLevel[];
  private level_: number;
  private forced_: number | null = null;
  private settleLeft: number;
  private clock = 0;
  private frames = 0;
  private sum = 0;
  private good = 0;
  private upAt: number | null = null;
  private noMoreUp = false;
  private decided = false;
  /** Called with every change of the effective level (auto or forced). */
  readonly listeners: Array<() => void> = [];
  /** Called with the auto level after each automatic change (the device memory). */
  onAutoLevel: ((level: number) => void) | null = null;

  constructor(readonly t: TuningQuality, start?: number) {
    this.levels = qualityLevels(t);
    this.level_ = clamp(start ?? t.startLevel);
    this.settleLeft = t.settleS;
  }

  /** The automatic level (without a forced one). */
  get level(): number {
    return this.level_;
  }

  /** The debug panel's forced level, null = Auto. */
  get forced(): number | null {
    return this.forced_;
  }

  set forced(v: number | null) {
    if (v === this.forced_) return;
    this.forced_ = v === null ? null : clamp(v);
    this.settle();
    this.notify();
  }

  get effective(): number {
    return this.forced_ ?? this.level_;
  }

  get current(): QualityLevel {
    return this.levels[this.effective + 1]!;
  }

  /** The CPU guard is on. */
  get guard(): boolean {
    return this.effective === QUALITY_GUARD;
  }

  /** FPS overlay label: `Q2`, `Q1*` (forced), `Q0!` (the CPU guard). */
  get label(): string {
    return this.guard ? 'Q0!' : `Q${this.effective}${this.forced_ !== null ? '*' : ''}`;
  }

  /** Starts a calm period (start, view or city change, resume, day/night, level change). */
  settle(): void {
    this.settleLeft = this.t.settleS;
    this.frames = 0;
    this.sum = 0;
  }

  /** One frame of the game loop; [dt] before the cut, [measuring] = not paused, visible. */
  frame(dt: number, measuring: boolean): void {
    if (!measuring || dt <= 0) return;
    if (this.settleLeft > 0) {
      this.settleLeft -= dt;
      return;
    }
    const t = this.t;
    this.clock += dt;
    this.frames++;
    this.sum += dt;
    if (this.sum < t.windowS) return;
    const fps = this.frames / this.sum, span = this.sum;
    this.frames = 0;
    this.sum = 0;
    if (!t.auto || this.forced_ !== null) return;
    if (fps < t.downFps) {
      this.good = 0;
      // From level 0 only a window under guard_fps enters the CPU guard (v2).
      if (this.level_ === QUALITY_GUARD || (this.level_ === 0 && fps >= t.guardFps)) return;
      if (this.upAt !== null && this.clock - this.upAt < t.relapseS) this.noMoreUp = true;
      this.change(this.level_ - 1);
    } else if (fps >= t.upFps) {
      this.good += span;
      if (this.good >= t.upAfterS && this.level_ < QUALITY_MAX && !this.noMoreUp) {
        this.good = 0;
        this.upAt = this.clock;
        this.change(this.level_ + 1);
      }
    } else {
      this.good = 0;
    }
  }

  /** The level stored on this device; ignored once auto has decided. */
  restore(saved: number): void {
    if (this.decided || saved === this.level_) return;
    this.level_ = clamp(saved);
    this.settle();
    this.notify();
  }

  private change(next: number): void {
    this.decided = true;
    this.level_ = next;
    this.settle();
    // The guard is decided again each run: it is stored as 0.
    this.onAutoLevel?.(Math.max(0, next));
    this.notify();
  }

  private notify(): void {
    for (const l of this.listeners) l();
  }
}

function clamp(v: number): number {
  return Math.max(0, Math.min(QUALITY_MAX, Math.trunc(v)));
}

/** W memory of the level (specs/quality.md "Paměť"). */
export const QUALITY_KEY = 'metropole:quality';

export interface QualityStore {
  getItem(k: string): string | null;
  setItem(k: string, v: string): void;
}

/** The level of a stored `{"level": n}`; null for anything else. */
export function parseQualityLevel(text: string | null): number | null {
  if (text === null) return null;
  try {
    const j = JSON.parse(text) as unknown;
    const n = j !== null && typeof j === 'object' ? (j as { level?: unknown }).level : undefined;
    return typeof n === 'number' && Number.isInteger(n) && n >= 0 && n <= QUALITY_MAX ? n : null;
  } catch {
    return null;
  }
}

export function readQuality(store: QualityStore | null): number | null {
  try {
    return parseQualityLevel(store?.getItem(QUALITY_KEY) ?? null);
  } catch {
    return null;
  }
}

export function writeQuality(store: QualityStore | null, level: number): void {
  try {
    store?.setItem(QUALITY_KEY, JSON.stringify({ level }));
  } catch {
    // Private mode or full storage: the next start begins at start_level.
  }
}

/** The run's [Quality]: starts at the stored level, writes every automatic change back. */
export function createQuality(t: TuningQuality, store: QualityStore | null): Quality {
  const q = new Quality(t, readQuality(store) ?? undefined);
  q.onAutoLevel = (l) => writeQuality(store, l);
  return q;
}
