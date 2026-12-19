// Race trophies in client W (specs/racecups.md v1, P1/P2): cups drawn by code, the podium photo,
// the Passport page "Závody", the shelf section and the new-trophy lines of the results.
import type { MessageKey } from '../gen/i18n';
import { cityIdNames, cityIdValues, raceTrackIds, type CityId } from '../gen/ids';
import type { SaveRace } from '../gen/schema';
import { tokens } from '../gen/tokens';
import { h, svg } from '../minigames/dom';
import { Prng } from '../rules/prng';
import { addCard, cupsSummary, heldDay, newTrophies, readCards, RACE_CARDS_KEY, RACE_HELD_KEY, type CupsSummary, type PodiumCard } from './trophies';

type T = (k: MessageKey, a?: Record<string, string | number>) => string;
type Store = { getItem(k: string): string | null; setItem(k: string, v: string): void } | null;

const cupColor = (c: number): string | null =>
  c === 1 ? tokens.colorRaceGold : c === 2 ? tokens.colorRaceSilver : c === 3 ? tokens.colorRaceBronze : null;

export const cupKey = (c: number): MessageKey => (c === 1 ? 'raceCupGold' : c === 2 ? 'raceCupSilver' : 'raceCupBronze');

/** A cup silhouette (spec "Poháry kreslené kódem"): 0 = empty outline. */
export function cupSvg(cup: number, title?: string): SVGSVGElement {
  const fill = cupColor(cup);
  const ink = fill ? tokens.colorRaceCupInk : tokens.colorRaceCupEmpty;
  const root = svg('svg', { viewBox: '-2 -2 44 54', class: `race-cupsvg${fill ? '' : ' empty'}`, role: 'img' });
  if (title) root.append(Object.assign(svg('title'), { textContent: title }));
  const paint = { fill: fill ?? 'none', stroke: ink, 'stroke-width': 1.6, 'stroke-linejoin': 'round' };
  // Handles first, so the bowl covers their ends.
  for (const d of ['M7 10 C-1 10 0 22 10 23', 'M33 10 C41 10 40 22 30 23']) root.append(svg('path', { d, fill: 'none', stroke: fill ?? ink, 'stroke-width': 2.8 }));
  root.append(svg('rect', { x: 17.6, y: 27, width: 4.8, height: 17, ...paint }));
  root.append(svg('rect', { x: 8.8, y: 44, width: 22.4, height: 6, rx: 1, ...paint }));
  root.append(svg('path', { d: 'M6 7.5 L34 7.5 L28 27.5 Q20 31 12 27.5 Z', ...paint }));
  return root;
}

/** The podium photo (spec "Fotka z pódia"): steps 2-1-3, the cars, PRNG confetti, the player's arrow. */
export function paintPodiumPhoto(g: CanvasRenderingContext2D, w: number, hh: number, card: PodiumCard, confettiN: number): void {
  g.fillStyle = tokens.colorRacePill;
  g.fillRect(0, 0, w, hh);
  const rng = new Prng(card.t);
  const conf = tokens.colorRaceConfetti;
  const pieces = Array.from({ length: confettiN }, (_, i) => ({ x: rng.nextInt(1000), y: rng.nextInt(1000), a: rng.nextInt(180), c: conf[i % conf.length]! }));
  const base = hh * 0.92, stepW = w * 0.24;
  const steps = [
    { place: 2, x: w / 2 - stepW * 1.05, hgt: hh * 0.28, col: tokens.colorRaceSilver },
    { place: 1, x: w / 2, hgt: hh * 0.4, col: tokens.colorRaceGold },
    { place: 3, x: w / 2 + stepW * 1.05, hgt: hh * 0.2, col: tokens.colorRaceBronze },
  ];
  for (const st of steps) {
    g.fillStyle = st.col;
    g.fillRect(st.x - stepW / 2, base - st.hgt, stepW, st.hgt);
    g.fillStyle = tokens.colorRaceStartDark;
    g.font = `900 ${Math.round(st.hgt * 0.45)}px system-ui, sans-serif`;
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    g.fillText(String(st.place), st.x, base - st.hgt / 2);
    const col = card.cars[st.place - 1];
    if (!col) continue;
    const cw = stepW * 0.8, ch = cw * 0.26, cy = base - st.hgt - ch / 2 - 4;
    g.fillStyle = col;
    g.beginPath();
    g.roundRect(st.x - cw / 2, cy - ch / 2, cw, ch, ch * 0.3);
    g.fill();
    g.beginPath();
    g.roundRect(st.x - cw * 0.25, cy - ch * 1.05, cw * 0.48, ch * 0.7, ch * 0.25);
    g.fill();
    g.fillStyle = tokens.colorRaceStartDark;
    for (const k of [-0.3, 0.3]) {
      g.beginPath();
      g.arc(st.x + k * cw, cy + ch / 2, ch * 0.32, 0, 2 * Math.PI);
      g.fill();
    }
    if (st.place === card.place) {
      // The player's arrow over the car.
      const ay = cy - ch * 1.3;
      g.fillStyle = tokens.colorRaceMe;
      g.beginPath();
      g.moveTo(st.x, ay);
      g.lineTo(st.x - ch * 0.45, ay - ch * 0.6);
      g.lineTo(st.x + ch * 0.45, ay - ch * 0.6);
      g.closePath();
      g.fill();
    }
  }
  for (const p of pieces) {
    g.save();
    g.translate((p.x / 1000) * w, (p.y / 1000) * hh);
    g.rotate((p.a * Math.PI) / 180);
    g.fillStyle = p.c;
    g.fillRect(-3, -1.5, 6, 3);
    g.restore();
  }
}

/** The photo as a 3 : 2 canvas element. */
export function podiumPhotoEl(card: PodiumCard, confettiN: number): HTMLCanvasElement {
  const cv = h('canvas.race-photo-img', {});
  cv.width = 360;
  cv.height = 240;
  const g = cv.getContext('2d');
  if (g) paintPodiumPhoto(g, 360, 240, card, confettiN);
  return cv;
}

export interface TrophiesEnv {
  t: T;
  city: string;
  store: Store;
  podiumPhotosMax: number;
  podiumConfetti: number;
  /** Race part of the city this session plays. */
  current(): SaveRace;
  /** Race parts of the other cities (loaded saves). */
  others(): ReadonlyMap<string, SaveRace>;
  /** Licence line ("Licence C · 52 bodů"). */
  licence(): string;
}

export interface Trophies {
  summary(): CupsSummary;
  /** Result lines of the trophies `after` has and `before` lacked. */
  newLines(before: CupsSummary): Array<{ text: string; up: boolean }>;
  readonly cards: PodiumCard[];
  addPhoto(card: PodiumCard): void;
  /** Record-of-the-day hook (Spolu): true when race.held of the city should grow. */
  noteDayRecord(day: number): boolean;
  passportPage(): HTMLElement;
  shelfSection(): HTMLElement | null;
}

export function installTrophies(env: TrophiesEnv): Trophies {
  const { t } = env;
  const trackTitle = (id: string): string => {
    const k = `race_${id}_title` as MessageKey;
    const s = t(k);
    return s === k ? id : s;
  };
  const cityName = (id: string): string => cityIdNames[id as CityId] ?? id;
  const read = (k: string): unknown => {
    try {
      return JSON.parse(env.store?.getItem(k) ?? 'null');
    } catch {
      return null;
    }
  };
  const write = (k: string, v: unknown): void => {
    try {
      env.store?.setItem(k, JSON.stringify(v));
    } catch {
      // Full or blocked storage: kept for this session only.
    }
  };
  let cards = readCards(read(RACE_CARDS_KEY));

  // W plays every city (specs/cities.md v6), so every city is owned.
  const summary = (): CupsSummary => {
    const others = env.others();
    return cupsSummary(cityIdValues, cityIdValues.map((c) => ({
      city: c, tracks: raceTrackIds[c], race: c === env.city ? env.current() : others.get(c) ?? null,
    })));
  };
  const trophyName = (k: string): string => {
    if (k.startsWith('master:')) return `${t('raceCupMaster')} · ${cityName(k.slice(7))}`;
    switch (k) {
      case 'tour':
        return t('raceCupGrandTour');
      case 'fastest':
        return t('raceCupFastest');
      case 'holder':
        return t('raceCupHolder');
      case 'demolition':
        return t('raceCupDemolition');
      default:
        return t('raceCupClean');
    }
  };
  const newLines = (before: CupsSummary): Array<{ text: string; up: boolean }> =>
    newTrophies(before, summary()).map((k) => {
      if (k.startsWith('cup:')) {
        const [, track, c] = k.split(':');
        return { text: t('raceTrophyCup', { cup: t(cupKey(Number(c))), track: trackTitle(track!) }), up: true };
      }
      return { text: t('raceTrophyNew', { name: trophyName(k) }), up: true };
    });

  const date = (s: number): string => {
    try {
      return new Date(s * 1000).toLocaleDateString();
    } catch {
      return new Date(s * 1000).toISOString().slice(0, 10);
    }
  };
  const badge = (got: boolean, name: string, value: string, hint?: string): HTMLElement =>
    h('div.race-trophy', {}, cupSvg(got ? 1 : 0, name), h('div.race-trophy-name', {}, name), h('div.race-trophy-n', {}, value),
      hint ? h('div.race-trophy-hint', {}, hint) : null);

  const passportPage = (): HTMLElement => {
    const s = summary();
    const head = h('h2', {}, t('raceCupsTitle'), h('span.pp-count', {}, String(s.gold + s.silver + s.bronze)));
    const stats = h('p', {}, t('racePassportStats', { starts: s.starts, wins: s.wins, podiums: s.podiums }));
    const lic = h('p.pp-muted', {}, env.licence());
    if (s.starts === 0) return h('section.pp-section.race-pp', {}, head, stats, lic, h('p.pp-muted', {}, t('raceCupsNone')));
    const trophies = h('div.race-trophies', {},
      badge(s.masters > 0, t('raceCupMaster'), String(s.masters)),
      badge(s.tour.got, t('raceCupGrandTour'), t('raceTourProgress', { done: s.tour.done, of: s.tour.of })),
      badge(s.fastest > 0, t('raceCupFastest'), String(s.fastest)),
      badge(s.held > 0, t('raceCupHolder'), String(s.held), t('raceCupHolderHint')),
      badge(s.takedowns > 0, t('raceCupDemolition'), String(s.takedowns)),
      badge(s.clean > 0, t('raceCupClean'), String(s.clean)));
    const others = env.others();
    const rows = s.cities.filter((c) => c.city === env.city || (others.get(c.city)?.starts ?? 0) > 0).map((c) => {
      const tracks = raceTrackIds[c.city as CityId] ?? [];
      return h('div.race-city', {},
        h('div.race-city-name', {}, cityName(c.city), c.master ? h('span.race-master', {}, t('raceCupMaster')) : null),
        h('div.race-city-cups', {}, ...tracks.map((id, i) => {
          const cup = c.cups[i] ?? 0;
          return h('div.race-city-cup', {}, cupSvg(cup, cup ? t(cupKey(cup)) : undefined), h('div.race-city-track', {}, trackTitle(id)));
        })));
    });
    const photos = cards.map((c) => h('figure.coop-postcard.race-photo', {}, podiumPhotoEl(c, env.podiumConfetti),
      h('figcaption', {}, t('racePodiumCard', { track: trackTitle(c.track), place: c.place, date: date(c.t) }))));
    return h('section.pp-section.race-pp', {}, head, stats, lic, trophies, ...rows,
      photos.length ? h('h3', {}, t('racePodiumPhotos')) : null,
      photos.length ? h('div.coop-postcards', {}, ...photos) : null);
  };

  const shelfSection = (): HTMLElement | null => {
    const cur = env.current();
    const tracks = raceTrackIds[env.city as CityId] ?? [];
    const items = tracks.filter((id) => (cur.cups[id] ?? 0) >= 1 && (cur.cups[id] ?? 0) <= 3).map((id) => {
      const c = cur.cups[id]!;
      return h('div.shop-shelf-item', {}, h('div.shop-shelf-icon.race-shelf-cup', {}, cupSvg(c, t(cupKey(c)))), h('div.shop-shelf-name', {}, trackTitle(id)));
    });
    if (items.length === 0) return null;
    const master = tracks.length > 0 && tracks.every((id) => cur.cups[id] === 1);
    return h('div.shop-shelf.race-shelf', {}, h('h2', {}, t('raceShelfCups')),
      master ? h('p.race-master', {}, t('raceCupMaster')) : null,
      h('div.shop-shelf-grid', {}, ...items));
  };

  return {
    summary,
    newLines,
    get cards() {
      return cards;
    },
    addPhoto(card) {
      cards = addCard(cards, card, env.podiumPhotosMax);
      write(RACE_CARDS_KEY, cards);
    },
    noteDayRecord(day) {
      const last = read(RACE_HELD_KEY);
      const r = heldDay(typeof last === 'number' ? last : -1, day);
      if (r.count) write(RACE_HELD_KEY, r.last);
      return r.count;
    },
    passportPage,
    shelfSection,
  };
}
