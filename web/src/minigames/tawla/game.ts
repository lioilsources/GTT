import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { h, svg } from '../dom';
import { drawNardBoard, drawNardDice } from '../nard/game';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { turnDriver } from '../turns';
import { MEN, START_K, TawlaRules, across, pips, tawlaConfig, type TawlaAction, type TawlaState } from './rules';

type Move = Extract<TawlaAction, { op: 'move' }>;

/** Tawla 31, specs/minigames/tawla.md: the nard board and controls with Cairo's rules. */
export function tawla(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.tawla;
  return {
    meta: minigameCatalog.tawla,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'tawla',
        rules: ['tawlaRules1', 'tawlaRules2', 'tawlaRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new TawlaRules();
          const ai = aiPrng(ctx.seed);
          let s: TawlaState = rules.init(tawlaConfig(tm), ctx.seed);
          let legal: TawlaAction[] = [];
          let from = -1;
          /** Points (player's count) the rival's men reached in its last turn. */
          let lastAi: number[] = [];
          let message = t('tawlaOpening', { you: s.opening[0]!, rival: s.opening[1]! });

          const info = h('div.board-info');
          const board = svg('svg', { class: 'nard-board', preserveAspectRatio: 'xMidYMid meet' });
          const wrap = h('div.nard-wrap');
          wrap.append(board);
          const dice = svg('svg', { class: 'nard-dice', viewBox: '0 0 92 20' });
          const note = h('div.nard-note');
          const controls = h('div.nard-controls');
          controls.append(dice, note);
          api.body.append(h('div.nard.tawla', {}, info, wrap, controls));

          const resultNote = (): string => {
            const r = rules.result(s);
            return !r ? '' : r.byPips ? t('tawlaByPips') : r.winner === 'player' ? t('tawlaMen', { men: r.men }) : '';
          };
          const driver = turnDriver({
            api, thinkS: tm.aiThinkS,
            aiTurn: () => !s.over && s.turn === 1,
            aiMove: () => play(rules.aiAction(s, ctx.difficulty, ai)),
            result: () => rules.result(s),
            note: resultNote,
          });
          const mine = (): boolean => !s.over && s.turn === 0;
          const moves = (): Move[] => legal.filter((a): a is Move => 'op' in a && a.op === 'move');
          /** The lead man has not passed the rival's start yet and the others wait. */
          const waiting = (): boolean => s.men[0]![START_K]! < MEN && s.men[0]![START_K]! > 0 && s.men[0]!.slice(0, 11).every((n) => n === 0);

          function refresh(): void {
            legal = mine() ? rules.legalActions(s) : [];
            const froms = new Set(moves().map((m) => m.from));
            from = froms.size === 1 ? [...froms][0]! : -1;
          }

          function drawBoard(): void {
            const own = [...s.men[0]!, 0];
            const rival = own.map((_, k) => (k < 24 ? s.men[1]![across(k)]! : 0));
            const movable = new Set(moves().map((m) => m.from));
            const targets = new Set(moves().filter((m) => m.from === from).map((m) => Math.max(-1, m.from - m.die)));
            drawNardBoard(board, wrap, { own, rival, off: s.off, from, movable, targets, last: lastAi, bar: false }, tap);
          }

          function draw(): void {
            info.textContent = t('tawlaPips', { you: pips(s.men[0]!), rival: pips(s.men[1]!) });
            drawBoard();
            drawNardDice(dice, s.dice, s.left, s.turn === 1);
            const stuck = mine() && !moves().length;
            note.replaceChildren(stuck
              ? h('button.mg-btn', { type: 'button', onclick: () => tapPass() }, t('tawlaNoMove'))
              : message || (mine() && waiting() ? t('tawlaRunner') : ''));
            api.status(s.over ? '' : mine() ? t('yourTurn') : t('opponentTurn'));
          }

          function tap(k: number): void {
            if (api.paused || !mine()) return;
            const hits = moves().filter((m) => m.from === from && Math.max(-1, m.from - m.die) === k);
            if (hits.length) {
              // Bearing off with either die: the lower one is enough.
              play(hits.reduce((a, b) => (b.die < a.die ? b : a)));
              return;
            }
            const next = moves().some((m) => m.from === k) ? k : -1;
            from = next === from && new Set(moves().map((m) => m.from)).size > 1 ? -1 : next >= 0 ? next : from;
            draw();
          }

          function tapPass(): void {
            if (!api.paused && mine()) play({ by: 'player', op: 'pass' });
          }

          function play(a: TawlaAction): void {
            if (s.over) return;
            const before = s;
            s = rules.apply(s, a);
            message = '';
            if ('op' in a && a.op === 'pass' && a.by === 'ai') message = t('tawlaRivalNoMove');
            else if (a.by === 'player' && s.turn === 1 && before.left.length > 1 && s.off[0]! < MEN && 'op' in a && a.op === 'move') message = t('tawlaRestLost');
            if (a.by === 'ai') {
              // The rival's point k is the player's point (k + 12) mod 24.
              if ('op' in a && a.op === 'move' && a.from >= a.die) lastAi = [...lastAi, across(a.from - a.die)];
            } else if (s.turn === 1) lastAi = [];
            refresh();
            draw();
            driver.after();
          }

          const watch = typeof ResizeObserver === 'undefined' ? null : new ResizeObserver(() => drawBoard());
          watch?.observe(wrap);
          refresh();
          draw();
          driver.after();
          return {
            stop: () => {
              driver.stop();
              watch?.disconnect();
            },
            timeout: () => {
              if (s.over) return;
              driver.stop();
              s = rules.apply(s, { by: 'timeout' });
              refresh();
              draw();
              api.finish(rules.result(s)!, { note: t('tawlaByPips') });
            },
          };
        },
      }, onFinish),
  };
}
