// @vitest-environment happy-dom
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { afterEach, describe, expect, it } from 'vitest';
import { parse } from 'yaml';

import { Tuning } from '../src/gen/tuning';
import type { MessageKey } from '../src/gen/i18n';
import { feedConfig, FeedRules, type FeedCandidate, type FeedState } from '../src/phone/feed';
import { mountFeed, outgoing, pagePitch, ringNeighbours, wideCard } from '../src/phone/feedView';

// Dogfood 0.2.0 (specs/feed.md v3, specs/phone.md v10): ring deck, back swipe, seen != dismissed,
// page gap and outgoing card, landscape card layout.
const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const ph = tuning.phone;
const t = (k: MessageKey): string => k;

const cand = (spot: string): FeedCandidate => ({
  spot, game: 'dama', engine: 'board', local: false, district: '', distDm: 11000, visits: 0, landmark: false,
});

function mount(n: number, size: { w: number; h: number }) {
  const rules = new FeedRules();
  let state: FeedState = rules.init({ ...feedConfig(tuning.feed, ['a', 'b', 'c', 'd'].slice(0, n).map(cand), {}, []), deckSize: n }, 3);
  const host = document.createElement('div');
  document.body.append(host);
  const restore = [
    Object.getOwnPropertyDescriptor(HTMLElement.prototype, 'clientWidth'),
    Object.getOwnPropertyDescriptor(HTMLElement.prototype, 'clientHeight'),
  ];
  Object.defineProperty(HTMLElement.prototype, 'clientWidth', { configurable: true, get: () => size.w });
  Object.defineProperty(HTMLElement.prototype, 'clientHeight', { configurable: true, get: () => size.h });
  const accepted: string[] = [];
  const unmount = mountFeed(host, {
    t, phone: ph, nav: tuning.nav, imperial: false, deck: () => ({ rules, state }), setState: (s) => void (state = s),
    spotName: (id) => id, onAccept: (id) => void accepted.push(id),
  });
  cleanups.push(() => {
    unmount();
    host.remove();
    Object.defineProperty(HTMLElement.prototype, 'clientWidth', restore[0]!);
    Object.defineProperty(HTMLElement.prototype, 'clientHeight', restore[1]!);
  });
  return { host, feed: host.querySelector<HTMLElement>('.feed')!, get state() { return state; }, accepted };
}
const cleanups: Array<() => void> = [];
afterEach(() => {
  while (cleanups.length) cleanups.pop()!();
});

const wait = (ms: number) => new Promise((r) => setTimeout(r, ms));
async function swipe(el: HTMLElement, dx: number, dy: number): Promise<void> {
  const at = (type: string, x: number, y: number) =>
    el.dispatchEvent(new PointerEvent(type, { pointerId: 1, clientX: x, clientY: y, bubbles: true }));
  at('pointerdown', 200, 300);
  for (let i = 1; i <= 4; i++) at('pointermove', 200 + (dx * i) / 4, 300 + (dy * i) / 4);
  at('pointerup', 200 + dx, 300 + dy);
  await wait(ph.feedSnapMs + 120);
}

describe('feed ring and transition maths (phone.md v10)', () => {
  it('ring neighbours wrap both ways, none in a deck of one', () => {
    expect(ringNeighbours(0, 4)).toEqual({ prev: 3, next: 1 });
    expect(ringNeighbours(3, 4)).toEqual({ prev: 2, next: 0 });
    expect(ringNeighbours(0, 2)).toEqual({ prev: 1, next: 1 });
    expect(ringNeighbours(0, 1)).toBeNull();
  });

  it('the outgoing card shrinks to feed_scale_pct and dims over one page pitch', () => {
    const p = pagePitch(600, ph);
    expect(p).toBe(600 + ph.feedGapPx);
    expect(outgoing(0, p, ph)).toEqual({ scale: 1, dim: 0 });
    expect(outgoing(-p / 2, p, ph).scale).toBeCloseTo(1 - (100 - ph.feedScalePct) / 200);
    expect(outgoing(p * 2, p, ph)).toEqual({ scale: ph.feedScalePct / 100, dim: 1 });
  });

  it('a card is wide when the feed is at least as wide as tall', () => {
    expect(wideCard(460, 300)).toBe(true);
    expect(wideCard(400, 700)).toBe(false);
    expect(wideCard(0, 0)).toBe(false);
  });
});

describe('feed view (dogfood 0.2.0)', () => {
  it('swiping past the last card shows the first again, never feedDone', async () => {
    const f = mount(3, { w: 400, h: 700 });
    for (let i = 0; i < 4; i++) await swipe(f.feed, 0, -300);
    expect(f.state.at).toBe(1);
    expect(f.state.over).toBe(false);
    expect(f.feed.querySelector('.feed-done')).toBeNull();
    expect(f.feed.querySelectorAll('.feed-card')).toHaveLength(3);
  });

  it('swiping down on the first card goes back to the last one', async () => {
    const f = mount(3, { w: 400, h: 700 });
    await swipe(f.feed, 0, 300);
    expect(f.state.at).toBe(2);
    await swipe(f.feed, 0, 300);
    expect(f.state.at).toBe(1);
  });

  it('only less and accept remove cards; feedDone after the last one', async () => {
    const f = mount(3, { w: 400, h: 700 });
    const want = f.state.deck[0]!.spot;
    await swipe(f.feed, 200, 0);
    expect(f.accepted).toEqual([want]);
    expect(f.state.deck.map((c) => c.spot)).not.toContain(want);
    expect(f.state.over).toBe(false);
    await swipe(f.feed, -200, 0);
    expect(f.state.deck).toHaveLength(1);
    expect(f.feed.querySelector('.feed-done')).toBeNull();
    await swipe(f.feed, -200, 0);
    expect(f.state.over).toBe(true);
    expect(f.feed.querySelector('.feed-done')).not.toBeNull();
  });

  it('landscape: the wide card keeps a portrait column next to the text', () => {
    const f = mount(3, { w: 460, h: 300 });
    const card = f.feed.querySelector<HTMLElement>('.feed-page .feed-card')!;
    expect(card.classList.contains('wide')).toBe(true);
    const hostEl = card.querySelector<HTMLElement>('.feed-host')!;
    expect(hostEl.style.flexBasis).toBe(`${ph.feedWideHostPct}%`);
    expect(card.querySelector('.feed-info .feed-go')).not.toBeNull();
  });

  it('portrait: the narrow card keeps a minimum portrait height', () => {
    const f = mount(3, { w: 400, h: 700 });
    const card = f.feed.querySelector<HTMLElement>('.feed-card')!;
    expect(card.classList.contains('wide')).toBe(false);
    expect(card.querySelector<HTMLElement>('.feed-host')!.style.minHeight).toBe(`${ph.feedHostMinPct}%`);
  });
});
