import { minigameCatalog } from '../../gen/ids';
import { tokens } from '../../gen/tokens';
import type { Minigame, MinigameEnv } from '../api';
import { bindDrag, begin, disc, dragPower, fit, playback, sx, sy, toWorld, toast, type View } from '../canvas';
import { h } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { pausableTimer } from '../swipe';
import { BotaoRules, botaoConfig, simulateFlick, teamSize, type BotaoFlick, type BotaoState, type Pt } from './rules';

const P = tokens.colorGaragePaints;
/** Fictional team colours (plan X12: no real club colours): orange at the bottom, violet at the top. */
const TEAM_PLAYER = P[5]!;
const TEAM_AI = P[6]!;
const BALL = P[0]!;
/** Board margin around the pitch (u). */
const RIM = 4000;

interface Shown {
  ball: Pt;
  player: Pt[];
  ai: Pt[];
}

/** Knoflíkový fotbal, specs/minigames/botao.md: press one of your buttons and drag to flick it. */
export function botao(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.botao;
  return {
    meta: minigameCatalog.botao,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'botao',
        rules: ['botaoRules1', 'botaoRules2', 'botaoRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const cfg = botaoConfig(tm);
          const n = teamSize(cfg);
          const rules = new BotaoRules();
          let s: BotaoState = rules.init(cfg, ctx.seed);
          const ai = aiPrng(ctx.seed);
          const timer = pausableTimer(() => api.paused);
          let shown: Shown = s;
          let busy = false;
          let picked = -1;
          let aim: { x: number; y: number; power: number } | null = null;
          let cancel = (): void => {};
          let raf = 0;

          const canvas = h('canvas.mgc-canvas');
          const info = h('div.mgc-info');
          const fill = h('div.mgc-power-fill');
          const power = h('div.mgc-power', {}, fill);
          api.body.append(h('div.mgc', {}, info, h('div.mgc-wrap', {}, canvas), power));

          const view = (): View => fit(canvas, -RIM, -RIM, cfg.w + RIM, cfg.h + RIM, 8);

          function hud(): void {
            api.status(`${t('botaoScore', { player: s.playerGoals, ai: s.aiGoals })} · ${t('botaoFlicks', { n: s.flicks, total: cfg.maxFlicks })}`);
            info.textContent = s.over ? '' : s.turn === 'player' ? t('yourTurn') : t('opponentTurn');
            fill.style.width = `${aim ? aim.power : 0}%`;
          }

          function pitch(g: CanvasRenderingContext2D, v: View): void {
            const k = v.k, mid = cfg.w / 2, gh = cfg.goalHalf;
            g.fillStyle = tokens.colorCarDetailLimoPillar;
            g.fillRect(sx(v, -RIM), sy(v, cfg.h + RIM), (cfg.w + 2 * RIM) * k, (cfg.h + 2 * RIM) * k);
            g.fillStyle = tokens.colorGreenGrass;
            g.fillRect(sx(v, 0), sy(v, cfg.h), cfg.w * k, cfg.h * k);
            g.strokeStyle = tokens.colorWorldDayMarking;
            g.lineWidth = Math.max(1, 250 * k);
            g.strokeRect(sx(v, 0), sy(v, cfg.h), cfg.w * k, cfg.h * k);
            g.beginPath();
            g.moveTo(sx(v, 0), sy(v, cfg.h / 2));
            g.lineTo(sx(v, cfg.w), sy(v, cfg.h / 2));
            g.stroke();
            g.beginPath();
            g.arc(sx(v, mid), sy(v, cfg.h / 2), 8000 * k, 0, Math.PI * 2);
            g.stroke();
            for (const [y0, dir] of [[0, 1], [cfg.h, -1]] as const) {
              // Penalty box and the goal mouth (its corners are the posts).
              const bw = 2 * gh + 12000, bd = 11000;
              g.strokeRect(sx(v, mid - bw / 2), sy(v, dir > 0 ? y0 + bd : y0), bw * k, bd * k);
              g.fillStyle = tokens.colorUiLabelShadow;
              g.fillRect(sx(v, mid - gh), sy(v, dir > 0 ? y0 : y0 + RIM * 0.6), 2 * gh * k, RIM * 0.6 * k);
              disc(g, sx(v, mid - gh), sy(v, y0), 300 * k, tokens.colorWorldDayMarking);
              disc(g, sx(v, mid + gh), sy(v, y0), 300 * k, tokens.colorWorldDayMarking);
            }
          }

          function button(g: CanvasRenderingContext2D, v: View, p: Pt, color: string, hot: boolean): void {
            const r = cfg.buttonR * v.k, x = sx(v, p.x), y = sy(v, p.y);
            disc(g, x, y, r, color, hot ? tokens.colorWorldDayMarking : tokens.colorUiLabelShadow, hot ? 3 : 1);
            disc(g, x, y, r * 0.55, color, tokens.colorUiLabelShadow, 1);
          }

          function draw(): void {
            const g = begin(canvas);
            if (!g) return;
            const v = view();
            pitch(g, v);
            if (aim && !busy && picked >= 0) {
              const c = s.player[picked]!;
              const dx = aim.x - c.x, dy = aim.y - c.y;
              const L = Math.hypot(dx, dy) || 1;
              const len = (cfg.buttonR * 2 + aim.power * 300) * v.k;
              g.setLineDash([6, 6]);
              g.strokeStyle = tokens.colorWorldDayMarking;
              g.lineWidth = 2;
              g.beginPath();
              g.moveTo(sx(v, c.x), sy(v, c.y));
              g.lineTo(sx(v, c.x) + (dx / L) * len, sy(v, c.y) - (dy / L) * len);
              g.stroke();
              g.setLineDash([]);
            }
            shown.ai.forEach((p) => button(g, v, p, TEAM_AI, false));
            shown.player.forEach((p, i) => button(g, v, p, TEAM_PLAYER, i === picked && !busy));
            disc(g, sx(v, shown.ball.x), sy(v, shown.ball.y), cfg.ballR * v.k, BALL, tokens.colorUiLabelShadow, 1);
          }

          function frame(): void {
            raf = requestAnimationFrame(frame);
            hud();
            draw();
          }

          /** Animates a flick from the recorded steps, then applies it through the rules. */
          function play(a: BotaoFlick): void {
            busy = true;
            aim = null;
            picked = -1;
            const frames: Shown[] = [];
            let k = 0;
            simulateFlick(cfg, s, a.by, a.b, a.x, a.y, a.power, (bodies) => {
              if (++k % tm.stepsPerFrame !== 0) return;
              const at = (i: number): Pt => ({ x: bodies[i]!.x, y: bodies[i]!.y });
              frames.push({
                ball: at(0),
                player: Array.from({ length: n }, (_, i) => at(1 + i)),
                ai: Array.from({ length: n }, (_, i) => at(1 + n + i)),
              });
            });
            cancel = playback(api, frames, (f) => (shown = f), () => {
              s = rules.apply(s, a);
              shown = s;
              if (s.last.goal !== '') toast(api.body, t('botaoGoal'));
              const r = rules.result(s);
              if (r) {
                api.finish(r);
                return;
              }
              if (s.turn === 'ai') timer.later(tm.aiThinkS * 1000, () => play(rules.aiAction(s, ctx.difficulty, ai) as BotaoFlick));
              else busy = false;
            });
          }

          /** Own button nearest to the touch, within 1.5 × its radius. */
          function pick(e: { clientX: number; clientY: number }): number {
            const w = toWorld(canvas, view(), e);
            let best = -1, bd = (1.5 * cfg.buttonR) ** 2;
            s.player.forEach((p, i) => {
              const d = (p.x - w.x) ** 2 + (p.y - w.y) ** 2;
              if (d <= bd) {
                bd = d;
                best = i;
              }
            });
            return best;
          }

          bindDrag(canvas, {
            canStart: (e) => {
              if (api.paused || busy || s.over || s.turn !== 'player') return false;
              picked = pick(e);
              return picked >= 0;
            },
            move(dx, dy) {
              if (picked < 0) return;
              const v = view();
              const c = s.player[picked]!;
              const p = dragPower(dx, dy, Math.min(canvas.clientWidth, canvas.clientHeight) * 0.45);
              const ax = c.x + Math.round(dx / v.k), ay = c.y + Math.round(-dy / v.k);
              aim = p > 0 && (ax !== c.x || ay !== c.y) ? { x: ax, y: ay, power: p } : null;
            },
            release(_dx, _dy, ok) {
              const a = aim, b = picked;
              aim = null;
              if (!ok || !a || busy || b < 0 || s.turn !== 'player') {
                picked = -1;
                return;
              }
              play({ by: 'player', op: 'flick', b, x: a.x, y: a.y, power: a.power });
            },
          });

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
