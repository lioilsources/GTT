import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { toast } from '../canvas';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { opponent, withHistory } from '../table';
import { SachyRules, material, sachyConfig, type SachyAction, type SachyState } from './rules';

const CELL = 20;
/** Solid chess glyphs (no text), coloured per side by CSS. */
const GLYPH: Record<string, string> = { k: '♚', q: '♛', r: '♜', b: '♝', n: '♞', p: '♟' };

/**
 * Bulvárové šachy, specs/minigames/sachy.md: Gardner 5×5. Tap your piece to see its targets, tap a
 * target to move; the last move stays highlighted.
 */
export function sachy(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.sachy;
  return {
    meta: minigameCatalog.sachy,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'sachy',
        rules: ['sachyRules1', 'sachyRules2', 'sachyRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new SachyRules();
          const ai = aiPrng(ctx.seed);
          const cfg = sachyConfig(tm);
          const apply = (st: SachyState, a: Record<string, unknown>): SachyState => rules.apply(st, a as SachyAction);
          let s: SachyState = withHistory(env, rules.init(cfg, ctx.seed), apply);
          let sel = -1;
          let last: number[] = [];

          const board = svg('svg', { class: 'dama-board sachy-board', viewBox: '0 0 100 100', preserveAspectRatio: 'xMidYMid meet' });
          const info = h('div.board-info');
          api.body.append(h('div.board-game', {}, info, board));

          const op = opponent({
            api, env, thinkS: tm.aiThinkS,
            state: () => s, snapshot: () => s, result: () => rules.result(s),
            aiMove: () => rules.aiAction(s, ctx.difficulty, ai),
            play: (a) => play(a as { by: 'player' | 'ai'; from: number; to: number }),
            reset: (hist) => {
              s = rules.init(cfg, ctx.seed);
              for (const a of hist) s = apply(s, a);
              sel = -1;
              last = [];
              draw();
            },
            refresh: () => api.status(op.status()),
          });
          const me = op.me;

          const moves = (): Array<{ from: number; to: number }> =>
            s.turn === me && !s.over ? (rules.legalActions(s) as Array<{ from: number; to: number }>) : [];

          function draw(): void {
            board.replaceChildren();
            const ms = moves();
            const targets = new Set(ms.filter((m) => m.from === sel).map((m) => m.to));
            // The guest at one table (side ai) sees the board turned: own pieces at the bottom (contract v2).
            for (let i = 0; i < 25; i++) {
              const v = me === 'ai' ? 24 - i : i;
              const r = Math.floor(v / 5), c = v % 5;
              const x = c * CELL, y = r * CELL;
              const g = svg('g', { class: 'dama-cell' });
              g.append(svg('rect', { x, y, width: CELL, height: CELL, class: (r + c) & 1 ? 'sq dark' : 'sq light' }));
              if (last.includes(i) || i === sel) g.append(svg('rect', { x, y, width: CELL, height: CELL, class: 'trail' }));
              const ch = s.board[i]!;
              if (ch !== '.') {
                const p = svg('text', { x: x + CELL / 2, y: y + CELL * 0.78, class: `sachy-piece ${ch === ch.toUpperCase() ? 'player' : 'ai'}` });
                p.textContent = GLYPH[ch.toLowerCase()]! + '\uFE0E';
                g.append(p);
              }
              if (targets.has(i)) g.append(svg('circle', { cx: x + CELL / 2, cy: y + CELL / 2, r: CELL * 0.14, class: 'target' }));
              g.addEventListener('click', () => tap(i, ms));
              board.append(g);
            }
            info.textContent = t('sachyMaterial', { player: material(s.board, me), ai: material(s.board, me === 'player' ? 'ai' : 'player') });
            api.status(op.status());
          }

          function tap(i: number, ms: Array<{ from: number; to: number }>): void {
            if (api.paused || !op.myTurn()) return;
            if (sel >= 0 && ms.some((m) => m.from === sel && m.to === i)) {
              play({ by: me, from: sel, to: i });
              return;
            }
            sel = ms.some((m) => m.from === i) ? i : -1;
            draw();
          }

          function play(a: { by: 'player' | 'ai'; from: number; to: number }): void {
            if (s.over) return;
            s = rules.apply(s, a);
            sel = -1;
            last = [a.from, a.to];
            draw();
            if (!s.over && rules.check(s)) toast(api.body, t('sachyCheck'), 900);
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
