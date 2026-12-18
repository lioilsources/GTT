import { minigameCatalog } from '../../gen/ids';
import { tokens } from '../../gen/tokens';
import type { Minigame, MinigameEnv } from '../api';
import { begin, bindDrag, disc, fit, playback, sx, sy, toWorld, toast, type View } from '../canvas';
import { h } from '../dom';
import { AIM_R } from '../physics';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { pausableTimer } from '../swipe';
import {
  CarromRules,
  COINS,
  baseOf,
  canPlace,
  carromConfig,
  defaultPlace,
  left,
  ownerOf,
  pocket,
  simulateShot,
  type CarromShot,
  type CarromState,
  type Coin,
} from './rules';

/** Wooden frame drawn around the playing surface (u). */
const FRAME = 60000;
/** A press that moved less than this (CSS px) is a tap: aim straight at the point. */
const TAP_PX = 6;

function line(g: CanvasRenderingContext2D, ax: number, ay: number, bx: number, by: number): void {
  g.beginPath();
  g.moveTo(ax, ay);
  g.lineTo(bx, by);
  g.stroke();
}

/** Carrom, specs/minigames/carrom.md: slide the striker on the baseline, turn the aim, pull the power bar. */
export function carrom(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.carrom;
  return {
    meta: minigameCatalog.carrom,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'carrom',
        rules: ['carromRules1', 'carromRules2', 'carromRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const cfg = carromConfig(tm);
          const rules = new CarromRules();
          let s: CarromState = rules.init(cfg, ctx.seed);
          const ai = aiPrng(ctx.seed);
          const timer = pausableTimer(() => api.paused);
          const B = cfg.board, r = cfg.coinR, SR = cfg.strikerR, mid = B / 2;
          let shown: Coin[] = s.coins;
          /** Striker shown on the board: x on the baseline of the side on turn, or the moving body. */
          let striker: { x: number; y: number; on: boolean } = { x: defaultPlace(cfg, s.coins, 'player'), y: cfg.baseY, on: true };
          let busy = false;
          let angle = Math.PI / 2;
          let power = 0;
          let cancel = (): void => {};
          let raf = 0;

          const canvas = h('canvas.mgc-canvas');
          const info = h('div.mgc-info');
          const fill = h('div.snooker-fill');
          const hint = h('div.snooker-hint', {}, t('carromPower'));
          const bar = h('div.snooker-bar', {}, fill, hint);
          api.body.append(h('div.mgc.mgc-side', {}, info, h('div.mgc-wrap', {}, canvas), bar));

          const view = (): View => fit(canvas, -FRAME, -FRAME, B + FRAME, B + FRAME, 2);
          const myTurn = (): boolean => !api.paused && !busy && !s.over && s.turn === 'player';
          const targets = (): number[] => rules.targets(s);

          /** Aims at the nearest coin to pocket, so the guide starts somewhere useful. */
          function aimNearest(): void {
            let best = Infinity;
            for (const i of targets()) {
              const k = s.coins[i]!;
              const d = Math.hypot(k.x - striker.x, k.y - striker.y);
              if (d < best) {
                best = d;
                angle = Math.atan2(k.y - striker.y, k.x - striker.x);
              }
            }
          }

          function queenText(): string {
            if (s.queen === 'pending') return t('carromQueenPending');
            if (s.queen === 'player') return t('carromQueenPlayer');
            if (s.queen === 'ai') return t('carromQueenAi');
            return t('carromQueenBoard');
          }

          function hud(): void {
            api.status(t('carromScore', { player: COINS - left(s.coins, 'player'), ai: COINS - left(s.coins, 'ai') }));
            const who = s.turn !== 'player' ? t('opponentTurn') : busy ? t('yourTurn') : t('carromPlace');
            info.textContent = s.over ? '' : `${who} · ${queenText()}`;
            fill.style.width = `${power}%`;
            hint.textContent = power > 0 ? `${power}` : t('carromPower');
            bar.classList.toggle('off', !myTurn());
          }

          /** Where the striker stops along the aim: its centre at the touch and the coin it would touch. */
          function guide(): { x: number; y: number; hit: number } {
            const ux = Math.cos(angle), uy = Math.sin(angle);
            const R = r + SR;
            let best = Infinity, hit = -1;
            shown.forEach((k, i) => {
              if (!k.on) return;
              const ox = k.x - striker.x, oy = k.y - striker.y;
              const along = ox * ux + oy * uy;
              const perp2 = ox * ox + oy * oy - along * along;
              if (along <= 0 || perp2 >= R * R) return;
              const d = along - Math.sqrt(R * R - perp2);
              if (d < best) {
                best = d;
                hit = i;
              }
            });
            const wall = Math.min(
              ux > 0 ? (B - SR - striker.x) / ux : ux < 0 ? (SR - striker.x) / ux : Infinity,
              uy > 0 ? (B - SR - striker.y) / uy : uy < 0 ? (SR - striker.y) / uy : Infinity,
            );
            if (wall < best) hit = -1;
            const d = Math.max(0, Math.min(best, wall));
            return { x: striker.x + ux * d, y: striker.y + uy * d, hit };
          }

          function coin(g: CanvasRenderingContext2D, v: View, i: number, k: Coin, ring: boolean): void {
            const x = sx(v, k.x), y = sy(v, k.y), rr = r * v.k;
            if (ring) {
              g.beginPath();
              g.arc(x, y, rr + 2.5, 0, Math.PI * 2);
              g.strokeStyle = tokens.colorCarromOnRing;
              g.lineWidth = 2.5;
              g.stroke();
            }
            const own = ownerOf(i);
            const fillC = own === '' ? tokens.colorCarromQueen : own === 'player' ? tokens.colorCarromWhite : tokens.colorCarromBlack;
            disc(g, x, y, rr, fillC, tokens.colorCarromEdge, 1);
            // Carved rings on every coin; the queen has a solid centre so she reads without colour.
            g.beginPath();
            g.arc(x, y, rr * 0.62, 0, Math.PI * 2);
            g.strokeStyle = own === 'player' ? tokens.colorCarromStrikerMark : tokens.colorCarromMark;
            g.lineWidth = 1;
            g.stroke();
            if (own === '') disc(g, x, y, rr * 0.3, tokens.colorCarromMark);
          }

          function drawStriker(g: CanvasRenderingContext2D, v: View, x: number, y: number, ghost = false): void {
            const px = sx(v, x), py = sy(v, y), rr = SR * v.k;
            if (ghost) {
              g.beginPath();
              g.arc(px, py, rr, 0, Math.PI * 2);
              g.strokeStyle = tokens.colorCarromGuide;
              g.lineWidth = 1.5;
              g.stroke();
              return;
            }
            disc(g, px, py, rr, tokens.colorCarromStriker, tokens.colorCarromEdge, 1.5);
            // A star marks the striker apart from the coins by shape.
            g.beginPath();
            for (let j = 0; j < 10; j++) {
              const a = -Math.PI / 2 + (j * Math.PI) / 5, q = j % 2 === 0 ? rr * 0.6 : rr * 0.26;
              const fx = px + Math.cos(a) * q, fy = py + Math.sin(a) * q;
              if (j === 0) g.moveTo(fx, fy);
              else g.lineTo(fx, fy);
            }
            g.closePath();
            g.fillStyle = tokens.colorCarromStrikerMark;
            g.fill();
          }

          function board(g: CanvasRenderingContext2D, v: View): void {
            const k = v.k;
            g.fillStyle = tokens.colorCarromFrame;
            g.fillRect(sx(v, -FRAME), sy(v, B + FRAME), (B + 2 * FRAME) * k, (B + 2 * FRAME) * k);
            g.strokeStyle = tokens.colorCarromFrameEdge;
            g.lineWidth = 2;
            g.strokeRect(sx(v, -FRAME), sy(v, B + FRAME), (B + 2 * FRAME) * k, (B + 2 * FRAME) * k);
            g.fillStyle = tokens.colorCarromBoard;
            g.fillRect(sx(v, 0), sy(v, B), B * k, B * k);
            // Baselines: a pair of lines with a red circle at each end, on all four sides.
            const bh = cfg.baseHalf, by = cfg.baseY, w = SR;
            g.strokeStyle = tokens.colorCarromLine;
            g.lineWidth = 1;
            for (let side = 0; side < 4; side++) {
              const seg = (a: number, b: number, c: number, d: number): void => {
                const P = [
                  [a, b],
                  [c, d],
                ].map(([x, y]) => {
                  // Rotate the bottom side's points around the centre for the other sides.
                  const dx = x! - mid, dy = y! - mid;
                  const rx = side === 0 ? dx : side === 1 ? -dy : side === 2 ? -dx : dy;
                  const ry = side === 0 ? dy : side === 1 ? dx : side === 2 ? -dy : -dx;
                  return { x: sx(v, mid + rx), y: sy(v, mid + ry) };
                });
                line(g, P[0]!.x, P[0]!.y, P[1]!.x, P[1]!.y);
              };
              seg(mid - bh, by - w, mid + bh, by - w);
              seg(mid - bh, by + w, mid + bh, by + w);
              for (const e of [-1, 1]) {
                const cx0 = mid + e * bh, dx = cx0 - mid, dy = by - mid;
                const rx = side === 0 ? dx : side === 1 ? -dy : side === 2 ? -dx : dy;
                const ry = side === 0 ? dy : side === 1 ? dx : side === 2 ? -dy : -dx;
                disc(g, sx(v, mid + rx), sy(v, mid + ry), w * k, tokens.colorCarromLineRed, tokens.colorCarromLine, 1);
              }
            }
            // Centre circles.
            g.beginPath();
            g.arc(sx(v, mid), sy(v, mid), 85000 * k, 0, Math.PI * 2);
            g.stroke();
            g.beginPath();
            g.arc(sx(v, mid), sy(v, mid), 16000 * k, 0, Math.PI * 2);
            g.strokeStyle = tokens.colorCarromLineRed;
            g.stroke();
            // Diagonal arrows towards the pockets.
            g.strokeStyle = tokens.colorCarromLine;
            for (const [ex, ey] of [[-1, -1], [1, -1], [-1, 1], [1, 1]] as const) {
              line(g, sx(v, mid + ex * 130000), sy(v, mid + ey * 130000), sx(v, mid + ex * 270000), sy(v, mid + ey * 270000));
            }
            if (myTurn()) {
              // The zone the striker may slide in.
              g.fillStyle = tokens.colorCarromZone;
              g.fillRect(sx(v, mid - bh), sy(v, by + w), 2 * bh * k, 2 * w * k);
            }
            for (let p = 0; p < 4; p++) {
              const pk = pocket(cfg, p);
              disc(g, sx(v, pk.x), sy(v, pk.y), pk.r * k, tokens.colorCarromPocket);
            }
          }

          function draw(): void {
            const g = begin(canvas);
            if (!g) return;
            const v = view();
            board(g, v);
            const aiming = myTurn();
            if (aiming) {
              const e = guide();
              g.strokeStyle = tokens.colorCarromGuide;
              g.lineWidth = 1.5;
              g.setLineDash([6, 5]);
              line(g, sx(v, striker.x), sy(v, striker.y), sx(v, e.x), sy(v, e.y));
              g.setLineDash([]);
              drawStriker(g, v, e.x, e.y, true);
              if (e.hit >= 0) {
                const k = shown[e.hit]!;
                const L = Math.hypot(k.x - e.x, k.y - e.y) || 1;
                const len = r * 9;
                line(g, sx(v, k.x), sy(v, k.y), sx(v, k.x + ((k.x - e.x) / L) * len), sy(v, k.y + ((k.y - e.y) / L) * len));
              }
            }
            const ring = aiming ? new Set(targets()) : new Set<number>();
            shown.forEach((k, i) => {
              if (k.on) coin(g, v, i, k, ring.has(i));
            });
            if (striker.on) drawStriker(g, v, striker.x, striker.y);
          }

          function frame(): void {
            raf = requestAnimationFrame(frame);
            hud();
            draw();
          }

          function placeFor(side: 'player' | 'ai'): void {
            striker = { x: defaultPlace(cfg, s.coins, side), y: baseOf(cfg, side), on: true };
          }

          /** Animates a shot from the recorded steps, then applies it through the rules. */
          function play(a: CarromShot): void {
            busy = true;
            power = 0;
            striker = { x: a.sx, y: baseOf(cfg, a.by), on: true };
            const frames: Array<{ coins: Coin[]; st: { x: number; y: number; on: boolean } }> = [];
            let n = 0;
            simulateShot(cfg, s.coins, a.by, a.sx, a.x, a.y, a.power, (bodies) => {
              if (++n % tm.stepsPerFrame === 0) {
                frames.push({
                  coins: bodies.slice(1).map((b) => ({ x: b.x, y: b.y, on: b.on })),
                  st: { x: bodies[0]!.x, y: bodies[0]!.y, on: bodies[0]!.on },
                });
              }
            });
            cancel = playback(api, frames, (f) => {
              shown = f.coins;
              striker = f.st;
            }, () => {
              const before = s.queen;
              s = rules.apply(s, a);
              shown = s.coins;
              if (s.last.foul) toast(api.body, t(a.by === 'player' ? 'carromFoulPlayer' : 'carromFoulAi'));
              else if (s.queen === a.by && before !== a.by) toast(api.body, t('carromCovered'));
              else if (before === 'pending' && s.queen === '') toast(api.body, t('carromQueenBack'));
              else if (s.last.pots.length > 0) toast(api.body, `+${s.last.pots.filter((i) => ownerOf(i) === a.by).length}`);
              const res = rules.result(s);
              if (res) {
                api.finish(res);
                return;
              }
              placeFor(s.turn);
              if (s.turn === 'ai') {
                timer.later(tm.aiThinkS * 1000, () => {
                  const next = rules.aiAction(s, ctx.difficulty, ai) as CarromShot;
                  striker = { x: next.sx, y: baseOf(cfg, 'ai'), on: true };
                  timer.later(350, () => play(next));
                });
              } else {
                busy = false;
                aimNearest();
              }
            });
          }

          // Over the board: slide the striker when the press starts on the baseline, else turn the aim.
          let sliding = false;
          let last = { x: 0, y: 0 };
          bindDrag(canvas, {
            canStart: (e) => {
              if (!myTurn()) return false;
              last = toWorld(canvas, view(), e);
              sliding = Math.abs(last.y - cfg.baseY) < 2.2 * SR && Math.abs(last.x - mid) < cfg.baseHalf + 2 * SR;
              return true;
            },
            move(_dx, _dy, e) {
              if (!myTurn()) return;
              const p = toWorld(canvas, view(), e);
              if (sliding) {
                const x = Math.round(Math.max(mid - cfg.baseHalf, Math.min(mid + cfg.baseHalf, p.x)));
                if (canPlace(cfg, s.coins, 'player', x)) striker = { x, y: cfg.baseY, on: true };
              } else {
                const near = (q: { x: number; y: number }): boolean => Math.hypot(q.x - striker.x, q.y - striker.y) < 2 * SR;
                if (!near(p) && !near(last)) {
                  angle += Math.atan2(p.y - striker.y, p.x - striker.x) - Math.atan2(last.y - striker.y, last.x - striker.x);
                }
              }
              last = p;
            },
            release(dx, dy, ok) {
              if (ok && !sliding && myTurn() && Math.hypot(dx, dy) < TAP_PX && Math.hypot(last.x - striker.x, last.y - striker.y) > SR) {
                angle = Math.atan2(last.y - striker.y, last.x - striker.x);
              }
              sliding = false;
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
              play({
                by: 'player', op: 'shot', power: p, sx: striker.x,
                x: striker.x + Math.round(Math.cos(angle) * AIM_R), y: striker.y + Math.round(Math.sin(angle) * AIM_R),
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
