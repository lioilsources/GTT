import { minigameCatalog } from '../../gen/ids';
import { tokens } from '../../gen/tokens';
import type { Minigame, MinigameEnv } from '../api';
import { begin, capture, disc, roundRect, toast } from '../canvas';
import { GameClock } from '../clock';
import { h } from '../dom';
import { mountShell } from '../shell';
import { beatTimes, DragonboatRules, dragonboatConfig, placeOf, type DragonboatAction, type DragonboatState } from './rules';

/** Swipe up: at least this many CSS px upwards, faster than SWIPE_MS (spec "UI", as Double Dutch). */
export const SWIPE_PX = 40, SWIPE_MS = 300;
/** Course units visible on screen (UI only). */
const VIEW_SPAN = 150;
/** How long the paddles take one pull (UI only). */
const PULL_MS = 260;

/**
 * Which beat an input at `atMs` belongs to: `next` when it comes at most okMs before its time or
 * later; null (ignored) when earlier.
 */
export function inputErr(times: readonly number[], next: number, atMs: number, okMs: number): number | null {
  const tb = times[next];
  if (tb === undefined || atMs < tb - okMs) return null;
  return Math.floor(atMs - tb);
}

/** Moves a shown distance towards the real one so boats glide between beats. */
export function glide(shown: number, real: number, dtMs: number): number {
  const k = 1 - Math.exp(-Math.max(0, dtMs) / 180);
  return shown + (real - shown) * k;
}

/** Paddle swing −1…1 for a pull that started at `t0` (−1 = forward, reaching for the catch). */
export function paddleSwing(t0: number, ms: number): number {
  const ph = (ms - t0) / PULL_MS;
  if (ph < 0 || ph >= 2) return -1;
  return ph < 1 ? -1 + 2 * ph : 1 - 2 * (ph - 1);
}

/** Dragon boats, specs/minigames/dragonboat.md: paddle on the drum beat, swipe up for a power stroke. */
export function dragonboat(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.dragonboat;
  return {
    meta: minigameCatalog.dragonboat,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'dragonboat',
        rules: ['dragonboatRules1', 'dragonboatRules2', 'dragonboatRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const cfg = dragonboatConfig(tm, ctx.difficulty);
          const rules = new DragonboatRules();
          const clock = GameClock.of(api);
          let s: DragonboatState = rules.init(cfg, ctx.seed);
          const times = beatTimes(cfg, tm.leadInMs);
          let finished = false;
          let shownMe = 0;
          const shownNpc = s.npc.map(() => 0);
          let pullAt = -1e9, pullPower = false, lastMs = 0;
          const npcCols = [tokens.colorDragonboatNpcA, tokens.colorDragonboatNpcB, tokens.colorDragonboatNpcC];

          const canvas = h('canvas.mgc-canvas');
          const info = h('div.mgc-info');
          const wrap = h('div.mgc-wrap', {}, canvas);
          api.body.append(h('div.mgc', {}, info, wrap));

          function play(a: DragonboatAction): void {
            if (finished) return;
            const before = s;
            s = rules.apply(s, a);
            if (a.by === 'player') {
              const missed = s.misses > before.misses;
              const power = s.powers > before.powers;
              if (!missed) {
                pullAt = clock.now;
                pullPower = power;
              }
              const word = missed
                ? t('dragonboatMiss')
                : power
                  ? t('dragonboatPower')
                  : s.perfect > before.perfect
                    ? t('dragonboatPerfect')
                    : s.good > before.good
                      ? t('dragonboatGood')
                      : t('dragonboatOk');
              toast(wrap, s.combo >= 2 && !missed ? `${word} · ${t('dragonboatCombo', { n: s.combo })}` : word, 600);
            }
            const r = rules.result(s);
            if (r) {
              finished = true;
              api.finish(r);
            }
          }

          function boat(g: CanvasRenderingContext2D, x: number, bowY: number, len: number, w: number, hull: string, swing: number, power: boolean, drumLit: boolean): void {
            // Hull: a long narrow boat, bow up.
            g.fillStyle = hull;
            roundRect(g, x - w / 2, bowY, w, len, w / 2);
            g.fill();
            // Tail at the stern.
            g.beginPath();
            g.moveTo(x - w * 0.3, bowY + len - w * 0.2);
            g.lineTo(x + w * 0.3, bowY + len - w * 0.2);
            g.lineTo(x, bowY + len + w * 0.9);
            g.closePath();
            g.fill();
            // Dragon head on the bow: neck, head, mane spikes and an eye.
            const hy = bowY - w * 0.5;
            g.fillStyle = tokens.colorDragonboatDragon;
            g.beginPath();
            g.moveTo(x - w * 0.45, bowY + w * 0.4);
            g.lineTo(x + w * 0.45, bowY + w * 0.4);
            g.lineTo(x + w * 0.35, hy);
            g.lineTo(x - w * 0.35, hy);
            g.closePath();
            g.fill();
            disc(g, x, hy, w * 0.5, tokens.colorDragonboatDragon);
            g.beginPath();
            for (const sx of [-1, 1]) {
              g.moveTo(x + sx * w * 0.3, hy + w * 0.2);
              g.lineTo(x + sx * w * 0.9, hy + w * 0.5);
              g.lineTo(x + sx * w * 0.35, hy + w * 0.6);
            }
            g.fill();
            disc(g, x - w * 0.18, hy - w * 0.1, w * 0.1, tokens.colorDragonboatEye);
            disc(g, x + w * 0.18, hy - w * 0.1, w * 0.1, tokens.colorDragonboatEye);
            // Drummer at the bow.
            disc(g, x, bowY + w * 0.9, w * 0.32, drumLit ? tokens.colorDragonboatDrumHead : tokens.colorDragonboatDrum);
            // Crew in pairs with paddles.
            const rows = 5;
            g.lineCap = 'round';
            for (let i = 0; i < rows; i++) {
              const cy = bowY + w * 1.7 + (i * (len - w * 2.4)) / (rows - 1);
              for (const sx of [-1, 1]) {
                disc(g, x + sx * w * 0.22, cy, w * 0.17, tokens.colorDragonboatCrew);
                const reach = w * (power ? 0.95 : 0.75);
                g.strokeStyle = power && swing > -1 ? tokens.colorDragonboatPower : tokens.colorDragonboatPaddle;
                g.lineWidth = Math.max(1.5, w * 0.12);
                g.beginPath();
                g.moveTo(x + sx * w * 0.35, cy);
                g.lineTo(x + sx * (w * 0.5 + reach), cy + swing * w * 0.8);
                g.stroke();
              }
            }
          }

          function draw(): void {
            const ms = clock.now;
            const dt = ms - lastMs;
            lastMs = ms;
            shownMe = glide(shownMe, s.dist, dt);
            for (let k = 0; k < shownNpc.length; k++) shownNpc[k] = glide(shownNpc[k]!, s.npc[k]!, dt);
            api.status(t('scoreValue', { score: s.score }));
            info.textContent = t('dragonboatPlace', { n: placeOf(s), max: s.npc.length + 1 });
            const g = begin(canvas);
            if (!g) return;
            const W = canvas.clientWidth, H = canvas.clientHeight;
            const u = Math.min(W, H);
            const scale = (H * 0.78) / VIEW_SPAN;
            const meY = H * 0.42;
            const yOf = (d: number): number => meY - (d - shownMe) * scale;
            g.fillStyle = tokens.colorDragonboatWater;
            g.fillRect(0, 0, W, H);
            // Waves drift with the course so the water moves past the boats.
            g.strokeStyle = tokens.colorDragonboatWave;
            g.lineWidth = 2;
            const step = 18;
            const first = Math.floor((shownMe - VIEW_SPAN) / step) * step;
            for (let d = first; d < shownMe + VIEW_SPAN; d += step) {
              const y = yOf(d);
              const off = ((d / step) % 2) * W * 0.12;
              for (let x = off + W * 0.05; x < W; x += W * 0.24) {
                g.beginPath();
                g.moveTo(x, y);
                g.quadraticCurveTo(x + W * 0.03, y - 5, x + W * 0.06, y);
                g.stroke();
              }
            }
            // Lanes: player second from the left.
            const lanes = shownNpc.length + 1;
            const laneW = W / lanes;
            g.strokeStyle = tokens.colorDragonboatLane;
            g.lineWidth = 3;
            for (let i = 1; i < lanes; i++) {
              g.beginPath();
              g.moveTo(i * laneW, 0);
              g.lineTo(i * laneW, H);
              g.stroke();
            }
            // Finish line: a checkered band across the water (no text, no flags).
            const fy = yOf(cfg.course);
            if (fy > -20 && fy < H) {
              const sq = W / 16;
              for (let i = 0; i < 16; i++) {
                g.fillStyle = i % 2 === 0 ? tokens.colorDragonboatFinish : tokens.colorDragonboatLane;
                g.fillRect(i * sq, fy - sq / 2, sq, sq / 2);
                g.fillStyle = i % 2 === 1 ? tokens.colorDragonboatFinish : tokens.colorDragonboatLane;
                g.fillRect(i * sq, fy, sq, sq / 2);
              }
            }
            // Boats: the bow sits at the boat's distance.
            const bw = Math.min(laneW * 0.32, u * 0.08);
            const blen = bw * 7;
            const beatT = times[Math.max(0, s.next - 1)] ?? 0;
            const drumLit = ms - beatT < 120 && s.next > 0;
            const order = [1, 0, 2, 3].slice(0, lanes);
            for (let k = 0; k < shownNpc.length; k++) {
              const lane = order[k + 1]!;
              const swing = s.next > 0 ? paddleSwing(beatT, ms) : -1;
              boat(g, (lane + 0.5) * laneW, yOf(shownNpc[k]!), blen, bw, npcCols[k % npcCols.length]!, swing, false, drumLit);
            }
            boat(g, (order[0]! + 0.5) * laneW, yOf(shownMe), blen, bw, tokens.colorDragonboatHull, paddleSwing(pullAt, ms), pullPower, drumLit);

            // The drum at the bottom with a ring closing on it before the beat.
            const dx = W / 2, dy = H * 0.9, dr = u * 0.07;
            disc(g, dx, dy, dr * 1.15, tokens.colorDragonboatDrum);
            disc(g, dx, dy, dr, drumLit ? tokens.colorDragonboatRing : tokens.colorDragonboatDrumHead);
            if (!s.over) {
              const left = times[s.next]! - ms;
              if (left < 1200) disc(g, dx, dy, dr * (1 + Math.max(0, left) / 350), 'transparent', tokens.colorDragonboatRing, 3);
            }
            // Crew strength next to the drum; grey when a power stroke is not possible.
            const sw = u * 0.05, sh = u * 0.22, sx = dx + dr * 2.2, sy = dy + dr - sh;
            g.fillStyle = tokens.colorDragonboatLane;
            roundRect(g, sx, sy, sw, sh, sw / 3);
            g.fill();
            const f = s.stamina / cfg.maxStamina;
            g.fillStyle = s.stamina >= cfg.powerCost ? tokens.colorDragonboatStamina : tokens.colorDragonboatMiss;
            roundRect(g, sx, sy + sh * (1 - f), sw, sh * f, sw / 3);
            g.fill();
            // Power arrow above the gauge.
            g.fillStyle = s.stamina >= cfg.powerCost ? tokens.colorDragonboatPower : tokens.colorDragonboatMiss;
            g.beginPath();
            g.moveTo(sx + sw / 2, sy - sw * 1.4);
            g.lineTo(sx + sw * 1.1, sy - sw * 0.3);
            g.lineTo(sx - sw * 0.1, sy - sw * 0.3);
            g.closePath();
            g.fill();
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
            // No stroke until ok_ms after the beat: a miss.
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
