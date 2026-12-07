import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { toast } from '../canvas';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { opponent, withHistory } from '../table';
import { COLS, ROWS, XiangqiRules, material, xiangqiConfig, type Side, type XiangqiAction, type XiangqiState } from './rules';

const CELL = 100 / COLS;
const VIEW_H = ROWS * CELL;
/** Piece glyphs, red (player) and black (AI): the pieces' faces like chess glyphs, not UI text. */
const GLYPH: Record<string, string> = {
  K: '帥', A: '仕', E: '相', H: '傌', R: '俥', C: '炮', P: '兵',
  k: '將', a: '士', e: '象', h: '馬', r: '車', c: '砲', p: '卒',
};
const color = (name: string): string => `var(--color-xiangqi-${name})`;
const cx = (c: number): number => (c + 0.5) * CELL;
const cy = (r: number): number => (r + 0.5) * CELL;

function line(x1: number, y1: number, x2: number, y2: number): SVGElement {
  return svg('line', { x1, y1, x2, y2, stroke: color('line'), 'stroke-width': 0.4 });
}

/** The grid: 9 × 10 points, the river band between rows 4 and 5, diagonals in both palaces. */
function grid(): SVGElement[] {
  const out: SVGElement[] = [svg('rect', { x: 0, y: 0, width: 100, height: VIEW_H, fill: color('board') })];
  out.push(svg('rect', { x: cx(0), y: cy(4), width: cx(8) - cx(0), height: CELL, fill: color('river') }));
  for (let r = 0; r < ROWS; r++) out.push(line(cx(0), cy(r), cx(8), cy(r)));
  for (let c = 0; c < COLS; c++) {
    if (c === 0 || c === COLS - 1) out.push(line(cx(c), cy(0), cx(c), cy(9)));
    else out.push(line(cx(c), cy(0), cx(c), cy(4)), line(cx(c), cy(5), cx(c), cy(9)));
  }
  for (const r0 of [0, 7]) {
    out.push(line(cx(3), cy(r0), cx(5), cy(r0 + 2)), line(cx(5), cy(r0), cx(3), cy(r0 + 2)));
  }
  return out;
}

function piece(ch: string, x: number, y: number): SVGGElement {
  const g = svg('g', { 'pointer-events': 'none' });
  const red = ch === ch.toUpperCase();
  g.append(svg('circle', { cx: x, cy: y, r: CELL * 0.44, fill: color('piece'), stroke: color('piece-edge'), 'stroke-width': 0.8 }));
  g.append(svg('circle', { cx: x, cy: y, r: CELL * 0.36, fill: 'none', stroke: color(red ? 'red' : 'black'), 'stroke-width': 0.4 }));
  const t = svg('text', {
    x, y, 'text-anchor': 'middle', 'dominant-baseline': 'central', 'font-size': CELL * 0.48,
    fill: color(red ? 'red' : 'black'), 'font-weight': 700,
  });
  t.textContent = GLYPH[ch] ?? '';
  g.append(t);
  return g;
}

/**
 * Čínské šachy, specs/minigames/xiangqi.md: a portrait 9 × 10 board. Tap your piece to see its
 * targets, tap a target to move; the last move stays highlighted.
 */
export function xiangqi(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.xiangqi;
  return {
    meta: minigameCatalog.xiangqi,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'xiangqi',
        rules: ['xiangqiRules1', 'xiangqiRules2', 'xiangqiRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new XiangqiRules();
          const ai = aiPrng(ctx.seed);
          const cfg = xiangqiConfig(tm);
          const apply = (st: XiangqiState, a: Record<string, unknown>): XiangqiState => rules.apply(st, a as XiangqiAction);
          let s: XiangqiState = withHistory(env, rules.init(cfg, ctx.seed), apply);
          let sel: number | null = null;
          let last: number[] = [];

          const board = svg('svg', { class: 'dama-board xiangqi-board', viewBox: `0 0 100 ${VIEW_H}`, preserveAspectRatio: 'xMidYMid meet' });
          const info = h('div.board-info');
          api.body.append(h('div.board-game', {}, info, board));

          const op = opponent({
            api, env, thinkS: tm.aiThinkS,
            state: () => s, snapshot: () => s, result: () => rules.result(s),
            aiMove: () => rules.aiAction(s, ctx.difficulty, ai),
            play: (a) => play(a as Exclude<XiangqiAction, { by: 'timeout' }>),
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

          type Act = { from: number; to: number };
          const acts = (): Act[] => (s.turn === me && !s.over ? (rules.legalActions(s) as Act[]) : []);

          function draw(): void {
            board.replaceChildren(...grid());
            const ms = acts();
            const targets = new Set(ms.filter((m) => m.from === sel).map((m) => m.to));
            // The guest at a table (side ai) sees the board turned so own pieces are at the bottom.
            for (let i = 0; i < ROWS * COLS; i++) {
              const v = me === 'ai' ? ROWS * COLS - 1 - i : i;
              const x = cx(v % COLS), y = cy(Math.floor(v / COLS));
              const g = svg('g', { class: 'dama-cell' });
              g.append(svg('rect', { x: x - CELL / 2, y: y - CELL / 2, width: CELL, height: CELL, fill: 'transparent' }));
              if (i === sel) g.append(svg('circle', { cx: x, cy: y, r: CELL * 0.5, fill: color('highlight') }));
              else if (last.includes(i)) g.append(svg('circle', { cx: x, cy: y, r: CELL * 0.5, fill: color('last'), opacity: 0.55 }));
              const ch = s.board[i]!;
              if (ch !== '.') g.append(piece(ch, x, y));
              if (targets.has(i)) g.append(svg('circle', { cx: x, cy: y, r: CELL * 0.14, fill: color('dot') }));
              g.addEventListener('click', () => tap(i, ms));
              board.append(g);
            }
            info.textContent = t('xiangqiMaterial', { player: material(s, me), ai: material(s, them) });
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

          function play(a: Exclude<XiangqiAction, { by: 'timeout' }>): void {
            if (s.over) return;
            s = rules.apply(s, a);
            sel = null;
            last = [a.from, a.to];
            draw();
            if (!s.over && rules.check(s)) toast(api.body, t('xiangqiCheck'), 900);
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
