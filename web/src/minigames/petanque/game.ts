import { minigameCatalog } from '../../gen/ids';
import { tokens } from '../../gen/tokens';
import type { Minigame, MinigameEnv } from '../api';
import { begin, bindDrag, disc, longView, playback, toast, type LongView } from '../canvas';
import { h } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { pausableTimer } from '../swipe';
import {
  PetanqueRules,
  bestDist2,
  circle,
  petanqueConfig,
  simulateThrow,
  standing,
  type Boule,
  type PetanqueState,
  type PetanqueThrow,
  type Pt,
  type Side,
  type ThrowKind,
} from './rules';

/** Wooden edge drawn around the lane (u). */
const EDGE = 90000;
/** Pebbles of the ground (drawing only). */
const PEBBLES = 170;

/** What is on the lane right now; `h` > 0 lifts the last boule (a lob in flight). */
interface Shown {
  jack: Pt;
  boules: Boule[];
  h: number;
}

/** Pétanque, specs/minigames/petanque.md: choose roll or shoot, drag up the lane to aim, let go to throw. */
export function petanque(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.petanque;
  return {
    meta: minigameCatalog.petanque,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'petanque',
        rules: ['petanqueRules1', 'petanqueRules2', 'petanqueRules3'],
        ruleArgs: { target: tm.target },
        timeCapS: tm.timeCapS,
        start(api) {
          const cfg = petanqueConfig(tm);
          const rules = new PetanqueRules();
          let s: PetanqueState = rules.init(cfg, ctx.seed);
          const ai = aiPrng(ctx.seed);
          const timer = pausableTimer(() => api.paused);
          const W = cfg.laneW, H = cfg.laneH, o = circle(cfg);
          let shown: Shown = { jack: s.jack, boules: s.boules, h: 0 };
          let busy = false;
          /** The finished end is on screen with its measuring lines. */
          let measured = false;
          let endText = '';
          let kind: ThrowKind = 'roll';
          let aim: Pt | null = null;
          let cancel = (): void => {};
          let raf = 0;

          const canvas = h('canvas.mgc-canvas');
          const info = h('div.mgc-info');
          const pick = (k: ThrowKind): void => {
            kind = k;
            rollBtn.classList.toggle('on', k === 'roll');
            lobBtn.classList.toggle('on', k === 'lob');
          };
          const rollBtn = h('button.petanque-kind', { type: 'button', onclick: () => pick('roll') }, t('petanqueRoll'));
          const lobBtn = h('button.petanque-kind', { type: 'button', onclick: () => pick('lob') }, t('petanqueLob'));
          pick('roll');
          api.body.append(h('div.mgc.mgc-side', {}, info, h('div.mgc-wrap', {}, canvas), h('div.petanque-kinds', {}, rollBtn, lobBtn)));

          const view = (): LongView => longView(canvas, -EDGE, -EDGE, W + EDGE, H + EDGE, 2);
          const myTurn = (): boolean => !api.paused && !busy && !s.over && s.turn === 'player';

          function hud(): void {
            api.status(t('petanqueScore', { player: s.scores.player, ai: s.scores.ai, target: cfg.target }));
            info.classList.toggle('strong', measured);
            if (measured || s.over) {
              info.textContent = endText;
              return;
            }
            const hold = standing(s.jack, s.boules).winner;
            const parts = [s.turn === 'player' ? t('yourTurn') : t('opponentTurn')];
            if (hold !== '') parts.push(t(hold === 'player' ? 'petanqueHoldPlayer' : 'petanqueHoldAi'));
            info.textContent = parts.join(' · ');
          }

          /** A boule with its side's mark: the player's has a ring, the rival's a cross, so hue is not needed. */
          function boule(g: CanvasRenderingContext2D, x: number, y: number, r: number, by: Side, alpha = 1): void {
            g.globalAlpha = alpha;
            disc(g, x, y, r, by === 'player' ? tokens.colorPetanquePlayer : tokens.colorPetanqueRival, tokens.colorPetanqueEdge, 1.5);
            g.strokeStyle = by === 'player' ? tokens.colorPetanquePlayerMark : tokens.colorPetanqueRivalMark;
            g.lineWidth = Math.max(1.5, r * 0.2);
            g.beginPath();
            if (by === 'player') g.arc(x, y, r * 0.52, 0, Math.PI * 2);
            else {
              const d = r * 0.5;
              g.moveTo(x - d, y - d);
              g.lineTo(x + d, y + d);
              g.moveTo(x + d, y - d);
              g.lineTo(x - d, y + d);
            }
            g.stroke();
            g.globalAlpha = 1;
          }

          function lane(g: CanvasRenderingContext2D, v: LongView): void {
            const k = v.k;
            const edge = v.box(-EDGE, -EDGE, W + EDGE, H + EDGE);
            g.fillStyle = tokens.colorPetanqueBorder;
            g.beginPath();
            g.roundRect(edge.x, edge.y, edge.w, edge.h, EDGE * k);
            g.fill();
            for (let i = 0; i < 5; i++) {
              const q = v.box(0, (i * H) / 5, W, ((i + 1) * H) / 5);
              g.fillStyle = i % 2 === 0 ? tokens.colorPetanqueGroundShade : tokens.colorPetanqueGround;
              g.fillRect(q.x, q.y, q.w, q.h);
            }
            g.fillStyle = tokens.colorPetanquePebble;
            for (let i = 1; i <= PEBBLES; i++) {
              // A fixed scatter from two irrational strides, the same in both clients.
              const q = v.p(((i * 0.754877) % 1) * W, (0.01 + 0.98 * ((i * 0.56984) % 1)) * H);
              g.fillRect(q.x, q.y, i % 3 === 0 ? 2.5 : 1.5, i % 4 === 0 ? 2 : 1.5);
            }
            const c = v.p(o.x, o.y);
            g.strokeStyle = tokens.colorPetanqueLine;
            g.lineWidth = 2;
            g.beginPath();
            g.arc(c.x, c.y, cfg.bouleR * 1.8 * k, 0, Math.PI * 2);
            g.stroke();
          }

          function aimGuide(g: CanvasRenderingContext2D, v: LongView, a: Pt): void {
            const k = v.k;
            const { x: x0, y: y0 } = v.p(o.x, o.y), { x: x1, y: y1 } = v.p(a.x, a.y);
            g.strokeStyle = tokens.colorPetanqueAim;
            g.lineWidth = 2;
            g.setLineDash([7, 6]);
            g.beginPath();
            g.moveTo(x0, y0);
            if (kind === 'roll') g.lineTo(x1, y1);
            else if (v.wide) g.quadraticCurveTo((x0 + x1) / 2, (y0 + y1) / 2 - Math.abs(x1 - x0) * 0.28, x1, y1);
            else g.quadraticCurveTo((x0 + x1) / 2 + Math.abs(y1 - y0) * 0.28, (y0 + y1) / 2, x1, y1);
            g.stroke();
            g.setLineDash([]);
            const sc = (kind === 'roll' ? cfg.scatterRoll : cfg.scatterLob)[ctx.difficulty - 1]!;
            g.beginPath();
            g.arc(x1, y1, (cfg.bouleR + sc) * k, 0, Math.PI * 2);
            g.stroke();
            disc(g, x1, y1, 3, tokens.colorPetanqueAim);
            if (kind === 'lob') {
              // It keeps going a little after it lands.
              const L = Math.hypot(a.x - o.x, a.y - o.y) || 1;
              const run = (cfg.lobSpeed * cfg.lobSpeed) / (2 * cfg.decBoule);
              const { x: x2, y: y2 } = v.p(a.x + ((a.x - o.x) / L) * run, a.y + ((a.y - o.y) / L) * run);
              const an = Math.atan2(y2 - y1, x2 - x1);
              g.beginPath();
              g.moveTo(x1, y1);
              g.lineTo(x2, y2);
              g.moveTo(x2 - 9 * Math.cos(an - 0.5), y2 - 9 * Math.sin(an - 0.5));
              g.lineTo(x2, y2);
              g.lineTo(x2 - 9 * Math.cos(an + 0.5), y2 - 9 * Math.sin(an + 0.5));
              g.stroke();
            }
          }

          function draw(): void {
            const g = begin(canvas);
            if (!g) return;
            const v = view();
            const k = v.k, r = cfg.bouleR * k;
            lane(g, v);
            const hold = standing(shown.jack, shown.boules);
            const jack = v.p(shown.jack.x, shown.jack.y);
            if (measured) {
              // Measuring lines from the jack to the best boule of each side.
              g.strokeStyle = tokens.colorPetanqueMeasure;
              g.lineWidth = 2;
              for (const side of ['player', 'ai'] as const) {
                const d2 = bestDist2(shown.jack, shown.boules, side);
                const b = shown.boules.find((q) => q.by === side && q.on && (q.x - shown.jack.x) ** 2 + (q.y - shown.jack.y) ** 2 === d2);
                if (!b) continue;
                g.beginPath();
                const q = v.p(b.x, b.y);
                g.moveTo(jack.x, jack.y);
                g.lineTo(q.x, q.y);
                g.stroke();
              }
            }
            const rival = bestDist2(shown.jack, shown.boules, hold.winner === 'player' ? 'ai' : 'player');
            shown.boules.forEach((b, i) => {
              const fly = shown.h > 0 && i === shown.boules.length - 1;
              const lift = fly ? shown.h : 0;
              const { x, y } = v.p(b.x, b.y);
              if (b.on) disc(g, x + 2 + lift * 14, y + 3 + lift * 22, r, tokens.colorPetanqueShadow);
              const counts = !fly && b.on && b.by === hold.winner && (rival < 0 || (b.x - shown.jack.x) ** 2 + (b.y - shown.jack.y) ** 2 < rival);
              if (counts && (measured || !busy)) {
                g.beginPath();
                g.arc(x, y, r + 3.5, 0, Math.PI * 2);
                g.strokeStyle = tokens.colorPetanqueLine;
                g.lineWidth = 3;
                g.stroke();
              }
              boule(g, x, y, r * (1 + lift * 0.55), b.by, b.on ? 1 : 0.35);
            });
            disc(g, jack.x, jack.y, Math.max(4, cfg.jackR * k), tokens.colorPetanqueJack, tokens.colorPetanqueEdge, 1.5);
            // Boules still to throw: the player's bottom left, the rival's bottom right.
            const thrown = busy && !measured ? s.turn : '';
            for (const side of ['player', 'ai'] as const) {
              const n = measured ? 0 : s.left[side] - (thrown === side && shown.boules.length > s.boules.length ? 1 : 0);
              for (let i = 0; i < n; i++) {
                const x = 110000 + i * cfg.bouleR * 2.3;
                const q = v.p(side === 'player' ? x : W - x, 110000);
                boule(g, q.x, q.y, r, side);
              }
            }
            if (aim && myTurn()) aimGuide(g, v, aim);
          }

          function frame(): void {
            raf = requestAnimationFrame(frame);
            hud();
            draw();
          }

          function next(): void {
            measured = false;
            endText = '';
            shown = { jack: s.jack, boules: s.boules, h: 0 };
            const r = rules.result(s);
            if (r) {
              api.finish(r);
              return;
            }
            if (s.turn === 'ai') {
              busy = true;
              timer.later(tm.aiThinkS * 1000, () => play(rules.aiAction(s, ctx.difficulty, ai) as PetanqueThrow));
            } else busy = false;
          }

          /** Applies a throw, animates it (flight of a lob, then the recorded steps) and shows a finished end. */
          function play(a: PetanqueThrow): void {
            busy = true;
            aim = null;
            const before = s;
            const after = rules.apply(s, a);
            const { kind: k, x, y } = after.last;
            const frames: Shown[] = [];
            if (k === 'lob') {
              for (let i = 0; i < tm.lobFrames; i++) {
                const f = i / tm.lobFrames;
                const b: Boule = { by: a.by, x: o.x + (x - o.x) * f, y: o.y + (y - o.y) * f, on: true };
                frames.push({ jack: before.jack, boules: [...before.boules, b], h: 4 * f * (1 - f) + 1e-6 });
              }
            }
            const owners = [...before.boules.map((b) => b.by), a.by];
            let n = 0;
            const out = simulateThrow(cfg, before.jack, before.boules, a.by, k as ThrowKind, x, y, (bodies) => {
              if (++n % tm.stepsPerFrame !== 0) return;
              const at = (i: number): Pt => ({ x: bodies[i]!.x, y: bodies[i]!.y });
              frames.push({ jack: at(0), boules: owners.map((by, i) => ({ by, ...at(i + 1), on: bodies[i + 1]!.on })), h: 0 });
            });
            cancel = playback(api, frames, (f) => (shown = f), () => {
              s = after;
              shown = { jack: out.jack, boules: out.boules, h: 0 };
              if (!s.over && s.end === before.end) {
                next();
                return;
              }
              const e = s.lastEnd;
              measured = true;
              if (e.void) toast(api.body, t('petanqueJackOut'));
              endText = e.winner === '' ? t('petanqueEndNone') : t(e.winner === 'player' ? 'petanqueEndPlayer' : 'petanqueEndAi', { pts: e.pts });
              timer.later(tm.endShowS * 1000, next);
            });
          }

          bindDrag(canvas, {
            canStart: () => myTurn(),
            move(dx, dy) {
              const v = view();
              const d = v.d(dx, dy);
              // Up the lane by at least 10 px; dragging back cancels.
              if (!myTurn() || d.y * v.k < 10) {
                aim = null;
                return;
              }
              aim = {
                x: Math.round(Math.max(0, Math.min(W, o.x + d.x * tm.aimGain))),
                y: Math.round(Math.max(o.y + cfg.bouleR, Math.min(H, o.y + d.y * tm.aimGain))),
              };
            },
            release(_dx, _dy, ok) {
              const a = aim;
              aim = null;
              if (ok && a && myTurn()) play({ by: 'player', op: 'throw', kind, x: a.x, y: a.y, level: ctx.difficulty });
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
