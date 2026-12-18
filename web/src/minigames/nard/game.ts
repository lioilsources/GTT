import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { PIPS } from '../dice';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { turnDriver } from '../turns';
import { BAR, MEN, NardRules, nardConfig, pips, type NardAction, type NardState } from './rules';

/**
 * Board geometry in own units, shared with the Flutter client: `u` runs along the board from the home
 * end, `v` across it from the player's edge. Wide: home right, player below; tall: home below, player right.
 */
export const BOARD = { long: 151, across: 104, tray: 13, frame: 3, point: 10, bar: 12, length: 43, man: 4.6 };

/** Middle of point `k` (player's count) along the board. */
export function pointU(k: number): number {
  const i = k < 12 ? k : 23 - k;
  return BOARD.tray + BOARD.frame + (i + 0.5) * BOARD.point + (i > 5 ? BOARD.bar : 0);
}
const BAR_U = BOARD.tray + BOARD.frame + 6 * BOARD.point + BOARD.bar / 2;

type Move = Extract<NardAction, { op: 'move' }>;

/** Takhte nard, specs/minigames/nard.md: tap a man (movable ones are ringed), then one of its marked targets. */
export function nard(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.nard;
  return {
    meta: minigameCatalog.nard,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'nard',
        rules: ['nardRules1', 'nardRules2', 'nardRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new NardRules();
          const ai = aiPrng(ctx.seed);
          let s: NardState = rules.init(nardConfig(tm), ctx.seed);
          let legal: NardAction[] = [];
          let from = -1;
          /** Points (player's count) the rival's men reached in its last turn. */
          let lastAi: number[] = [];
          let message = t('nardOpening', { you: s.opening[0]!, rival: s.opening[1]! });

          const info = h('div.board-info');
          const board = svg('svg', { class: 'nard-board', preserveAspectRatio: 'xMidYMid meet' });
          const wrap = h('div.nard-wrap');
          wrap.append(board);
          const dice = svg('svg', { class: 'nard-dice', viewBox: '0 0 92 20' });
          const note = h('div.nard-note');
          const controls = h('div.nard-controls');
          controls.append(dice, note);
          api.body.append(h('div.nard', {}, info, wrap, controls));

          const driver = turnDriver({
            api, thinkS: tm.aiThinkS,
            aiTurn: () => !s.over && s.turn === 1,
            aiMove: () => play(rules.aiAction(s, ctx.difficulty, ai)),
            result: () => rules.result(s),
            note: () => {
              const r = rules.result(s);
              return r?.mars ? t('nardMars') : r?.byPips ? t('nardByPips') : '';
            },
          });
          const mine = (): boolean => !s.over && s.turn === 0;
          const moves = (): Move[] => legal.filter((a): a is Move => 'op' in a && a.op === 'move');

          function refresh(): void {
            legal = mine() ? rules.legalActions(s) : [];
            const froms = new Set(moves().map((m) => m.from));
            from = froms.size === 1 ? [...froms][0]! : -1;
          }

          function drawBoard(): void {
            const own = s.men[0]!;
            const rival = own.map((_, k) => (k === BAR ? s.men[1]![BAR]! : s.men[1]![23 - k]!));
            const movable = new Set(moves().map((m) => m.from));
            const targets = new Set(moves().filter((m) => m.from === from).map((m) => Math.max(-1, m.from - m.die)));
            drawNardBoard(board, wrap, { own, rival, off: s.off, from, movable, targets, last: lastAi, bar: true }, tap);
          }

          function drawDice(): void {
            drawNardDice(dice, s.dice, s.left, s.turn === 1);
          }

          function draw(): void {
            info.textContent = t('nardPips', { you: pips(s.men[0]!), rival: pips(s.men[1]!) });
            drawBoard();
            drawDice();
            const stuck = mine() && !moves().length;
            note.replaceChildren(stuck
              ? h('button.mg-btn', { type: 'button', onclick: () => tapPass() }, t('nardNoMove'))
              : mine() && s.men[0]![BAR]! > 0 ? t('nardFromBar') : message);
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

          function play(a: NardAction): void {
            if (s.over) return;
            const before = s;
            s = rules.apply(s, a);
            message = '';
            if ('op' in a && a.op === 'pass' && a.by === 'ai') message = t('nardRivalNoMove');
            else if (a.by === 'player' && s.turn === 1 && before.left.length > 1 && s.off[0]! < MEN && 'op' in a && a.op === 'move') message = t('nardRestLost');
            if (a.by === 'ai') {
              if ('op' in a && a.op === 'move') lastAi = [...lastAi, 23 - (a.from - a.die)];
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
              api.finish(rules.result(s)!, { note: t('nardByPips') });
            },
          };
        },
      }, onFinish),
  };
}

/** What the board shows, every count in the player's numbering of points (24 = the bar). */
export interface NardView {
  own: readonly number[];
  rival: readonly number[];
  off: readonly number[];
  /** The picked point, −1 none. */
  from: number;
  movable: ReadonlySet<number>;
  /** Targets of the picked man, −1 = bearing off. */
  targets: ReadonlySet<number>;
  /** Points the rival's men reached in its last turn. */
  last: readonly number[];
  /** Whether the bar holds men (nard) or is only the middle of the board (tawla). */
  bar: boolean;
}

/** Draws the board of a backgammon game (nard, tawla) into `board`; taps go to `tap(point)`. */
export function drawNardBoard(board: SVGSVGElement, wrap: HTMLElement, view: NardView, tap: (k: number) => void): void {
  const wide = wrap.clientWidth > wrap.clientHeight;
  /** Board units → viewBox. */
  const at = (u: number, v: number): [number, number] =>
    wide ? [BOARD.long - u, BOARD.across - v] : [BOARD.across - v, BOARD.long - u];
  const box = (u: number, v: number, du: number, dv: number, cls: string, r = 0): SVGRectElement => {
    const [x1, y1] = at(u, v), [x2, y2] = at(u + du, v + dv);
    return svg('rect', { x: Math.min(x1, x2), y: Math.min(y1, y2), width: Math.abs(x1 - x2), height: Math.abs(y1 - y2), rx: r, class: cls });
  };
  const text = (u: number, v: number, value: string, cls: string): SVGTextElement => {
    const [x, y] = at(u, v);
    const el = svg('text', { x, y: y + 1.9, class: cls });
    el.textContent = value;
    return el;
  };

  function man(u: number, v: number, side: number, cls: string): SVGElement {
    const [cx, cy] = at(u, v);
    const g = svg('g', { class: `nard-man ${side ? 'rival' : 'own'} ${cls}` });
    g.append(svg('circle', { cx, cy, r: BOARD.man }), svg('circle', { cx, cy, r: BOARD.man * 0.6, class: 'groove' }));
    return g;
  }

  /** A column of men from the edge of their point towards the middle. */
  function stack(g: SVGGElement, u: number, start: number, dir: number, n: number, side: number, room: number, cls: string): void {
    const step = n > 1 ? Math.min(BOARD.man * 2, (room - BOARD.man * 2) / (n - 1)) : 0;
    for (let i = 0; i < n; i++) g.append(man(u, start + dir * (BOARD.man + i * step), side, i === n - 1 ? cls : ''));
    if (n > 5) g.append(text(u, start + dir * (BOARD.man + (n - 1) * step), String(n), `nard-count ${side ? 'rival' : 'own'}`));
  }

  board.setAttribute('viewBox', wide ? `0 0 ${BOARD.long} ${BOARD.across}` : `0 0 ${BOARD.across} ${BOARD.long}`);
  const { tray, frame, point, bar, across, long, length } = BOARD;
  const { from, movable, targets } = view;
  const inner = tray + frame;
  const all: SVGElement[] = [
    box(0, 0, long, across, 'frame', 3),
    box(inner, frame, 6 * point, across - 2 * frame, 'field'),
    box(inner + 6 * point + bar, frame, 6 * point, across - 2 * frame, 'field'),
    box(2, frame, tray - 3, across / 2 - frame - 1, 'tray', 1.5),
    box(2, across / 2 + 1, tray - 3, across / 2 - frame - 1, 'tray', 1.5),
    // The player's home quarter: an inlaid edge.
    box(inner, frame - 1.6, 6 * point, 1.6, 'home'),
  ];
  for (let k = 0; k < 24; k++) {
    const u = pointU(k);
    const low = k < 12;
    const start = low ? frame : across - frame;
    const dir = low ? 1 : -1;
    const g = svg('g', { class: 'nard-point', 'data-k': k });
    const corners = [at(u - point / 2 + 0.4, start), at(u + point / 2 - 0.4, start), at(u, start + dir * length)];
    g.append(svg('polygon', { points: corners.map((c) => c.join(',')).join(' '), class: k % 2 ? 'wedge dark' : 'wedge light' }));
    const own = view.own[k]!, foe = view.rival[k]!;
    if (own) stack(g, u, start, dir, own, 0, length + 4, k === from ? 'picked' : movable.has(k) ? 'movable' : '');
    if (foe) stack(g, u, start, dir, foe, 1, length + 4, view.last.includes(k) ? 'last' : '');
    if (targets.has(k)) {
      const [cx, cy] = at(u, start + dir * (length + 4));
      g.append(svg('circle', { cx, cy, r: 2.6, class: 'target' }));
    }
    g.append(box(u - point / 2, low ? frame : across / 2, point, across / 2 - frame, 'hit'));
    g.addEventListener('click', () => tap(k));
    all.push(g);
  }
  if (view.bar) {
    const barG = svg('g', { class: 'nard-point', 'data-k': BAR });
    stack(barG, BAR_U, across / 2 - 3, -1, view.own[BAR]!, 0, 40, from === BAR ? 'picked' : movable.has(BAR) ? 'movable' : '');
    stack(barG, BAR_U, across / 2 + 3, 1, view.rival[BAR]!, 1, 40, '');
    barG.append(box(BAR_U - bar / 2, 0, bar, across / 2, 'hit'));
    barG.addEventListener('click', () => tap(BAR));
    all.push(barG);
  }
  const off = svg('g', { class: 'nard-point', 'data-k': -1 });
  for (const side of [0, 1]) {
    // Men already borne off lie edgewise in the tray.
    for (let i = 0; i < view.off[side]!; i++) {
      off.append(box(3, side ? across - frame - 1 - (i + 1) * 2.9 : frame + 1 + i * 2.9, tray - 5, 2.4, `slab ${side ? 'rival' : 'own'}`, 0.8));
    }
  }
  if (targets.has(-1)) off.append(box(2, frame, tray - 3, across / 2 - frame - 1, 'target-tray', 1.5));
  off.append(box(0, 0, tray + frame / 2, across / 2, 'hit'));
  off.addEventListener('click', () => tap(-1));
  board.replaceChildren(...all, off);
}

/** The throw of this turn; played dice fade (every value keeps as many bright faces as are still in `left`). */
export function drawNardDice(dice: SVGSVGElement, roll: readonly number[], left0: readonly number[], rival: boolean): void {
  const [a, b] = roll as [number, number];
  const faces = a === b ? [a, a, a, a] : [a, b];
  const left = [...left0];
  dice.replaceChildren(...faces.map((v, i) => {
    const at0 = left.indexOf(v);
    if (at0 >= 0) left.splice(at0, 1);
    const x = 46 - faces.length * 11.5 + i * 23 + 2;
    const g = svg('g', { class: `nard-die ${at0 < 0 ? 'used' : ''} ${rival ? 'rival' : 'own'}` });
    g.append(svg('rect', { x, y: 0.75, width: 18.5, height: 18.5, rx: 4 }));
    for (const [px, py] of PIPS[v]!) g.append(svg('circle', { cx: x + px * 18.5, cy: 0.75 + py * 18.5, r: 1.9 }));
    return g;
  }));
}
