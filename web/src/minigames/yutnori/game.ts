import { minigameCatalog } from '../../gen/ids';
import type { MessageKey } from '../../gen/i18n';
import type { Minigame, MinigameEnv } from '../api';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { turnDriver } from '../turns';
import {
  DONE, HOME, SHORTCUTS, STATIONS, YutnoriRules, dest, left, stationXY, yutnoriConfig, type YutnoriAction, type YutnoriState,
} from './rules';

/**
 * Board geometry in viewBox units, shared with the Flutter client: stations on 0–100 (stationXY), the
 * rival's tray above, the player's below, the goal mark outside the start corner.
 */
export const LAYOUT = { minX: -12, minY: -38, width: 128, height: 178, station: 4, corner: 6, piece: 4.4, rivalTray: -22, ownTray: 128, goal: [109, 108] as const };

/** i18n key of a throw value. */
export const THROW_KEYS: Record<number, MessageKey> = {
  [-1]: 'yutnoriBackDo', 1: 'yutnoriDo', 2: 'yutnoriGae', 3: 'yutnoriGeol', 4: 'yutnoriYut', 5: 'yutnoriMo',
};

type Move = Extract<YutnoriAction, { op: 'move' }>;

/** Yut nori, specs/minigames/yutnori.md: throw the sticks, then tap a piece (or the home tray) and a marked target. */
export function yutnori(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.yutnori;
  return {
    meta: minigameCatalog.yutnori,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'yutnori',
        rules: ['yutnoriRules1', 'yutnoriRules2', 'yutnoriRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new YutnoriRules();
          const ai = aiPrng(ctx.seed);
          let s: YutnoriState = rules.init(yutnoriConfig(tm), ctx.seed);
          let legal: YutnoriAction[] = [];
          /** Picked source: HOME, a station, or null. */
          let from: number | null = null;
          /** Stations the rival's pieces reached in its current turn. */
          let lastAi: number[] = [];
          let message = '';

          const info = h('div.board-info');
          const board = svg('svg', {
            class: 'yutnori-board', preserveAspectRatio: 'xMidYMid meet',
            viewBox: `${LAYOUT.minX} ${LAYOUT.minY} ${LAYOUT.width} ${LAYOUT.height}`,
          });
          const wrap = h('div.yutnori-wrap');
          wrap.append(board);
          const sticks = svg('svg', { class: 'yutnori-sticks', viewBox: '0 0 60 34' });
          const chips = h('div.yutnori-throws');
          const note = h('div.yutnori-note');
          const controls = h('div.yutnori-controls');
          controls.append(sticks, h('div.yutnori-side', {}, chips, note));
          api.body.append(h('div.yutnori', {}, info, wrap, controls));

          const driver = turnDriver({
            api, thinkS: tm.aiThinkS,
            aiTurn: () => !s.over && s.turn === 1,
            aiMove: () => play(rules.aiAction(s, ctx.difficulty, ai)),
            result: () => rules.result(s),
            note: () => (rules.result(s)?.byRace ? t('yutnoriByRace') : ''),
          });
          const mine = (): boolean => !s.over && s.turn === 0;
          const moves = (): Move[] => legal.filter((a): a is Move => 'op' in a && a.op === 'move');

          function refresh(): void {
            legal = mine() ? rules.legalActions(s) : [];
            const froms = new Set(moves().map((m) => m.from));
            from = froms.size === 1 ? [...froms][0]! : from !== null && froms.has(from) ? from : null;
          }

          const circle = (x: number, y: number, r: number, cls: string): SVGCircleElement => svg('circle', { cx: x, cy: y, r, class: cls });
          const text = (x: number, y: number, value: string, cls: string): SVGTextElement => {
            const el = svg('text', { x, y, class: cls });
            el.textContent = value;
            return el;
          };

          /** A stack of `n` pieces of `side` on one spot, the count on top when more than one. */
          function piece(x: number, y: number, side: number, n: number, cls: string): SVGGElement {
            const g = svg('g', { class: `yutnori-piece ${side ? 'rival' : 'own'} ${cls}` });
            for (let i = Math.min(n, 3) - 1; i >= 0; i--) g.append(circle(x, y - i * 1.2, LAYOUT.piece, i ? 'under' : 'top'));
            if (n > 1) g.append(text(x, y + 1.9 - (Math.min(n, 3) - 1) * 1.2, String(n), 'count'));
            return g;
          }

          /** The row of one side's pieces at home (left) and finished (right). */
          function tray(side: number, picked: boolean, movable: boolean): SVGGElement {
            const y = side ? LAYOUT.rivalTray : LAYOUT.ownTray;
            const g = svg('g', { class: `yutnori-tray ${side ? 'rival' : 'own'}` });
            g.append(svg('rect', { x: -10, y: y - 8, width: 54, height: 16, rx: 4, class: `home ${picked ? 'picked' : movable ? 'movable' : ''}` }));
            g.append(text(-8, y - 9.5, t('yutnoriHome'), 'label'));
            g.append(svg('rect', { x: 56, y: y - 8, width: 54, height: 16, rx: 4, class: 'done' }));
            g.append(text(108, y - 9.5, t('yutnoriDone'), 'label end'));
            const ps = s.pieces[side]!;
            const home = ps.filter((p) => p === HOME).length, done = ps.filter((p) => p === DONE).length;
            for (let i = 0; i < home; i++) g.append(piece(-2 + i * 10.5, y, side, 1, ''));
            for (let i = 0; i < done; i++) g.append(piece(102 - i * 10.5, y, side, 1, 'finished'));
            if (!side) {
              const hit = svg('rect', { x: -12, y: y - 12, width: 58, height: 24, class: 'hit' });
              hit.addEventListener('click', () => tap(HOME));
              g.append(hit);
            }
            return g;
          }

          function drawBoard(): void {
            const all: SVGElement[] = [svg('rect', { x: -9, y: -9, width: 118, height: 118, rx: 5, class: 'mat' })];
            const line = (a: number, b: number): SVGLineElement => {
              const [x1, y1] = stationXY(a), [x2, y2] = stationXY(b);
              return svg('line', { x1, y1, x2, y2, class: 'path' });
            };
            all.push(svg('rect', { x: 0, y: 0, width: 100, height: 100, class: 'path' }), line(5, 15), line(10, 0));
            const ms = moves();
            const sources = new Set(ms.map((m) => m.from));
            const targets = new Map<number, number[]>();
            for (const m of ms) {
              if (m.from !== from) continue;
              const to = dest(m.from, m.steps);
              targets.set(to, [...(targets.get(to) ?? []), m.steps]);
            }
            for (let k = 0; k < STATIONS; k++) {
              const [x, y] = stationXY(k);
              const big = SHORTCUTS.includes(k) || k === 0;
              const g = svg('g', { class: 'yutnori-station', 'data-k': k });
              g.append(circle(x, y, big ? LAYOUT.corner : LAYOUT.station, `spot ${k === 0 ? 'start' : big ? 'corner' : ''}`));
              const own = s.pieces[0]!.filter((p) => p === k).length;
              const foe = s.pieces[1]!.filter((p) => p === k).length;
              if (own) g.append(piece(x, y, 0, own, k === from ? 'picked' : sources.has(k) ? 'movable' : ''));
              if (foe) g.append(piece(x, y, 1, foe, lastAi.includes(k) ? 'last' : ''));
              const vs = targets.get(k);
              if (vs) {
                g.append(circle(x, y, LAYOUT.corner + 1.4, 'target'));
                g.append(text(x, y - LAYOUT.corner - 3, vs.map((v) => t(THROW_KEYS[v]!)).join(' · '), 'target-label'));
              }
              g.append(circle(x, y, 7.5, 'hit'));
              g.addEventListener('click', () => tap(k));
              all.push(g);
            }
            // The goal: past the start corner.
            const [gx, gy] = LAYOUT.goal;
            const goal = svg('g', { class: 'yutnori-goal' });
            goal.append(svg('path', { d: `M ${gx - 5} ${gy - 5} L ${gx + 2} ${gy + 2} M ${gx + 2} ${gy - 3} L ${gx + 2} ${gy + 2} L ${gx - 3} ${gy + 2}`, class: 'arrow' }));
            if (targets.has(DONE)) goal.append(circle(gx, gy, 6, 'target'));
            goal.append(circle(gx, gy, 8, 'hit'));
            goal.addEventListener('click', () => tap(DONE));
            all.push(goal, tray(1, false, false), tray(0, from === HOME, sources.has(HOME)));
            board.replaceChildren(...all);
          }

          function drawSticks(): void {
            sticks.replaceChildren(...s.sticks.map((f, i) => {
              const g = svg('g', { class: `yutnori-stick ${f ? 'flat' : 'round'}` });
              const y = 1 + i * 8.2;
              g.append(svg('rect', { x: 2, y, width: 56, height: 6.4, rx: 3.2 }));
              if (f && i === 0) g.append(svg('path', { d: `M 27 ${y + 0.8} l 4.8 4.8 M 31.8 ${y + 0.8} l -4.8 4.8`, class: 'mark' }));
              return g;
            }));
          }

          function draw(): void {
            info.textContent = t('yutnoriLeft', { you: left(s.pieces[0]!), rival: left(s.pieces[1]!) });
            drawBoard();
            drawSticks();
            chips.replaceChildren(...s.throws.map((v) => h(`span.yutnori-chip${v < 0 ? '.back' : ''}${s.turn ? '.rival' : ''}`, {}, t(THROW_KEYS[v]!))));
            note.replaceChildren(mine() && s.phase === 'throw'
              ? h('button.mg-btn', { type: 'button', onclick: () => tapThrow() }, t('yutnoriThrow'))
              : message || (mine() ? t('yutnoriPick') : ''));
            api.status(s.over ? '' : mine() ? t('yourTurn') : t('opponentTurn'));
          }

          function tap(k: number): void {
            if (api.paused || !mine() || s.phase !== 'move') return;
            const hits = moves().filter((m) => m.from === from && dest(m.from, m.steps) === k);
            if (hits.length) {
              // Into the goal with several throws: the smallest is enough.
              play(hits.reduce((a, b) => (b.steps < a.steps ? b : a)));
              return;
            }
            if (moves().some((m) => m.from === k)) from = k === from && new Set(moves().map((m) => m.from)).size > 1 ? null : k;
            draw();
          }

          function tapThrow(): void {
            if (!api.paused && mine() && s.phase === 'throw') play({ by: 'player', op: 'throw' });
          }

          function play(a: YutnoriAction): void {
            if (s.over) return;
            const side = s.turn;
            s = rules.apply(s, a);
            message = '';
            if ('op' in a) {
              const v = a.op === 'throw' ? s.sticks.reduce((x, y) => x + y, 0) : -2;
              if (s.lost) message = t('yutnoriLost');
              else if (side === 0 && a.op === 'throw' && v === 4) message = t('yutnoriAgainYut');
              else if (side === 0 && a.op === 'throw' && v === 0) message = t('yutnoriAgainMo');
              else if (side === 0 && s.captured) message = t('yutnoriCaught');
              if (a.by === 'ai' && a.op === 'move') {
                const to = dest(a.from, a.steps);
                if (to !== DONE) lastAi = [...lastAi, to];
              }
            }
            if (side === 1 && s.turn === 0) from = null;
            if (side === 0 && s.turn === 1) lastAi = [];
            refresh();
            draw();
            driver.after();
          }

          refresh();
          draw();
          driver.after();
          return {
            stop: () => driver.stop(),
            timeout: () => {
              if (s.over) return;
              driver.stop();
              s = rules.apply(s, { by: 'timeout' });
              refresh();
              draw();
              api.finish(rules.result(s)!, { note: t('yutnoriByRace') });
            },
          };
        },
      }, onFinish),
  };
}
