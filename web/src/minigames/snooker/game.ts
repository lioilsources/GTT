import type { MessageKey } from '../../gen/i18n';
import { minigameCatalog } from '../../gen/ids';
import { tokens } from '../../gen/tokens';
import type { Minigame, MinigameEnv } from '../api';
import { begin, bindDrag, disc, longView, playback, toast, type LongView } from '../canvas';
import { h } from '../dom';
import { AIM_R } from '../physics';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { pausableTimer } from '../swipe';
import {
  SnookerRules,
  canPlace,
  isOn,
  pocket,
  simulateShot,
  snookerConfig,
  valueOf,
  type Ball,
  type SnookerShot,
  type SnookerState,
} from './rules';

/** Wooden rail and cushion drawn around the playing surface (u). */
const RAIL = 62000;
const CUSHION = 22000;
/** A press that moved less than this (CSS px) is a tap: aim straight at the point. */
const TAP_PX = 6;

function line(g: CanvasRenderingContext2D, a: { x: number; y: number }, b: { x: number; y: number }): void {
  g.beginPath();
  g.moveTo(a.x, a.y);
  g.lineTo(b.x, b.y);
  g.stroke();
}

/** Snooker, specs/minigames/snooker.md: turn the aim over the table, pull the power bar to shoot. */
export function snooker(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.snooker;
  return {
    meta: minigameCatalog.snooker,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'snooker',
        rules: ['snookerRules1', 'snookerRules2', 'snookerRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const cfg = snookerConfig(tm);
          const rules = new SnookerRules();
          let s: SnookerState = rules.init(cfg, ctx.seed);
          const ai = aiPrng(ctx.seed);
          const timer = pausableTimer(() => api.paused);
          const R = cfg.ballR, W = cfg.tableW, H = cfg.tableH, mid = W / 2;
          let shown: Ball[] = s.balls;
          let busy = false;
          /** Aim direction in the world (radians), kept between drags. */
          let angle = Math.PI / 2;
          let power = 0;
          let cancel = (): void => {};
          let raf = 0;

          const canvas = h('canvas.mgc-canvas');
          const info = h('div.mgc-info');
          const fill = h('div.snooker-fill');
          const hint = h('div.snooker-hint', {}, t('snookerPower'));
          const bar = h('div.snooker-bar', {}, fill, hint);
          api.body.append(h('div.mgc.mgc-side', {}, info, h('div.mgc-wrap', {}, canvas), bar));

          const view = (): LongView => longView(canvas, -RAIL, -RAIL, W + RAIL, H + RAIL, 2);
          const myTurn = (): boolean => !api.paused && !busy && !s.over && s.turn === 'player';

          /** Aims at the nearest ball on, so the guide always starts somewhere useful. */
          function aimNearest(): void {
            const c = s.balls[0]!;
            let best = Infinity;
            s.balls.forEach((b, i) => {
              if (i === 0 || !b.on || !isOn(cfg, s.on, i)) return;
              const d = Math.hypot(b.x - c.x, b.y - c.y);
              if (d < best) {
                best = d;
                angle = Math.atan2(b.y - c.y, b.x - c.x);
              }
            });
          }

          function hud(): void {
            api.status(t('snookerScore', { player: s.scores.player, ai: s.scores.ai }));
            const on = t((s.on === 1 ? 'snookerOnRed' : s.on === 0 ? 'snookerOnAny' : `snookerOn${s.on}`) as MessageKey);
            const parts = [s.turn !== 'player' ? t('opponentTurn') : s.inHand && !busy ? t('snookerInHand') : t('yourTurn'), on];
            if (s.run > 0) parts.push(t('snookerBreak', { n: s.run }));
            info.textContent = s.over ? '' : parts.join(' · ');
            fill.style.width = `${power}%`;
            hint.textContent = power > 0 ? `${power}` : t('snookerPower');
            bar.classList.toggle('off', !myTurn());
          }

          /** Where the cue ball stops along the aim: ghost-ball centre and the ball it would touch. */
          function guide(): { x: number; y: number; hit: number } {
            const c = shown[0]!;
            const ux = Math.cos(angle), uy = Math.sin(angle);
            let best = Infinity, hit = -1;
            shown.forEach((b, i) => {
              if (i === 0 || !b.on) return;
              const ox = b.x - c.x, oy = b.y - c.y;
              const along = ox * ux + oy * uy;
              const perp2 = ox * ox + oy * oy - along * along;
              if (along <= 0 || perp2 >= 4 * R * R) return;
              const d = along - Math.sqrt(4 * R * R - perp2);
              if (d < best) {
                best = d;
                hit = i;
              }
            });
            const wall = Math.min(
              ux > 0 ? (W - R - c.x) / ux : ux < 0 ? (R - c.x) / ux : Infinity,
              uy > 0 ? (H - R - c.y) / uy : uy < 0 ? (R - c.y) / uy : Infinity,
            );
            if (wall < best) hit = -1;
            const d = Math.max(0, Math.min(best, wall));
            return { x: c.x + ux * d, y: c.y + uy * d, hit };
          }

          function ball(g: CanvasRenderingContext2D, v: LongView, i: number, b: Ball, ring: boolean): void {
            const { x, y } = v.p(b.x, b.y), r = R * v.k;
            if (ring) {
              g.beginPath();
              g.arc(x, y, r + 2, 0, Math.PI * 2);
              g.strokeStyle = tokens.colorSnookerOnRing;
              g.lineWidth = 2;
              g.stroke();
            }
            const val = valueOf(cfg, i);
            disc(g, x, y, r, i === 0 ? tokens.colorSnookerCueBall : tokens.colorSnookerBalls[val - 1]!, tokens.colorSnookerEdge, 1);
            if (val >= 2) {
              // The value on every colour: readable without telling the hues apart.
              g.fillStyle = val === 2 || val === 6 ? tokens.colorSnookerMarkDark : tokens.colorSnookerMarkLight;
              g.font = `800 ${Math.max(8, r * 1.5)}px system-ui, sans-serif`;
              g.textAlign = 'center';
              g.textBaseline = 'middle';
              g.fillText(String(val), x, y + r * 0.08);
            } else {
              disc(g, x - r * 0.32, y - r * 0.32, r * 0.2, tokens.colorSnookerHand);
            }
          }

          function table(g: CanvasRenderingContext2D, v: LongView): void {
            const k = v.k;
            const box = (m: number, fillStyle: string, rad: number): void => {
              const q = v.box(-m, -m, W + m, H + m);
              g.fillStyle = fillStyle;
              g.beginPath();
              g.roundRect(q.x, q.y, q.w, q.h, rad * k);
              g.fill();
            };
            box(RAIL, tokens.colorSnookerRail, RAIL * 0.6);
            box(CUSHION, tokens.colorSnookerCushion, CUSHION);
            box(0, tokens.colorSnookerCloth, 0);
            g.strokeStyle = tokens.colorSnookerLine;
            g.lineWidth = 1;
            line(g, v.p(0, cfg.baulkY), v.p(W, cfg.baulkY));
            const d = v.p(mid, cfg.baulkY);
            g.beginPath();
            g.arc(d.x, d.y, cfg.dR * k, v.wide ? Math.PI / 2 : 0, v.wide ? 1.5 * Math.PI : Math.PI);
            if (s.inHand && myTurn()) {
              g.fillStyle = tokens.colorSnookerHand;
              g.fill();
            }
            g.stroke();
            for (let i = 0; i < 6; i++) {
              const q = v.p(cfg.spots[2 * i]!, cfg.spots[2 * i + 1]!);
              disc(g, q.x, q.y, 1.2, tokens.colorSnookerLine);
            }
            for (let p = 0; p < 6; p++) {
              const pk = pocket(cfg, p);
              const q = v.p(pk.x, pk.y);
              disc(g, q.x, q.y, pk.r * k, tokens.colorSnookerPocket);
            }
          }

          function draw(): void {
            const g = begin(canvas);
            if (!g) return;
            const v = view();
            const k = v.k;
            table(g, v);
            const aiming = myTurn();
            const c = shown[0]!;
            if (aiming) {
              const e = guide();
              g.strokeStyle = tokens.colorSnookerGuide;
              g.lineWidth = 1.5;
              g.setLineDash([6, 5]);
              const q = v.p(e.x, e.y);
              line(g, v.p(c.x, c.y), q);
              g.setLineDash([]);
              g.beginPath();
              g.arc(q.x, q.y, R * k, 0, Math.PI * 2);
              g.stroke();
              if (e.hit > 0 && isOn(cfg, s.on, e.hit)) {
                // Which way the ball on will go; nothing for a ball that would be a foul.
                const b = shown[e.hit]!;
                const L = Math.hypot(b.x - e.x, b.y - e.y) || 1;
                const len = R * 9;
                line(g, v.p(b.x, b.y), v.p(b.x + ((b.x - e.x) / L) * len, b.y + ((b.y - e.y) / L) * len));
              }
            }
            for (let i = shown.length - 1; i >= 0; i--) {
              const b = shown[i]!;
              if (b.on) ball(g, v, i, b, aiming && i > 0 && isOn(cfg, s.on, i));
            }
            if (aiming) {
              const ux = Math.cos(angle), uy = Math.sin(angle);
              const back = R * 1.6 + power * 1600, far = back + W * 0.75;
              g.strokeStyle = tokens.colorSnookerStick;
              g.lineCap = 'round';
              g.lineWidth = Math.max(3, R * 0.5 * k);
              line(g, v.p(c.x - ux * back, c.y - uy * back), v.p(c.x - ux * far, c.y - uy * far));
              g.lineCap = 'butt';
            }
          }

          function frame(): void {
            raf = requestAnimationFrame(frame);
            hud();
            draw();
          }

          /** Animates a shot from the recorded steps, then applies it through the rules. */
          function play(a: SnookerShot): void {
            busy = true;
            power = 0;
            const frames: Ball[][] = [];
            let n = 0;
            simulateShot(cfg, s.balls, a.x, a.y, a.power, (bodies) => {
              if (++n % tm.stepsPerFrame === 0) frames.push(bodies.map((b) => ({ x: b.x, y: b.y, on: b.on })));
            });
            cancel = playback(api, frames, (f) => (shown = f), () => {
              const tied = s.on === 7;
              s = rules.apply(s, a);
              shown = s.balls;
              if (s.last.foul > 0) toast(api.body, t(a.by === 'player' ? 'snookerFoulPlayer' : 'snookerFoulAi', { pts: s.last.foul }));
              else if (s.last.pts > 0) toast(api.body, `+${s.last.pts}`);
              if (tied && !s.over && s.scores.player === s.scores.ai && s.inHand) toast(api.body, t('snookerTie'));
              const r = rules.result(s);
              if (r) {
                api.finish(r);
                return;
              }
              if (s.turn === 'ai') timer.later(tm.aiThinkS * 1000, () => play(rules.aiAction(s, ctx.difficulty, ai) as SnookerShot));
              else {
                busy = false;
                aimNearest();
              }
            });
          }

          // Over the table: drag the white inside the D when in hand, else turn the aim around it.
          let moving = false;
          let last = { x: 0, y: 0 };
          const overCue = (p: { x: number; y: number }, r: number): boolean => Math.hypot(p.x - s.balls[0]!.x, p.y - s.balls[0]!.y) < r;
          bindDrag(canvas, {
            canStart: (e) => {
              if (!myTurn()) return false;
              last = view().at(e);
              moving = s.inHand && overCue(last, 3 * R);
              return true;
            },
            move(_dx, _dy, e) {
              if (!myTurn()) return;
              const p = view().at(e);
              const c = s.balls[0]!;
              if (moving) {
                let x = p.x - mid, y = Math.min(0, p.y - cfg.baulkY);
                const L = Math.hypot(x, y), m = cfg.dR - 2;
                if (L > m) {
                  x *= m / L;
                  y *= m / L;
                }
                const q = { x: Math.round(mid + x), y: Math.min(cfg.baulkY, Math.round(cfg.baulkY + y)) };
                if (canPlace(cfg, s.balls, q.x, q.y)) {
                  s = rules.apply(s, { by: 'player', op: 'place', ...q });
                  shown = s.balls;
                }
              } else if (!overCue(p, 2 * R) && !overCue(last, 2 * R)) {
                angle += Math.atan2(p.y - c.y, p.x - c.x) - Math.atan2(last.y - c.y, last.x - c.x);
              }
              last = p;
            },
            release(dx, dy, ok) {
              const c = s.balls[0]!;
              if (ok && !moving && myTurn() && Math.hypot(dx, dy) < TAP_PX && !overCue(last, R)) angle = Math.atan2(last.y - c.y, last.x - c.x);
              moving = false;
            },
          });
          bindDrag(bar, {
            canStart: () => myTurn(),
            move(dx) {
              power = myTurn() ? Math.max(0, Math.min(100, Math.round((dx / (bar.clientWidth * 0.8)) * 100))) : 0;
            },
            release(_dx, _dy, ok) {
              const p = power;
              power = 0;
              if (!ok || p < 2 || !myTurn()) return;
              const c = s.balls[0]!;
              play({
                by: 'player', op: 'shot', power: p,
                x: c.x + Math.round(Math.cos(angle) * AIM_R), y: c.y + Math.round(Math.sin(angle) * AIM_R),
              });
            },
          });

          aimNearest();
          raf = requestAnimationFrame(frame);
          return {
            stop: () => {
              cancelAnimationFrame(raf);
              cancel();
              timer.cancel();
            },
            timeout: () => {
              if (s.over) return;
              cancel();
              timer.cancel();
              s = rules.apply(s, { by: 'timeout' });
              api.finish(rules.result(s)!);
            },
          };
        },
      }, onFinish),
  };
}
