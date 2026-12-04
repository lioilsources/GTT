import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { h } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { turnDriver } from '../turns';
import { moveTile, sortSlots, syncSlots, type Slots } from './rack';
import { colorOf, FAKE, isWild, kindOf, numberOf, OkeyRules, okeyConfig, type OkeyAction, type OkeyState } from './rules';

/** One tile face: an ivory plate with the number in its colour; the false joker as ✦ in the okey colour. */
export function tileEl(t: number, okey: number): HTMLElement {
  const k = kindOf(t);
  const face = k === FAKE ? okey : k;
  const el = h(`div.okey-tile.c${colorOf(face)}`, {}, k === FAKE ? '✦' : String(numberOf(k)));
  if (isWild(t, okey)) el.classList.add('wild');
  el.dataset['tile'] = String(t);
  return el;
}

/**
 * Okey, specs/minigames/okey.md: the three NPCs around the table with their discards, the pile,
 * the indicator and the okey in the middle, your discard below, and your two-row rack at the bottom.
 * Tap or drag tiles to arrange them, drag one onto your discard (or tap Discard) to play it.
 */
export function okey(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.okey;
  return {
    meta: minigameCatalog.okey,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'okey',
        rules: ['okeyRules1', 'okeyRules2', 'okeyRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new OkeyRules();
          const ai = aiPrng(ctx.seed);
          const cols = tm.rackCols;
          let s: OkeyState = rules.init(okeyConfig(tm, ctx.difficulty), ctx.seed);
          let slots: Slots = syncSlots([], s.racks[0]!, cols);
          let sel = -1;

          const top = h('div.okey-row');
          const mid = h('div.okey-row.okey-mid');
          const own = h('div.okey-own');
          const note = h('div.oko-info');
          const rack = h('div.okey-rack');
          rack.style.setProperty('--okey-cols', String(cols));
          const buttons = h('div.oko-buttons.okey-buttons');
          api.body.append(h('div.okey', {}, top, mid, own, note, rack, buttons));

          const driver = turnDriver({
            api, thinkS: tm.aiThinkS,
            aiTurn: () => !s.over && s.turn !== 0,
            aiMove: () => play(rules.aiAction(s, ctx.difficulty, ai)),
            result: () => rules.result(s),
          });

          const mine = (): boolean => !s.over && s.turn === 0;
          const pileTop = (i: number): HTMLElement => {
            const p = s.piles[i]!;
            return p.length ? tileEl(p[p.length - 1]!, s.okey) : h('div.okey-tile.empty');
          };

          function seat(i: number): HTMLElement {
            const el = h('div.okey-seat', {},
              h('div.okey-name', {}, t('okeyOpp', { n: i })),
              h('div.okey-count', {}, t('okeyTiles', { n: s.racks[i]!.length })),
              pileTop(i));
            if (!s.over && s.turn === i) el.classList.add('turn');
            if (i === 3 && mine() && s.phase === 'draw' && s.piles[3]!.length) {
              el.classList.add('tap');
              el.addEventListener('click', () => tap({ by: 'player', op: 'take' }));
            }
            return el;
          }

          function draw(): void {
            top.replaceChildren(seat(2));
            const stock = h('div.okey-stock', {}, h('div.okey-tile.back'), h('div.okey-name', {}, t('okeyStock', { n: s.stock.length })));
            if (mine() && s.phase === 'draw') {
              stock.classList.add('tap');
              stock.addEventListener('click', () => tap({ by: 'player', op: 'draw' }));
            }
            const ind = h('div.okey-stock', {}, tileEl(s.indicator, -1), h('div.okey-name', {}, t('okeyIndicator')));
            const wild = h('div.okey-stock', {}, tileEl(s.okey, -1), h('div.okey-name', {}, t('okeyWild')));
            wild.firstElementChild!.classList.add('wild');
            mid.replaceChildren(seat(3), h('div.okey-center', {}, stock, ind, wild), seat(1));
            const ownTop = pileTop(0);
            own.replaceChildren(h('div.okey-name', {}, t('okeyYou')), ownTop);
            own.classList.toggle('drop', mine() && s.phase === 'discard');
            if (!s.over && s.turn === 0) own.classList.add('turn');
            else own.classList.remove('turn');

            slots = syncSlots(slots, s.racks[0]!, cols);
            if (!s.racks[0]!.includes(sel)) sel = -1;
            rack.replaceChildren(
              ...slots.map((tile, i) => {
                const slot = h('div.okey-slot');
                slot.dataset['slot'] = String(i);
                if (tile >= 0) {
                  const el = tileEl(tile, s.okey);
                  if (tile === sel) el.classList.add('sel');
                  el.addEventListener('pointerdown', (e) => grab(e, el, tile));
                  slot.append(el);
                } else slot.addEventListener('click', () => tapSlot(i));
                return slot;
              }),
            );

            const legal = mine() ? rules.legalActions(s) : [];
            const fin = legal.filter((l): l is OkeyAction & { op: 'finish'; tile: number } => 'op' in l && l.op === 'finish');
            const canDiscard = mine() && s.phase === 'discard';
            buttons.replaceChildren(
              h('button.mg-btn.ghost', { type: 'button', onclick: () => sortBy('runs') }, t('okeyRuns')),
              h('button.mg-btn.ghost', { type: 'button', onclick: () => sortBy('groups') }, t('okeyGroups')),
              ...(fin.length
                ? [h('button.mg-btn', { type: 'button', onclick: () => discard(fin.some((f) => f.tile === sel) ? sel : fin[0]!.tile) }, t('okeyFinish'))]
                : canDiscard
                  ? [h('button.mg-btn', { type: 'button', disabled: sel < 0, onclick: () => discard(sel) }, t('okeyDiscardBtn'))]
                  : []),
            );
            note.textContent = !mine() ? '' : s.phase === 'draw' ? t('okeyDraw') : t('okeyDiscard');
            api.status(s.over ? '' : mine() ? t('yourTurn') : t('opponentTurn'));
          }

          function sortBy(mode: 'runs' | 'groups'): void {
            if (api.paused) return;
            slots = sortSlots(s.racks[0]!, s.okey, mode, cols);
            sel = -1;
            draw();
          }

          function tapTile(tile: number): void {
            if (api.paused) return;
            if (sel < 0 || sel === tile) sel = sel === tile ? -1 : tile;
            else {
              slots = moveTile(slots, sel, slots.indexOf(tile));
              sel = -1;
            }
            draw();
          }

          function tapSlot(i: number): void {
            if (api.paused || sel < 0) return;
            slots = moveTile(slots, sel, i);
            sel = -1;
            draw();
          }

          /** Pointer drag on a rack tile: a short press is a tap, a drag moves or discards it. */
          function grab(e: PointerEvent, el: HTMLElement, tile: number): void {
            if (api.paused) return;
            e.preventDefault();
            const x0 = e.clientX, y0 = e.clientY;
            let ghost: HTMLElement | null = null;
            el.setPointerCapture(e.pointerId);
            const move = (m: PointerEvent): void => {
              if (!ghost && Math.hypot(m.clientX - x0, m.clientY - y0) > 8) {
                ghost = tileEl(tile, s.okey);
                ghost.classList.add('ghost');
                document.body.append(ghost);
                el.classList.add('lifted');
              }
              if (ghost) {
                ghost.style.left = `${m.clientX}px`;
                ghost.style.top = `${m.clientY}px`;
              }
            };
            const up = (u: PointerEvent): void => {
              el.removeEventListener('pointermove', move);
              el.removeEventListener('pointerup', up);
              el.removeEventListener('pointercancel', up);
              if (!ghost) return tapTile(tile);
              ghost.remove();
              el.classList.remove('lifted');
              const target = document.elementFromPoint(u.clientX, u.clientY);
              const slot = target?.closest<HTMLElement>('.okey-slot');
              if (slot && rack.contains(slot)) {
                slots = moveTile(slots, tile, Number(slot.dataset['slot']));
                sel = -1;
                draw();
              } else if (target?.closest('.okey-own')) discard(tile);
            };
            el.addEventListener('pointermove', move);
            el.addEventListener('pointerup', up);
            el.addEventListener('pointercancel', up);
          }

          /** Plays a tile from the rack: a winning discard always lays the rack out. */
          function discard(tile: number): void {
            if (api.paused || !mine() || s.phase !== 'discard' || tile < 0) return;
            const legal = rules.legalActions(s);
            const fin = legal.find((l) => 'op' in l && l.op === 'finish' && l.tile === tile);
            sel = -1;
            play(fin ?? { by: 'player', op: 'discard', tile });
          }

          function tap(a: OkeyAction): void {
            if (api.paused || !mine()) return;
            play(a);
          }

          function play(a: OkeyAction): void {
            if (s.over) return;
            s = rules.apply(s, a);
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
