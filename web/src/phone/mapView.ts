import type { Spots } from '../gen/pb/citypack_pb';
import { tokens } from '../gen/tokens';
import { h } from '../minigames/dom';
import type { TuningPhone } from '../gen/tuning';
import type { RoadGraph } from '../world/model';
import { padHooks } from '../gamepad/focus';
import { MapCamera, mapFit } from './mapCamera';
import type { MapNatureSource } from './mapNature';

/** The Map app (specs/phone.md "Mapa"): north-up overview of kept roads, spots, player and route. */
export interface MapViewEnv {
  graph: RoadGraph;
  spots: Spots;
  /** City area ring, metres (interleaved). */
  area: Float32Array;
  phone: TuningPhone;
  player: () => { x: number; y: number; heading: number };
  route: () => number[];
  target: () => string | null;
  /** Extra points (metres, colour, optional name) over the spots, e.g. a ringing booth (specs/booths.md) or a peer (specs/coop.md). */
  extra?: () => Array<{ x: number; y: number; color: string; label?: string }>;
  /** Water, parks and their names (specs/nature.md "mapa v telefonu"); absent without nature. */
  nature?: MapNatureSource | null;
  /** Extra lines under the spots (metres, interleaved), e.g. race track outlines (specs/raceworld.md). */
  lines?: () => Array<{ pts: ArrayLike<number>; color: string; widthPx: number }>;
  /** A tap on the map (world metres, and the tap radius in metres); true = handled. */
  tap?: (x: number, y: number, radiusM: number) => boolean;
  /** The faster and the shorter way to the target (specs/artery.md v2); null = nothing to choose. */
  routes?: () => Array<{ text: string; on: boolean; pick: () => void }> | null;
  /** The daily Shortcut (specs/artery.md v3); null = not now. */
  offer?: () => { text: string; pick: () => void } | null;
}

/** Label sizes on the map by area (presentation): big bodies get the bigger font. */
const LABEL_PX = [[1_000_000, 12], [100_000, 11], [0, 10]] as const;

export function mountMap(host: HTMLElement, env: MapViewEnv): () => void {
  const canvas = document.createElement('canvas');
  canvas.className = 'phone-map';
  host.append(canvas);
  const ctx = canvas.getContext('2d')!;
  let roads: Path2D | null = null;
  let arteries: Path2D | null = null;
  // The transform of this frame, and the whole-city one the cached layers are built in.
  let fit = { s: 1, ox: 0, oy: 0 };
  let base = fit;
  const start = env.player();
  const camera = new MapCamera(env.area, start.x, start.y, env.phone);
  let w = 0, hgt = 0;
  // The nature fill layer is drawn once per layout and data version into its own canvas.
  const fill = document.createElement('canvas');
  // The same layer as paths, drawn directly while zoomed in (the canvas would blur).
  let fillPaths: Array<{ path: Path2D; color: string; water: boolean }> = [];
  let fillVersion = -1;
  env.nature?.start();

  const layout = (): void => {
    const r = canvas.getBoundingClientRect();
    const dpr = Math.min(window.devicePixelRatio || 1, 3);
    if (r.width === w && r.height === hgt) return;
    fillVersion = -1;
    w = r.width;
    hgt = r.height;
    canvas.width = Math.max(1, Math.round(w * dpr));
    canvas.height = Math.max(1, Math.round(hgt * dpr));
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    fit = base = mapFit(env.area, w, hgt, env.phone.mapPaddingPx);
    roads = new Path2D();
    arteries = new Path2D();
    for (const e of env.graph.edges) {
      if (!e.kept) continue;
      for (let i = 0; i < e.pointCount; i++) {
        const x = e.pts[2 * i]! * fit.s + fit.ox, y = -e.pts[2 * i + 1]! * fit.s + fit.oy;
        const p = e.artery ? arteries : roads;
        if (i === 0) p.moveTo(x, y);
        else p.lineTo(x, y);
      }
    }
  };

  const sx = (x: number): number => x * fit.s + fit.ox;
  const sy = (y: number): number => -y * fit.s + fit.oy;

  const natureFill = (): void => {
    const n = env.nature?.data;
    if (!n || n.version === fillVersion) return;
    fillVersion = n.version;
    fill.width = canvas.width;
    fill.height = canvas.height;
    const f = fill.getContext('2d')!;
    f.setTransform(canvas.width / Math.max(w, 1), 0, 0, canvas.height / Math.max(hgt, 1), 0, 0);
    fillPaths = [];
    const masses = (list: typeof n.wood, col: string): void => {
      const p = new Path2D();
      for (const m of list) {
        let start = 0;
        for (const end of m.ends) {
          for (let i = start; i < end; i++) {
            const x = sx(m.xy[2 * i]!), y = sy(m.xy[2 * i + 1]!);
            if (i === start) p.moveTo(x, y);
            else p.lineTo(x, y);
          }
          p.closePath();
          start = end;
        }
      }
      fillPaths.push({ path: p, color: col, water: false });
    };
    masses(n.park, tokens.colorGreenParkland);
    masses(n.wood, tokens.colorGreenWood);
    const p = new Path2D();
    for (const t of n.water) {
      for (let i = 0; i + 5 < t.length; i += 6) {
        p.moveTo(sx(t[i]!), sy(t[i + 1]!));
        p.lineTo(sx(t[i + 2]!), sy(t[i + 3]!));
        p.lineTo(sx(t[i + 4]!), sy(t[i + 5]!));
        p.closePath();
      }
    }
    fillPaths.push({ path: p, color: tokens.colorWaterRiver, water: true });
    paintFill(f, 1);
  };
  const paintFill = (f: CanvasRenderingContext2D, k: number): void => {
    for (const { path, color, water } of fillPaths) {
      f.fillStyle = f.strokeStyle = color;
      f.fill(path, water ? 'nonzero' : 'evenodd');
      // A thin stroke closes the hairline gaps between triangles.
      f.lineWidth = 0.6 / k;
      if (water) f.stroke(path);
    }
  };

  /** Names by area, biggest first; a name that would overlap one already drawn is skipped. */
  const natureLabels = (): void => {
    const n = env.nature?.data;
    if (!n || n.labels.length === 0) return;
    const boxes: Array<[number, number, number, number]> = [];
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    for (const l of n.labels) {
      const x = sx(l.x), y = sy(l.y);
      if (x < 0 || y < 0 || x > w || y > hgt) continue;
      const px = LABEL_PX.find(([a]) => l.area >= a)![1];
      ctx.font = `${l.water ? 'italic ' : ''}600 ${px}px system-ui, sans-serif`;
      const tw = ctx.measureText(l.name).width / 2 + 2, th = px / 2 + 1;
      if (x - tw < 0 || x + tw > w) continue;
      if (boxes.some(([x0, y0, x1, y1]) => x + tw > x0 && x - tw < x1 && y + th > y0 && y - th < y1)) continue;
      boxes.push([x - tw, y - th, x + tw, y + th]);
      ctx.fillStyle = l.water ? tokens.colorWaterLine : tokens.colorGreenWood;
      ctx.fillText(l.name, x, y);
    }
  };

  const draw = (): void => {
    layout();
    fit = base;
    ctx.fillStyle = tokens.colorPhoneMapLand;
    ctx.fillRect(0, 0, w, hgt);
    if (env.nature) natureFill();
    // The cached layers are scaled from the whole city to the zoomed view.
    fit = camera.fit(w, hgt);
    const k = fit.s / base.s;
    const zoomed = k > 1.001;
    if (env.nature && !zoomed) {
      ctx.save();
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.drawImage(fill, 0, 0);
      ctx.restore();
    }
    ctx.save();
    ctx.translate(fit.ox - base.ox * k, fit.oy - base.oy * k);
    ctx.scale(k, k);
    if (env.nature && zoomed) paintFill(ctx, k);
    ctx.strokeStyle = tokens.colorPhoneMapRoad;
    ctx.lineWidth = 1 / k;
    if (roads) ctx.stroke(roads);
    if (arteries) {
      ctx.strokeStyle = tokens.colorPhoneMapArtery;
      ctx.lineWidth = env.phone.mapArteryPx / k;
      ctx.stroke(arteries);
    }
    ctx.restore();
    const route = env.route();
    if (route.length >= 4) {
      ctx.strokeStyle = tokens.colorUiRouteArrow;
      ctx.lineWidth = env.phone.mapRoutePx;
      ctx.lineJoin = ctx.lineCap = 'round';
      ctx.beginPath();
      for (let i = 0; i + 1 < route.length; i += 2) {
        if (i === 0) ctx.moveTo(sx(route[i]!), sy(route[i + 1]!));
        else ctx.lineTo(sx(route[i]!), sy(route[i + 1]!));
      }
      ctx.stroke();
    }
    for (const l of env.lines?.() ?? []) {
      ctx.strokeStyle = l.color;
      ctx.lineWidth = l.widthPx;
      ctx.lineJoin = ctx.lineCap = 'round';
      ctx.beginPath();
      for (let i = 0; i + 1 < l.pts.length; i += 2) {
        if (i === 0) ctx.moveTo(sx(l.pts[i]!), sy(l.pts[i + 1]!));
        else ctx.lineTo(sx(l.pts[i]!), sy(l.pts[i + 1]!));
      }
      ctx.stroke();
    }
    natureLabels();
    const target = env.target();
    for (const s of env.spots.items) {
      // Only a ringing booth shows, as an extra point; photo spots are extra points in their colour.
      if (s.kind === 'booth' || s.kind === 'photo') continue;
      const r = env.phone.mapSpotPx * (s.id === target ? 1.6 : 1);
      ctx.fillStyle = s.minigame ? tokens.colorPhoneMapGame : tokens.colorPhoneMapSpot;
      ctx.beginPath();
      ctx.arc(sx(s.x / 10), sy(s.y / 10), s.minigame ? r : r * 0.7, 0, 2 * Math.PI);
      ctx.fill();
    }
    for (const e of env.extra?.() ?? []) {
      ctx.fillStyle = e.color;
      ctx.beginPath();
      ctx.arc(sx(e.x), sy(e.y), env.phone.mapSpotPx * 1.6, 0, 2 * Math.PI);
      ctx.fill();
      if (e.label) {
        ctx.font = '600 10px system-ui, sans-serif';
        ctx.textAlign = 'left';
        ctx.textBaseline = 'middle';
        ctx.strokeStyle = tokens.colorPhoneMapLand;
        ctx.lineWidth = 3;
        ctx.strokeText(e.label, sx(e.x) + env.phone.mapSpotPx * 2.2, sy(e.y));
        ctx.fillText(e.label, sx(e.x) + env.phone.mapSpotPx * 2.2, sy(e.y));
      }
    }
    const p = env.player(), pr = env.phone.mapPlayerPx;
    ctx.save();
    ctx.translate(sx(p.x), sy(p.y));
    ctx.rotate(-p.heading);
    ctx.fillStyle = tokens.colorPhoneMapPlayer;
    ctx.beginPath();
    ctx.moveTo(pr * 1.4, 0);
    ctx.lineTo(-pr, pr);
    ctx.lineTo(-pr * 0.4, 0);
    ctx.lineTo(-pr, -pr);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  };

  let lastDraw = 0;
  // Fingers and the mouse (specs/phone.md "Přiblížení a posun prstem").
  const fingers = new Map<number, { x: number; y: number }>();
  let moved = 0;
  const middle = (): { x: number; y: number; d: number } => {
    const p = [...fingers.values()], a = p[0]!, b = p[1] ?? a;
    return { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2, d: Math.hypot(a.x - b.x, a.y - b.y) };
  };
  const at = (e: PointerEvent | WheelEvent): { x: number; y: number } => {
    const r = canvas.getBoundingClientRect();
    return { x: e.clientX - r.left, y: e.clientY - r.top };
  };
  canvas.addEventListener('pointerdown', (e) => {
    if (fingers.size === 0) moved = 0;
    fingers.set(e.pointerId, at(e));
    canvas.setPointerCapture(e.pointerId);
  });
  canvas.addEventListener('pointermove', (e) => {
    if (!fingers.has(e.pointerId)) return;
    const a = middle();
    fingers.set(e.pointerId, at(e));
    const b = middle();
    moved += Math.hypot(b.x - a.x, b.y - a.y) + Math.abs(b.d - a.d);
    if (moved <= 8) return;
    camera.touch(w, hgt, b.x, b.y, b.x - a.x, b.y - a.y, fingers.size > 1 && a.d > 1 ? b.d / a.d : 1);
    lastDraw = 0;
  });
  const lift = (e: PointerEvent): void => void fingers.delete(e.pointerId);
  canvas.addEventListener('pointerup', lift);
  canvas.addEventListener('pointercancel', lift);
  canvas.addEventListener('wheel', (e) => {
    e.preventDefault();
    const p = at(e);
    camera.touch(w, hgt, p.x, p.y, 0, 0, Math.exp(-e.deltaY / 400));
    lastDraw = 0;
  }, { passive: false });
  canvas.addEventListener('click', (e) => {
    if (!env.tap || moved > 8) return;
    const r = canvas.getBoundingClientRect();
    const px = e.clientX - r.left, py = e.clientY - r.top;
    env.tap((px - fit.ox) / fit.s, -(py - fit.oy) / fit.s, env.phone.mapSpotPx * 4 / Math.max(fit.s, 1e-6));
  });
  let raf = 0;
  // Controller (specs/phone.md v11): triggers zoom, both sticks pan; a change draws the next frame.
  padHooks(canvas, {
    analog: (a) => {
      if (camera.step(a.dt, w, hgt, a.zoomIn, a.zoomOut, a.x, a.y)) lastDraw = 0;
      return true;
    },
  });
  const loop = (now: number): void => {
    if (now - lastDraw > 100) {
      lastDraw = now;
      draw();
    }
    raf = requestAnimationFrame(loop);
  };
  raf = requestAnimationFrame(loop);
  // Two ways to the target: the game stands still under the phone, so once per opening is enough.
  const bar = h('div.map-routes', {});
  const showRoutes = (): void => {
    const list = env.routes?.() ?? null;
    bar.replaceChildren(...(list ?? []).map((r) =>
      h(`button.map-route${r.on ? '.on' : ''}`, {
        type: 'button',
        onclick: () => {
          r.pick();
          lastDraw = 0;
          showRoutes();
        },
      }, r.text)));
    const offer = list === null ? env.offer?.() ?? null : null;
    if (offer) bar.replaceChildren(h('button.map-route.on', { type: 'button', onclick: offer.pick }, offer.text));
    bar.hidden = list === null && offer === null;
  };
  host.append(bar);
  showRoutes();
  return () => {
    cancelAnimationFrame(raf);
    canvas.remove();
    bar.remove();
  };
}
