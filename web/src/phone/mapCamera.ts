import type { TuningPhone } from '../gen/tuning';

export interface MapFit {
  s: number;
  ox: number;
  oy: number;
}

/** Fits the bounds of a ring into w × h with padding; north up. */
export function mapFit(ring: ArrayLike<number>, w: number, h: number, pad: number): MapFit {
  const [x0, y0, x1, y1] = bounds(ring);
  if (!Number.isFinite(x0)) return { s: 1, ox: w / 2, oy: h / 2 };
  const s = Math.min((w - 2 * pad) / Math.max(1, x1 - x0), (h - 2 * pad) / Math.max(1, y1 - y0));
  // screen = (x * s + ox, -y * s + oy), centred.
  return { s, ox: w / 2 - ((x0 + x1) / 2) * s, oy: h / 2 + ((y0 + y1) / 2) * s };
}

function bounds(ring: ArrayLike<number>): [number, number, number, number] {
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
  for (let i = 0; i + 1 < ring.length; i += 2) {
    x0 = Math.min(x0, ring[i]!);
    x1 = Math.max(x1, ring[i]!);
    y0 = Math.min(y0, ring[i + 1]!);
    y1 = Math.max(y1, ring[i + 1]!);
  }
  return [x0, y0, x1, y1];
}

const clampAxis = (c: number, a: number, b: number, half: number): number =>
  b - a <= 2 * half ? (a + b) / 2 : Math.min(b - half, Math.max(a + half, c));

/**
 * Zoom and pan of the Map with the controller (specs/phone.md v11); mirrors
 * packages/feed_hub/lib/src/map_camera.dart. The wanted centre starts at the player and is clamped
 * per axis so the city keeps covering the view; zoom 1 = the whole city.
 */
export class MapCamera {
  zoom = 1;
  private readonly b: [number, number, number, number];

  constructor(
    private readonly ring: ArrayLike<number>, public cx: number, public cy: number,
    private readonly t: Pick<TuningPhone, 'mapPaddingPx' | 'mapZoomMax' | 'mapZoomRate' | 'mapPanPxS'>,
  ) {
    this.b = bounds(ring);
  }

  private centre(w: number, h: number, s: number): [number, number] {
    const [x0, y0, x1, y1] = this.b, pad = this.t.mapPaddingPx;
    return [clampAxis(this.cx, x0, x1, (w / 2 - pad) / s), clampAxis(this.cy, y0, y1, (h / 2 - pad) / s)];
  }

  /** The transform of a w × h view: screen = (x·s + ox, −y·s + oy), like [mapFit]. */
  fit(w: number, h: number): MapFit {
    const f = mapFit(this.ring, w, h, this.t.mapPaddingPx);
    if (this.zoom <= 1 || !Number.isFinite(this.b[0])) return f;
    const s = f.s * this.zoom;
    const [x, y] = this.centre(w, h, s);
    return { s, ox: w / 2 - x * s, oy: h / 2 + y * s };
  }

  /** Fingers moved the map by (dx, dy) px and stretched it `k` times round (x, y) px: what was under them stays there. */
  touch(w: number, h: number, x: number, y: number, dx: number, dy: number, k: number): void {
    if (!Number.isFinite(this.b[0])) return;
    const f = this.fit(w, h);
    const mx = (x - dx - f.ox) / f.s, my = -(y - dy - f.oy) / f.s;
    this.zoom = Math.min(this.t.mapZoomMax, Math.max(1, this.zoom * k));
    const s = mapFit(this.ring, w, h, this.t.mapPaddingPx).s * this.zoom;
    this.cx = mx - (x - w / 2) / s;
    this.cy = my + (y - h / 2) / s;
    [this.cx, this.cy] = this.centre(w, h, s);
  }

  /** One frame: [zoomIn], [zoomOut] 0..1 (triggers), the stick sum (px right, py up); true = the view changed. */
  step(dt: number, w: number, h: number, zoomIn: number, zoomOut: number, px: number, py: number): boolean {
    const t = this.t;
    if (!Number.isFinite(this.b[0]) || w <= 2 * t.mapPaddingPx || h <= 2 * t.mapPaddingPx) return false;
    const z0 = this.zoom, x0 = this.cx, y0 = this.cy;
    if (zoomIn !== zoomOut) this.zoom = Math.min(t.mapZoomMax, Math.max(1, this.zoom * t.mapZoomRate ** ((zoomIn - zoomOut) * dt)));
    const l = Math.hypot(px, py);
    if (l > 0 && this.zoom > 1) {
      const k = (t.mapPanPxS * dt) / Math.max(1, l), s = mapFit(this.ring, w, h, t.mapPaddingPx).s * this.zoom;
      const [x, y] = this.centre(w, h, s);
      this.cx = x + (px * k) / s;
      this.cy = y + (py * k) / s;
      [this.cx, this.cy] = this.centre(w, h, s);
    }
    return this.zoom !== z0 || this.cx !== x0 || this.cy !== y0;
  }
}
