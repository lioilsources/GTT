import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { turnDriver } from '../turns';
import { cell, CongklakRules, congklakConfig, HOLES, sow, type Board, type CongklakAction, type CongklakState } from './rules';

/**
 * Board geometry in own units, shared with the Flutter client: `u` runs along the board from the
 * player's store, `v` across it from the player's edge (marks lie outside the board at `v` < 7.5).
 * Wide: own store left, own holes below; tall: own store below, own holes right.
 */
export const BOARD = { long: 141, across: 72, edge: 7.5, store: 17, pitch: 15, hole: 6.9, own: 25, foe: 47, ownCount: 12.7, foeCount: 59.3, mark: 3.7 };

/** Middle of a cell (side · 8 + k, k = 7 the store). */
export function cellAt(c: number): [number, number] {
  const k = c % 8;
  const side = c >= 8 ? 1 : 0;
  const mid = (BOARD.own + BOARD.foe) / 2;
  if (k === 7) return [side ? BOARD.long - BOARD.store / 2 - 1 : BOARD.store / 2 + 1, mid];
  const i = side ? 6 - k : k;
  return [BOARD.store + 1 + (i + 0.5) * BOARD.pitch, side ? BOARD.foe : BOARD.own];
}

/** Places of `n` shells around the middle of a hole: a sunflower spiral, always the same. */
export function shellSpots(n: number, rx: number, ry: number): Array<[number, number, number]> {
  return Array.from({ length: n }, (_, i) => {
    const r = Math.sqrt((i + 0.4) / Math.max(n, 7));
    const a = i * 2.39996;
    return [Math.cos(a) * r * rx, Math.sin(a) * r * ry, (i * 67) % 180];
  });
}
/** More shells than this are only counted, not drawn. */
export const DRAWN = { hole: 18, store: 60 };

interface Frame {
  board: Board;
  cell: number;
  hand: number;
}

/** Congklak, specs/minigames/congklak.md: tap a hole of yours and watch the shells go round; a tap skips the sowing. */
export function congklak(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.congklak;
  return {
    meta: minigameCatalog.congklak,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'congklak',
        rules: ['congklakRules1', 'congklakRules2', 'congklakRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new CongklakRules();
          const ai = aiPrng(ctx.seed);
          let s: CongklakState = rules.init(congklakConfig(tm), ctx.seed);
          let frames: Frame[] = [];
          let timer = 0;

          const info = h('div.board-info');
          const board = svg('svg', { class: 'congklak-board', preserveAspectRatio: 'xMidYMid meet' });
          const wrap = h('div.congklak-wrap', { onclick: () => skip() });
          wrap.append(board);
          const note = h('div.board-note');
          api.body.append(h('div.congklak', {}, info, wrap, note));

          const driver = turnDriver({
            api, thinkS: tm.aiThinkS,
            aiTurn: () => !s.over && s.turn === 1,
            aiMove: () => play(rules.aiAction(s, ctx.difficulty, ai)),
            result: () => rules.result(s),
          });
          const names = [t('mgSeatYou'), t('mgSeatRival')];
          const flat = (x: CongklakState): Board => [...x.holes[0]!, x.store[0]!, ...x.holes[1]!, x.store[1]!];
          const mine = (): boolean => !s.over && !frames.length && s.turn === 0;

          let wide = false;
          const at = (u: number, v: number): [number, number] => (wide ? [u, BOARD.across - v] : [BOARD.across - v, BOARD.long - u]);
          const label = (u: number, v: number, value: string, cls: string): SVGTextElement => {
            const [x, y] = at(u, v);
            const el = svg('text', { x, y: y + 2.1, class: cls });
            el.textContent = value;
            return el;
          };
          const box = (u: number, v: number, du: number, dv: number, cls: string, r: number): SVGRectElement => {
            const [x1, y1] = at(u, v), [x2, y2] = at(u + du, v + dv);
            return svg('rect', { x: Math.min(x1, x2), y: Math.min(y1, y2), width: Math.abs(x1 - x2), height: Math.abs(y1 - y2), rx: r, class: cls });
          };

          /** "Once more": an arrow going round. */
          function again(u: number, v: number): SVGElement {
            const [x, y] = at(u, v);
            const g = svg('g', { class: 'mark-again', transform: `translate(${x} ${y})` });
            g.append(svg('path', { d: 'M 2.4 -0.9 A 2.6 2.6 0 1 0 2.4 1.1' }), svg('polygon', { points: '0.9,-1 3.9,-1 2.9,-3.4' }));
            return g;
          }

          function drawBoard(): void {
            wide = wrap.clientWidth > wrap.clientHeight;
            board.setAttribute('viewBox', wide ? `0 0 ${BOARD.long} ${BOARD.across}` : `0 0 ${BOARD.across} ${BOARD.long}`);
            const f = frames[0];
            const b = f ? f.board : flat(s);
            const all: SVGElement[] = [box(0, BOARD.edge, BOARD.long, BOARD.across - 2 * BOARD.edge, 'plank', 9)];
            const tall = BOARD.foe - BOARD.own + 2 * BOARD.hole;
            for (let c = 0; c < 16; c++) {
              const [u, v] = cellAt(c);
              const k = c % 8;
              const own = c < 8;
              const store = k === 7;
              const g = svg('g', { class: `congklak-cell ${own ? 'own' : 'foe'}${store ? ' store' : ''}`, 'data-cell': c });
              const [x, y] = at(u, v);
              const half = BOARD.store / 2 - 1.5;
              g.append(store ? box(u - half, v - tall / 2, half * 2, tall, 'pit', half) : svg('circle', { cx: x, cy: y, r: BOARD.hole, class: 'pit' }));
              if (f?.cell === c || (!f && s.move.by >= 0 && c === cell(s.move.by, s.move.hole))) g.classList.add('last');
              const n = b[c]!;
              const across = store ? tall / 2 - 4 : BOARD.hole - 2;
              const along = store ? half - 2.5 : BOARD.hole - 2;
              for (const [dx, dy, a] of shellSpots(Math.min(n, store ? DRAWN.store : DRAWN.hole), wide ? along : across, wide ? across : along)) {
                const shell = svg('g', { class: 'shell', transform: `translate(${x + dx} ${y + dy}) rotate(${a})` });
                shell.append(svg('ellipse', { rx: 1.75, ry: 1.25 }), svg('line', { x1: -1.1, y1: 0, x2: 1.1, y2: 0 }));
                g.append(shell);
              }
              g.append(label(u, store ? (own ? BOARD.ownCount : BOARD.foeCount) : own ? BOARD.ownCount : BOARD.foeCount, String(n), 'count'));
              if (own && !store && mine() && n > 0) {
                g.classList.add('open');
                const m = sow([...b], 0, k);
                if (m.end === 'store' && s.left > 1) g.append(again(u, BOARD.mark));
                if (m.end === 'take') g.append(label(u, BOARD.mark, `+${m.taken}`, 'mark'));
                g.append(box(u - BOARD.pitch / 2, 0, BOARD.pitch, BOARD.across / 2, 'hit', 0));
                g.addEventListener('click', (e) => {
                  e.stopPropagation();
                  if (!api.paused && mine()) play({ by: 'player', hole: k });
                });
              }
              all.push(g);
            }
            if (f && f.hand > 0) all.push(label(BOARD.long / 2, (BOARD.own + BOARD.foe) / 2, String(f.hand), 'hand'));
            board.replaceChildren(...all);
          }

          function draw(): void {
            drawBoard();
            const n = [...s.holes[0]!, ...s.holes[1]!].reduce((a, b) => a + b, 0);
            info.textContent = `${names[0]} ${s.store[0]} : ${s.store[1]} ${names[1]} · ${t('congklakLeft', { n })}`;
            info.classList.toggle('hidden', frames.length > 0);
            const m = s.move;
            note.textContent = frames.length ? '' : m.end === 'take' ? t('congklakTook', { name: names[m.by]!, n: m.taken })
              : mine() ? (m.by === 0 ? t('congklakAgain') : t('congklakPick')) : '';
            api.status(s.over || frames.length ? '' : mine() ? t('yourTurn') : t('opponentTurn'));
          }

          function play(a: CongklakAction): void {
            if (s.over) return;
            const b = flat(s);
            if ('hole' in a) sow(b, s.turn, a.hole, (c, hand) => frames.push({ board: [...b], cell: c, hand }));
            s = rules.apply(s, a);
            const ms = Math.min(tm.sowStepMs, tm.sowMaxMs / Math.max(1, frames.length));
            const tick = (): void => {
              if (!api.paused) {
                frames.shift();
                if (!frames.length) {
                  settle();
                  return;
                }
                drawBoard();
              }
              timer = window.setTimeout(tick, ms);
            };
            draw();
            timer = window.setTimeout(tick, ms);
          }

          function settle(): void {
            window.clearTimeout(timer);
            frames = [];
            draw();
            driver.after();
          }

          function skip(): void {
            if (frames.length && !api.paused) settle();
          }

          const watch = typeof ResizeObserver === 'undefined' ? null : new ResizeObserver(() => drawBoard());
          watch?.observe(wrap);
          draw();
          driver.after();
          return {
            stop: () => {
              window.clearTimeout(timer);
              driver.stop();
              watch?.disconnect();
            },
            timeout: () => {
              if (s.over) return;
              window.clearTimeout(timer);
              frames = [];
              driver.stop();
              s = rules.apply(s, { by: 'timeout' });
              draw();
              api.finish(rules.result(s)!);
            },
          };
        },
      }, onFinish),
  };
}
