import { minigameCatalog } from '../../gen/ids';
import { tokens } from '../../gen/tokens';
import type { Minigame, MinigameEnv } from '../api';
import { begin, disc, tickLoop, toast } from '../canvas';
import { h } from '../dom';
import { mountShell } from '../shell';
import { DondurmaRules, dondurmaConfig, type DondurmaAction, type DondurmaState } from './rules';

/** How long a caught cone stays in the hand on screen (UI only). */
const GOT_MS = 700;

/** Draws a cone with its scoop; `flip` turns it upside down about its middle. */
function cone(g: CanvasRenderingContext2D, x: number, y: number, size: number, flip: boolean): void {
  g.save();
  g.translate(x, y);
  if (flip) g.rotate(Math.PI);
  g.fillStyle = tokens.colorCityIstanbulFacades[3]!;
  g.beginPath();
  g.moveTo(-size * 0.45, -size * 0.1);
  g.lineTo(size * 0.45, -size * 0.1);
  g.lineTo(0, size * 0.9);
  g.closePath();
  g.fill();
  g.strokeStyle = tokens.colorCityIstanbulFacades[5]!;
  g.lineWidth = 1;
  for (let i = 1; i < 4; i++) {
    g.beginPath();
    g.moveTo(-size * 0.45 + i * size * 0.22, -size * 0.1);
    g.lineTo(0, size * 0.9);
    g.stroke();
  }
  disc(g, 0, -size * 0.3, size * 0.42, tokens.colorCityIstanbulMarking);
  disc(g, -size * 0.12, -size * 0.55, size * 0.26, tokens.colorCityIstanbulFacades[1]!);
  g.restore();
}

/** Chyť zmrzlinu, specs/minigames/dondurma.md: tap when the teasing vendor really hands the cone over. */
export function dondurma(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.dondurma;
  return {
    meta: minigameCatalog.dondurma,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'dondurma',
        rules: ['dondurmaRules1', 'dondurmaRules2', 'dondurmaRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const cfg = dondurmaConfig(tm, ctx.difficulty);
          const rules = new DondurmaRules();
          let s: DondurmaState = rules.init(cfg, ctx.seed);
          let finished = false;
          let gotAt = -1e9;

          const canvas = h('canvas.mgc-canvas');
          const info = h('div.mgc-info');
          api.body.append(h('div.mgc', {}, info, h('div.mgc-wrap', {}, canvas)));

          function play(a: DondurmaAction): void {
            if (finished || s.over) return;
            const before = s;
            s = rules.apply(s, a);
            if (s.caught > before.caught) {
              gotAt = performance.now();
              toast(api.body, t('dondurmaGot'));
            } else if (s.misses > before.misses) toast(api.body, t('dondurmaMiss'), 700);
            else if (s.lost > before.lost) toast(api.body, t('dondurmaGone'));
            const r = rules.result(s);
            if (r) {
              finished = true;
              api.finish(r);
            }
          }

          function draw(now: number): void {
            api.status(t('scoreValue', { score: s.score }));
            const note = `${t('dondurmaRound', { n: s.round, total: cfg.rounds })} · ${t('dondurmaCaught', { n: s.caught })}`;
            if (info.textContent !== note) info.textContent = note;
            const g = begin(canvas);
            if (!g) return;
            const w = canvas.clientWidth, hh = canvas.clientHeight;
            // Street and the stall.
            g.fillStyle = tokens.colorCityIstanbulSidewalk;
            g.fillRect(0, 0, w, hh);
            const awn = hh * 0.1;
            for (let i = 0; i < 8; i++) {
              g.fillStyle = i % 2 === 0 ? tokens.colorCityIstanbulFacades[1]! : tokens.colorCityIstanbulMarking;
              g.fillRect((i * w) / 8, 0, w / 8 + 1, awn);
            }
            g.fillStyle = tokens.colorCityIstanbulFacades[2]!;
            g.fillRect(0, awn, w, hh * 0.02);
            // The vendor: a fictional adult in a waistcoat behind the counter.
            const vx = w * 0.5, headY = hh * 0.17, headR = Math.min(w, hh) * 0.06;
            g.fillStyle = tokens.colorCityIstanbulFacades[2]!;
            g.beginPath();
            g.ellipse(vx, headY + headR * 2.6, headR * 1.7, headR * 1.6, 0, Math.PI, 0);
            g.fill();
            g.fillStyle = tokens.colorCityIstanbulMarking;
            g.fillRect(vx - headR * 0.5, headY + headR, headR, headR * 1.6);
            disc(g, vx, headY, headR, tokens.colorCityIstanbulFacades[0]!, tokens.colorCityIstanbulFacades[5]!, 1.5);
            g.fillStyle = tokens.colorCityIstanbulFacades[5]!;
            g.fillRect(vx - headR * 0.55, headY + headR * 0.3, headR * 1.1, headR * 0.18);
            disc(g, vx - headR * 0.35, headY - headR * 0.15, headR * 0.1, tokens.colorCityIstanbulRail);
            disc(g, vx + headR * 0.35, headY - headR * 0.15, headR * 0.1, tokens.colorCityIstanbulRail);
            const counterY = hh * 0.28;
            g.fillStyle = tokens.colorCityIstanbulFacades[2]!;
            g.fillRect(0, counterY, w, hh * 0.06);
            for (let i = 0; i < 6; i++) disc(g, w * (0.12 + i * 0.152), counterY + hh * 0.03, hh * 0.018, i % 2 ? tokens.colorCityIstanbulLandmark : tokens.colorCityIstanbulModelGold);
            // The cone on the long stick: p 0 at the vendor's hand, 100 at the player's hand.
            const handY = hh * 0.84;
            const y0 = counterY + hh * 0.04, y1 = handY - hh * 0.07;
            const coneY = y0 + ((y1 - y0) * s.p) / 100;
            const sway = Math.sin(now / 220 + s.seg) * w * 0.03 * (s.p / 100);
            const cx = vx + w * 0.08 + sway;
            const size = Math.min(w, hh) * 0.07;
            const got = now - gotAt < GOT_MS;
            g.strokeStyle = tokens.colorCityIstanbulModelCopper;
            g.lineWidth = 5;
            g.lineCap = 'round';
            g.beginPath();
            g.moveTo(vx + headR * 1.4, headY + headR * 2);
            g.lineTo(cx, got ? y0 : coneY - size * 0.2);
            g.stroke();
            // Catch zone ring near the hand.
            const zy = y0 + ((y1 - y0) * cfg.catchAt) / 100;
            g.strokeStyle = tokens.colorCityIstanbulLandmark;
            g.globalAlpha = 0.35;
            g.lineWidth = 2;
            g.setLineDash([5, 5]);
            g.beginPath();
            g.ellipse(vx + w * 0.08, (zy + y1) / 2 + size * 0.4, size * 1.3, (y1 - zy) / 2 + size, 0, 0, Math.PI * 2);
            g.stroke();
            g.setLineDash([]);
            g.globalAlpha = 1;
            if (!got) cone(g, cx, coneY, size, s.flip);
            // The player's hand at the bottom, greyed while pulled back.
            const locked = s.lock > 0;
            const hx = vx + w * 0.08, hy = handY + (locked ? hh * 0.05 : 0);
            g.globalAlpha = locked ? 0.45 : 1;
            disc(g, hx, hy, size * 0.75, tokens.colorCityIstanbulFacades[0]!, tokens.colorCityIstanbulFacades[5]!, 1.5);
            for (let i = 0; i < 4; i++) {
              const fx = hx - size * 0.5 + i * size * 0.33;
              g.fillStyle = tokens.colorCityIstanbulFacades[0]!;
              g.beginPath();
              g.ellipse(fx, hy - size * 0.75, size * 0.13, size * 0.32, 0, 0, Math.PI * 2);
              g.fill();
            }
            g.fillStyle = tokens.colorCityIstanbulFacades[2]!;
            g.fillRect(hx - size * 0.6, hy + size * 0.55, size * 1.2, hh);
            g.globalAlpha = 1;
            if (got) cone(g, hx, hy - size * 0.9, size, false);
          }

          canvas.addEventListener('pointerdown', (e) => {
            if (api.paused || finished) return;
            e.preventDefault();
            play({ by: 'player', op: 'tap' });
          });

          const stop = tickLoop(api, tm.tickHz, () => !finished, (n) => play({ by: 'player', op: 'tick', n }), draw);
          return { stop, timeout: () => play({ by: 'timeout' }) };
        },
      }, onFinish),
  };
}
