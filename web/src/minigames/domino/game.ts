import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { dealSheet, sheetTimer } from '../dealSheet';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { turnDriver } from '../turns';
import { bounds, layoutLine } from './layout';
import { DominoRules, dominoConfig, TILES, type DominoAction, type DominoState } from './rules';

const color = (name: string): string => `var(--color-domino-${name})`;
/** Widest row of the line in half tiles: a tall table takes shorter rows and larger tiles. */
const rowOf = (w: number, hh: number): number => (hh > w * 1.2 ? 13 : 18);
/** Pips 0–9 on a 3 × 3 grid, read row by row. */
const PIPS = ['', '4', '08', '048', '0268', '02468', '023568', '0234568', '01235678', '012345678'];

/** One tile in its own box of 1 × 2 units (100 each); `a` on top, or at the left when lying. */
function tileSvg(a: number, b: number, vertical: boolean): SVGGElement {
  const g = svg('g');
  const [w, hh] = vertical ? [100, 200] : [200, 100];
  g.append(svg('rect', { x: 3, y: 3, width: w - 6, height: hh - 6, rx: 14, fill: color('tile'), stroke: color('tile-edge'), 'stroke-width': 5 }));
  g.append(vertical
    ? svg('line', { x1: 16, x2: 84, y1: 100, y2: 100, stroke: color('divider'), 'stroke-width': 4 })
    : svg('line', { x1: 100, x2: 100, y1: 16, y2: 84, stroke: color('divider'), 'stroke-width': 4 }));
  [a, b].forEach((n, k) => {
    for (const p of PIPS[n]!) {
      const i = Number(p);
      const u = 24 + (i % 3) * 26;
      const v = 24 + Math.floor(i / 3) * 26;
      // A lying tile is the upright one turned by 90°, so the pips turn with it.
      const [cx, cy] = vertical ? [u, v + k * 100] : [v + k * 100, 100 - u];
      g.append(svg('circle', { cx, cy, r: 10, fill: color('pip') }));
    }
  });
  return g;
}

/** A standing tile of the double-nine set. */
export function tileEl(t: number): SVGSVGElement {
  const s = svg('svg', { viewBox: '0 0 100 200', class: 'domino-tile' });
  s.append(tileSvg(TILES[t]![0], TILES[t]![1], true));
  s.dataset['tile'] = String(t);
  return s;
}

/**
 * Cuban dominoes, specs/minigames/domino.md: the three NPCs above, the line on the table, your ten
 * tiles in one row below. Tap a tile to play it; when it fits both ends two buttons ask which one.
 */
export function domino(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.domino;
  return {
    meta: minigameCatalog.domino,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'domino',
        rules: ['dominoRules1', 'dominoRules2', 'dominoRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new DominoRules();
          const ai = aiPrng(ctx.seed);
          let s: DominoState = rules.init(dominoConfig(tm), ctx.seed);
          let sel = -1;
          /** Index in the line of the newest tile, −1 none. */
          let newest = -1;

          const score = h('div.domino-score');
          const seats = h('div.domino-seats');
          const table = h('div.domino-table');
          const note = h('div.oko-info');
          const buttons = h('div.oko-buttons.deal-buttons');
          const hand = h('div.domino-hand');
          api.body.append(h('div.domino', {}, score, seats, table, note, buttons, hand));

          const pop = sheetTimer(() => draw());
          const driver = turnDriver({
            api, thinkS: tm.aiThinkS,
            aiTurn: () => !s.over && rules.actor(s) !== 0,
            aiMove: () => play(rules.aiAction(s, ctx.difficulty, ai)),
            result: () => rules.result(s),
          });

          const names = [t('mgSeatYou'), t('mgSeatLeft'), t('dominoPartner'), t('mgSeatRight')];
          const teams = [t('dominoUs'), t('dominoThem')];
          const mine = (): boolean => !s.over && s.phase === 'play' && s.turn === 0;

          function seat(i: number): HTMLElement {
            const el = h(`div.domino-seat.${i % 2 === 0 ? 'us' : 'them'}`, {},
              h('div.domino-name', {}, names[i]!),
              h('div.domino-backs', {}, ...s.hands[i]!.map(() => h('span'))),
              h('div.domino-said', {}, s.passed[i] ? t('dominoPass') : ''));
            if (!s.over && s.phase === 'play' && s.turn === i) el.classList.add('turn');
            return el;
          }

          function drawLine(): SVGSVGElement | null {
            const row = rowOf(table.clientWidth, table.clientHeight);
            const p = layoutLine(s.line, s.first, row);
            if (!p.length) return null;
            const [x0, y0, x1, y1] = bounds(p);
            const w = Math.max(row, x1 - x0);
            const hh = Math.max(6, y1 - y0);
            const cx = (x0 + x1) / 2;
            const cy = (y0 + y1) / 2;
            const el = svg('svg', { viewBox: `${(cx - w / 2) * 100} ${(cy - hh / 2) * 100} ${w * 100} ${hh * 100}`, class: 'domino-line' });
            p.forEach((q, i) => {
              const g = tileSvg(q.a, q.b, q.vertical);
              g.setAttribute('transform', `translate(${q.x * 100} ${q.y * 100})`);
              if (i === newest) g.classList.add('newest');
              el.append(g);
            });
            return el;
          }

          function sheet(): HTMLElement {
            const l = s.last;
            const done = Math.max(...s.scores) >= tm.target || s.deal >= tm.maxDeals;
            return dealSheet({
              title: l.how === 'out' ? t('dominoOut', { name: names[l.seat]! }) : t('dominoBlocked'),
              lines: [l.team < 0 ? t('dominoTie') : t('dominoGain', { team: teams[l.team]!, n: l.points })],
              rows: [0, 2, 1, 3].map((i) => h(`div.domino-left.${i % 2 === 0 ? 'us' : 'them'}`, {},
                h('span.domino-name', {}, names[i]!),
                h('span.domino-rest', {}, ...s.hands[i]!.map((x) => tileEl(x))),
                h('b', {}, String(l.pips[i])))),
              button: done ? t('mgShowResult') : t('mgNextDeal'),
              tap: () => tap({ by: 'player', op: 'next' }),
            });
          }

          function draw(): void {
            score.replaceChildren(
              h('span.us', {}, `${teams[0]} `, h('b', {}, String(s.scores[0]))),
              h('span.mid', {}, t('mgDealTo', { n: s.deal, total: tm.target })),
              h('span.them', {}, `${teams[1]} `, h('b', {}, String(s.scores[1]))));
            seats.replaceChildren(seat(1), seat(2), seat(3));
            const legal = mine() ? rules.legalActions(s) : [];
            const sides = (x: number): Array<'l' | 'r'> =>
              legal.flatMap((l) => ('op' in l && l.op === 'play' && l.tile === x ? [l.side] : []));
            const canPass = legal.some((l) => 'op' in l && l.op === 'pass');
            if (!s.hands[0]!.includes(sel) || !mine()) sel = -1;
            const line = drawLine();
            table.replaceChildren(...(line ? [line] : []), ...(pop.ready(s.phase === 'score' && !s.over) ? [sheet()] : []));
            const ends = rules.ends(s);
            buttons.replaceChildren(
              ...(sel >= 0 ? [
                h('button.mg-btn', { type: 'button', onclick: () => tap({ by: 'player', op: 'play', tile: sel, side: 'l' }) }, t('dominoEndLeft', { n: ends[0]! })),
                h('button.mg-btn', { type: 'button', onclick: () => tap({ by: 'player', op: 'play', tile: sel, side: 'r' }) }, t('dominoEndRight', { n: ends[1]! })),
              ] : canPass ? [h('button.mg-btn', { type: 'button', onclick: () => tap({ by: 'player', op: 'pass' }) }, t('dominoPass'))] : []));
            hand.replaceChildren(...s.hands[0]!.map((x) => {
              const can = sides(x);
              const el = h('button.domino-own', { type: 'button' }, tileEl(x));
              if (x === sel) el.classList.add('sel');
              if (can.length) el.addEventListener('click', () => pick(x, can));
              else if (mine()) el.classList.add('dim');
              return el;
            }));
            note.textContent = !mine() ? '' : canPass ? t('dominoNoMove') : sel >= 0 ? t('dominoPick') : s.line.length ? t('dominoPlay') : t('dominoLead');
            api.status(s.over || s.phase === 'score' ? '' : mine() ? t('yourTurn') : names[s.turn]!);
          }

          function pick(x: number, can: Array<'l' | 'r'>): void {
            if (api.paused || !mine()) return;
            if (can.length === 1) return tap({ by: 'player', op: 'play', tile: x, side: can[0]! });
            sel = sel === x ? -1 : x;
            draw();
          }

          function tap(a: DominoAction): void {
            if (api.paused || s.over || rules.actor(s) !== 0) return;
            play(a);
          }

          function play(a: DominoAction): void {
            if (s.over) return;
            if ('op' in a && a.op === 'play') newest = a.side === 'l' ? 0 : s.line.length;
            else if ('op' in a && a.op === 'next') newest = -1;
            s = rules.apply(s, a);
            draw();
            driver.after();
          }

          draw();
          driver.after();
          return {
            stop: () => {
              driver.stop();
              pop.stop();
            },
            timeout: () => {
              if (s.over) return;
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
