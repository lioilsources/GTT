import { minigameCatalog } from '../../gen/ids';
import { tokens } from '../../gen/tokens';
import type { Minigame, MinigameEnv } from '../api';
import { begin, capture, disc, toast } from '../canvas';
import { GameClock } from '../clock';
import { h } from '../dom';
import { mountShell } from '../shell';
import { catchTimes, KendamaRules, kendamaConfig, type KendamaAction, type KendamaState } from './rules';

/** Swipe up: at least this many CSS px upwards, faster than SWIPE_MS (spec "UI", as Double Dutch). */
export const SWIPE_PX = 40, SWIPE_MS = 300;
/** How long a dropped ball dangles below the ken (UI only). */
const DROP_MS = 500;

/**
 * Which catch an input at `atMs` belongs to: `next` when it comes at most okMs before its time or
 * later; null (ignored) when earlier.
 */
export function inputErr(times: readonly number[], next: number, atMs: number, okMs: number): number | null {
  const tc = times[next];
  if (tc === undefined || atMs < tc - okMs) return null;
  return Math.floor(atMs - tc);
}

/**
 * Ball height above its catch point as a fraction of the flight's apex height: a parabola from the
 * previous catch (0) through the apex at half the gap (1) to the next catch (0).
 */
export function flightLift(t0: number, t1: number, ms: number): number {
  const ph = Math.max(0, Math.min(1, (ms - t0) / Math.max(1, t1 - t0)));
  return 4 * ph * (1 - ph);
}

/** Kendama, specs/minigames/kendama.md: tap to catch the ball in the cup, swipe up to spike it. */
export function kendama(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.kendama;
  return {
    meta: minigameCatalog.kendama,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'kendama',
        rules: ['kendamaRules1', 'kendamaRules2', 'kendamaRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const cfg = kendamaConfig(tm, ctx.difficulty);
          const rules = new KendamaRules();
          const clock = GameClock.of(api);
          let s: KendamaState = rules.init(cfg, ctx.seed);
          const times = catchTimes(cfg, s.kinds, tm.leadInMs);
          let finished = false;
          let dropAt = -1e9;

          const canvas = h('canvas.mgc-canvas');
          const info = h('div.mgc-info');
          const wrap = h('div.mgc-wrap', {}, canvas);
          api.body.append(h('div.mgc', {}, info, wrap));

          function play(a: KendamaAction): void {
            if (finished) return;
            const before = s;
            s = rules.apply(s, a);
            if (a.by === 'player') {
              const dropped = s.drops > before.drops;
              if (dropped) dropAt = clock.now;
              const word = dropped ? t('kendamaDrop') : s.perfect > before.perfect ? t('kendamaPerfect') : s.good > before.good ? t('kendamaGood') : t('kendamaOk');
              toast(wrap, s.combo >= 2 && !dropped ? `${word} · ${t('kendamaCombo', { n: s.combo })}` : word, 600);
            }
            const r = rules.result(s);
            if (r) {
              finished = true;
              api.finish(r);
            }
          }

          function draw(): void {
            const ms = clock.now;
            api.status(t('scoreValue', { score: s.score }));
            info.textContent = t('kendamaDrops', { n: s.drops, max: cfg.maxDrops });
            const g = begin(canvas);
            if (!g) return;
            const W = canvas.clientWidth, H = canvas.clientHeight;
            const u = Math.min(W, H);
            g.fillStyle = tokens.colorCityTokyoPark;
            g.fillRect(0, 0, W, H);
            // The ken: a handle with a cross piece (cups on its ends) and the spike on top.
            const kx = W / 2, handTop = H * 0.7, handBot = H * 0.9;
            const cupY = H * 0.66, spikeTip = H * 0.6;
            g.strokeStyle = tokens.colorKendamaKen;
            g.lineCap = 'round';
            g.lineWidth = u * 0.035;
            g.beginPath();
            g.moveTo(kx, handBot);
            g.lineTo(kx, spikeTip);
            g.stroke();
            g.lineWidth = u * 0.03;
            g.beginPath();
            g.moveTo(kx - u * 0.1, cupY);
            g.lineTo(kx + u * 0.1, cupY);
            g.stroke();
            for (const dx of [-1, 1]) {
              g.fillStyle = tokens.colorKendamaKen;
              g.beginPath();
              g.arc(kx + dx * u * 0.1, cupY - u * 0.01, u * 0.035, 0, Math.PI);
              g.fill();
            }
            disc(g, kx, handTop + (handBot - handTop) * 0.5, u * 0.02, tokens.colorKendamaKen);

            // The ball: flies from the previous catch to the next one; a spike catch flies higher.
            const br = u * 0.04;
            const i = Math.min(s.next, times.length - 1);
            const t1 = times[i]!, t0 = i > 0 ? times[i - 1]! : 0;
            const spike = !s.over && s.kinds[s.next] === 1;
            const landY = spike ? spikeTip - br * 0.6 : cupY - br;
            const apex = (spike ? 0.48 : 0.36) * H;
            const dropped = ms - dropAt < DROP_MS;
            let bx = kx, by: number;
            if (dropped || s.over) {
              // Dangling below the cross piece on the string, swinging out.
              const k = Math.max(0, 1 - (ms - dropAt) / DROP_MS);
              bx = kx + Math.sin((ms - dropAt) / 70) * u * 0.12 * k;
              by = cupY + H * 0.12;
            } else {
              by = landY - apex * flightLift(t0, t1, ms);
            }
            // String from the cross piece to the ball.
            g.strokeStyle = tokens.colorKendamaString;
            g.lineWidth = 1.5;
            g.beginPath();
            g.moveTo(kx, cupY);
            g.quadraticCurveTo(kx + u * 0.08, (cupY + by) / 2, bx, by);
            g.stroke();
            disc(g, bx, by, br, dropped ? tokens.colorKendamaMiss : tokens.colorKendamaBall);

            // Approaching catch: a ring closing on the landing point, an arrow before a spike catch.
            if (!s.over) {
              const left = times[s.next]! - ms;
              const col = spike ? tokens.colorKendamaSpike : tokens.colorKendamaRing;
              const r0 = br * 1.6;
              const r = r0 * (1 + Math.max(0, left) / 400);
              if (left < 1200) disc(g, kx, landY, r, 'transparent', col, 3);
              if (spike) {
                const ay = H * 0.2, aw = u * 0.06;
                g.fillStyle = col;
                g.beginPath();
                g.moveTo(kx, ay - aw);
                g.lineTo(kx + aw, ay + aw * 0.4);
                g.lineTo(kx - aw, ay + aw * 0.4);
                g.closePath();
                g.fill();
              }
            }
          }

          function step(now: number): void {
            const ms = clock.frame(now);
            if (finished || api.paused || s.over) return;
            // A held finger that has not swiped up within SWIPE_MS is a tap (its time is the touch).
            if (down && !down.sent) {
              if (now - down.real >= SWIPE_MS) send(0);
              else if (down.at >= times[s.next]! - cfg.okMs) return;
            }
            if (s.over) return;
            // No input until ok_ms after the catch time: a drop.
            if (ms > times[s.next]! + cfg.okMs) play({ by: 'player', op: 'miss' });
          }

          let down: { id: number; x: number; y: number; at: number; real: number; sent: boolean } | null = null;
          const send = (input: number): void => {
            if (!down || down.sent) return;
            down.sent = true;
            const err = inputErr(times, s.next, down.at, cfg.okMs);
            if (err !== null) play({ by: 'player', op: 'hit', input, errMs: err });
          };
          canvas.addEventListener('pointerdown', (e) => {
            if (api.paused || finished || down) return;
            e.preventDefault();
            capture(canvas, e.pointerId);
            const now = performance.now();
            down = { id: e.pointerId, x: e.clientX, y: e.clientY, at: clock.at(now), real: now, sent: false };
          });
          canvas.addEventListener('pointermove', (e) => {
            if (!down || e.pointerId !== down.id) return;
            if (down.y - e.clientY >= SWIPE_PX && performance.now() - down.real < SWIPE_MS) send(1);
          });
          const up = (e: PointerEvent): void => {
            if (!down || e.pointerId !== down.id) return;
            if (e.type === 'pointerup') {
              const swipe = down.y - e.clientY >= SWIPE_PX && performance.now() - down.real < SWIPE_MS;
              send(swipe ? 1 : 0);
            }
            down = null;
          };
          canvas.addEventListener('pointerup', up);
          canvas.addEventListener('pointercancel', up);
          const onKey = (e: KeyboardEvent): void => {
            if (api.paused || finished || e.repeat) return;
            const input = e.code === 'Space' ? 0 : e.code === 'ArrowUp' ? 1 : -1;
            if (input < 0) return;
            e.preventDefault();
            const err = inputErr(times, s.next, clock.at(performance.now()), cfg.okMs);
            if (err !== null) play({ by: 'player', op: 'hit', input, errMs: err });
          };
          window.addEventListener('keydown', onKey);

          let raf = 0;
          const frame = (now: number): void => {
            raf = requestAnimationFrame(frame);
            step(now);
            draw();
          };
          raf = requestAnimationFrame(frame);
          return {
            stop: () => {
              cancelAnimationFrame(raf);
              window.removeEventListener('keydown', onKey);
            },
            timeout: () => play({ by: 'timeout' }),
          };
        },
      }, onFinish),
  };
}
