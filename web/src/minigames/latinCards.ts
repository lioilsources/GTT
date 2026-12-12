import { h, svg } from './dom';
import { FIGURES, PLACES, SYMBOLS, type Shape } from './truco/art';

/** Cards with the Latin suits (swords, clubs, coins, cups) of truco and scopa; colours from color.<game>. */
export type LatinGame = 'truco' | 'scopa';

const SUITS = ['swords', 'clubs', 'coins', 'cups'];

/**
 * One card drawn procedurally: `label` in two corners, symbols for the faces 1–7, a figure for 10–12.
 * `id` goes to data-card; the element has the class `<game>-card`.
 */
export function latinCard(game: LatinGame, id: number, suit: number, face: number, label: number): HTMLElement {
  const color = (name: string): string => `var(--color-${game}-${name.replace(/[A-Z]/g, (x) => `-${x.toLowerCase()}`)})`;
  const shape = (s: Shape): SVGElement => {
    const fill = color(s.f === 'suit' ? SUITS[suit]! : s.f);
    if ('c' in s) return svg('circle', { cx: s.c[0], cy: s.c[1], r: s.c[2], fill });
    return svg('polygon', { points: s.p.join(' '), fill, stroke: fill, 'stroke-width': 0.6, 'stroke-linejoin': 'round' });
  };
  const symbol = (x: number, y: number, size: number): SVGGElement => {
    const g = svg('g', { transform: `translate(${x - size / 2} ${y - size / 2}) scale(${size / 20})` });
    g.append(...SYMBOLS[suit]!.map(shape));
    return g;
  };
  const s = svg('svg', { viewBox: '0 0 60 92', class: 'latin-face' });
  for (const [x, y] of [[4, 13], [56, 88]] as const) {
    const text = svg('text', { x, y, 'font-size': 13, 'font-weight': 800, fill: color(SUITS[suit]!), 'text-anchor': x < 30 ? 'start' : 'end' });
    text.textContent = String(label);
    s.append(text);
  }
  if (face >= 10) s.append(...FIGURES[face - 10]!.map(shape), symbol(47, 15, 17));
  else for (const [x, y, size] of PLACES[face - 1]!) s.append(symbol(x!, y!, size!));
  const el = h('div', { className: `${game}-card` }, s);
  el.dataset['card'] = String(id);
  return el;
}
