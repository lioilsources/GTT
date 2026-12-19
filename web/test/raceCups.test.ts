// @vitest-environment happy-dom
// Race trophies in client W (specs/racecups.md v1): summary, new trophies, podium cards, the
// record-of-the-day hook, the Passport page and the shelf section.
import { describe, expect, it } from 'vitest';

import { messages, type MessageKey } from '../src/gen/i18n';
import { raceTrackIds } from '../src/gen/ids';
import type { SaveRace } from '../src/gen/schema';
import { cupSvg, installTrophies } from '../src/race/cups';
import { addCard, cupsSummary, heldDay, newTrophies, readCards, RACE_CARDS_KEY } from '../src/race/trophies';

const cs = messages['cs'] as Record<string, string>;
const t = (k: MessageKey, a?: Record<string, string | number>): string =>
  (cs[k] ?? k).replace(/\{(\w+)\}/g, (_, n: string) => String(a?.[n] ?? `{${n}}`));

const empty = (): SaveRace => ({ pts: 0, starts: 0, finishes: 0, wins: 0, podiums: 0, fastest: 0, held: 0, takedowns: 0, clean: 0, records: {}, cups: {} });
const nyc = raceTrackIds.nyc;

class MemStore {
  m = new Map<string, string>();
  getItem(k: string): string | null {
    return this.m.get(k) ?? null;
  }
  setItem(k: string, v: string): void {
    this.m.set(k, v);
  }
}

describe('racecups summary', () => {
  it('every city has its three tracks in the generated list', () => {
    expect(nyc).toEqual(['nyc_midtown', 'nyc_broadway_eight', 'nyc_manhattan_grand']);
    expect(raceTrackIds.prague.length).toBe(3);
  });

  it('a gold on all three tracks is City master and a new trophy', () => {
    const before = cupsSummary(['nyc'], [{ city: 'nyc', tracks: nyc, race: { ...empty(), cups: { [nyc[0]!]: 1, [nyc[1]!]: 1, [nyc[2]!]: 2 } } }]);
    const after = cupsSummary(['nyc'], [{ city: 'nyc', tracks: nyc, race: { ...empty(), finishes: 1, cups: { [nyc[0]!]: 1, [nyc[1]!]: 1, [nyc[2]!]: 1 } } }]);
    expect(before.masters).toBe(0);
    expect(after.masters).toBe(1);
    expect(newTrophies(before, after)).toEqual([`cup:${nyc[2]}:1`, 'master:nyc', 'tour']);
  });

  it('Grand Tour needs a finish in every owned city with tracks', () => {
    const s = cupsSummary(['nyc', 'prague', 'mumbai'], [
      { city: 'nyc', tracks: nyc, race: { ...empty(), finishes: 2 } },
      { city: 'prague', tracks: raceTrackIds.prague, race: null },
      { city: 'mumbai', tracks: [], race: null },
    ]);
    expect(s.tour).toEqual({ done: 1, of: 2, got: false });
  });
});

describe('podium cards and the record hook', () => {
  it('keeps the newest first up to the max and drops bad entries', () => {
    let cards = readCards([{ t: 1, city: 'nyc', track: 'a', place: 2, cars: ['#fff'] }, { t: 'x' }, null]);
    expect(cards.length).toBe(1);
    for (let i = 2; i < 20; i++) cards = addCard(cards, { t: i, city: 'nyc', track: 'a', place: 1, cars: [] }, 12);
    expect(cards.length).toBe(12);
    expect(cards[0]!.t).toBe(19);
    expect(readCards('nonsense')).toEqual([]);
  });

  it('counts a record day once', () => {
    expect(heldDay(-1, 100)).toEqual({ count: true, last: 100 });
    expect(heldDay(100, 100)).toEqual({ count: false, last: 100 });
    expect(heldDay(100, 99).count).toBe(false);
  });
});

describe('trophies UI', () => {
  const setup = (cur: SaveRace, others = new Map<string, SaveRace>()) => {
    const store = new MemStore();
    const tr = installTrophies({
      t, city: 'nyc', store, podiumPhotosMax: 12, podiumConfetti: 40, current: () => cur, others: () => others,
      licence: () => t('raceLicense', { tier: 'C', pts: 52 }),
    });
    return { tr, store };
  };

  it('draws a filled cup and an empty outline', () => {
    expect(cupSvg(1).querySelector('path[d^="M6"]')!.getAttribute('fill')).not.toBe('none');
    expect(cupSvg(0).querySelector('path[d^="M6"]')!.getAttribute('fill')).toBe('none');
  });

  it('shows "no race yet" without starts and no shelf section', () => {
    const { tr } = setup(empty());
    const el = tr.passportPage();
    expect(el.textContent).toContain(cs['raceCupsNone']);
    expect(tr.shelfSection()).toBeNull();
  });

  it('shows stats, trophies, cups per city and photos', () => {
    const cur = { ...empty(), starts: 3, finishes: 3, wins: 2, podiums: 3, takedowns: 4, cups: { [nyc[0]!]: 1, [nyc[1]!]: 3 } };
    const others = new Map([['prague', { ...empty(), starts: 1, finishes: 1, cups: { prague_new_town: 2 } }]]);
    const { tr, store } = setup(cur, others);
    tr.addPhoto({ t: 1_800_000_000, city: 'nyc', track: nyc[0]!, place: 1, cars: ['#F4C430', '#9AA5B1', '#9AA5B1'] });
    expect(JSON.parse(store.getItem(RACE_CARDS_KEY)!)).toHaveLength(1);
    const el = tr.passportPage();
    const text = el.textContent ?? '';
    expect(text).toContain(t('racePassportStats', { starts: 4, wins: 2, podiums: 3 }));
    expect(text).toContain('Licence C');
    expect(text).toContain(cs['raceCupDemolition']);
    expect(el.querySelectorAll('.race-city').length).toBe(2);
    expect(text).toContain(cs['race_nyc_midtown_title']);
    expect(el.querySelectorAll('.race-photo').length).toBe(1);
    const shelf = tr.shelfSection()!;
    expect(shelf.querySelectorAll('.shop-shelf-item').length).toBe(2);
  });

  it('new-trophy lines name the cup and the track', () => {
    const cur = { ...empty() };
    const { tr } = setup(cur);
    const before = tr.summary();
    cur.cups = { [nyc[0]!]: 2 };
    cur.finishes = 1;
    const lines = tr.newLines(before).map((l) => l.text);
    expect(lines[0]).toBe(t('raceTrophyCup', { cup: cs['raceCupSilver']!, track: cs['race_nyc_midtown_title']! }));
  });

  it('the record day counts once per day', () => {
    const { tr } = setup(empty());
    expect(tr.noteDayRecord(20000)).toBe(true);
    expect(tr.noteDayRecord(20000)).toBe(false);
    expect(tr.noteDayRecord(20001)).toBe(true);
  });
});
