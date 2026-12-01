import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { opponent, withHistory } from '../table';
import { DamaRules, colOf, countPieces, damaConfig, mustCapture, rowOf, type DamaAction, type DamaState } from './rules';

const CELL = 12.5;

/**
 * Dama, specs/minigames/dama.md: tap a piece, then its destination; a multi-jump is tapped square by
 * square, only along prefixes of legal paths. The opponent answers after `ai_think_s`.
 */
export function dama(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.dama;
  return {
    meta: minigameCatalog.dama,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'dama',
        rules: ['damaRules1', 'damaRules2', 'damaRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new DamaRules();
          const ai = aiPrng(ctx.seed);
          const cfg = damaConfig(tm);
          const apply = (st: DamaState, a: Record<string, unknown>): DamaState => rules.apply(st, a as DamaAction);
          let s: DamaState = withHistory(env, rules.init(cfg, ctx.seed), apply);
          let legal: number[][] = [];
          let sel: number[] = [];

          const board = svg('svg', { class: 'dama-board', viewBox: '0 0 100 100', preserveAspectRatio: 'xMidYMid meet' });
          const info = h('div.dama-info');
          const note = h('div.dama-note');
          api.body.append(h('div.dama', {}, info, board, note));

          const op = opponent({
            api, env, thinkS: tm.aiThinkS,
            state: () => s, snapshot: () => s, result: () => rules.result(s),
            aiMove: () => rules.aiAction(s, ctx.difficulty, ai),
            play: (a) => play(a as DamaAction),
            reset: (hist) => {
              s = rules.init(cfg, ctx.seed);
              for (const a of hist) s = apply(s, a);
              sel = [];
              refresh();
              draw();
            },
            refresh: () => api.status(op.status()),
          });
          const me = op.me;
          // The guest at one table (side ai) sees the board turned: own pieces at the bottom (contract v2).
          const flip = me === 'ai';

          const refresh = (): void => {
            legal = s.turn === me && !s.over ? rules.legalActions(s).map((a) => ('path' in a ? a.path : [])) : [];
          };
          const extends_ = (p: number[]): boolean => sel.every((x, i) => p[i] === x);

          function draw(): void {
            board.replaceChildren();
            const must = s.turn === me && mustCapture(s);
            const starts = new Set(legal.map((p) => p[0]!));
            const next = new Set(sel.length ? legal.filter((p) => p.length > sel.length && extends_(p)).map((p) => p[sel.length]!) : []);
            for (let r = 0; r < 8; r++) {
              for (let c = 0; c < 8; c++) {
                board.append(svg('rect', { x: c * CELL, y: r * CELL, width: CELL, height: CELL, class: (r + c) & 1 ? 'sq dark' : 'sq light' }));
              }
            }
            for (let i = 0; i < 32; i++) {
              const x = (flip ? 7 - colOf(i) : colOf(i)) * CELL + CELL / 2, y = (flip ? 7 - rowOf(i) : rowOf(i)) * CELL + CELL / 2;
              const ch = s.board[i]!;
              const g = svg('g', { class: 'dama-cell' });
              g.append(svg('rect', { x: x - CELL / 2, y: y - CELL / 2, width: CELL, height: CELL, class: 'hit' }));
              if (sel.includes(i)) g.append(svg('rect', { x: x - CELL / 2, y: y - CELL / 2, width: CELL, height: CELL, class: 'trail' }));
              if (ch !== '.') {
                const mine = ch === 'w' || ch === 'W';
                let cls = mine ? 'piece player' : 'piece ai';
                if (sel[0] === i) cls += ' selected';
                else if (must && starts.has(i)) cls += ' must';
                g.append(svg('circle', { cx: x, cy: y, r: CELL * 0.38, class: cls }));
                if (ch === 'W' || ch === 'B') g.append(svg('circle', { cx: x, cy: y, r: CELL * 0.18, class: 'crown' }));
              }
              if (next.has(i)) g.append(svg('circle', { cx: x, cy: y, r: CELL * 0.14, class: 'target' }));
              g.addEventListener('click', () => tap(i));
              board.append(g);
            }
            info.textContent = t('damaPieces', { player: countPieces(s.board, me), ai: countPieces(s.board, me === 'player' ? 'ai' : 'player') });
            api.status(op.status());
            note.textContent = !s.over && must ? t('damaMustCapture') : '';
          }

          function tap(i: number): void {
            if (api.paused || !op.myTurn()) return;
            const step = [...sel, i];
            const matches = sel.length ? legal.filter((p) => p.length >= step.length && step.every((x, k) => p[k] === x)) : [];
            if (matches.length) {
              const full = matches.find((p) => p.length === step.length);
              if (full) {
                sel = [];
                play({ by: me, path: full });
                return;
              }
              sel = step;
            } else {
              sel = legal.some((p) => p[0] === i) ? [i] : [];
            }
            draw();
          }

          function play(a: DamaAction): void {
            if (api.paused || s.over) return;
            s = rules.apply(s, a);
            refresh();
            draw();
            op.after(a);
          }

          refresh();
          draw();
          return {
            stop: () => op.stop(),
            timeout: () => {
              if (s.over || op.table) return;
              op.stop();
              s = rules.apply(s, { by: 'timeout' });
              sel = [];
              legal = [];
              draw();
              api.finish(rules.result(s)!);
            },
          };
        },
      }, onFinish),
  };
}
