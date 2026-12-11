import type { MessageKey } from '../gen/i18n';
import { padRoot } from '../gamepad/focus';

/**
 * The intro card of the first run (specs/firstrun.md "Úvodní karta"): controls in three lines and
 * the city choice, once per device (localStorage `metropole:intro`, every access in try/catch).
 */

export const INTRO_KEY = 'metropole:intro';
/** Parameters of automated runs and deep links: no intro card. */
export const INTRO_SKIP_PARAMS = ['bench', 'demo', 'gallery', 'mg', 'skits', 'cars', 'nointro'] as const;

export interface IntroStore {
  getItem(k: string): string | null;
  setItem(k: string, v: string): void;
}

/** Pure: whether the card shows for these parameters and this storage (null = no storage). */
export function shouldShowIntro(params: URLSearchParams, store: IntroStore | null): boolean {
  if (INTRO_SKIP_PARAMS.some((p) => params.has(p))) return false;
  try {
    return store?.getItem(INTRO_KEY) !== '1';
  } catch {
    return true;
  }
}

export function rememberIntro(store: IntroStore | null): void {
  try {
    store?.setItem(INTRO_KEY, '1');
  } catch {
    // Storage blocked: the card shows again next time, the game goes on.
  }
}

/** localStorage, or null when even the accessor throws. */
export function introStore(): IntroStore | null {
  try {
    return window.localStorage;
  } catch {
    return null;
  }
}

export interface IntroDeps {
  parent: HTMLElement;
  t: (key: MessageKey, args?: Record<string, string | number>) => string;
  cities: readonly string[];
  names: Readonly<Record<string, string>>;
  current: string;
  /** Called once when the card closes: null = stay, else the chosen other city. */
  onClose: (city: string | null) => void;
  /** Spolu on this page (specs/firstrun.md v2): the line, the city of the day and late counts. */
  coop?: {
    line: string;
    cityOfDay: string;
    dayLabel: string;
    countLabel: (n: number) => string;
    /** v3: the next meetup of this city, or null. */
    meetLine?: string | null;
    onCounts: (fill: (counts: Record<string, number>, cityOfDay: string) => void) => void;
  } | null;
}

/** Shows the card; returns a function that closes it as if staying. */
export function showIntro(d: IntroDeps): () => void {
  const card = document.createElement('div');
  card.className = 'intro';
  card.setAttribute('role', 'dialog');
  const box = document.createElement('div');
  box.className = 'intro-box';
  const h = document.createElement('h2');
  h.textContent = d.t('introTitle');
  box.append(h);
  for (const k of ['introLine1', 'introLine2', 'introLine3'] as const) {
    const p = document.createElement('p');
    p.textContent = d.t(k);
    box.append(p);
  }
  if (d.coop) {
    const p = document.createElement('p');
    p.className = 'intro-coop';
    p.textContent = d.coop.line;
    box.append(p);
    if (d.coop.meetLine) {
      const m = document.createElement('p');
      m.className = 'intro-coop intro-meet';
      m.textContent = d.coop.meetLine;
      box.append(m);
    }
  }
  const ch = document.createElement('h3');
  ch.textContent = d.t('introCity');
  box.append(ch);
  const row = document.createElement('div');
  row.className = 'intro-cities';
  let closed = false;
  const close = (city: string | null): void => {
    if (closed) return;
    closed = true;
    card.remove();
    d.onClose(city);
  };
  const notes = new Map<string, HTMLElement>();
  for (const id of d.cities) {
    const b = document.createElement('button');
    b.type = 'button';
    const name = document.createElement('span');
    name.textContent = d.names[id] ?? id;
    b.append(name);
    b.dataset.city = id;
    if (id === d.current) b.classList.add('current');
    if (d.coop) {
      const note = document.createElement('small');
      note.className = 'intro-note';
      b.append(note);
      notes.set(id, note);
    }
    b.addEventListener('click', () => close(id === d.current ? null : id));
    row.append(b);
  }
  box.append(row);
  if (d.coop) {
    const c = d.coop;
    const mark = (day: string, counts: Record<string, number>): void => {
      for (const [id, note] of notes) {
        const parts: string[] = [];
        if (id === day) parts.push(c.dayLabel);
        if ((counts[id] ?? 0) > 0) parts.push(c.countLabel(counts[id]!));
        note.textContent = parts.join(' · ');
        note.hidden = parts.length === 0;
        note.parentElement?.classList.toggle('day', id === day);
      }
    };
    mark(c.cityOfDay, {});
    // Counts arrive after the first frame; once the card is closed they are dropped.
    c.onCounts((counts, day) => {
      if (!closed) mark(day, counts);
    });
  }
  const go = document.createElement('button');
  go.type = 'button';
  go.className = 'intro-go';
  go.textContent = d.t('introGo');
  go.addEventListener('click', () => close(null));
  // Controller (specs/gamepad.md v2): "Jedeme" has the focus and is also what B / Menu press.
  go.dataset['padMain'] = '';
  go.dataset['padClose'] = '';
  padRoot(card, 'intro');
  box.append(go);
  card.append(box);
  d.parent.append(card);
  return () => close(null);
}
