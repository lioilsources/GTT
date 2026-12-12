import { h } from './dom';

/** The last card or tile stays visible this long before the sheet covers the table. */
const SHEET_DELAY_MS = 900;

/** Shows the sheet once after the delay; `show` redraws, `ready` says whether the sheet may be drawn. */
export function sheetTimer(show: () => void): { ready(waiting: boolean): boolean; stop(): void } {
  let timer = 0;
  let due = false;
  return {
    ready: (waiting) => {
      if (!waiting) {
        window.clearTimeout(timer);
        timer = 0;
        due = false;
      } else if (!timer) {
        timer = window.setTimeout(() => {
          due = true;
          show();
        }, SHEET_DELAY_MS);
      }
      return due;
    },
    stop: () => window.clearTimeout(timer),
  };
}

/** A signed number with a real minus. */
export const signed = (n: number, plus = false): string => (n < 0 ? `−${-n}` : plus && n > 0 ? `+${n}` : String(n));

/**
 * The sheet between two deals (domino, skat, truco): headline, lines, optional rows and one button.
 * It covers the table, not the hand; the rules wait in phase "score" for the tap.
 */
export function dealSheet(opts: {
  title: string;
  lines: Array<string | HTMLElement>;
  rows?: HTMLElement[];
  button: string;
  tap: () => void;
}): HTMLElement {
  return h('div.deal-sheet', {},
    h('div.deal-title', {}, opts.title),
    ...opts.lines.map((l) => h('div.deal-line', {}, l)),
    ...(opts.rows ?? []),
    h('button.mg-btn', { type: 'button', onclick: opts.tap }, opts.button));
}
