// Travel phone app of client W (specs/cities.md "Aplikace Cesty"): city list, passport percent,
// switching by reloading with ?city=<id>.
import { ASSET_BASE_URL } from '../config';
import { messages, type MessageKey } from '../gen/i18n';
import { cityIdNames, cityIdValues, type CityId } from '../gen/ids';
import type { Tuning } from '../gen/tuning';
import type { SaveStore } from '../loop/store';
import { h } from '../minigames/dom';
import type { PassportTracker } from '../passport/tracker';
import { registerPhoneApp, type PhoneApi } from '../phone';
import { HttpPackSource } from '../world/citypack';
import { cityPassportPercent, switchCity } from './cities';

export interface TravelEnv {
  cityId: string;
  tuning: Tuning;
  t: (k: MessageKey, a?: Record<string, string | number>) => string;
  phone: PhoneApi;
  /** Live passport of the current city. */
  tracker: PassportTracker;
  store: SaveStore;
  /** Saves the current city (LoopApi.save). */
  save(): Promise<void>;
  /** Called before leaving the city (booth offer → clear, specs/booths.md). */
  onSwitch?: () => void;
  /** Spolu: people per city, the city of the day (specs/cities.md v3) and the meetups (v4); counts null = none. */
  people?: {
    counts: (() => Promise<{ counts: Record<string, number>; cityOfDay: string; meets?: Record<string, { meet: string; startS: number; phase: string }> } | null>) | null;
  };
}

export function installTravel(env: TravelEnv): void {
  const { t } = env;
  // Percent of other cities, computed lazily the first time the app opens.
  const percents = new Map<CityId, Promise<number | null>>();
  const percentOf = (id: CityId): Promise<number | null> => {
    let p = percents.get(id);
    if (!p) {
      p = cityPassportPercent(id, env.tuning, env.store, (c) => HttpPackSource.open(ASSET_BASE_URL, c)).catch((e: unknown) => {
        console.warn(`travel: passport of ${id} failed`, e);
        percents.delete(id);
        return null;
      });
      percents.set(id, p);
    }
    return p;
  };
  let switching = false;

  registerPhoneApp('travel', (host) => {
    let alive = true;
    const peopleEls = new Map<string, HTMLElement>();
    const meetEls = new Map<string, HTMLElement>();
    const rows = cityIdValues.map((id) => {
      const here = id === env.cityId;
      const pct = h('span.travel-pct', {});
      const setPct = (n: number | null): void => {
        if (alive && n !== null) pct.textContent = t('travelPassport', { pct: n });
      };
      if (here) setPct(env.tracker.result.percent);
      else void percentOf(id).then(setPct);
      return h('button.travel-row', {
        type: 'button',
        disabled: here || switching,
        onclick: () => {
          if (here || switching) return;
          switching = true;
          env.phone.phone.close();
          env.onSwitch?.();
          void switchCity(id, { save: env.save, navigate: (url) => location.assign(url), href: location.href });
        },
      },
      h('span.travel-name', {}, cityIdNames[id], here ? h('span.travel-here', {}, t('travelHere')) : null),
      pct,
      ((): HTMLElement => {
        const el = h('span.travel-people', {});
        peopleEls.set(id, el);
        return el;
      })(),
      ((): HTMLElement => {
        const el = h('span.travel-meet', { hidden: true });
        meetEls.set(id, el);
        return el;
      })());
    });
    void env.people?.counts?.().then((r) => {
      if (!alive || !r) return;
      for (const [id, el] of peopleEls) {
        const n = r.counts[id] ?? 0;
        el.textContent = [t('coopCitiesOnline', { count: n }), r.cityOfDay === id ? t('coopCityOfDay') : ''].filter(Boolean).join(' · ');
      }
      // v4: the meetup of each city (specs/cities.md v4, specs/coop.md v7 "Srazy").
      for (const [id, el] of meetEls) {
        const m = r.meets?.[id];
        if (!m) continue;
        const k = `lm_${m.meet}_title`;
        const landmark = k in messages.en ? t(k as MessageKey) : m.meet.replace(/_/g, ' ');
        const d = new Date(m.startS * 1000);
        const time = `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
        el.textContent = m.phase === 'on' ? t('coopCitiesMeetNow', { landmark }) : t('coopCitiesMeet', { time, landmark });
        el.classList.toggle('near', m.phase === 'on' || m.phase === 'soon');
        el.hidden = false;
      }
    });
    host.append(h('div.travel', {}, h('div.travel-title', {}, t('travelTitle')), ...rows));
    return () => {
      alive = false;
    };
  });
}
