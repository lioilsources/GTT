import { minigameCatalog } from '../../gen/ids';
import type { Minigame, MinigameEnv } from '../api';
import { dealSheet, sheetTimer, signed } from '../dealSheet';
import { h } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { turnDriver } from '../turns';
import { GRAND, isTrump, powerOf, rankOf, SkatRules, skatConfig, suitOf, type SkatAction, type SkatState } from './rules';

/** Rank and suit glyphs (symbols, not texts): rank = c mod 8, suit = c div 8. */
const RANKS = ['7', '8', '9', 'Q', 'K', '10', 'A', 'J'];
const SUITS = ['♦', '♥', '♠', '♣'];
/** Table areas of the seats: you below, left, right. */
const AREAS = ['s', 'w', 'e'] as const;

const suitEl = (s: number): HTMLElement => h(`span.skat-suit${s < 2 ? '.red' : ''}`, {}, SUITS[s]!);

/** One card face; `trump` marks the cards that are trump now with a gold corner. */
export function cardEl(c: number, trump: number): HTMLElement {
  const s = suitOf(c);
  const el = h(`div.skat-card${s < 2 ? '.red' : ''}`, {},
    h('span.corner', {}, RANKS[rankOf(c)]!, h('i', {}, SUITS[s]!)), h('span.big', {}, SUITS[s]!));
  if (trump >= 0 && isTrump(c, trump)) el.classList.add('trump');
  el.dataset['card'] = String(c);
  return el;
}

/** Hand order: trumps first from the strongest, then the suits from clubs, high cards first. */
function sorted(hand: readonly number[], trump: number): number[] {
  const t = trump < 0 ? GRAND : trump;
  const key = (c: number): number => (isTrump(c, t) ? 1000 : suitOf(c) * 100) + powerOf(c, t);
  return [...hand].sort((a, b) => key(b) - key(a));
}

/**
 * Simplified skat, specs/minigames/skat.md: the two NPCs above, the trick in the middle, trump and the
 * count you play for under it, your hand in two rows. Bids, trump and the discard use the same buttons row.
 */
export function skat(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.skat;
  return {
    meta: minigameCatalog.skat,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'skat',
        rules: ['skatRules1', 'skatRules2', 'skatRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new SkatRules();
          const ai = aiPrng(ctx.seed);
          let s: SkatState = rules.init(skatConfig(tm), ctx.seed);
          let sel: number[] = [];

          const info = h('div.oko-info');
          const seats = [0, 1, 2].map((i) => h(`div.skat-seat.${AREAS[i]}`));
          const trick = h('div.skat-trick');
          const table = h('div.skat-table', {}, seats[1]!, seats[2]!, trick);
          const trump = h('div.skat-trumps');
          const note = h('div.skat-note');
          const buttons = h('div.oko-buttons.deal-buttons');
          const hand = h('div.skat-hand');
          api.body.append(h('div.skat', {}, info, table, trump, seats[0]!, note, buttons, hand));

          const fresh = (): boolean => s.phase === 'play' && !s.trick.length && s.lastTrick.winner >= 0;
          const pop = sheetTimer(() => draw());
          const driver = turnDriver({
            api,
            // A finished trick stays on the table for a moment before an NPC leads the next one.
            get thinkS() { return fresh() ? tm.trickHoldS : tm.aiThinkS; },
            aiTurn: () => !s.over && rules.actor(s) !== 0,
            aiMove: () => play(rules.aiAction(s, ctx.difficulty, ai)),
            result: () => rules.result(s),
          });

          const names = [t('mgSeatYou'), t('mgSeatLeft'), t('mgSeatRight')];
          const bidNames = [t('skatBidPass'), t('skatBidSuit'), t('skatGrand')];
          const mine = (): boolean => !s.over && s.phase !== 'score' && s.turn === 0;

          function drawSeat(i: number): void {
            const el = seats[i]!;
            const bid = s.phase === 'bid' ? s.bids[i]! : -1;
            el.replaceChildren(...[
              h('div.skat-name', {}, names[i]!, ' ', h('b', {}, t('skatScore', { n: signed(s.scores[i]!) }))),
              i ? h('div.skat-backs', {}, ...s.hands[i]!.map(() => h('span'))) : null,
              s.solo === i ? h('span.skat-solo', {}, t('skatSoloTag')) : null,
              bid >= 0 ? h('span.skat-bid', {}, bidNames[bid]!) : null,
            ].filter((x) => x !== null));
            el.classList.toggle('turn', !s.over && s.phase !== 'score' && s.turn === i);
          }

          function trumpLine(): Array<string | HTMLElement> {
            if (s.trump < 0) return s.solo >= 0 ? [t('skatSoloNow', { name: names[s.solo]! })] : [];
            const what = s.trump === GRAND ? [t('skatGrand'), h('small', {}, ` ♣ ♠ ♥ ♦ ${t('skatJacks')}`)] : [t('skatTrump', { suit: '' }), suitEl(s.trump)];
            const count = s.solo === 0 ? t('skatMine', { n: s.points[0]! }) : t('skatDefence', { n: s.points[1]! });
            return [h('span.skat-what', {}, ...what), h('span', {}, count)];
          }

          function sheet(): HTMLElement {
            const l = s.last;
            return dealSheet({
              title: t(l.won ? 'skatWon' : 'skatLost', { name: names[l.solo]! }),
              lines: [
                t('skatCards', { solo: l.points, rest: 120 - l.points }),
                ...(l.schneider ? [t('skatSchneider')] : []),
                h('b', {}, `${names[l.solo]} ${signed(l.value, true)}`),
              ],
              rows: [h('div.skat-totals', {}, ...names.map((n, i) => h('div', {}, n, h('b', {}, signed(s.scores[i]!)))))],
              button: s.deal >= tm.deals ? t('mgShowResult') : t('mgNextDeal'),
              tap: () => tap({ by: 'player', op: 'next' }),
            });
          }

          const btn = (label: string | HTMLElement, a: SkatAction | null, ghost = false): HTMLElement =>
            h(`button.mg-btn${ghost ? '.ghost' : ''}`, { type: 'button', disabled: !a, onclick: () => a && tap(a) }, label);

          function drawButtons(): void {
            const by = 'player' as const;
            const out: HTMLElement[] = [];
            if (mine() && s.phase === 'bid') {
              for (const a of rules.legalActions(s)) if ('op' in a && a.op === 'bid') out.push(btn(bidNames[a.bid]!, a, a.bid === 0));
            } else if (mine() && s.phase === 'trump') {
              for (const i of [3, 2, 1, 0]) out.push(btn(suitEl(i), { by, op: 'trump', trump: i }));
              out.push(btn(t('skatGrand'), { by, op: 'trump', trump: GRAND }));
            } else if (mine() && s.phase === 'discard') {
              out.push(btn(t('skatDiscardBtn'), sel.length === 2 ? { by, op: 'discard', cards: [...sel].sort((a, b) => a - b) } : null));
            }
            buttons.replaceChildren(...out);
            buttons.classList.toggle('suits', mine() && s.phase === 'trump');
            buttons.hidden = s.phase === 'play' || s.phase === 'score';
          }

          /** What a careful player would bid with this hand: a newcomer cannot judge it yet. */
          function hint(): HTMLElement {
            const a = rules.advice(s.hands[0]!);
            return h('div.skat-hint', {}, t('skatHint', { bid: bidNames[a.bid]! }), a.bid === 1 ? suitEl(a.suit) : '');
          }

          function noteText(): string {
            if (s.phase === 'bid') return mine() ? t('skatBidAsk') : t('skatBidWait');
            if (s.phase === 'trump' && mine()) return s.forced ? t('skatForced', { name: names[0]! }) : t('skatPickTrump');
            if (s.phase === 'discard' && mine()) return t('skatDiscard', { n: sel.length });
            return s.forced && s.phase === 'play' && s.tricks === 0 && s.solo !== 0 ? t('skatForced', { name: names[s.solo]! }) : '';
          }

          function draw(): void {
            info.textContent = t('mgDealOf', { n: s.deal, total: tm.deals });
            [0, 1, 2].forEach(drawSeat);
            const live = s.trick.length > 0;
            const cards = live ? s.trick : s.lastTrick.cards;
            const leader = live ? s.leader : s.lastTrick.leader;
            trick.replaceChildren(...cards.map((c, k) => {
              const at = (leader + k) % 3;
              const el = cardEl(c, s.trump);
              el.classList.add('played', AREAS[at]!);
              if (!live && at === s.lastTrick.winner) el.classList.add('won');
              return el;
            }));
            // The two hidden cards lie in the middle until the soloist takes them.
            if (s.phase === 'bid') trick.append(h('div.skat-hidden', {}, h('span'), h('span')));
            table.querySelector('.deal-sheet')?.remove();
            if (pop.ready(s.phase === 'score' && !s.over)) table.append(sheet());
            trump.replaceChildren(...trumpLine());
            if (s.phase !== 'discard') sel = [];
            note.replaceChildren(noteText(), ...(mine() && s.phase === 'bid' ? [hint()] : []));
            drawButtons();
            const legal = new Set(mine() && s.phase === 'play' ? rules.legalCards(s) : []);
            const own = sorted(s.hands[0]!, s.trump);
            const per = own.length > 10 ? 6 : 5;
            hand.style.setProperty('--skat-cols', String(per));
            hand.replaceChildren(...own.map((c) => {
              const el = cardEl(c, s.trump);
              if (mine() && s.phase === 'discard') {
                el.classList.add('tap');
                if (sel.includes(c)) el.classList.add('sel');
                el.addEventListener('click', () => choose(c));
              } else if (legal.has(c)) {
                el.classList.add('tap');
                el.addEventListener('click', () => tap({ by: 'player', op: 'play', card: c }));
              } else if (mine() && s.phase === 'play') el.classList.add('dim');
              return el;
            }));
            api.status(s.over || s.phase === 'score' ? '' : mine() ? t('yourTurn') : names[s.turn]!);
          }

          function choose(c: number): void {
            if (api.paused) return;
            sel = sel.includes(c) ? sel.filter((x) => x !== c) : [...sel, c].slice(-2);
            draw();
          }

          function tap(a: SkatAction): void {
            if (api.paused || s.over || rules.actor(s) !== 0) return;
            play(a);
          }

          function play(a: SkatAction): void {
            if (s.over) return;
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
