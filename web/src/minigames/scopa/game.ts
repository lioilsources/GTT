import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { toast } from '../canvas';
import { dealSheet, sheetTimer } from '../dealSheet';
import { h } from '../dom';
import { latinCard } from '../latinCards';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { turnDriver } from '../turns';
import { captures, COINS, ScopaRules, scopaConfig, suitOf, valueOf, type ScopaAction, type ScopaState } from './rules';

/** One card: its value 1–10 in the corners, figures for 8–10. */
const cardEl = (c: number): HTMLElement => latinCard('scopa', c, suitOf(c), valueOf(c) < 8 ? valueOf(c) : valueOf(c) + 2, valueOf(c));

/** Widest card (px) at which `n` cards of 60 : 92 fit into w × h, and the columns for it. */
export function fitCards(n: number, w: number, hgt: number, gap: number, max: number): number {
  let best = 0;
  for (let cols = 1; cols <= Math.max(1, n); cols++) {
    const rows = Math.ceil(n / cols);
    best = Math.max(best, Math.min((w - gap * (cols - 1)) / cols, (((hgt - gap * (rows - 1)) / rows) * 60) / 92));
  }
  return Math.floor(Math.max(20, Math.min(best, max)));
}

/**
 * Scopa one on one, specs/minigames/scopa.md: the rival above, the open table, your pile and hand below.
 * A card with one possible capture plays at once; with more, the sets are offered as buttons.
 */
export function scopa(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.scopa;
  return {
    meta: minigameCatalog.scopa,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'scopa',
        rules: ['scopaRules1', 'scopaRules2', 'scopaRules3'],
        ruleArgs: { target: tm.target },
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new ScopaRules();
          const ai = aiPrng(ctx.seed);
          let s: ScopaState = rules.init(scopaConfig(tm), ctx.seed);
          /** The hand card waiting for the choice of what it takes, −1 none. */
          let picked = -1;

          const info = h('div.oko-info');
          const rival = h('div.scopa-side');
          const cards = h('div.scopa-cards');
          const table = h('div.scopa-table', {}, cards);
          const me = h('div.scopa-side');
          const note = h('div.scopa-note');
          const hand = h('div.scopa-hand');
          api.body.append(h('div.scopa', {}, info, rival, table, me, note, hand));

          const pop = sheetTimer(() => draw());
          const driver = turnDriver({
            api, thinkS: tm.aiThinkS,
            aiTurn: () => !s.over && rules.actor(s) !== 0,
            aiMove: () => play(rules.aiAction(s, ctx.difficulty, ai)),
            result: () => rules.result(s),
          });
          const names = [t('mgSeatYou'), t('mgSeatRival')];
          const mine = (): boolean => !s.over && s.phase === 'play' && s.turn === 0;

          function side(el: HTMLElement, i: number): void {
            const pile = s.taken[i]!;
            const coins = pile.filter((c) => suitOf(c) === COINS).length;
            el.replaceChildren(
              h('div.scopa-name', {}, names[i]!, ' ', h('b', {}, String(s.scores[i]))),
              ...(i ? [h('div.scopa-backs', {}, ...s.hands[1]!.map(() => h('span')))] : []),
              h('div.scopa-pile', {}, t('scopaPile', { n: pile.length, m: coins }), ...(s.scope[i] ? [h('b', {}, ` +${s.scope[i]}`)] : [])),
            );
            el.classList.toggle('turn', !s.over && s.phase === 'play' && s.turn === i);
          }

          function sheet(): HTMLElement {
            const l = s.last;
            const row = (label: string, a: string, b: string, win: number): HTMLElement => h('div.scopa-row', {},
              h('span', {}, label), h(`b${win === 0 ? '.on' : ''}`, {}, a), h(`b${win === 1 ? '.on' : ''}`, {}, b));
            const pair = (label: string, p: number[]): HTMLElement => row(label, String(p[0]), String(p[1]), p[0] === p[1] ? -1 : p[0]! > p[1]! ? 0 : 1);
            return dealSheet({
              title: t('scopaGain', { you: l.gain[0]!, rival: l.gain[1]! }),
              lines: [],
              rows: [h('div.scopa-score', {},
                row('', names[0]!, names[1]!, -1),
                pair(t('scopaRowCards'), l.cards), pair(t('scopaRowCoins'), l.coins),
                row(t('scopaRowSeven'), l.settebello === 0 ? '+1' : '', l.settebello === 1 ? '+1' : '', l.settebello),
                pair(t('scopaRowPrime'), l.prime), pair(t('scopaRowSweeps'), l.scope))],
              button: rules.decided(s) ? t('mgShowResult') : t('mgNextDeal'),
              tap: () => tap({ by: 'player', op: 'next' }),
            });
          }

          /** The choice of the picked card, or what the last card did. */
          function drawNote(): void {
            if (picked >= 0) {
              note.replaceChildren(h('div', {}, t('scopaChoose')), h('div.scopa-choice', {}, ...captures(s.table, picked).map((take) =>
                h('button.scopa-set', { type: 'button', onclick: () => tap({ by: 'player', op: 'play', card: picked, take }) }, ...take.map(cardEl)))));
              return;
            }
            const m = s.move;
            if (m.by < 0) note.replaceChildren();
            else {
              note.replaceChildren(h('div.scopa-last', {}, h('span', {}, names[m.by]!), cardEl(m.card),
                h('span', {}, m.take.length ? '→' : t('scopaLays')), ...m.take.map(cardEl)));
            }
          }

          function draw(): void {
            info.textContent = `${t('mgDealTo', { n: s.deal, total: tm.target })} · ${t('scopaDeck', { n: s.deck.length })}`;
            side(rival, 1);
            side(me, 0);
            const offered = new Set(picked >= 0 ? captures(s.table, picked).flat() : []);
            cards.replaceChildren(...s.table.map((c) => {
              const el = cardEl(c);
              if (offered.has(c)) el.classList.add('offer');
              else if (s.move.by >= 0 && !s.move.take.length && s.move.card === c) el.classList.add('last');
              return el;
            }));
            table.querySelector('.deal-sheet')?.remove();
            if (pop.ready(s.phase === 'score' && !s.over)) table.append(sheet());
            drawNote();
            hand.replaceChildren(...s.hands[0]!.map((c) => {
              const sets = captures(s.table, c);
              const n = Math.max(0, ...sets.map((x) => x.length));
              const el = h('button.scopa-own', { type: 'button' }, cardEl(c),
                h(`small${sets.length ? '.takes' : ''}`, {}, sets.length ? t('scopaTakes', { n }) : t('scopaLays')));
              if (c === picked) el.classList.add('picked');
              if (mine()) el.addEventListener('click', () => pick(c, sets));
              else el.classList.add('dim');
              return el;
            }));
            api.status(s.over || s.phase === 'score' ? '' : mine() ? t('yourTurn') : t('opponentTurn'));
            size();
          }

          /** The largest cards the table has room for. */
          function size(): void {
            cards.style.setProperty('--card', `${fitCards(Math.max(4, s.table.length), cards.clientWidth, cards.clientHeight, 8, 104)}px`);
          }
          const watch = typeof ResizeObserver === 'undefined' ? null : new ResizeObserver(size);
          watch?.observe(cards);

          function pick(card: number, sets: number[][]): void {
            if (api.paused || !mine()) return;
            if (sets.length < 2) {
              tap({ by: 'player', op: 'play', card, take: sets[0] ?? [] });
              return;
            }
            picked = picked === card ? -1 : card;
            draw();
          }

          function tap(a: ScopaAction): void {
            if (api.paused || s.over || rules.actor(s) !== 0) return;
            play(a);
          }

          function play(a: ScopaAction): void {
            if (s.over) return;
            s = rules.apply(s, a);
            picked = -1;
            draw();
            if ('op' in a && a.op === 'play' && s.move.scopa) toast(table, t('scopaSweep'));
            driver.after();
          }

          draw();
          driver.after();
          return {
            stop: () => {
              driver.stop();
              pop.stop();
              watch?.disconnect();
            },
            timeout: () => {
              if (s.over) return;
              driver.stop();
              s = rules.apply(s, { by: 'timeout' });
              picked = -1;
              draw();
              api.finish(rules.result(s)!);
            },
          };
        },
      }, onFinish),
  };
}
