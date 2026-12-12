import { minigameCatalog } from '../../gen/ids';
import type { MessageKey } from '../../gen/i18n';
import type { Minigame, MinigameEnv } from '../api';
import { dealSheet, sheetTimer } from '../dealSheet';
import { h, svg } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { turnDriver } from '../turns';
import { FIGURES, PLACES, SYMBOLS, type Shape } from './art';
import { envidoOf, numberOf, strengthOf, suitOf, TrucoRules, trucoConfig, type TrucoAction, type TrucoState } from './rules';

const SUITS = ['swords', 'clubs', 'coins', 'cups'];
const color = (name: string): string => `var(--color-truco-${name.replace(/[A-Z]/g, (x) => `-${x.toLowerCase()}`)})`;

function shape(s: Shape, suit: string): SVGElement {
  const fill = color(s.f === 'suit' ? suit : s.f);
  if ('c' in s) return svg('circle', { cx: s.c[0], cy: s.c[1], r: s.c[2], fill });
  return svg('polygon', { points: s.p.join(' '), fill, stroke: fill, 'stroke-width': 0.6, 'stroke-linejoin': 'round' });
}

function symbol(suit: number, x: number, y: number, size: number): SVGGElement {
  const g = svg('g', { transform: `translate(${x - size / 2} ${y - size / 2}) scale(${size / 20})` });
  g.append(...SYMBOLS[suit]!.map((s) => shape(s, SUITS[suit]!)));
  return g;
}

/** One Spanish card drawn procedurally: numbers in two corners, symbols for 1–7, a figure for 10–12. */
export function cardEl(c: number): HTMLElement {
  const n = numberOf(c);
  const suit = suitOf(c);
  const s = svg('svg', { viewBox: '0 0 60 92', class: 'truco-face' });
  for (const [x, y] of [[4, 13], [56, 88]] as const) {
    const label = svg('text', { x, y, 'font-size': 13, 'font-weight': 800, fill: color(SUITS[suit]!), 'text-anchor': x < 30 ? 'start' : 'end' });
    label.textContent = String(n);
    s.append(label);
  }
  if (n >= 10) s.append(...FIGURES[n - 10]!.map((x) => shape(x, SUITS[suit]!)), symbol(suit, 47, 15, 17));
  else for (const [x, y, size] of PLACES[n - 1]!) s.append(symbol(suit, x!, y!, size!));
  const el = h('div.truco-card', {}, s);
  el.dataset['card'] = String(c);
  return el;
}

/** What a side said, as shown in its bubble. */
const SAID: Record<string, MessageKey> = {
  truco2: 'trucoCall2', truco3: 'trucoCall3', truco4: 'trucoCall4', envido: 'trucoEnvido', real: 'trucoReal',
  falta: 'trucoFalta', quiero: 'trucoYes', no: 'trucoNo',
};
const callKey = (n: number): MessageKey => SAID[`truco${n}`]!;

/**
 * Truco one on one, specs/minigames/truco.md: the rival above, the three tricks side by side, your hand
 * with the strength of each card below, and the bets that are legal now as buttons.
 */
export function truco(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.truco;
  return {
    meta: minigameCatalog.truco,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'truco',
        rules: ['trucoRules1', 'trucoRules2', 'trucoRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new TrucoRules();
          const ai = aiPrng(ctx.seed);
          let s: TrucoState = rules.init(trucoConfig(tm), ctx.seed);

          const info = h('div.oko-info');
          const rival = h('div.truco-side');
          const table = h('div.truco-table');
          const me = h('div.truco-side');
          const note = h('div.truco-note');
          const hand = h('div.truco-hand');
          const buttons = h('div.oko-buttons.deal-buttons.truco-buttons');
          api.body.append(h('div.truco', {}, info, rival, table, me, note, hand, buttons));

          const pop = sheetTimer(() => draw());
          const driver = turnDriver({
            api, thinkS: tm.aiThinkS,
            aiTurn: () => !s.over && rules.actor(s) !== 0,
            aiMove: () => play(rules.aiAction(s, ctx.difficulty, ai)),
            result: () => rules.result(s),
          });

          const names = [t('mgSeatYou'), t('trucoRival')];
          const mine = (): boolean => !s.over && s.phase === 'play' && s.turn === 0;

          function side(el: HTMLElement, i: number): void {
            const said = s.said[i]!;
            el.replaceChildren(...[
              h('div.truco-name', {}, names[i]!, ' ', h('b', {}, String(s.scores[i])), s.mano === i ? h('small', {}, t('trucoMano')) : ''),
              i ? h('div.truco-backs', {}, ...s.hands[1]!.map(() => h('span'))) : null,
              said ? h('div.truco-bubble', {}, t(SAID[said]!)) : null,
            ].filter((x) => x !== null));
            el.classList.toggle('turn', !s.over && s.phase === 'play' && s.turn === i);
          }

          function envidoLine(): string {
            const e = s.envido;
            if (e.winner < 0) return '';
            const gain = t('trucoGain', { name: names[e.winner]!, n: e.points });
            return `${e.counts[0]! >= 0 ? t('trucoEnvidoShown', { you: e.counts[0]!, rival: e.counts[1]! }) : t('trucoEnvidoRefused')} · ${gain}`;
          }

          function sheet(): HTMLElement {
            const l = s.last;
            const how = t(l.how === 'tricks' ? 'trucoHandTricks' : l.how === 'declined' ? 'trucoHandRefused' : 'trucoHandEnvido');
            const left = s.hands[1]!;
            return dealSheet({
              title: t('trucoGain', { name: names[l.winner]!, n: l.points }),
              lines: [how, ...(s.envido.winner >= 0 && l.how !== 'envido' ? [envidoLine()] : []),
                ...(l.how === 'envido' && s.envido.counts[0]! >= 0 ? [t('trucoEnvidoShown', { you: s.envido.counts[0]!, rival: s.envido.counts[1]! })] : [])],
              rows: left.length ? [h('div.truco-shown', {}, h('span', {}, names[1]!), ...left.map(cardEl))] : [],
              button: Math.max(...s.scores) >= tm.target ? t('mgShowResult') : t('mgNextDeal'),
              tap: () => tap({ by: 'player', op: 'next' }),
            });
          }

          function trickEl(k: number): HTMLElement {
            const won = s.tricks[k];
            const slot = (i: number): HTMLElement => {
              const c = s.table[i]![k];
              const el = c === undefined ? h('div.truco-card.empty') : cardEl(c);
              if (won === i) el.classList.add('won');
              return el;
            };
            return h('div.truco-trick', {}, slot(1), h('div.truco-tie', {}, won === -1 ? t('trucoTie') : ''), slot(0));
          }

          function question(): string {
            if (s.envido.ask) {
              const calls = s.envido.calls;
              return t('trucoAsk', { call: t(SAID[calls[calls.length - 1]!]!), n: rules.envidoPoints(s, calls), m: rules.refusedPoints(s) });
            }
            return t('trucoAsk', { call: t(callKey(s.truco.ask)), n: s.truco.ask, m: s.truco.value });
          }

          function drawButtons(): void {
            const legal = mine() ? rules.legalActions(s) : [];
            const label = (op: string): string => op === 'truco' ? t(callKey((s.truco.ask || s.truco.value) + 1))
              : op === 'accept' ? t('trucoAccept') : op === 'decline' ? t('trucoDecline') : t(SAID[op]!);
            buttons.replaceChildren(...legal.flatMap((a) => 'op' in a && a.op !== 'play'
              ? [h(`button.mg-btn${a.op === 'accept' || a.op === 'truco' ? '' : '.ghost'}`, { type: 'button', onclick: () => tap(a) }, label(a.op))]
              : []));
          }

          function draw(): void {
            info.textContent = `${t('mgDealTo', { n: s.deal, total: tm.target })} · ${t('trucoStake', { n: s.truco.value })}`;
            side(rival, 1);
            side(me, 0);
            table.replaceChildren(trickEl(0), trickEl(1), trickEl(2), ...(pop.ready(s.phase === 'score' && !s.over) ? [sheet()] : []));
            const asked = mine() && (s.envido.ask || s.truco.ask > 0);
            const own = [...s.hands[0]!, ...s.table[0]!];
            const count = t('trucoCount', { n: envidoOf(own) });
            note.replaceChildren(asked ? question() : envidoLine() || (s.tricks.length ? '' : count), ...(s.envido.ask && asked ? [h('div.truco-count', {}, count)] : []));
            note.classList.toggle('ask', asked);
            hand.replaceChildren(...s.hands[0]!.map((c) => {
              const el = h('button.truco-own', { type: 'button' }, cardEl(c), h('small', {}, t('trucoStrength', { n: strengthOf(c) })));
              if (mine() && !asked) el.addEventListener('click', () => tap({ by: 'player', op: 'play', card: c }));
              else el.classList.add('dim');
              return el;
            }));
            drawButtons();
            api.status(s.over || s.phase === 'score' ? '' : mine() ? t('yourTurn') : t('opponentTurn'));
          }

          function tap(a: TrucoAction): void {
            if (api.paused || s.over || rules.actor(s) !== 0) return;
            play(a);
          }

          function play(a: TrucoAction): void {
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
