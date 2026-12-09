import type { MessageKey } from '../gen/i18n';
import { h } from '../minigames/dom';
import type { FrameProfile, FrameSection } from './frameProfile';
import { QUALITY_MAX, type Quality } from './quality';
import { PERF_SWITCHES, type PerfSwitch, type PerfSwitches } from './perfSwitches';

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

const PART_KEY: Record<FrameSection, MessageKey> = {
  input: 'perfPartInput', box2d: 'perfPartBox2d', traffic: 'perfPartTraffic', trams: 'perfPartTrams', drive: 'perfPartDrive',
  police: 'perfPartPolice', hooks: 'perfPartHooks', coop: 'perfPartCoop', camera: 'perfPartCamera', stream: 'perfPartStream',
  peds: 'perfPartPeds', hud: 'perfPartHud', world2d: 'perfPartWorld2d', world3d: 'perfPartWorld3d', overlays: 'perfPartOverlays',
};

const SWITCH_KEY: Record<PerfSwitch, MessageKey> = {
  radio: 'perfOffRadio', coop: 'perfOffCoop', traffic: 'perfOffTraffic', peds: 'perfOffPeds', trams: 'perfOffTrams', trees: 'perfOffTrees', audio: 'perfOffAudio',
};

export const perfPartName = (t: T, s: FrameSection): string => t(PART_KEY[s]);
export const perfSwitchName = (t: T, s: PerfSwitch): string => t(SWITCH_KEY[s]);

export const ms = (v: number): string => v.toFixed(v < 10 ? 2 : 1);

/** Counts of the breakdown's "Auta … stopa" line. */
export interface PerfCounts {
  cars: number;
  peds: number;
  trams: number;
  parked: number;
  chunks: number;
  skids: number;
  trail: number;
}

/** The whole breakdown as text lines (the panel and its Copy button; specs/diag.md v2, W without UI/raster). */
export function perfLines(t: T, label: string, p: FrameProfile, bodies: number, counts: PerfCounts): string[] {
  return [
    `${label} · ${t('perfFrame', { avg: ms(p.frameAvgMs), max: ms(p.frameMaxMs) })}`,
    t('perfSteps', { avg: p.stepsAvg.toFixed(1), max: p.stepsMax, sub: p.substeps, bodies }),
    p.radioLoad === null ? t('perfRadioIdle') : t('perfRadio', { pct: Math.round(p.radioLoad * 100) }),
    t('perfCounts', { ...counts }),
    t('perfHead'),
    ...p.ranked().map((s) => `${perfPartName(t, s)}: ${ms(p.avg(s))} / ${ms(p.max(s))}`),
  ];
}

/** FPS overlay lines under the FPS (specs/diag.md v2): the top parts and `kroky · těla`. */
export function perfOverlayLines(t: T, p: FrameProfile, top: number, bodies: number): string[] {
  return [
    p.ranked().slice(0, top).map((s) => `${perfPartName(t, s)} ${p.avg(s).toFixed(1)}`).join('  '),
    t('perfOverlaySteps', { steps: Math.ceil(p.stepsAvg), bodies }),
  ];
}

/**
 * The quality row and the "Výkon" section of the debug panel (specs/quality.md "Ladicí panel",
 * specs/diag.md v2): Auto / Q2 / Q1 / Q0, the breakdown (a snapshot, the panel pauses the game),
 * Copy and the switches. `refresh` repaints it (on open).
 */
export function perfPanel(env: {
  t: T;
  quality: Quality;
  switches: PerfSwitches;
  lines: () => string[];
}): { el: HTMLElement; refresh: () => void } {
  const { t, quality, switches } = env;
  const levels: Array<number | null> = [null];
  for (let v = QUALITY_MAX; v >= 0; v--) levels.push(v);
  const qButtons = levels.map((v) => h('button.perf-chip', { type: 'button', onclick: () => {
    quality.forced = v;
    refresh();
  } }));
  const text = h('pre.perf-lines', {});
  const copy = h('button.round', { type: 'button' }, t('perfCopy'));
  copy.onclick = () => void navigator.clipboard?.writeText(text.textContent ?? '').then(() => (copy.textContent = t('copied')));
  const sButtons = PERF_SWITCHES.map((s) => h('button.perf-chip', { type: 'button', onclick: () => {
    if (switches.forced(s)) return;
    switches.set(s, !switches.on(s));
    refresh();
  } }, perfSwitchName(t, s)));
  function refresh(): void {
    levels.forEach((v, i) => {
      const b = qButtons[i]!;
      b.textContent = v === null ? `${t('qualityAuto')} (Q${quality.level})` : `Q${v}`;
      b.classList.toggle('on', quality.forced === v);
    });
    text.textContent = env.lines().join('\n');
    copy.textContent = t('perfCopy');
    PERF_SWITCHES.forEach((s, i) => {
      const b = sButtons[i]!;
      b.classList.toggle('on', switches.on(s));
      b.disabled = switches.forced(s);
    });
  }
  refresh();
  const el = h('div.perf-section', {},
    h('p.perf-head', {}, t('qualityLevel')), h('div.perf-chips', {}, ...qButtons),
    h('p.perf-head', {}, t('perfSection')), text, copy,
    h('p.perf-head', {}, t('perfSwitches')), h('div.perf-chips', {}, ...sButtons));
  return { el, refresh };
}
