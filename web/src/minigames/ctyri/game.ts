import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { opponent, withHistory } from '../table';
import { COLS, CtyriRules, ROWS, ctyriConfig, winningLine, type CtyriAction, type CtyriState } from './rules';

/** Čtyři v řadě, specs/minigames/ctyri.md: a tap anywhere in a column drops a disc there. */
export function ctyri(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.ctyri;
  return {
    meta: minigameCatalog.ctyri,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'ctyri',
        rules: ['ctyriRules1', 'ctyriRules2', 'ctyriRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new CtyriRules();
          const ai = aiPrng(ctx.seed);
          const cfg = ctyriConfig(tm);
          const apply = (st: CtyriState, a: Record<string, unknown>): CtyriState => rules.apply(st, a as CtyriAction);
          let s: CtyriState = withHistory(env, rules.init(cfg, ctx.seed), apply);
          let last = -1;

          const board = svg('svg', { class: 'grid-board', viewBox: `0 0 ${COLS * 10} ${ROWS * 10}`, preserveAspectRatio: 'xMidYMid meet' });
          api.body.append(h('div.board-game', {}, board, h('div.board-note')));

          const op = opponent({
            api, env, thinkS: tm.aiThinkS,
            state: () => s, snapshot: () => s, result: () => rules.result(s),
            aiMove: () => rules.aiAction(s, ctx.difficulty, ai),
            play: (a) => play(a as { by: 'player' | 'ai'; col: number }),
            reset: (hist) => {
              s = rules.init(cfg, ctx.seed);
              for (const a of hist) s = apply(s, a);
              draw();
            },
            refresh: () => api.status(op.status()),
          });
          const me = op.me;

          function draw(): void {
            board.replaceChildren();
            const win = new Set(s.over && last >= 0 ? winningLine(s.board, last) : []);
            board.append(svg('rect', { x: 0, y: 0, width: COLS * 10, height: ROWS * 10, class: 'c4-frame' }));
            for (let i = 0; i < COLS * ROWS; i++) {
              const ch = s.board[i];
              const cls = ch === 'x' ? 'disc player' : ch === 'o' ? 'disc ai' : 'hole';
              const c = svg('circle', { cx: (i % COLS) * 10 + 5, cy: Math.floor(i / COLS) * 10 + 5, r: 4, class: cls + (win.has(i) ? ' win' : '') });
              if (i === last && !s.over) {
                c.classList.add('drop');
                c.style.setProperty('--drop', `${-(Math.floor(i / COLS) + 1) * 10}px`);
              }
              board.append(c);
            }
            for (let col = 0; col < COLS; col++) {
              const hit = svg('rect', { x: col * 10, y: 0, width: 10, height: ROWS * 10, class: 'col-hit' });
              hit.addEventListener('click', () => tap(col));
              board.append(hit);
            }
            api.status(op.status());
          }

          function tap(col: number): void {
            if (api.paused || !op.myTurn() || s.board[col] !== '.') return;
            play({ by: me, col });
          }

          function play(a: { by: 'player' | 'ai'; col: number }): void {
            if (s.over) return;
            last = rules.landingCell(s, a.col);
            s = rules.apply(s, a);
            draw();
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
