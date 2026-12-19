import type { MessageKey } from '../gen/i18n';
import { h } from '../minigames/dom';
import { TRAFFIC_ON_KEY, type TrafficSwitch } from './trafficSwitch';

function storage(): Storage | null {
  try {
    return window.localStorage;
  } catch {
    return null;
  }
}

/**
 * The "Hra" block of the Settings app (specs/traffic.md v8): the switch "Provoz ve městě" with its
 * hint. A change applies at once and is stored under metropole:trafficOn.
 */
export function trafficSettings(sw: TrafficSwitch, t: (k: MessageKey) => string): HTMLElement {
  const box = h('input.sound-on.traffic-on', { type: 'checkbox', 'aria-label': t('settingTraffic') });
  box.checked = sw.userOn;
  box.addEventListener('change', () => {
    sw.userOn = box.checked;
    try {
      storage()?.setItem(TRAFFIC_ON_KEY, box.checked ? '1' : '0');
    } catch {
      // Private mode or full storage: the switch still holds for this session.
    }
  });
  return h('div.sound-settings.traffic-settings', {},
    h('p.sound-title', {}, t('settingGameTitle')),
    h('div.sound-row', {}, h('label.sound-label', {}, box, h('span', {}, t('settingTraffic')))),
    h('p.gp-status', {}, t('settingTrafficHint')));
}
