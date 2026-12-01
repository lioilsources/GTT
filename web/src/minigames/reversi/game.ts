import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { opponent, withHistory } from '../table';
import { ReversiRules, discs, reversiConfig, type ReversiAction, type ReversiState } from './rules';

/**
 * Reversi, specs/minigames/reversi.md: legal squares carry small dots, a tap plays. Without a legal
 * move the UI passes on its own with a short toast.
 */
export function reversi(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.reversi;
  return {
    meta: minigameCatalog.reversi,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'reversi',
        rules: ['reversiRules1', 'reversiRules2', 'reversiRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new ReversiRules();
          const ai = aiPrng(ctx.seed);
          const cfg = reversiConfig(tm);
          const apply = (st: ReversiState, a: Record<string, unknown>): ReversiState => rules.apply(st, a as ReversiAction);
          let s: ReversiState = withHistory(env, rules.init(cfg, ctx.seed), apply);
          let last = -1;
          let passTimer = 0;

          const board = svg('svg', { class: 'grid-board reversi-board', viewBox: '0 0 80 80', preserveAspectRatio: 'xMidYMid meet' });
          const info = h('div.board-info');
          const note = h('div.board-note');
          api.body.append(h('div.board-game', {}, info, board, note));

          const op = opponent({
            api, env, thinkS: tm.aiThinkS,
            state: () => s, snapshot: () => s, result: () => rules.result(s),
            aiMove: () => rules.aiAction(s, ctx.difficulty, ai),
            play: (a) => play(a as { by: 'player' | 'ai'; cell: number }),
            reset: (hist) => {
              s = rules.init(cfg, ctx.seed);
              for (const a of hist) s = apply(s, a);
              draw();
            },
            refresh: () => api.status(op.status()),
          });
          const me = op.me;

          const legalCells = (): number[] =>
            s.turn === me && !s.over ? rules.legalActions(s).map((a) => ('cell' in a ? a.cell : -1)) : [];

          function draw(): void {
            board.replaceChildren();
            const legal = new Set(legalCells());
            for (let i = 0; i < 64; i++) {
              const x = (i & 7) * 10, y = (i >> 3) * 10;
              const g = svg('g', { class: 'grid-cell' });
              g.append(svg('rect', { x, y, width: 10, height: 10, class: 'sq felt' }));
              const ch = s.board[i];
              if (ch !== '.') g.append(svg('circle', { cx: x + 5, cy: y + 5, r: 4, class: (ch === 'x' ? 'disc player' : 'disc ai') + (i === last ? ' last' : '') }));
              else if (legal.has(i)) g.append(svg('circle', { cx: x + 5, cy: y + 5, r: 1.2, class: 'dot target' }));
              g.addEventListener('click', () => tap(i));
              board.append(g);
            }
            info.textContent = t('reversiCount', { player: discs(s.board, me), ai: discs(s.board, me === 'player' ? 'ai' : 'player') });
            api.status(op.status());
          }

          function tap(i: number): void {
            if (api.paused || !op.myTurn() || !legalCells().includes(i)) return;
            play({ by: me, cell: i });
          }

          function play(a: { by: 'player' | 'ai'; cell: number }): void {
            if (s.over) return;
            s = rules.apply(s, a);
            if (a.cell >= 0) last = a.cell;
            draw();
            if (op.after(a)) return;
            // The player has only the pass: show the toast, then pass on their behalf.
            if (s.turn === me && legalCells()[0] === -1) {
              note.textContent = t('reversiPass');
              window.clearTimeout(passTimer);
              passTimer = window.setTimeout(function tick() {
                if (api.paused) {
                  passTimer = window.setTimeout(tick, 200);
                  return;
                }
                note.textContent = '';
                play({ by: me, cell: -1 });
              }, 1200);
            }
          }

          draw();
          return {
            stop: () => {
              op.stop();
              window.clearTimeout(passTimer);
            },
            timeout: () => {
              if (s.over || op.table) return;
              op.stop();
              window.clearTimeout(passTimer);
              s = rules.apply(s, { by: 'timeout' });
              draw();
              api.finish(rules.result(s)!);
            },
          };
        },
      }, onFinish),
  };
}
