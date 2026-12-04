import type { MessageKey } from '../../gen/i18n';
import { minigameCatalog } from '../../gen/ids';
import { tokens } from '../../gen/tokens';
import type { Minigame, MinigameEnv } from '../api';
import { begin, capture, disc, dragPower, tickLoop, toast } from '../canvas';
import { h } from '../dom';
import { mountShell } from '../shell';
import { BalikRules, balikConfig, castPoint, nibbling, type BalikAction, type BalikConfig, type BalikState } from './rules';

/** Bobber flight after a cast (UI only). */
const FLIGHT_MS = 450;

interface Layout {
  w: number;
  h: number;
  /** Horizon line (far edge of the water) and the rail top (near edge). */
  top: number;
  rail: number;
  /** Rod tip on screen. */
  tipX: number;
  tipY: number;
}

function layout(canvas: HTMLCanvasElement): Layout {
  const w = canvas.clientWidth, hh = canvas.clientHeight;
  const top = hh * 0.16, rail = hh * 0.8;
  return { w, h: hh, top, rail, tipX: w / 2, tipY: rail - hh * 0.02 };
}

/** Water point (x across, d away from the bridge) → screen, with a little perspective. */
function toScreen(c: BalikConfig, l: Layout, x: number, d: number): { x: number; y: number; k: number } {
  const far = c.castMax + (c.castMax - c.castMin) / 8;
  const f = Math.max(0, Math.min(1, d / far));
  const k = 1 - 0.45 * f;
  return { x: l.w / 2 + (x / c.halfW) * (l.w / 2 - 18) * k, y: l.rail - f * (l.rail - l.top), k };
}

/** Rybaření z mostu, specs/minigames/balik.md: cast, wait for a bite, strike, play the fish. */
export function balik(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.balik;
  return {
    meta: minigameCatalog.balik,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'balik',
        rules: ['balikRules1', 'balikRules2', 'balikRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const cfg = balikConfig(tm, ctx.difficulty);
          const rules = new BalikRules();
          let s: BalikState = rules.init(cfg, ctx.seed);
          let finished = false;
          let castAt = -1e9;
          let aim: { aim: number; power: number } | null = null;
          let down: { id: number; x: number; y: number; mode: 'drag' | 'hold' | 'tap' } | null = null;

          const canvas = h('canvas.mgc-canvas');
          const info = h('div.mgc-info');
          api.body.append(h('div.mgc', {}, info, h('div.mgc-wrap', {}, canvas)));

          function play(a: BalikAction): void {
            if (finished || s.over) return;
            const before = s;
            s = rules.apply(s, a);
            const caught = s.caught.findIndex((n, i) => n > before.caught[i]!);
            if (caught >= 0) {
              toast(api.body, t('balikCaught', { fish: t(`balikFish_${caught}` as MessageKey), points: cfg.fishPoints[caught]! }));
            } else if (s.snaps > before.snaps) toast(api.body, t('balikSnap'));
            else if (s.escaped > before.escaped) toast(api.body, t('balikEscaped'));
            else if (s.scared > before.scared) toast(api.body, t('balikScared'));
            const r = rules.result(s);
            if (r) {
              finished = true;
              api.finish(r);
            }
          }

          function hint(): string {
            switch (s.phase) {
              case 'aim':
                return t('balikCast');
              case 'wait':
                return t('balikWait');
              case 'bite':
                return t('balikBite');
              default:
                return t('balikFight');
            }
          }

          function drawSkyline(g: CanvasRenderingContext2D, l: Layout): void {
            // Far shore: domes and minarets as flat silhouettes (no real building traced).
            g.fillStyle = tokens.colorCityIstanbulRail;
            const base = l.top;
            g.fillRect(0, base - l.h * 0.025, l.w, l.h * 0.025);
            const domes = [0.18, 0.5, 0.79];
            domes.forEach((u, i) => {
              const cx = l.w * u, r = l.w * (i === 1 ? 0.085 : 0.06);
              g.beginPath();
              g.arc(cx, base - l.h * 0.025, r, Math.PI, 0);
              g.fill();
              for (const side of [-1, 1]) {
                const mx = cx + side * r * 1.6;
                g.fillRect(mx - 2, base - l.h * 0.025 - r * 2.1, 4, r * 2.1);
                g.beginPath();
                g.moveTo(mx - 3, base - l.h * 0.025 - r * 2.1);
                g.lineTo(mx + 3, base - l.h * 0.025 - r * 2.1);
                g.lineTo(mx, base - l.h * 0.025 - r * 2.5);
                g.fill();
              }
            });
          }

          function draw(now: number): void {
            const left = Math.max(0, Math.ceil((cfg.gameTicks - s.tick) / tm.tickHz));
            api.status(`${t('scoreValue', { score: s.score })} · ${t('balikTime', { seconds: left })}`);
            const note = hint();
            if (info.textContent !== note) info.textContent = note;
            const g = begin(canvas);
            if (!g) return;
            const l = layout(canvas);
            g.fillStyle = tokens.colorCityIstanbulLand;
            g.fillRect(0, 0, l.w, l.top);
            drawSkyline(g, l);
            g.fillStyle = tokens.colorCityIstanbulWater;
            g.fillRect(0, l.top, l.w, l.rail - l.top);
            // Wave strokes drifting slowly.
            g.strokeStyle = tokens.colorCityIstanbulMarking;
            g.globalAlpha = 0.25;
            g.lineWidth = 1.5;
            for (let i = 0; i < 9; i++) {
              const y = l.top + ((i + 0.5) / 9) * (l.rail - l.top);
              const off = ((now / 40 + i * 37) % 60) - 30;
              for (let x = -60 + off; x < l.w; x += 70) {
                g.beginPath();
                g.moveTo(x, y);
                g.quadraticCurveTo(x + 10, y - 4, x + 20, y);
                g.stroke();
              }
            }
            g.globalAlpha = 1;
            // The shoal: rings on the surface.
            const R = cfg.shoalR[cfg.level - 1]!;
            const sh = toScreen(cfg, l, s.shoalX, s.shoalD);
            const rw = (R / cfg.halfW) * (l.w / 2) * sh.k;
            g.strokeStyle = tokens.colorCityIstanbulMarking;
            for (let i = 0; i < 3; i++) {
              const ph = ((now / 900 + i / 3) % 1);
              g.globalAlpha = 0.6 * (1 - ph);
              g.lineWidth = 2;
              g.beginPath();
              g.ellipse(sh.x, sh.y, rw * (0.3 + ph * 0.7), rw * (0.3 + ph * 0.7) * 0.4, 0, 0, Math.PI * 2);
              g.stroke();
            }
            g.globalAlpha = 1;
            // Aim preview while dragging.
            if (s.phase === 'aim' && aim && aim.power > 0) {
              const p = castPoint(cfg, aim.aim, aim.power);
              const q = toScreen(cfg, l, p.x, p.d);
              g.setLineDash([6, 6]);
              g.strokeStyle = tokens.colorCityIstanbulMarking;
              g.lineWidth = 2;
              g.beginPath();
              g.moveTo(l.tipX, l.tipY);
              g.lineTo(q.x, q.y);
              g.stroke();
              g.setLineDash([]);
              disc(g, q.x, q.y, 6, tokens.colorCityIstanbulFacades[1]!, tokens.colorCityIstanbulMarking, 2);
            }
            // Line and float.
            if (s.phase !== 'aim') {
              const q = toScreen(cfg, l, s.x, s.d);
              const fl = Math.min(1, (now - castAt) / FLIGHT_MS);
              let bx = l.tipX + (q.x - l.tipX) * fl;
              let by = l.tipY + (q.y - l.tipY) * fl - Math.sin(fl * Math.PI) * l.h * 0.15;
              if (s.phase === 'fight') {
                const f = Math.min(1, s.dist / cfg.fishDist[s.fish]!);
                bx = l.tipX + (q.x - l.tipX) * f + Math.sin(now / 60) * (2 + s.surge / 3);
                by = l.tipY + (q.y - l.tipY) * f;
              }
              const taut = s.phase === 'fight' ? Math.min(1, s.tension / cfg.snapAt) : 0.2;
              g.strokeStyle = tokens.colorCityIstanbulMarking;
              g.lineWidth = 1.2;
              g.beginPath();
              g.moveTo(l.tipX, l.tipY);
              g.quadraticCurveTo((l.tipX + bx) / 2, (l.tipY + by) / 2 + (1 - taut) * 30, bx, by);
              g.stroke();
              if (s.phase === 'fight') {
                // The fish: a dark shape thrashing under the surface.
                g.fillStyle = tokens.colorCityIstanbulRail;
                g.beginPath();
                g.ellipse(bx, by + 4, 14, 6, Math.sin(now / 90) * 0.5, 0, Math.PI * 2);
                g.fill();
                for (let i = 0; i < 2; i++) {
                  const ph = (now / 500 + i / 2) % 1;
                  g.globalAlpha = 1 - ph;
                  g.strokeStyle = tokens.colorCityIstanbulMarking;
                  g.beginPath();
                  g.ellipse(bx, by, 10 + ph * 20, (10 + ph * 20) * 0.4, 0, 0, Math.PI * 2);
                  g.stroke();
                }
                g.globalAlpha = 1;
              } else {
                const bob = fl < 1 ? 0 : Math.sin(now / 300) * 1.5;
                const dip = s.phase === 'bite' ? 9 : nibbling(cfg, s) ? 4 + Math.sin(now / 40) * 2 : 0;
                const r = 6 * (fl < 1 ? 1 : q.k + 0.3);
                if (s.phase === 'bite') {
                  for (let i = 0; i < 3; i++) {
                    const ph = (now / 350 + i / 3) % 1;
                    g.globalAlpha = 1 - ph;
                    g.strokeStyle = tokens.colorCityIstanbulMarking;
                    g.lineWidth = 2;
                    g.beginPath();
                    g.ellipse(bx, by, 6 + ph * 26, (6 + ph * 26) * 0.4, 0, 0, Math.PI * 2);
                    g.stroke();
                  }
                  g.globalAlpha = 1;
                }
                g.save();
                g.beginPath();
                g.rect(bx - 20, by - 40, 40, 40 + (fl < 1 ? 40 : 0));
                g.clip();
                disc(g, bx, by + bob + dip, r, tokens.colorCityIstanbulFacades[1]!);
                g.fillStyle = tokens.colorCityIstanbulMarking;
                g.beginPath();
                g.arc(bx, by + bob + dip, r, Math.PI, 0);
                g.fill();
                g.restore();
              }
            }
            // The bridge rail in front, the rod over it.
            g.fillStyle = tokens.colorCityIstanbulBridgeDeck;
            g.fillRect(0, l.rail, l.w, l.h - l.rail);
            g.fillStyle = tokens.colorCityIstanbulBridgeEdge;
            g.fillRect(0, l.rail, l.w, 6);
            for (let x = 10; x < l.w; x += 34) g.fillRect(x, l.rail + 6, 5, l.h * 0.07);
            g.fillRect(0, l.rail + 6 + l.h * 0.07, l.w, 5);
            g.strokeStyle = tokens.colorCityIstanbulFacades[5]!;
            g.lineWidth = 5;
            g.lineCap = 'round';
            g.beginPath();
            g.moveTo(l.w * 0.62, l.h - 4);
            g.lineTo(l.tipX, l.tipY);
            g.stroke();
            // Tension gauge during the fight.
            if (s.phase === 'fight') {
              const gx = l.w - 26, gy = l.top + 12, gh = l.rail - l.top - 24;
              g.fillStyle = tokens.colorCityIstanbulShadow;
              g.fillRect(gx, gy, 14, gh);
              const f = Math.min(1, s.tension / cfg.snapAt);
              const warn = s.tension * 100 >= cfg.snapAt * tm.warnPct;
              g.fillStyle = warn ? tokens.colorCityIstanbulFacades[1]! : s.tension === 0 ? tokens.colorCityIstanbulFacades[3]! : tokens.colorCityIstanbulLandmark;
              g.fillRect(gx, gy + gh * (1 - f), 14, gh * f);
              g.strokeStyle = tokens.colorCityIstanbulMarking;
              g.lineWidth = 2;
              g.strokeRect(gx, gy, 14, gh);
              const wy = gy + gh * (1 - tm.warnPct / 100);
              g.beginPath();
              g.moveTo(gx - 4, wy);
              g.lineTo(gx + 18, wy);
              g.stroke();
            }
          }

          canvas.addEventListener('pointerdown', (e) => {
            if (api.paused || finished || down) return;
            e.preventDefault();
            capture(canvas, e.pointerId);
            if (s.phase === 'aim') {
              down = { id: e.pointerId, x: e.clientX, y: e.clientY, mode: 'drag' };
              aim = { aim: 0, power: 0 };
            } else if (s.phase === 'fight') {
              down = { id: e.pointerId, x: e.clientX, y: e.clientY, mode: 'hold' };
              play({ by: 'player', op: 'hold', on: true });
            } else {
              down = { id: e.pointerId, x: e.clientX, y: e.clientY, mode: 'hold' };
              play({ by: 'player', op: 'strike' });
            }
          });
          const aimFrom = (from: { x: number; y: number }, e: PointerEvent): { aim: number; power: number } => {
            const dx = e.clientX - from.x, dy = e.clientY - from.y;
            const l = layout(canvas);
            const a = Math.max(-100, Math.min(100, Math.round((-dx / (l.w * 0.4)) * 100)));
            return { aim: a, power: dy > 0 ? dragPower(0, dy, l.h * 0.35) : 0 };
          };
          canvas.addEventListener('pointermove', (e) => {
            if (!down || e.pointerId !== down.id || down.mode !== 'drag') return;
            aim = aimFrom(down, e);
          });
          const end = (e: PointerEvent): void => {
            if (!down || e.pointerId !== down.id) return;
            const d = down;
            down = null;
            if (d.mode === 'drag') {
              const a = e.type === 'pointerup' ? aimFrom(d, e) : null;
              aim = null;
              if (a && a.power > 0 && s.phase === 'aim' && !api.paused) {
                castAt = performance.now();
                play({ by: 'player', op: 'cast', aim: a.aim, power: a.power });
              }
            } else if (s.phase === 'fight' && s.hold) play({ by: 'player', op: 'hold', on: false });
          };
          canvas.addEventListener('pointerup', end);
          canvas.addEventListener('pointercancel', end);

          const stop = tickLoop(api, tm.tickHz, () => !finished, (n) => play({ by: 'player', op: 'tick', n }), draw);
          return { stop, timeout: () => play({ by: 'timeout' }) };
        },
      }, onFinish),
  };
}
