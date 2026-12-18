import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { toast } from '../canvas';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { opponent, withHistory } from '../table';
import { MakrukRules, SIZE, makrukConfig, material, owner, type MakrukAction, type MakrukState, type Side } from './rules';

const CELL = 100 / SIZE;
const color = (name: string): string => `var(--color-makruk-${name})`;

/**
 * Piece silhouettes in a 100 × 100 box (specs/minigames/makruk.md, UI): abstract turned pieces,
 * no letters, crowns or portraits. Every piece stands on the plinth rect(24, 82, 52, 8).
 */
export const SHAPES: Record<string, { polys: number[][]; knob?: [number, number, number] }> = {
  p: { polys: [[28, 82, 32, 70, 50, 64, 68, 70, 72, 82]] },
  m: { polys: [[32, 82, 40, 56, 50, 46, 60, 56, 68, 82]] },
  s: { polys: [[28, 82, 34, 64, 40, 64, 44, 42, 50, 32, 56, 42, 60, 64, 66, 64, 72, 82]] },
  n: { polys: [[30, 82, 34, 62, 40, 48, 35, 38, 44, 24, 56, 20, 70, 34, 68, 44, 56, 42, 60, 58, 70, 82]] },
  r: { polys: [[20, 82, 16, 60, 30, 64, 70, 64, 84, 60, 80, 82], [38, 64, 38, 50, 62, 50, 62, 64]] },
  k: { polys: [[30, 82, 36, 58, 42, 58, 42, 38, 38, 38, 40, 32, 60, 32, 62, 38, 58, 38, 58, 58, 64, 58, 70, 82]], knob: [50, 24, 7] },
};

/** A piece drawn by code into the cell whose top-left corner is (x, y). */
function piece(ch: string, x: number, y: number): SVGGElement {
  const light = owner(ch) === 1;
  const fill = color(light ? 'light' : 'dark');
  const edge = color(light ? 'light-edge' : 'dark-edge');
  const k = CELL / 100;
  const g = svg('g', { 'pointer-events': 'none', transform: `translate(${x} ${y}) scale(${k})` });
  const shape = SHAPES[ch.toLowerCase()]!;
  const style = { fill, stroke: edge, 'stroke-width': 4, 'stroke-linejoin': 'round' };
  g.append(svg('rect', { x: 24, y: 82, width: 52, height: 8, rx: 3, ...style }));
  for (const p of shape.polys) g.append(svg('polygon', { points: p.join(' '), ...style }));
  if (shape.knob) g.append(svg('circle', { cx: shape.knob[0], cy: shape.knob[1], r: shape.knob[2], ...style }));
  return g;
}

/** The plain wooden board: lines between the squares, the promotion rows lightly tinted. */
function grid(flip: boolean): SVGElement[] {
  const out: SVGElement[] = [svg('rect', { x: 0, y: 0, width: 100, height: 100, fill: color('board') })];
  for (const r of [2, 5]) {
    const v = flip ? SIZE - 1 - r : r;
    out.push(svg('rect', { x: 0, y: v * CELL, width: 100, height: CELL, fill: color('zone') }));
  }
  for (let k = 0; k <= SIZE; k++) {
    out.push(svg('line', { x1: k * CELL, y1: 0, x2: k * CELL, y2: 100, stroke: color('line'), 'stroke-width': 0.4 }));
    out.push(svg('line', { x1: 0, y1: k * CELL, x2: 100, y2: k * CELL, stroke: color('line'), 'stroke-width': 0.4 }));
  }
  return out;
}

/**
 * Mak ruk, specs/minigames/makruk.md: Thai chess on an 8 × 8 board. Tap your piece to see its
 * targets, tap a target to move; the last move stays highlighted.
 */
export function makruk(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.makruk;
  return {
    meta: minigameCatalog.makruk,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'makruk',
        rules: ['makrukRules1', 'makrukRules2', 'makrukRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new MakrukRules();
          const ai = aiPrng(ctx.seed);
          const cfg = makrukConfig(tm);
          const apply = (st: MakrukState, a: Record<string, unknown>): MakrukState => rules.apply(st, a as MakrukAction);
          let s: MakrukState = withHistory(env, rules.init(cfg, ctx.seed), apply);
          let sel: number | null = null;
          let last: number[] = [];

          const board = svg('svg', { class: 'dama-board makruk-board', viewBox: '0 0 100 100', preserveAspectRatio: 'xMidYMid meet' });
          const info = h('div.board-info');
          api.body.append(h('div.board-game', {}, info, board));

          const op = opponent({
            api, env, thinkS: tm.aiThinkS,
            state: () => s, snapshot: () => s, result: () => rules.result(s),
            aiMove: () => rules.aiAction(s, ctx.difficulty, ai),
            play: (a) => play(a as Exclude<MakrukAction, { by: 'timeout' }>),
            reset: (hist) => {
              s = rules.init(cfg, ctx.seed);
              for (const a of hist) s = apply(s, a);
              sel = null;
              last = [];
              draw();
            },
            refresh: () => api.status(op.status()),
          });
          const me: Side = op.me;
          const them: Side = me === 'player' ? 'ai' : 'player';
          const flip = me === 'ai';

          type Act = { from: number; to: number };
          const acts = (): Act[] => (s.turn === me && !s.over ? (rules.legalActions(s) as Act[]) : []);

          function draw(): void {
            board.replaceChildren(...grid(flip));
            const ms = acts();
            const targets = new Set(ms.filter((m) => m.from === sel).map((m) => m.to));
            // The guest at a table (side ai) sees the board turned so own pieces are at the bottom.
            for (let i = 0; i < SIZE * SIZE; i++) {
              const v = flip ? SIZE * SIZE - 1 - i : i;
              const x = (v % SIZE) * CELL, y = Math.floor(v / SIZE) * CELL;
              const g = svg('g', { class: 'dama-cell' });
              g.append(svg('rect', { x, y, width: CELL, height: CELL, fill: 'transparent' }));
              if (i === sel) g.append(svg('rect', { x, y, width: CELL, height: CELL, fill: color('highlight') }));
              else if (last.includes(i)) g.append(svg('rect', { x, y, width: CELL, height: CELL, fill: color('last'), opacity: 0.55 }));
              const ch = s.board[i]!;
              if (ch !== '.') g.append(piece(ch, x, y));
              if (targets.has(i)) g.append(svg('circle', { cx: x + CELL / 2, cy: y + CELL / 2, r: CELL * 0.14, fill: color('dot') }));
              g.addEventListener('click', () => tap(i, ms));
              board.append(g);
            }
            info.textContent = s.bare > 0
              ? t('makrukCount', { n: s.bare, max: cfg.barePlies })
              : t('makrukMaterial', { player: material(s, me), ai: material(s, them) });
            api.status(op.status());
          }

          function tap(i: number, ms: Act[]): void {
            if (api.paused || !op.myTurn()) return;
            if (sel !== null && ms.some((a) => a.from === sel && a.to === i)) {
              play({ by: me, from: sel, to: i });
              return;
            }
            sel = ms.some((a) => a.from === i) && sel !== i ? i : null;
            draw();
          }

          function play(a: Exclude<MakrukAction, { by: 'timeout' }>): void {
            if (s.over) return;
            const before = s.board[a.from]!;
            s = rules.apply(s, a);
            sel = null;
            last = [a.from, a.to];
            draw();
            if (!s.over && rules.check(s)) toast(api.body, t('makrukCheck'), 900);
            else if (before.toLowerCase() === 'p' && s.board[a.to]!.toLowerCase() === 'm') toast(api.body, t('makrukPromote'), 900);
            op.after(a);
          }

          draw();
          return {
            stop: () => op.stop(),
            timeout: () => {
              if (s.over || op.table) return;
              op.stop();
              s = rules.apply(s, { by: 'timeout' });
              draw();
              api.finish(rules.result(s)!);
            },
          };
        },
      }, onFinish),
  };
}
