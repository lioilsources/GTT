import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { h, svg } from '../dom';
import { courtAim } from '../nohejbal/game';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { bindSwipe, pausableTimer, tween } from '../swipe';
import {
  FutevoleiRules,
  futevoleiConfig,
  futevoleiReach,
  futevoleiRecover,
  type FutevoleiAction,
  type FutevoleiState,
} from './rules';

const TWEEN_MS = 520;
const SHOW_MS = 850;
const AI_MS = 650;

/**
 * Futevôlei, specs/minigames/futevolei.md: beach footvolley on the nohejbal court. Top-down SVG
 * in cm (y down): the rival's half y ∈ [−depth, 0] at the top, the player's y ∈ [0, depth] below,
 * the net at y = 0, the sea beyond the rival's end line.
 */
export function futevolei(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.futevolei;
  return {
    meta: minigameCatalog.futevolei,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'futevolei',
        rules: ['futevoleiRules1', 'futevoleiRules2', 'futevoleiRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const cfg = futevoleiConfig(tm);
          const rules = new FutevoleiRules();
          const ai = aiPrng(ctx.seed);
          const level = ctx.difficulty;
          let s: FutevoleiState = rules.init(cfg, ctx.seed);
          const timer = pausableTimer(() => api.paused);
          let busy = false;
          let cancelTween = (): void => {};

          const pad = Math.max(...cfg.scatter, ...cfg.aiScatter) + cfg.serveExtra;
          const hw = cfg.halfWidth, d = cfg.depth;
          const w = hw + pad, dd = d + pad;
          const manR = hw * 0.1, ballR = hw * 0.05;
          const court = svg('svg', { class: 'koulena-lane', viewBox: [-w, -dd, 2 * w, 2 * dd].join(' '), preserveAspectRatio: 'xMidYMid meet' });
          court.append(svg('rect', { x: -w, y: -dd, width: 2 * w, height: 2 * dd, class: 'futevolei-sand' }));
          // The sea beyond the rival's end line, with a foam edge (decoration only).
          court.append(svg('rect', { x: -w, y: -dd, width: 2 * w, height: pad * 0.55, class: 'futevolei-sea' }));
          court.append(svg('path', {
            class: 'futevolei-foam',
            d: `M ${-w} ${-dd + pad * 0.55} q ${w / 4} ${pad * 0.12} ${w / 2} 0 t ${w / 2} 0 t ${w / 2} 0 t ${w / 2} 0`,
          }));
          // Footprints in the sand.
          for (let i = 0; i < 14; i++) {
            const fx = ((i * 337) % (2 * hw)) - hw, fy = ((i * 211) % (2 * d)) - d;
            court.append(svg('ellipse', { cx: fx, cy: fy, rx: ballR * 0.5, ry: ballR * 0.8, class: 'futevolei-print' }));
          }
          court.append(svg('rect', { x: -hw, y: -d, width: 2 * hw, height: 2 * d, class: 'futevolei-lines' }));
          court.append(svg('line', { x1: -w, y1: 0, x2: w, y2: 0, class: 'futevolei-net' }));
          const rivalReach = svg('circle', { class: 'nohejbal-reach', r: 0 });
          const myReach = svg('circle', { class: 'nohejbal-reach', r: 0 });
          const guide = svg('line', { class: 'koulena-guide', visibility: 'hidden' });
          const mark = svg('circle', { class: 'koulena-mark', r: ballR * 0.6, visibility: 'hidden' });
          const me = svg('circle', { class: 'futevolei-player', r: manR });
          const rival = svg('circle', { class: 'futevolei-rival', r: manR });
          const ball = svg('circle', { class: 'futevolei-ball', r: ballR });
          court.append(rivalReach, myReach, guide, mark, me, rival, ball);

          const info = h('div.koulena-info');
          const note = h('div.koulena-note');
          api.body.append(h('div.koulena', {}, info, court, note));

          const at = (el: SVGCircleElement, x: number, y: number): void => {
            el.setAttribute('cx', String(x));
            el.setAttribute('cy', String(y));
          };
          const pos = (el: SVGCircleElement): { x: number; y: number } => ({ x: Number(el.getAttribute('cx')), y: Number(el.getAttribute('cy')) });

          /** Reach circles where each side will stand when the next ball comes. */
          function reaches(): void {
            const show = !s.over;
            const rv = futevoleiRecover(cfg, s.ax, s.ay, cfg.aiRecover[level - 1]!);
            const pv = futevoleiRecover(cfg, s.px, s.py, cfg.recover);
            at(rivalReach, rv.x, -rv.y);
            rivalReach.setAttribute('r', String(futevoleiReach(cfg, 'ai', level, s.rally)));
            at(myReach, pv.x, pv.y);
            myReach.setAttribute('r', String(futevoleiReach(cfg, 'player', level, s.rally + (s.turn === 'ai' ? 0 : 1))));
            rivalReach.setAttribute('visibility', show && s.turn === 'player' ? 'visible' : 'hidden');
            myReach.setAttribute('visibility', show && s.turn === 'ai' ? 'visible' : 'hidden');
          }

          function draw(): void {
            api.status(t('futevoleiScore', { player: s.playerPts, ai: s.aiPts }));
            const turn = s.turn === 'player' ? t('yourTurn') : t('opponentTurn');
            info.textContent = s.over ? '' : s.rally === 0 ? `${turn} · ${t('futevoleiServe')}` : turn;
            reaches();
          }

          function home(): void {
            at(me, s.px, s.py);
            at(rival, s.ax, -s.ay);
            at(ball, s.turn === 'player' ? s.px : s.ax, s.turn === 'player' ? s.py - manR : -s.ay + manR);
          }

          /** Applies one hit and animates the ball and the receiver (back towards the centre, or to the ball). */
          function play(a: FutevoleiAction): void {
            const before = s;
            s = rules.apply(s, a);
            const shot = s.lastShot;
            const toRival = shot.by === 'player';
            const from = pos(ball);
            const tx = shot.x, ty = toRival ? -shot.y : shot.y;
            const runner = toRival ? rival : me;
            const r0 = pos(runner);
            const q = toRival ? cfg.aiRecover[level - 1]! : cfg.recover;
            const rv = toRival ? futevoleiRecover(cfg, before.ax, before.ay, q) : futevoleiRecover(cfg, before.px, before.py, q);
            const r1 = shot.reached ? { x: tx, y: ty } : { x: rv.x, y: toRival ? -rv.y : rv.y };
            busy = true;
            mark.setAttribute('visibility', 'hidden');
            rivalReach.setAttribute('visibility', 'hidden');
            myReach.setAttribute('visibility', 'hidden');
            note.textContent = '';
            api.status(t('futevoleiScore', { player: s.playerPts, ai: s.aiPts }));
            cancelTween = tween(TWEEN_MS, (k) => {
              // A lob: the ball grows towards the top of its arc.
              at(ball, from.x + (tx - from.x) * k, from.y + (ty - from.y) * k);
              ball.setAttribute('r', String(ballR * (1 + 0.6 * Math.sin(Math.PI * k))));
              at(runner, r0.x + (r1.x - r0.x) * k, r0.y + (r1.y - r0.y) * k);
            }, () => {
              ball.setAttribute('r', String(ballR));
              mark.setAttribute('cx', String(tx));
              mark.setAttribute('cy', String(ty));
              mark.setAttribute('visibility', 'visible');
              if (shot.reached) {
                draw();
                if (s.turn === 'ai') timer.later(AI_MS, rivalShot);
                else busy = false;
                return;
              }
              const won = s.playerPts > before.playerPts;
              note.textContent = t(won ? 'roundWon' : 'roundLost');
              note.classList.toggle('flash', won);
              timer.later(SHOW_MS, () => {
                const r = rules.result(s);
                if (r) {
                  api.finish(r);
                  return;
                }
                note.classList.remove('flash');
                mark.setAttribute('visibility', 'hidden');
                home();
                draw();
                if (s.turn === 'ai') timer.later(AI_MS, rivalShot);
                else busy = false;
              });
            });
          }

          function rivalShot(): void {
            if (s.over) return;
            play(rules.aiAction(s, level, ai));
          }

          bindSwipe(court, {
            canStart: () => !api.paused && !s.over && !busy && s.turn === 'player',
            move(dx, dy) {
              const aim = courtAim(dx, dy, tm.flickMmPerPx);
              const p = pos(me);
              guide.setAttribute('visibility', dy < 0 ? 'visible' : 'hidden');
              guide.setAttribute('x1', String(p.x));
              guide.setAttribute('y1', String(p.y));
              guide.setAttribute('x2', String(aim.x));
              guide.setAttribute('y2', String(-aim.y));
            },
            release(dx, dy, ok) {
              guide.setAttribute('visibility', 'hidden');
              if (!ok) return;
              const aim = courtAim(dx, dy, tm.flickMmPerPx);
              play({ by: 'player', x: aim.x, y: aim.y, level });
            },
          });

          home();
          draw();
          return {
            stop: () => {
              cancelTween();
              timer.cancel();
            },
            timeout: () => {
              if (s.over) return;
              cancelTween();
              timer.cancel();
              s = rules.apply(s, { by: 'timeout' });
              draw();
              api.finish(rules.result(s)!);
            },
          };
        },
      }, onFinish),
  };
}
