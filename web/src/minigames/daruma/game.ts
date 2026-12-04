import { minigameCatalog } from '../../gen/ids';
import type { MessageKey } from '../../gen/i18n';
import { tokens } from '../../gen/tokens';
import type { Minigame, MinigameEnv } from '../api';
import { begin, bindDrag, disc, roundRect, toast } from '../canvas';
import { h } from '../dom';
import { mountShell } from '../shell';
import { DarumaRules, darumaConfig, LAST_GOOD, LAST_OK, LAST_PERFECT, LAST_STRONG, LAST_WEAK, type DarumaState } from './rules';

/** Below this many CSS px of horizontal travel a release is not a strike (UI only). */
const MIN_SWIPE_PX = 12;
/** Animation lengths (UI only). */
const KNOCK_MS = 380, FALL_MS = 700;

/** Swipe → power 1–100: |dx| over `fullSwipe` ‰ of the play width (specs/minigames/daruma.md "UI"). */
export function swipePower(dx: number, width: number, fullSwipe: number): number {
  const full = (fullSwipe * width) / 1000;
  if (full <= 0) return 1;
  return Math.max(1, Math.min(100, Math.round((Math.abs(dx) * 100) / full)));
}

const blockColor = (w: number): string =>
  w === 0 ? tokens.colorDarumaLight : w === 1 ? tokens.colorDarumaMedium : tokens.colorDarumaHeavy;

const lastWord: Record<number, MessageKey> = {
  [LAST_PERFECT]: 'darumaPerfect',
  [LAST_GOOD]: 'darumaGood',
  [LAST_OK]: 'darumaOk',
  [LAST_WEAK]: 'darumaWeak',
  [LAST_STRONG]: 'darumaStrong',
};

/** Daruma otoshi, specs/minigames/daruma.md: swipe the bottom block out without toppling the tower. */
export function daruma(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.daruma;
  return {
    meta: minigameCatalog.daruma,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'daruma',
        rules: ['darumaRules1', 'darumaRules2', 'darumaRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const cfg = darumaConfig(tm, ctx.difficulty);
          const rules = new DarumaRules();
          let s: DarumaState = rules.init(cfg, ctx.seed);
          // What is drawn: the tower before the strike while the animation runs.
          let shownBlocks = [...s.blocks];
          let shownWob = 0;
          let power = 0;
          let dir = 1;
          let busy = false;
          let anim: { kind: 'knock' | 'fall'; at: number; dir: number } | null = null;
          let raf = 0;
          let timer = 0;

          const canvas = h('canvas.mgc-canvas');
          const info = h('div.mgc-info');
          const wrap = h('div.mgc-wrap', {}, canvas);
          api.body.append(h('div.mgc', {}, info, wrap));

          function hud(): void {
            api.status(t('scoreValue', { score: s.score }));
            const text = s.over ? '' : t('darumaTower', { n: s.tower, total: cfg.towers });
            if (info.textContent !== text) info.textContent = text;
          }

          function draw(now: number): void {
            const g = begin(canvas);
            if (!g) return;
            const W = canvas.clientWidth, H = canvas.clientHeight;
            g.fillStyle = tokens.colorWorldDayPark;
            g.fillRect(0, 0, W, H);
            // Stall table.
            const table = H * 0.72;
            g.fillStyle = tokens.colorDarumaStall;
            g.fillRect(0, table, W, H - table);
            const bw = Math.min(W * 0.42, 190);
            const unit = Math.min(H * 0.07, 46);
            const hgt = (w: number): number => unit * (1 + w * 0.15);
            // Sway: angle proportional to the wobble, oscillating in time.
            const amp = (shownWob / Math.max(1, cfg.wobMax)) * 0.12;
            let ang = amp * Math.sin(now / 160);
            let fallT = 0;
            if (anim && anim.kind === 'fall') {
              fallT = Math.min(1, (now - anim.at) / FALL_MS);
              ang = anim.dir * fallT * fallT * (Math.PI / 2.2);
            }
            const cx = W / 2;
            g.save();
            g.translate(cx, table);
            g.rotate(ang);
            let y = 0;
            const knocking = anim && anim.kind === 'knock' ? Math.min(1, (now - anim.at) / KNOCK_MS) : 0;
            shownBlocks.forEach((w, i) => {
              const bh = hgt(w);
              // While a block flies out, the rest drops by its height.
              const drop = i > 0 && anim?.kind === 'knock' ? hgt(shownBlocks[0]!) * knocking : 0;
              let x = -bw / 2;
              if (i === 0 && anim?.kind === 'knock') x += anim.dir * W * knocking;
              g.fillStyle = blockColor(w);
              roundRect(g, x, -y - bh + drop, bw, bh, 6);
              g.fill();
              g.strokeStyle = tokens.colorDarumaInk;
              g.lineWidth = 1.5;
              g.stroke();
              y += bh;
            });
            const headDrop = anim?.kind === 'knock' && shownBlocks.length > 0 ? hgt(shownBlocks[0]!) * knocking : 0;
            // Daruma head: a red body with a pale face and two eyes, drawn from shapes.
            const hr = bw * 0.45;
            const hy = -y - hr + headDrop;
            disc(g, 0, hy, hr, tokens.colorDarumaHead, tokens.colorDarumaInk, 1.5);
            g.fillStyle = tokens.colorDarumaFace;
            g.beginPath();
            g.ellipse(0, hy + hr * 0.08, hr * 0.55, hr * 0.48, 0, 0, Math.PI * 2);
            g.fill();
            disc(g, -hr * 0.22, hy, hr * 0.1, tokens.colorDarumaInk);
            disc(g, hr * 0.22, hy, hr * 0.1, tokens.colorDarumaInk);
            g.restore();
            // Mallet beside the bottom block, on the side the swipe comes from.
            if (!s.over) {
              const by = table - hgt(shownBlocks[0] ?? 0) / 2;
              const reach = power > 0 ? (power / 100) * W * 0.08 : 0;
              const mx = cx - dir * (bw / 2 + 28 - reach);
              g.fillStyle = tokens.colorDarumaMallet;
              roundRect(g, mx - 14, by - 16, 28, 32, 5);
              g.fill();
              g.fillRect(mx - 3, by + 16, 6, H * 0.12);
            }
            // Power meter with the ideal mark for the bottom block.
            if (!s.over && shownBlocks.length > 0) {
              const mw = Math.min(W * 0.7, 300), mh = 12, mx = (W - mw) / 2, my = H - mh - 14;
              g.fillStyle = tokens.colorDarumaMeter;
              roundRect(g, mx, my, mw, mh, 6);
              g.fill();
              g.fillStyle = blockColor(shownBlocks[0]!);
              if (power > 0) {
                roundRect(g, mx, my, (mw * power) / 100, mh, 6);
                g.fill();
              }
              const ideal = cfg.idealPower[shownBlocks[0]!]!;
              g.fillStyle = tokens.colorDarumaIdeal;
              g.fillRect(mx + (mw * ideal) / 100 - 2, my - 6, 4, mh + 12);
            }
          }

          function strike(p: number): void {
            if (busy || s.over) return;
            const a = { by: 'player' as const, op: 'strike' as const, power: p };
            if (!rules.legal(s, a)) return;
            const before = s;
            s = rules.apply(s, a);
            toast(wrap, t(lastWord[s.last]!), 700);
            busy = true;
            const fell = s.toppled > before.toppled;
            const clearedNow = s.cleared > before.cleared;
            const knocked = s.knocked > before.knocked;
            const settle = (): void => {
              anim = null;
              shownBlocks = [...s.blocks];
              shownWob = s.wob;
              busy = false;
              const r = rules.result(s);
              if (r) api.finish(r);
            };
            const afterKnock = (): void => {
              if (fell) {
                // The tower falls with what is left on it.
                if (knocked) shownBlocks = shownBlocks.slice(1);
                anim = { kind: 'fall', at: performance.now(), dir };
                toast(wrap, t('darumaToppled'), 900);
                timer = window.setTimeout(settle, FALL_MS + 400);
                return;
              }
              // The knocked block is gone; the rest stays as it landed until the next tower.
              anim = null;
              if (knocked) shownBlocks = shownBlocks.slice(1);
              if (clearedNow) toast(wrap, t('darumaCleared'), 900);
              timer = window.setTimeout(settle, clearedNow ? 700 : 60);
            };
            if (knocked) {
              anim = { kind: 'knock', at: performance.now(), dir };
              shownWob = Math.min(s.wob, cfg.wobMax);
              timer = window.setTimeout(afterKnock, KNOCK_MS);
            } else {
              shownWob = Math.min(s.wob, cfg.wobMax);
              afterKnock();
            }
          }

          bindDrag(canvas, {
            canStart: () => !api.paused && !busy && !s.over,
            move(dx) {
              if (Math.abs(dx) < MIN_SWIPE_PX) {
                power = 0;
                return;
              }
              dir = dx > 0 ? 1 : -1;
              power = swipePower(dx, canvas.clientWidth, tm.fullSwipe);
            },
            release(dx, _dy, ok) {
              const p = power;
              power = 0;
              if (!ok || Math.abs(dx) < MIN_SWIPE_PX || p < 1) return;
              strike(p);
            },
          });

          const frame = (now: number): void => {
            raf = requestAnimationFrame(frame);
            hud();
            draw(now);
          };
          raf = requestAnimationFrame(frame);
          return {
            stop: () => {
              cancelAnimationFrame(raf);
              window.clearTimeout(timer);
            },
            timeout: () => {
              if (s.over) return;
              window.clearTimeout(timer);
              s = rules.apply(s, { by: 'timeout' });
              api.finish(rules.result(s)!);
            },
          };
        },
      }, onFinish),
  };
}
