import { minigameCatalog } from '../../gen/ids';
import { tokens } from '../../gen/tokens';
import type { Minigame, MinigameEnv } from '../api';
import { begin, capture, disc, fit, sx, sy, tickLoop, toast, toWorld, type View } from '../canvas';
import { h } from '../dom';
import { mountShell } from '../shell';
import { PipaRules, pipaConfig, type PipaAction, type PipaState } from './rules';

/** Pause between rounds while the cut kite drifts away (UI only). */
const BREAK_MS = 1600;
/** Depth of the rooftops below the people (world units). */
const ROOFS = 200;

interface Ghost {
  x: number;
  y: number;
  base: number;
  player: boolean;
  wind: number;
  at: number;
}

/** A diamond paper kite with a ribbon tail at (x, y) in CSS px. */
function kite(g: CanvasRenderingContext2D, x: number, y: number, size: number, fill: string, trim: string, tilt: number, now: number): void {
  g.save();
  g.translate(x, y);
  g.rotate(tilt);
  g.strokeStyle = trim;
  g.lineWidth = Math.max(1.5, size * 0.08);
  g.beginPath();
  g.moveTo(0, size * 0.75);
  for (let i = 1; i <= 6; i++) g.lineTo(Math.sin(now / 160 + i) * size * 0.18, size * 0.75 + i * size * 0.22);
  g.stroke();
  g.fillStyle = fill;
  g.beginPath();
  g.moveTo(0, -size);
  g.lineTo(size * 0.7, 0);
  g.lineTo(0, size * 0.75);
  g.lineTo(-size * 0.7, 0);
  g.closePath();
  g.fill();
  g.strokeStyle = trim;
  g.lineWidth = Math.max(1, size * 0.06);
  g.beginPath();
  g.moveTo(0, -size);
  g.lineTo(0, size * 0.75);
  g.moveTo(-size * 0.7, 0);
  g.lineTo(size * 0.7, 0);
  g.stroke();
  g.restore();
}

/** Souboj draků, specs/minigames/pipa.md: cross the rival's kite line and out-pull it. */
export function pipa(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.pipa;
  return {
    meta: minigameCatalog.pipa,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'pipa',
        rules: ['pipaRules1', 'pipaRules2', 'pipaRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const cfg = pipaConfig(tm, ctx.difficulty);
          const rules = new PipaRules();
          let s: PipaState = rules.init(cfg, ctx.seed);
          let finished = false;
          let breakUntil = 0;
          let ghost: Ghost | null = null;
          let view: View | null = null;
          let pointer = -1;

          const canvas = h('canvas.mgc-canvas');
          const info = h('div.mgc-info');
          api.body.append(h('div.mgc', {}, info, h('div.mgc-wrap', {}, canvas)));

          function play(a: PipaAction): void {
            if (finished || s.over) return;
            const before = s;
            s = rules.apply(s, a);
            const roundEnded = a.by === 'player' && a.op === 'tick' && (s.round !== before.round || s.over);
            if (roundEnded) {
              // A round ended inside this step: show how and let the cut kite drift away.
              const ended = s.last;
              ghost = null;
              if (ended === 'cut' || ended === 'lost') {
                const mine = ended === 'lost';
                ghost = {
                  x: mine ? before.px : before.ax,
                  y: mine ? before.py : before.ay,
                  base: mine ? cfg.baseP : cfg.baseA,
                  player: mine,
                  wind: before.wind === 0 ? 1 : before.wind,
                  at: performance.now(),
                };
              }
              toast(api.body, t(ended === 'cut' ? 'pipaCut' : ended === 'lost' ? 'pipaLost' : 'pipaDraw'), BREAK_MS);
              breakUntil = performance.now() + BREAK_MS;
              pointer = -1; // the new round starts without pulling (rules)
            }
            const r = rules.result(s);
            if (r) {
              finished = true;
              if (roundEnded) window.setTimeout(() => api.finish(r), BREAK_MS);
              else api.finish(r);
            }
          }

          function bar(g: CanvasRenderingContext2D, x: number, y: number, w: number, hh: number, k: number, fill: string): void {
            g.fillStyle = tokens.colorPipaHpEmpty;
            g.fillRect(x, y, w, hh);
            g.fillStyle = fill;
            g.fillRect(x, y, w * Math.max(0, Math.min(1, k)), hh);
          }

          function draw(now: number): void {
            api.status(t('scoreValue', { score: s.score }));
            const note = `${t('pipaRound', { n: s.round })} · ${t('pipaScore', { player: s.pWins, ai: s.aWins })}`;
            if (info.textContent !== note) info.textContent = note;
            const g = begin(canvas);
            if (!g) return;
            const cw = canvas.clientWidth, ch = canvas.clientHeight;
            const v = fit(canvas, 0, -ROOFS, cfg.w, cfg.maxY + 120);
            view = v;
            // Sky.
            const sky = g.createLinearGradient(0, 0, 0, ch);
            sky.addColorStop(0, tokens.colorPipaSkyTop);
            sky.addColorStop(1, tokens.colorPipaSkyLow);
            g.fillStyle = sky;
            g.fillRect(0, 0, cw, ch);
            disc(g, sx(v, cfg.w * 0.84), sy(v, cfg.maxY + 40), v.k * 55, tokens.colorPipaSun);
            // Rooftops of a hillside neighbourhood (no signs, no text).
            const unit = cfg.w / 10;
            for (let i = 0; i < 10; i++) {
              const top = i % 3 === 0 ? 0 : -((i * 53) % 90);
              const x0 = sx(v, i * unit), x1 = sx(v, (i + 1) * unit);
              g.fillStyle = tokens.colorPipaFacades[i % tokens.colorPipaFacades.length]!;
              g.fillRect(x0, sy(v, top), x1 - x0 + 1, ch - sy(v, top));
              g.fillStyle = tokens.colorPipaRoof;
              g.fillRect(x0, sy(v, top) - v.k * 10, x1 - x0 + 1, v.k * 12);
              g.fillStyle = tokens.colorPipaWindow;
              for (let r = 0; r < 2; r++) {
                for (let c = 0; c < 2; c++) {
                  g.fillRect(x0 + (x1 - x0) * (0.2 + c * 0.42), sy(v, top - 40 - r * 70), (x1 - x0) * 0.2, v.k * 32);
                }
              }
            }
            // People on the flat roofs.
            const person = (bx: number): void => {
              const x = sx(v, bx), y = sy(v, 0);
              g.fillStyle = tokens.colorPipaPerson;
              g.fillRect(x - v.k * 9, y - v.k * 46, v.k * 18, v.k * 34);
              disc(g, x, y - v.k * 56, v.k * 11, tokens.colorPipaPerson);
            };
            person(cfg.baseP);
            person(cfg.baseA);
            // Wind flag.
            const fx = sx(v, cfg.w / 2), fy = sy(v, cfg.maxY + 70);
            g.strokeStyle = tokens.colorPipaPerson;
            g.lineWidth = 2;
            g.beginPath();
            g.moveTo(fx, fy - v.k * 30);
            g.lineTo(fx, fy + v.k * 30);
            g.stroke();
            g.fillStyle = tokens.colorPipaFlag;
            g.beginPath();
            g.moveTo(fx, fy - v.k * 30);
            g.lineTo(fx + v.k * (s.wind === 0 ? 8 : 40 * Math.sign(s.wind)) + Math.sin(now / 120) * v.k * 4, fy - v.k * 20);
            g.lineTo(fx, fy - v.k * 10);
            g.closePath();
            g.fill();
            // Lines, then kites.
            const size = v.k * 46;
            const line = (bx: number, x: number, y: number): void => {
              g.strokeStyle = s.cross ? tokens.colorPipaCross : tokens.colorPipaLine;
              g.lineWidth = s.cross ? 3 : 1.5;
              g.beginPath();
              // Straight, as in the rules: crossing on screen is crossing in the rules.
              g.moveTo(sx(v, bx), sy(v, 0) - v.k * 40);
              g.lineTo(sx(v, x), sy(v, y));
              g.stroke();
            };
            const resting = now < breakUntil;
            if (!resting || ghost?.player !== true) line(cfg.baseP, s.px, s.py);
            if (!resting || ghost?.player !== false) line(cfg.baseA, s.ax, s.ay);
            if (!resting || ghost?.player !== true) kite(g, sx(v, s.px), sy(v, s.py), size, tokens.colorPipaKitePlayer, tokens.colorPipaKitePlayerTrim, s.wind * 0.12, now);
            if (!resting || ghost?.player !== false) kite(g, sx(v, s.ax), sy(v, s.ay), size, tokens.colorPipaKiteRival, tokens.colorPipaKiteRivalTrim, s.wind * 0.12, now);
            if (ghost && now - ghost.at < BREAK_MS) {
              const k = (now - ghost.at) / BREAK_MS;
              const gx = ghost.x + ghost.wind * 260 * k, gy = ghost.y + 120 * Math.sin(k * Math.PI) - 200 * k * k;
              g.globalAlpha = 1 - k;
              kite(g, sx(v, gx), sy(v, gy), size, ghost.player ? tokens.colorPipaKitePlayer : tokens.colorPipaKiteRival,
                ghost.player ? tokens.colorPipaKitePlayerTrim : tokens.colorPipaKiteRivalTrim, k * 6, now);
              g.globalAlpha = 1;
            }
            // Line strength (yours left, rival right) and your arm under yours.
            const bw = cw * 0.36, bh = 8, m = 10;
            bar(g, m, m, bw, bh, s.pLine / cfg.lineHp, tokens.colorPipaHpPlayer);
            bar(g, cw - m - bw, m, bw, bh, s.aLine / cfg.lineHp, tokens.colorPipaHpRival);
            bar(g, m, m + bh + 4, bw, bh * 0.6, s.stam / cfg.stamMax, tokens.colorPipaStamina);
          }

          const steer = (e: PointerEvent): void => {
            if (!view) return;
            play({ by: 'player', op: 'steer', x: Math.round(toWorld(canvas, view, e).x) });
          };
          canvas.addEventListener('pointerdown', (e) => {
            if (api.paused || finished || pointer >= 0 || performance.now() < breakUntil) return;
            e.preventDefault();
            pointer = e.pointerId;
            capture(canvas, e.pointerId);
            steer(e);
            play({ by: 'player', op: 'pull', on: true });
          });
          canvas.addEventListener('pointermove', (e) => {
            if (e.pointerId !== pointer || finished) return;
            steer(e);
          });
          const up = (e: PointerEvent): void => {
            if (e.pointerId !== pointer) return;
            pointer = -1;
            play({ by: 'player', op: 'pull', on: false });
          };
          canvas.addEventListener('pointerup', up);
          canvas.addEventListener('pointercancel', up);

          const stop = tickLoop(api, tm.tickHz, () => !finished && performance.now() >= breakUntil, (n) => {
            // One tick at a time so a round end stops the clock right there.
            for (let i = 0; i < n && !finished && performance.now() >= breakUntil; i++) play({ by: 'player', op: 'tick', n: 1 });
          }, draw);
          return { stop, timeout: () => play({ by: 'timeout' }) };
        },
      }, onFinish),
  };
}
