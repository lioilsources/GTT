import { minigameCatalog } from '../../gen/ids';
import type { MessageKey } from '../../gen/i18n';
import { tokens } from '../../gen/tokens';
import type { Minigame, MinigameEnv } from '../api';
import { begin, disc, roundRect, toast } from '../canvas';
import { GameClock } from '../clock';
import { h } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { KriketRules, kriketConfig, type KriketAction, type KriketState } from './rules';

/** Pause between the end of one ball and the next run-up (UI only). */
const NEXT_MS = 1100;
/**
 * Yard geometry as fractions of the field, shared with the Flutter client: the bowler at the back
 * fence, the bin and the batter near the bottom, where a ball of each line arrives, and the bounce.
 */
export const YARD = {
  fence: 0.07, bowlerY: 0.14, arriveY: 0.8, binY: 0.86, batterX: 0.62, bounce: 0.6,
  lineX: [0.2, 0.5, 0.8] as const,
};

/** Shot direction of a tap at canvas x: the left, middle or right third of the yard. */
export function dirAt(x: number, width: number): number {
  return Math.max(0, Math.min(2, Math.floor((3 * x) / width)));
}

/** Ball position along its flight (f 0 at release, 1 at arrival): one bounce at YARD.bounce. */
export function ballAt(line: number, f: number, W: number, H: number): { x: number; y: number; lift: number } {
  const x0 = W * 0.5, y0 = H * (YARD.bowlerY + 0.03);
  const x1 = W * YARD.lineX[line]!, y1 = H * YARD.arriveY;
  const x = x0 + (x1 - x0) * f, y = y0 + (y1 - y0) * f;
  // Height above the ground: an arc to the bounce, a lower one after it.
  const b = YARD.bounce;
  const lift = f < b ? Math.sin((Math.PI * f) / b) * 0.08 : Math.sin((Math.PI * (f - b)) / (2 * (1 - b))) * 0.035;
  return { x, y, lift: lift * H };
}

/** Backyard cricket, specs/minigames/kriket.md: tap the third the ball comes into, on time. */
export function kriket(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.kriket;
  return {
    meta: minigameCatalog.kriket,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'kriket',
        rules: ['kriketRules1', 'kriketRules2', 'kriketRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const cfg = kriketConfig(tm, ctx.difficulty);
          const rules = new KriketRules();
          const ai = aiPrng(ctx.seed);
          const clock = GameClock.of(api);
          let s: KriketState = rules.init(cfg, ctx.seed);
          let finished = false;
          let nextAt = NEXT_MS;
          let bowlAt = 0;
          /** Swing animation: direction and when (game ms). */
          let swing: { dir: number; at: number } | null = null;

          const canvas = h('canvas.mgc-canvas');
          const info = h('div.mgc-info');
          const wrap = h('div.mgc-wrap', {}, canvas);
          api.body.append(h('div.mgc', {}, info, wrap));

          function play(a: KriketAction): void {
            if (finished) return;
            s = rules.apply(s, a);
            if (a.by === 'player') {
              if (s.last) toast(wrap, t(`kriketLast_${s.last}` as MessageKey), 1000);
              nextAt = clock.now + NEXT_MS;
            }
            const r = rules.result(s);
            if (r) {
              finished = true;
              api.finish(r);
            }
          }

          const arrival = (): number => bowlAt + s.ball.flightMs;

          function step(now: number): void {
            const ms = clock.frame(now);
            if (finished || api.paused) return;
            if (s.phase === 'bowl' && ms >= nextAt) {
              play(rules.aiAction(s, cfg.level, ai));
              bowlAt = ms;
              swing = null;
            } else if (s.phase === 'bat' && ms > arrival() + cfg.edgeMs) {
              play({ by: 'player', op: 'leave' });
            }
          }

          function draw(): void {
            api.status(t('kriketRuns', { n: s.runs }));
            info.textContent = t('kriketCount', {
              ball: Math.min(s.balls + (s.phase === 'bat' ? 1 : 0), cfg.maxBalls), balls: cfg.maxBalls,
              out: s.wickets, outs: cfg.maxWickets,
            });
            const g = begin(canvas);
            if (!g) return;
            const W = canvas.clientWidth, H = canvas.clientHeight, m = Math.min(W, H);
            const ms = clock.now;
            // Lawn with mowing stripes and the back fence.
            g.fillStyle = tokens.colorKriketGrass;
            g.fillRect(0, 0, W, H);
            g.fillStyle = tokens.colorKriketStripe;
            for (let i = 0; i < 8; i += 2) g.fillRect(0, H * (YARD.fence + (i * (1 - YARD.fence)) / 8), W, (H * (1 - YARD.fence)) / 8);
            g.fillStyle = tokens.colorKriketFence;
            g.fillRect(0, 0, W, H * YARD.fence);
            g.strokeStyle = tokens.colorKriketFenceEdge;
            g.lineWidth = 1;
            for (let x = 0; x < W; x += m * 0.05) {
              g.beginPath();
              g.moveTo(x, 0);
              g.lineTo(x, H * YARD.fence);
              g.stroke();
            }
            // Worn pitch from the bowler to the bin.
            g.fillStyle = tokens.colorKriketPitch;
            g.beginPath();
            g.moveTo(W * 0.45, H * YARD.bowlerY);
            g.lineTo(W * 0.55, H * YARD.bowlerY);
            g.lineTo(W * 0.62, H * YARD.binY);
            g.lineTo(W * 0.38, H * YARD.binY);
            g.closePath();
            g.fill();
            // The three thirds; the ball's one lights up while it flies.
            for (let i = 0; i < 3; i++) {
              g.fillStyle = s.phase === 'bat' && s.ball.line === i ? tokens.colorKriketLaneHot : tokens.colorKriketLane;
              g.fillRect((W * i) / 3 + 2, H * 0.62, W / 3 - 4, H * 0.3);
            }
            // Bowler.
            disc(g, W * 0.5, H * YARD.bowlerY, m * 0.035, tokens.colorKriketRival);
            // Wheelie bin as the wicket.
            const bw = m * 0.09, bh = m * 0.12;
            g.fillStyle = tokens.colorKriketBin;
            roundRect(g, W * 0.5 - bw / 2, H * YARD.binY - bh / 2, bw, bh, 4);
            g.fill();
            g.fillStyle = tokens.colorKriketBinLid;
            g.fillRect(W * 0.5 - bw * 0.55, H * YARD.binY - bh / 2 - 4, bw * 1.1, 6);
            // Batter and bat: the bat swings towards the tapped third.
            const bx = W * YARD.batterX, by = H * (YARD.binY + 0.02);
            disc(g, bx, by, m * 0.045, tokens.colorKriketPlayer);
            const swinging = swing && ms - swing.at < 250;
            const tx = swinging ? W * YARD.lineX[swing!.dir]! : bx - m * 0.06;
            const ty = swinging ? H * YARD.arriveY : by - m * 0.12;
            g.strokeStyle = tokens.colorKriketBat;
            g.lineWidth = 7;
            g.lineCap = 'round';
            g.beginPath();
            g.moveTo(bx - m * 0.02, by - m * 0.02);
            g.lineTo(bx + (tx - bx) * 0.6, by + (ty - by) * 0.6);
            g.stroke();
            // Ball in flight with its shadow on the grass.
            if (s.phase === 'bat') {
              const f = Math.min(1.25, Math.max(0, (ms - bowlAt) / s.ball.flightMs));
              const b = ballAt(s.ball.line, f, W, H);
              const r = m * (0.012 + 0.014 * Math.min(1, f));
              disc(g, b.x, b.y, r, tokens.colorKriketShadow);
              disc(g, b.x, b.y - b.lift, r, tokens.colorKriketBall);
            }
          }

          canvas.addEventListener('pointerdown', (e) => {
            if (api.paused || finished || s.phase !== 'bat') return;
            e.preventDefault();
            const at = clock.at(performance.now());
            if (at < arrival() - 2 * cfg.edgeMs) return;
            const r = canvas.getBoundingClientRect();
            const dir = dirAt(e.clientX - r.left, canvas.clientWidth);
            swing = { dir, at };
            play({ by: 'player', op: 'shot', dir, errMs: Math.floor(at - arrival()) });
          });

          let raf = 0;
          const frame = (now: number): void => {
            raf = requestAnimationFrame(frame);
            step(now);
            draw();
          };
          raf = requestAnimationFrame(frame);
          return { stop: () => cancelAnimationFrame(raf), timeout: () => play({ by: 'timeout' }) };
        },
      }, onFinish),
  };
}
