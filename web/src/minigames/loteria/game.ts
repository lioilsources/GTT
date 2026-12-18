import { art, artImage, usable } from '../../art';
import { minigameCatalog } from '../../gen/ids';
import type { MessageKey } from '../../gen/i18n';
import type { Minigame, MinigameEnv } from '../api';
import { dealSheet, sheetTimer } from '../dealSheet';
import { h } from '../dom';
import { aiPrng } from '../rules';
import { mountShell } from '../shell';
import { LOTERIA_CELLS, LOTERIA_SHAPES, LoteriaRules, loteriaConfig, type LoteriaAction, type LoteriaState } from './rules';

/** How long a wrong or late tap stays marked on the cell. */
const FLASH_MS = 450;

/**
 * Lotería, specs/minigames/loteria.md: three NPCs with their bean boards above, the caller's card in
 * the middle with the time it stays, your 4 × 4 board below and the big ¡Lotería! button.
 */
export function loteria(env: MinigameEnv): Minigame {
  const { t, tuning } = env;
  const tm = tuning.minigames.loteria;
  const nameOf = (card: number): string => t(`loteriaCard_${tm.cards[card]}` as MessageKey);

  /** One picture card: the picture (or a plain face when the art is missing) and its name. */
  function cardEl(card: number, cls = ''): HTMLElement {
    const el = h(`div.loteria-card${cls}`);
    const path = usable(art().loteriaCard(tm.cards[card]!));
    if (path) el.append(artImage(path, 'loteria-pic', () => el.classList.add('plain')));
    else el.classList.add('plain');
    el.append(h('span.loteria-name', {}, nameOf(card)));
    return el;
  }

  return {
    meta: minigameCatalog.loteria,
    mount: (host, ctx, onFinish) =>
      mountShell(host, ctx, env, {
        id: 'loteria',
        rules: ['loteriaRules1', 'loteriaRules2', 'loteriaRules3'],
        timeCapS: tm.timeCapS,
        start(api) {
          const rules = new LoteriaRules();
          const ai = aiPrng(ctx.seed);
          const level = Math.min(5, Math.max(1, ctx.difficulty));
          const callMs = tm.callS[level - 1]! * 1000;
          let s: LoteriaState = rules.init(loteriaConfig(tm), ctx.seed);
          let elapsed = 0;
          let lastTick = performance.now();
          let flash: { cell: number; kind: string; until: number } | null = null;
          let shoutNote = 0;

          const info = h('div.oko-info');
          const rivals = h('div.loteria-rivals');
          const caller = h('div.loteria-caller');
          const bar = h('div.loteria-bar', {}, h('span'));
          const board = h('div.loteria-board');
          const shout = h('button.mg-btn.loteria-shout', { type: 'button', onclick: () => tap({ by: 'player', op: 'loteria' }) },
            t('loteriaShout'));
          const root = h('div.loteria', {}, info, rivals, caller, bar, board, shout);
          api.body.append(root);

          const pop = sheetTimer(() => draw());
          const names = [t('mgSeatYou'), t('loteriaRival1'), t('loteriaRival2'), t('loteriaRival3')];
          const seatName = (i: number): string => names[i] ?? `${t('mgSeatRival')} ${i}`;
          const won = (seat: number): number => (s.phase === 'score' && s.winner === seat ? LOTERIA_SHAPES[s.shape]! : 0);

          function rivalEl(seat: number): HTMLElement {
            const shape = won(seat);
            const grid = h('div.loteria-mini', {}, ...Array.from({ length: LOTERIA_CELLS }, (_, i) =>
              h(`span${s.marks[seat]! & (1 << i) ? '.bean' : ''}${shape & (1 << i) ? '.win' : ''}`)));
            return h(`div.loteria-rival${s.winner === seat && s.phase === 'score' ? '.won' : ''}`, {},
              h('div.loteria-who', {}, seatName(seat), ' ', h('b', {}, String(s.wins[seat]))), grid);
          }

          function sheet(): HTMLElement {
            const w = s.winner;
            const last = s.round >= tm.rounds;
            return dealSheet({
              title: w >= 0 ? t('loteriaRoundWon', { name: seatName(w) }) : t('loteriaNoWinner'),
              lines: [s.wins.map((n, i) => `${seatName(i)} ${n}`).join(' · '),
                t('loteriaStats', { beans: s.beans, misses: s.misses, fouls: s.fouls })],
              rows: w > 0 ? [h('div.loteria-shown', {}, ...s.boards[w]!.map((c, i) =>
                cardEl(c, `${s.marks[w]! & (1 << i) ? '.bean' : ''}${won(w) & (1 << i) ? '.win' : ''}`)))] : [],
              button: last ? t('mgShowResult') : t('loteriaNextRound'),
              tap: () => tap({ by: 'player', op: 'next' }),
            });
          }

          function draw(): void {
            const playing = !s.over && s.phase === 'play';
            info.textContent = `${t('loteriaRound', { n: s.round, total: tm.rounds })} · ${t('loteriaCaller', { n: s.called })}`;
            rivals.replaceChildren(...Array.from({ length: tm.rivals }, (_, i) => rivalEl(i + 1)));
            const prev = [s.called - 2, s.called - 3].filter((i) => i >= 0).map((i) => cardEl(s.deck[i]!, '.small'));
            caller.replaceChildren(cardEl(rules.current(s), '.big'), h('div.loteria-prev', {}, ...prev));
            const mine = won(0);
            const now = performance.now();
            board.replaceChildren(...s.boards[0]!.map((c, i) => {
              const f = flash && flash.cell === i && flash.until > now ? `.${flash.kind}` : '';
              const el = cardEl(c, `${s.marks[0]! & (1 << i) ? '.bean' : ''}${mine & (1 << i) ? '.win' : ''}${f}`);
              el.addEventListener('pointerdown', () => tap({ by: 'player', op: 'mark', cell: i }));
              return el;
            }));
            shout.toggleAttribute('disabled', !playing);
            if (pop.ready(s.phase === 'score' && !s.over)) root.append(sheet());
            else root.querySelector('.deal-sheet')?.remove();
            api.status(playing ? (shoutNote > now ? t('loteriaFalse') : t('loteriaWins', { n: s.wins[0]! })) : '');
            bar.style.setProperty('--left', playing ? String(Math.max(0, 1 - elapsed / callMs)) : '0');
          }

          function tap(a: LoteriaAction): void {
            if (api.paused || s.over) return;
            if (a.by === 'player' && a.op === 'mark') {
              if (s.phase !== 'play' || s.marks[0]! & (1 << a.cell)) return;
              const kind = rules.tapKind(s, a.cell);
              if (kind !== 'bean') flash = { cell: a.cell, kind, until: performance.now() + FLASH_MS };
              if (kind === 'foul') api.status(t('loteriaFoul'));
            }
            if (a.by === 'player' && a.op === 'loteria') {
              if (s.phase !== 'play') return;
              const before = s.fouls;
              play(a);
              if (s.fouls > before) shoutNote = performance.now() + 1500;
              return;
            }
            if (a.by === 'player' && a.op === 'next' && s.phase !== 'score') return;
            play(a);
          }

          function play(a: LoteriaAction): void {
            if (s.over) return;
            const round = s.round;
            s = rules.apply(s, a);
            if (s.round !== round || a.by === 'ai') elapsed = 0;
            draw();
            if (s.over) {
              stopTimer();
              api.finish(rules.result(s)!);
            }
          }

          // The caller: one card per call_s of play time; the pause stops the clock.
          const timer = window.setInterval(() => {
            const now = performance.now();
            const dt = now - lastTick;
            lastTick = now;
            if (api.paused || s.over || s.phase !== 'play') return;
            elapsed += dt;
            if (elapsed >= callMs) play(rules.aiAction(s, level, ai));
            else bar.style.setProperty('--left', String(Math.max(0, 1 - elapsed / callMs)));
            if (flash && flash.until <= now) {
              flash = null;
              draw();
            }
          }, 100);
          const stopTimer = (): void => window.clearInterval(timer);

          draw();
          return {
            stop: () => {
              stopTimer();
              pop.stop();
            },
            timeout: () => {
              if (s.over) return;
              stopTimer();
              s = rules.apply(s, { by: 'timeout' });
              draw();
              api.finish(rules.result(s)!);
            },
          };
        },
      }, onFinish),
  };
}
