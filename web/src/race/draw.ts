// Race drawing on the overlay canvas (specs/raceworld.md "Kreslení a HUD", P2): the track line
// with chevrons, the next checkpoint bar, the start with its grid and gantry, the lights, name
// tags of the computer drivers and edge arrows. CSS pixels, like the navigation line.
import { tokens } from '../gen/tokens';
import type { Tuning } from '../gen/tuning';
import { edgeArrow } from '../phone/nav';
import type { CameraRig } from '../render/worldView';
import type { AiPose } from './session';
import { layerGroup, type TrackDef, type TrackGeom } from './track';
import { turnAhead, type RaceTurn } from './turns';

type Ctx = CanvasRenderingContext2D;

export interface DrawFrame {
  ctx: Ctx;
  w: number;
  h: number;
  rig: CameraRig;
  tuning: Tuning;
}

/** Vertices of the line from s0 to s1 (s1 > s0, may pass the start) in the layer group, split by groups. */
export function lineRuns(g: TrackGeom, s0: number, s1: number, group: number): number[][] {
  const runs: number[][] = [];
  let cur: number[] | null = null;
  const L = g.length;
  const push = (x: number, y: number, layer: number): void => {
    if (layerGroup(layer) !== group) {
      cur = null;
      return;
    }
    if (!cur) runs.push((cur = []));
    cur.push(x, y);
  };
  const a = g.at(s0);
  push(a.x, a.y, a.layer);
  // Vertices strictly between s0 and s1 (the lap may wrap past the start).
  let base = Math.floor(s0 / L) * L;
  let i = g.segAt(s0);
  for (let guard = 0; guard <= 2 * g.n; guard++) {
    const v = base + g.cum[i + 1]!;
    if (v >= s1) break;
    const j = (i + 1) % g.n;
    push(g.x[j]!, g.y[j]!, g.layer[i]!);
    i++;
    if (i >= g.n) {
      i = 0;
      base += L;
    }
  }
  const b = g.at(s1);
  push(b.x, b.y, b.layer);
  return runs;
}

function strokeRuns(f: DrawFrame, runs: number[][], color: string, widthPx: number): void {
  const { ctx, w, h, rig, tuning } = f;
  ctx.strokeStyle = color;
  ctx.lineWidth = widthPx;
  ctx.lineCap = ctx.lineJoin = 'round';
  ctx.beginPath();
  for (const r of runs) {
    for (let k = 0; k + 1 < r.length; k += 2) {
      const p = rig.toScreen(r[k]!, r[k + 1]!, w, h, tuning);
      if (k === 0) ctx.moveTo(p.x, p.y);
      else ctx.lineTo(p.x, p.y);
    }
  }
  ctx.stroke();
}

/** Pixels per metre at the drawn scale (as the navigation line). */
export const ppm = (f: DrawFrame): number => f.w / f.rig.viewWidth;

/**
 * The track line: fully `line_ahead_m` ahead of `from` (the player's projection, or the start
 * line), the rest of the lap faint; chevrons every `chevron_m` on the full part.
 */
export function drawTrackLine(f: DrawFrame, d: TrackDef, from: number, layer: number): void {
  const r = f.tuning.race, g = d.geom, L = g.length;
  const group = layerGroup(layer);
  const ahead = Math.min(r.lineAheadM, L - 1);
  const wpx = Math.max(3, r.lineWidthM * ppm(f));
  strokeRuns(f, lineRuns(g, from + ahead, from + L, group), tokens.colorRaceLineFar, wpx);
  strokeRuns(f, lineRuns(g, from, from + ahead, group), tokens.colorRaceLine, wpx);
  // Chevrons in the driving direction.
  const { ctx, w, h, rig, tuning } = f;
  const size = Math.max(4, wpx * 0.9);
  ctx.fillStyle = tokens.colorRaceChevron;
  const first = Math.ceil(from / r.chevronM) * r.chevronM;
  for (let s = first; s < from + ahead; s += r.chevronM) {
    const p = g.at(s);
    if (layerGroup(p.layer) !== group) continue;
    const a = rig.toScreen(p.x, p.y, w, h, tuning);
    const b = rig.toScreen(p.x + p.dirX, p.y + p.dirY, w, h, tuning);
    const ang = Math.atan2(b.y - a.y, b.x - a.x);
    ctx.save();
    ctx.translate(a.x, a.y);
    ctx.rotate(ang);
    ctx.beginPath();
    ctx.moveTo(size * 0.6, 0);
    ctx.lineTo(-size * 0.5, size * 0.55);
    ctx.lineTo(-size * 0.2, 0);
    ctx.lineTo(-size * 0.5, -size * 0.55);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }
}

/** A bar across the road at a checkpoint. */
export function drawCpBar(f: DrawFrame, c: TrackDef['cps'][number], color: string): void {
  const { ctx, w, h, rig, tuning } = f;
  const nx = -c.dirY, ny = c.dirX, hw = c.halfWidth;
  const a = rig.toScreen(c.x + nx * hw, c.y + ny * hw, w, h, tuning);
  const b = rig.toScreen(c.x - nx * hw, c.y - ny * hw, w, h, tuning);
  ctx.strokeStyle = color;
  ctx.lineWidth = Math.max(4, 1.2 * ppm(f));
  ctx.lineCap = 'butt';
  ctx.beginPath();
  ctx.moveTo(a.x, a.y);
  ctx.lineTo(b.x, b.y);
  ctx.stroke();
}

/** World quad (centre, forward unit, half length along, half width across) to a screen path. */
function quad(f: DrawFrame, cx: number, cy: number, fx: number, fy: number, hl: number, hw: number): void {
  const { ctx, w, h, rig, tuning } = f;
  const nx = -fy, ny = fx;
  const pts = [[hl, hw], [hl, -hw], [-hl, -hw], [-hl, hw]].map(([a, b]) => rig.toScreen(cx + fx * a! + nx * b!, cy + fy * a! + ny * b!, w, h, tuning));
  ctx.beginPath();
  pts.forEach((p, i) => (i === 0 ? ctx.moveTo(p.x, p.y) : ctx.lineTo(p.x, p.y)));
  ctx.closePath();
}

/**
 * Start and finish: a chequered strip across the road, the grid slots and the gantry with the
 * five lights (`lights` on, 0–5).
 */
export function drawStart(f: DrawFrame, d: TrackDef, lights: number, layer: number): void {
  const c = d.cps[0]!;
  if (layerGroup(c.layer) !== layerGroup(layer)) return;
  const { ctx } = f;
  // Across the approach to the line (the grid is behind it; the lap may turn right at the line).
  const inn = d.geom.at(d.geom.length - 0.5);
  const fx = inn.dirX, fy = inn.dirY, nx = -fy, ny = fx;
  const hw = c.halfWidth, cell = 1;
  const n = Math.max(2, Math.round((2 * hw) / cell));
  for (let row = 0; row < 2; row++) {
    for (let i = 0; i < n; i++) {
      const off = -hw + (i + 0.5) * ((2 * hw) / n);
      ctx.fillStyle = (i + row) % 2 ? tokens.colorRaceStartDark : tokens.colorRaceStart;
      quad(f, c.x + nx * off + fx * (row - 0.5) * cell, c.y + ny * off + fy * (row - 0.5) * cell, fx, fy, cell / 2, hw / n);
      ctx.fill();
    }
  }
  // Grid slots.
  const t = f.tuning, hl = (t.traffic.carLengthM * t.carScale) / 2 + 0.4, hwc = (t.traffic.carWidthM * t.carScale) / 2 + 0.3;
  ctx.strokeStyle = tokens.colorRaceStart;
  ctx.lineWidth = Math.max(1.5, 0.25 * ppm(f));
  for (const g of d.grid) {
    quad(f, g.x, g.y, Math.cos(g.heading), Math.sin(g.heading), hl, hwc);
    ctx.stroke();
  }
  // Gantry: a bar over the line with five lights.
  const gx = c.x - fx * 1.5, gy = c.y - fy * 1.5;
  ctx.fillStyle = tokens.colorRaceStartDark;
  quad(f, gx, gy, fx, fy, 0.5, hw + 0.8);
  ctx.fill();
  for (let i = 0; i < 5; i++) {
    const off = (i - 2) * Math.min(1.6, (2 * hw) / 6);
    const p = f.rig.toScreen(gx + nx * off, gy + ny * off, f.w, f.h, f.tuning);
    ctx.fillStyle = i < lights ? tokens.colorRaceLightOn : tokens.colorRaceLightOff;
    ctx.beginPath();
    ctx.arc(p.x, p.y, Math.max(2.5, 0.45 * ppm(f)), 0, 2 * Math.PI);
    ctx.fill();
  }
}

/** The five lights big at the top of the screen while they count down. */
export function drawLightsHud(f: DrawFrame, lights: number): void {
  const { ctx, w, h } = f;
  const r = Math.min(26, w / 18), gap = r * 0.6;
  const total = 5 * 2 * r + 4 * gap;
  const x0 = (w - total) / 2 + r, y = Math.max(h * 0.22, 120);
  ctx.fillStyle = tokens.colorRacePill;
  ctx.beginPath();
  ctx.roundRect(x0 - r - gap, y - r - gap, total + 2 * gap, 2 * r + 2 * gap, r);
  ctx.fill();
  for (let i = 0; i < 5; i++) {
    ctx.fillStyle = i < lights ? tokens.colorRaceLightOn : tokens.colorRaceLightOff;
    ctx.beginPath();
    ctx.arc(x0 + i * (2 * r + gap), y, r, 0, 2 * Math.PI);
    ctx.fill();
  }
}

/** Name tags over the computer drivers in the player's layer group within race.label_m. */
export function drawAiLabels(f: DrawFrame, ais: readonly AiPose[], names: readonly string[], tag: string, car: { x: number; y: number; layer: number }): void {
  const { ctx, w, h, rig, tuning } = f;
  const lim = tuning.race.labelM;
  ctx.font = `700 ${tokens.fontLabel}px system-ui, sans-serif`;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'bottom';
  for (const a of ais) {
    if (a.hidden || layerGroup(a.layer) !== layerGroup(car.layer)) continue;
    if (Math.hypot(a.x - car.x, a.y - car.y) > lim) continue;
    const p = rig.toScreen(a.x, a.y, w, h, tuning);
    const text = `${names[a.k] ?? a.id} · ${tag}`;
    const tw = ctx.measureText(text).width + 10;
    const y = p.y - Math.max(14, 2.2 * ppm(f));
    ctx.fillStyle = tokens.colorRaceAi;
    ctx.beginPath();
    ctx.roundRect(p.x - tw / 2, y - tokens.fontLabel - 4, tw, tokens.fontLabel + 6, 6);
    ctx.fill();
    ctx.fillStyle = tokens.colorRaceAiInk;
    ctx.fillText(text, p.x, y);
  }
}

/** An arrow at the screen edge towards a world point (as the navigation arrow). */
export function drawEdgeArrow(f: DrawFrame, x: number, y: number, color: string): void {
  const { ctx, w, h, rig, tuning } = f;
  const p = rig.toScreen(x, y, w, h, tuning);
  const a = edgeArrow(p.x, p.y, w, h, tuning.nav.arrowMarginPx, w * tuning.carAnchor.x, h * tuning.carAnchor.y);
  if (!a) return;
  const s = tuning.nav.arrowPx * 0.8;
  ctx.save();
  ctx.translate(a.x, a.y);
  ctx.rotate(a.angle);
  ctx.fillStyle = color;
  ctx.beginPath();
  ctx.moveTo(s, 0);
  ctx.lineTo(-s * 0.7, s * 0.8);
  ctx.lineTo(-s * 0.3, 0);
  ctx.lineTo(-s * 0.7, -s * 0.8);
  ctx.closePath();
  ctx.fill();
  ctx.restore();
}

/** A straight line from the car to a point and an arrow head there (missed checkpoint, way back). */
export function drawPointer(f: DrawFrame, from: { x: number; y: number }, to: { x: number; y: number }, color: string): void {
  const { ctx, w, h, rig, tuning } = f;
  const a = rig.toScreen(from.x, from.y, w, h, tuning), b = rig.toScreen(to.x, to.y, w, h, tuning);
  ctx.strokeStyle = color;
  ctx.lineWidth = Math.max(3, 0.8 * ppm(f));
  ctx.setLineDash([10, 8]);
  ctx.beginPath();
  ctx.moveTo(a.x, a.y);
  ctx.lineTo(b.x, b.y);
  ctx.stroke();
  ctx.setLineDash([]);
  drawEdgeArrow(f, to.x, to.y, color);
}

/** Smoke over a wrecked car (no fire, R7): a few grey puffs rising with time. */
export function drawSmoke(f: DrawFrame, x: number, y: number, t: number): void {
  const { ctx, w, h, rig, tuning } = f;
  const p = rig.toScreen(x, y, w, h, tuning);
  const k = ppm(f);
  ctx.fillStyle = tokens.colorRaceWrecked;
  for (let i = 0; i < 4; i++) {
    const ph = (t * 0.7 + i / 4) % 1;
    ctx.globalAlpha = 0.5 * (1 - ph);
    ctx.beginPath();
    ctx.arc(p.x + Math.sin(i * 2.1 + t) * k * 0.6, p.y - ph * k * 4, k * (0.8 + ph * 1.4), 0, 2 * Math.PI);
    ctx.fill();
  }
  ctx.globalAlpha = 1;
}

/** Striped barriers across the wrong exits of the junctions ahead of `from` (spec "Odbočky"). */
export function drawBarriers(f: DrawFrame, turns: readonly RaceTurn[], length: number, from: number, layer: number): void {
  const r = f.tuning.race;
  for (const u of turns) {
    if (turnAhead(u, length, from) > r.barrierAheadM) continue;
    for (const x of u.exits) {
      if (layerGroup(x.layer) !== layerGroup(layer)) continue;
      const n = Math.max(3, Math.round((2 * x.halfWidth) / r.barrierStripeM)), hw = x.halfWidth / n;
      for (let i = 0; i < n; i++) {
        const off = -x.halfWidth + (2 * i + 1) * hw;
        quad(f, x.x - x.dirY * off, x.y + x.dirX * off, x.dirX, x.dirY, r.barrierDepthM / 2, hw);
        f.ctx.fillStyle = i % 2 ? tokens.colorRaceBarrierAlt : tokens.colorRaceBarrier;
        f.ctx.fill();
      }
    }
  }
}
