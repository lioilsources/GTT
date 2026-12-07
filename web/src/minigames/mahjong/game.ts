import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { turnDriver } from '../turns';
import { kindOf, MahjongRules, mahjongConfig, numberOf, suitOf, type MahjongAction, type MahjongState, type Meld } from './rules';

const color = (name: string): string => `var(--color-mahjong-${name})`;
/** Character-suit numerals and honour glyphs: the tiles' faces like shogi kanji, not UI text. */
const NUMERALS = ['一', '二', '三', '四', '五', '六', '七', '八', '九'];
const WINDS = ['東', '南', '西', '北'];

/** Dot positions (0–1 box) for 1–9 dots. */
const DOTS: number[][][] = [
  [[0.5, 0.5]],
  [[0.5, 0.27], [0.5, 0.73]],
  [[0.25, 0.22], [0.5, 0.5], [0.75, 0.78]],
  [[0.28, 0.27], [0.72, 0.27], [0.28, 0.73], [0.72, 0.73]],
  [[0.28, 0.24], [0.72, 0.24], [0.5, 0.5], [0.28, 0.76], [0.72, 0.76]],
  [[0.3, 0.2], [0.7, 0.2], [0.3, 0.5], [0.7, 0.5], [0.3, 0.8], [0.7, 0.8]],
  [[0.22, 0.16], [0.5, 0.24], [0.78, 0.32], [0.3, 0.58], [0.7, 0.58], [0.3, 0.84], [0.7, 0.84]],
  [[0.3, 0.14], [0.7, 0.14], [0.3, 0.38], [0.7, 0.38], [0.3, 0.62], [0.7, 0.62], [0.3, 0.86], [0.7, 0.86]],
  [[0.2, 0.2], [0.5, 0.2], [0.8, 0.2], [0.2, 0.5], [0.5, 0.5], [0.8, 0.5], [0.2, 0.8], [0.5, 0.8], [0.8, 0.8]],
];

function glyph(text: string, fill: string, size: number, y = 50): SVGElement {
  const t = svg('text', { x: 30, y, 'text-anchor': 'middle', 'dominant-baseline': 'central', 'font-size': size, 'font-weight': 700, fill });
  t.textContent = text;
  return t;
}

/** The face of a tile kind drawn procedurally in a 60 × 84 box. */
function face(k: number): SVGElement {
  const s = svg('svg', { viewBox: '0 0 60 84', class: 'mahjong-face' });
  const suit = suitOf(k);
  if (suit === 0) {
    const n = numberOf(k);
    const r = n <= 2 ? 11 : n <= 6 ? 8 : 6;
    for (const [x, y] of DOTS[n - 1]!) {
      s.append(svg('circle', { cx: 6 + x! * 48, cy: 6 + y! * 72, r, fill: 'none', stroke: color('dots'), 'stroke-width': 3 }));
      s.append(svg('circle', { cx: 6 + x! * 48, cy: 6 + y! * 72, r: r * 0.35, fill: color(n === 1 || n === 5 ? 'red' : 'dots') }));
    }
  } else if (suit === 1) {
    const n = numberOf(k);
    const rows = n <= 3 ? 1 : n <= 6 ? 2 : 3;
    const per = Math.ceil(n / rows);
    let i = 0;
    for (let row = 0; row < rows; row++) {
      const here = Math.min(per, n - i);
      for (let c = 0; c < here; c++, i++) {
        const x = 30 + (c - (here - 1) / 2) * 13;
        const h0 = 72 / rows;
        const y = 6 + row * h0 + 3;
        s.append(svg('rect', { x: x - 3.5, y, width: 7, height: h0 - 6, rx: 3, fill: color(i === 0 && n === 1 ? 'red' : 'bamboo') }));
        s.append(svg('line', { x1: x - 3.5, x2: x + 3.5, y1: y + (h0 - 6) / 2, y2: y + (h0 - 6) / 2, stroke: color('tile'), 'stroke-width': 1.2 }));
      }
    }
  } else if (suit === 2) {
    s.append(glyph(NUMERALS[numberOf(k) - 1]!, color('ink'), 26, 26), glyph('萬', color('chars'), 30, 60));
  } else if (k < 31) {
    s.append(glyph(WINDS[k - 27]!, color('ink'), 40));
  } else if (k === 31) {
    s.append(glyph('中', color('red'), 42));
  } else if (k === 32) {
    s.append(glyph('發', color('green'), 40));
  } else {
    s.append(svg('rect', { x: 10, y: 12, width: 40, height: 60, rx: 3, fill: 'none', stroke: color('dots'), 'stroke-width': 4 }));
  }
  return s;
}

/** One tile: an ivory plate with its face; `small` for melds and discards. */
export function tileEl(t: number, small = false): HTMLElement {
  const el = h(`div.mahjong-tile${small ? '.small' : ''}`, {}, face(kindOf(t)));
  el.dataset['tile'] = String(t);
  return el;
}

const meldEl = (m: Meld, small: boolean): HTMLElement =>
  h(`div.mahjong-meld${m.type === 'ckong' ? '.concealed' : ''}`, {}, ...m.tiles.map((t) => tileEl(t, small)));

/**
 * Mahjong, specs/minigames/mahjong.md: the three NPCs around the table with their melds and
 * discards, the last discard and the wall in the middle, your melds and one-row hand below.
 * Tap a tile to select it, tap again (or swipe it up, or Discard) to discard; claim buttons
 * appear when a discard can be called.
 */
export function mahjong(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.mahjong;
  return {
    meta: minigameCatalog.mahjong,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'mahjong',
        rules: ['mahjongRules1', 'mahjongRules2', 'mahjongRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new MahjongRules();
          const ai = aiPrng(ctx.seed);
          let s: MahjongState = rules.init(mahjongConfig(tm), ctx.seed);
          let sel = -1;
          /** The tile the player just got from the wall, shown apart at the right. */
          let drawn = -1;

          const top = h('div.mahjong-row');
          const mid = h('div.mahjong-row.mahjong-mid');
          const own = h('div.mahjong-own');
          const note = h('div.oko-info');
          const hand = h('div.mahjong-hand');
          const buttons = h('div.oko-buttons.mahjong-buttons');
          api.body.append(h('div.mahjong', {}, top, mid, own, note, hand, buttons));

          const driver = turnDriver({
            api, thinkS: tm.aiThinkS,
            aiTurn: () => !s.over && rules.actor(s) !== 0,
            aiMove: () => play(rules.aiAction(s, ctx.difficulty, ai)),
            result: () => rules.result(s),
          });

          const mine = (): boolean => !s.over && rules.actor(s) === 0;
          const windTile = (seat: number): HTMLElement => tileEl((27 + rules.wind(s, seat)) * 4, true);
          const pond = (seat: number): HTMLElement => {
            const d = s.discards[seat]!;
            return h('div.mahjong-pond', {}, ...d.slice(-6).map((x) => {
              const el = tileEl(x, true);
              if (x === s.last) el.classList.add('last');
              return el;
            }));
          };

          function seat(i: number): HTMLElement {
            const el = h('div.mahjong-seat', {},
              h('div.mahjong-name', {}, windTile(i), h('span', {}, t('mahjongOpp', { n: i }))),
              h('div.mahjong-count', {}, t('mahjongTiles', { n: s.hands[i]!.length })),
              h('div.mahjong-melds', {}, ...s.melds[i]!.map((m) => meldEl(m, true))),
              pond(i));
            if (!s.over && rules.actor(s) === i) el.classList.add('turn');
            return el;
          }

          function draw(): void {
            top.replaceChildren(seat(2));
            const center = h('div.mahjong-center', {},
              s.last >= 0 ? tileEl(s.last) : h('div.mahjong-tile.back'),
              h('div.mahjong-count', {}, t('mahjongWall', { n: s.wall.length })));
            mid.replaceChildren(seat(3), center, seat(1));
            own.replaceChildren(
              h('div.mahjong-name', {}, windTile(0)),
              h('div.mahjong-melds', {}, ...s.melds[0]!.map((m) => meldEl(m, true))),
              pond(0));
            own.classList.toggle('turn', mine());

            const tiles = s.hands[0]!;
            if (!tiles.includes(drawn)) drawn = -1;
            if (!tiles.includes(sel)) sel = -1;
            const order = drawn >= 0 ? [...tiles.filter((x) => x !== drawn), drawn] : tiles;
            hand.replaceChildren(...order.map((tile) => {
              const el = tileEl(tile);
              if (tile === drawn) el.classList.add('drawn');
              if (tile === sel) el.classList.add('sel');
              el.addEventListener('pointerdown', (e) => grab(e, el, tile));
              return el;
            }));

            const legal = mine() ? rules.legalActions(s) : [];
            const opOf = (a: MahjongAction): string => (a as { op: string }).op;
            const btn = (label: string | HTMLElement[], a: MahjongAction, ghost = false): HTMLElement =>
              h(`button.mg-btn${ghost ? '.ghost' : ''}`, { type: 'button', onclick: () => tap(a) }, ...(typeof label === 'string' ? [label] : label));
            const out: HTMLElement[] = [];
            for (const a of legal) {
              const op = opOf(a);
              if (op === 'win') out.push(btn(t('mahjongWin'), a));
              else if (op === 'kong') out.push(btn(t('mahjongKong'), a));
              else if (op === 'pung') out.push(btn(t('mahjongPung'), a));
              else if (op === 'chow') {
                const low = (a as { low: number }).low;
                const run = [low, low + 1, low + 2].map((k) => tileEl(k * 4, true));
                out.push(btn([h('span', {}, t('mahjongChow')), ...run], a));
              } else if (op === 'pass') out.push(btn(t('mahjongPass'), a, true));
            }
            if (mine() && s.phase === 'discard') {
              out.push(h('button.mg-btn', { type: 'button', disabled: sel < 0, onclick: () => discard(sel) }, t('mahjongDiscardBtn')));
            }
            buttons.replaceChildren(...out);
            note.textContent = s.over ? overNote() : !mine() ? t('mahjongWaitNpc') : s.phase === 'claim' ? t('mahjongClaim') : t('mahjongYourTurn');
            api.status(s.over ? '' : mine() ? t('yourTurn') : t('opponentTurn'));
          }

          function overNote(): string {
            if (s.how === 'wall') return t('mahjongWallOut');
            if (s.how !== 'self' && s.how !== 'discard') return '';
            return `${s.how === 'self' ? t('mahjongSelf') : t('mahjongRon')} · ${t('mahjongFan', { n: s.fan })}`;
          }

          function tapTile(tile: number): void {
            if (api.paused) return;
            if (sel === tile && mine() && s.phase === 'discard') return discard(tile);
            sel = sel === tile ? -1 : tile;
            draw();
          }

          /** Pointer on a hand tile: a short press is a tap, a swipe up discards it. */
          function grab(e: PointerEvent, el: HTMLElement, tile: number): void {
            if (api.paused) return;
            e.preventDefault();
            const y0 = e.clientY;
            el.setPointerCapture(e.pointerId);
            const move = (m: PointerEvent): void => {
              el.style.transform = `translateY(${Math.min(0, m.clientY - y0)}px)`;
            };
            const up = (u: PointerEvent): void => {
              el.removeEventListener('pointermove', move);
              el.removeEventListener('pointerup', up);
              el.removeEventListener('pointercancel', up);
              el.style.transform = '';
              if (y0 - u.clientY > 40) discard(tile);
              else tapTile(tile);
            };
            el.addEventListener('pointermove', move);
            el.addEventListener('pointerup', up);
            el.addEventListener('pointercancel', up);
          }

          function discard(tile: number): void {
            if (api.paused || !mine() || s.phase !== 'discard' || tile < 0) return;
            sel = -1;
            play({ by: 'player', op: 'discard', tile });
          }

          function tap(a: MahjongAction): void {
            if (api.paused || !mine()) return;
            play(a);
          }

          function play(a: MahjongAction): void {
            if (s.over) return;
            const before = s.hands[0]!;
            s = rules.apply(s, a);
            if (!s.over && s.phase === 'discard' && s.turn === 0 && s.fresh) {
              const got = s.hands[0]!.filter((x) => !before.includes(x));
              drawn = got.length ? got[got.length - 1]! : -1;
            } else if (s.turn !== 0 || s.phase !== 'discard') drawn = -1;
            draw();
            driver.after();
          }

          draw();
          driver.after();
          return {
            stop: () => driver.stop(),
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
