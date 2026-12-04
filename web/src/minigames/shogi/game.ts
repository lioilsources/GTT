import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { toast } from '../canvas';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { opponent, withHistory } from '../table';
import { HAND, ShogiRules, material, shogiConfig, type ShogiAction, type ShogiState, type Side } from './rules';

const CELL = 20;
/** Board top in the SVG: the AI hand row sits above it, the player's below. */
const TOP = 22;
const VIEW_H = TOP + 5 * CELL + 22;
/** Piece glyphs (kanji are the pieces' faces, like chess glyphs, not UI text). */
const KANJI: Record<string, string> = {
  K: '玉', k: '王', g: '金', s: '銀', b: '角', r: '飛', p: '歩', t: 'と', e: '全', h: '馬', d: '龍',
};
const PROMOTED = new Set(['t', 'e', 'h', 'd']);
const color = (name: string): string => `var(--color-shogi-${name})`;

/** A pentagon piece at cell (x, y) pointing up, or down when `flip`. */
function piece(ch: string, x: number, y: number, flip: boolean, size = CELL): SVGGElement {
  const g = svg('g', { 'pointer-events': 'none' });
  if (flip) g.setAttribute('transform', `rotate(180 ${x + size / 2} ${y + size / 2})`);
  const p = (fx: number, fy: number): string => `${x + fx * size},${y + fy * size}`;
  g.append(svg('polygon', {
    points: [p(0.5, 0.08), p(0.82, 0.24), p(0.88, 0.92), p(0.12, 0.92), p(0.18, 0.24)].join(' '),
    fill: color('piece'), stroke: color('piece-edge'), 'stroke-width': 0.8,
  }));
  const lp = ch === 'K' ? 'K' : ch.toLowerCase();
  const t = svg('text', {
    x: x + size / 2, y: y + size * 0.6, 'text-anchor': 'middle', 'dominant-baseline': 'central',
    'font-size': size * 0.46, fill: color(PROMOTED.has(lp) ? 'promoted' : 'ink'),
  });
  t.textContent = KANJI[lp] ?? '';
  g.append(t);
  return g;
}

/**
 * Šógi, specs/minigames/shogi.md: minishogi 5×5. Tap your piece or a piece in hand to see its
 * targets, tap a target to move or drop; the last move stays highlighted.
 */
export function shogi(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.shogi;
  return {
    meta: minigameCatalog.shogi,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'shogi',
        rules: ['shogiRules1', 'shogiRules2', 'shogiRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new ShogiRules();
          const ai = aiPrng(ctx.seed);
          const cfg = shogiConfig(tm);
          const apply = (st: ShogiState, a: Record<string, unknown>): ShogiState => rules.apply(st, a as ShogiAction);
          let s: ShogiState = withHistory(env, rules.init(cfg, ctx.seed), apply);
          /** Selected board square (0–24), hand kind as −1 − k, or null. */
          let sel: number | null = null;
          let last: number[] = [];

          const board = svg('svg', { class: 'dama-board shogi-board', viewBox: `0 0 100 ${VIEW_H}`, preserveAspectRatio: 'xMidYMid meet' });
          const info = h('div.board-info');
          api.body.append(h('div.board-game', {}, info, board));

          const op = opponent({
            api, env, thinkS: tm.aiThinkS,
            state: () => s, snapshot: () => s, result: () => rules.result(s),
            aiMove: () => rules.aiAction(s, ctx.difficulty, ai),
            play: (a) => play(a as Exclude<ShogiAction, { by: 'timeout' }>),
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

          type Act = { from?: number; drop?: number; to: number };
          const acts = (): Act[] => (s.turn === me && !s.over ? (rules.legalActions(s) as Act[]) : []);
          const ofSel = (a: Act): boolean =>
            sel !== null && (sel >= 0 ? a.from === sel : a.drop === -1 - sel);

          function handRow(side: Side, y: number, ms: Act[]): void {
            const counts = side === 'player' ? s.hand : s.aiHand;
            const owned = side === me;
            for (let k = 0; k < HAND.length; k++) {
              const n = counts[k] ?? 0;
              const x = k * CELL;
              const g = svg('g', { class: 'dama-cell', 'aria-label': t('shogiHand') });
              g.append(svg('rect', { x, y, width: CELL, height: CELL, fill: 'transparent' }));
              if (owned && sel === -1 - k) g.append(svg('rect', { x, y, width: CELL, height: CELL, fill: color('highlight') }));
              if (n > 0) {
                const ch = side === 'player' ? HAND[k]!.toUpperCase() : HAND[k]!;
                g.append(piece(ch, x + 2, y + 2, !owned, CELL - 4));
                if (n > 1) {
                  const c = svg('text', { x: x + CELL - 1, y: y + CELL - 1, 'text-anchor': 'end', 'font-size': 6, fill: color('ink') });
                  c.textContent = String(n);
                  g.append(c);
                }
              }
              if (owned) g.addEventListener('click', () => tap(-1 - k, ms));
              board.append(g);
            }
          }

          function draw(): void {
            board.replaceChildren();
            const ms = acts();
            const targets = new Set(ms.filter(ofSel).map((m) => m.to));
            board.append(svg('rect', { x: 0, y: TOP, width: 5 * CELL, height: 5 * CELL, fill: color('board') }));
            handRow(them, 0, ms);
            handRow(me, TOP + 5 * CELL + 2, ms);
            // The guest at a table (side ai) sees the board turned so own pieces are at the bottom.
            for (let i = 0; i < 25; i++) {
              const v = me === 'ai' ? 24 - i : i;
              const x = (v % 5) * CELL, y = TOP + Math.floor(v / 5) * CELL;
              const g = svg('g', { class: 'dama-cell' });
              g.append(svg('rect', { x, y, width: CELL, height: CELL, fill: 'transparent', stroke: color('line'), 'stroke-width': 0.5 }));
              if (i === sel) g.append(svg('rect', { x, y, width: CELL, height: CELL, fill: color('highlight') }));
              else if (last.includes(i)) g.append(svg('rect', { x, y, width: CELL, height: CELL, fill: color('last'), opacity: 0.55 }));
              const ch = s.board[i]!;
              if (ch !== '.') {
                const mine = (ch === ch.toUpperCase()) === (me === 'player');
                g.append(piece(ch, x, y, !mine));
              }
              if (targets.has(i)) g.append(svg('circle', { cx: x + CELL / 2, cy: y + CELL / 2, r: CELL * 0.14, fill: color('dot') }));
              g.addEventListener('click', () => tap(i, ms));
              board.append(g);
            }
            info.textContent = t('shogiMaterial', { player: material(s, me), ai: material(s, them) });
            api.status(op.status());
          }

          function tap(i: number, ms: Act[]): void {
            if (api.paused || !op.myTurn()) return;
            if (sel !== null && i >= 0) {
              const m = ms.find((a) => ofSel(a) && a.to === i);
              if (m) {
                play(sel >= 0 ? { by: me, from: sel, to: i } : { by: me, drop: -1 - sel, to: i });
                return;
              }
            }
            const can = i >= 0 ? ms.some((a) => a.from === i) : ms.some((a) => a.drop === -1 - i);
            sel = can && sel !== i ? i : null;
            draw();
          }

          function play(a: Exclude<ShogiAction, { by: 'timeout' }>): void {
            if (s.over) return;
            s = rules.apply(s, a);
            sel = null;
            last = 'from' in a ? [a.from, a.to] : [a.to];
            draw();
            if (!s.over && rules.check(s)) toast(api.body, t('shogiCheck'), 900);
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
