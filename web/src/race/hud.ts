// Race HUD in DOM (specs/raceworld.md "Kreslení a HUD", P2): the race pill, the order tower, the
// flash and status lines, and the results screen with the podium drawn by code.
import { TURN_DEG, type TurnDir } from './turns';
import './race.css';

import type { MessageKey } from '../gen/i18n';
import { tokens } from '../gen/tokens';
import { h } from '../minigames/dom';
import { gapText, raceTime } from './results';
import { raceAiName, type RaceRow } from './rules';

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

/**
 * Which rows the tower shows (spec "Věž pořadí"): landscape all; portrait the first three and the
 * player with neighbours, at most `max` rows, in place order.
 */
export function towerRows(rows: readonly RaceRow[], me: string, portrait: boolean, max: number): RaceRow[] {
  if (!portrait || rows.length <= max) return [...rows];
  const i = rows.findIndex((r) => r.id === me);
  const keep = new Set<number>([0, 1, 2]);
  if (i >= 0) for (const j of [i - 1, i, i + 1]) if (j >= 0 && j < rows.length) keep.add(j);
  let list = [...keep].sort((a, b) => a - b);
  // Too many: drop the top rows the player is not next to (keep the leader).
  while (list.length > max) {
    const drop = list.find((j) => j !== 0 && (i < 0 || Math.abs(j - i) > 1));
    if (drop === undefined) break;
    list = list.filter((j) => j !== drop);
  }
  return list.slice(0, max).map((j) => rows[j]!);
}

/** Gap of a row to the leader at their last common progress (spec "Věž pořadí"). */
export function gapToLeader(row: RaceRow, leader: RaceRow, ncp: number, times: ReadonlyMap<string, number[]>, t: T): string {
  if (row.id === leader.id) return '';
  if (row.out !== '') return '';
  if (row.ms >= 0 && leader.ms >= 0) return gapText(row.ms - leader.ms);
  const behind = leader.cps - row.cps;
  if (behind >= ncp) return t('raceGapLap', { laps: Math.floor(behind / ncp) });
  const lt = times.get(leader.id)?.[row.cps];
  if (row.cps <= 0 || lt === undefined || row.cpMs < lt) return '';
  return gapText(row.cpMs - lt);
}

/**
 * Names of the computer drivers (spec "Jméno jezdce"): raceAiName, and an adjective already taken
 * by a smaller k moves on to the next free one, so names do not repeat in one race.
 */
export function raceNames(seed: number, ks: readonly number[], adjectives: number, nouns: number): Array<{ adj: number; noun: number }> {
  const a = Math.max(1, adjectives), used = new Set<number>();
  return [...ks].sort((x, y) => x - y).map((k) => {
    const n = raceAiName(seed, k, a, Math.max(1, nouns));
    let adj = n.adj;
    for (let i = 0; i < a && used.has(adj); i++) adj = (adj + 1) % a;
    used.add(adj);
    return { adj, noun: n.noun };
  });
}

export interface PillView {
  pos: number;
  total: number;
  lap: number;
  laps: number;
  ms: number;
  sub: { text: string; cls: string } | null;
  /** Damage 0–1, null without collisions. */
  damage: number | null;
}

export class RaceHud {
  readonly root: HTMLElement;
  private readonly pos = h('span.race-pos', {});
  private readonly lap = h('span.race-lap', {});
  private readonly time = h('span.race-time', {});
  private readonly sub = h('div.race-sub', { hidden: true });
  private readonly dmgFill = h('div', {});
  private readonly dmg = h('div.race-damage', { hidden: true }, this.dmgFill);
  private readonly turnPath = document.createElementNS('http://www.w3.org/2000/svg', 'path');
  private readonly turnDist = h('span', {});
  private readonly turn = h('div.race-turn', { hidden: true });
  readonly tower = h('div', { id: 'race-tower', hidden: true });
  private readonly flash = h('div.pill', { id: 'race-flash', hidden: true });
  private readonly status = h('div.pill', { id: 'race-status', hidden: true });
  private flashS = 0;

  constructor(private readonly t: T, parent: HTMLElement) {
    this.root = h('div', { id: 'race-hud', hidden: true }, h('div.race-pill', {}, this.pos, this.lap, this.time), this.sub, this.dmg);
    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('viewBox', '-20 -20 40 40');
    svg.append(this.turnPath);
    this.turn.append(svg, this.turnDist);
    parent.append(this.root, this.tower, this.turn);
    document.body.append(this.flash, this.status);
  }

  say(text: string, s: number): void {
    this.flash.textContent = text;
    this.flash.hidden = false;
    this.flashS = s;
  }

  setStatus(text: string | null): void {
    this.status.hidden = text === null;
    if (text !== null && this.status.textContent !== text) this.status.textContent = text;
  }

  tick(dt: number): void {
    if (this.flashS > 0 && (this.flashS -= dt) <= 0) this.flash.hidden = true;
  }

  pill(v: PillView | null, text: string | null = null): void {
    this.root.hidden = v === null && text === null;
    if (v === null) {
      this.pos.textContent = '';
      this.lap.textContent = text ?? '';
      this.time.textContent = '';
      this.sub.hidden = true;
      this.dmg.hidden = true;
      return;
    }
    this.pos.textContent = this.t('racePos', { pos: v.pos, total: v.total });
    this.lap.textContent = this.t('raceLap', { lap: Math.min(v.lap + 1, v.laps), laps: v.laps });
    this.time.textContent = raceTime(Math.max(0, v.ms));
    this.sub.hidden = v.sub === null;
    if (v.sub) {
      this.sub.textContent = v.sub.text;
      this.sub.className = `race-sub ${v.sub.cls}`;
    }
    this.dmg.hidden = v.damage === null;
    if (v.damage !== null) this.dmgFill.style.width = `${Math.round(Math.min(1, v.damage) * 100)}%`;
  }

  /** The next turn of the track (spec "Odbočky"); null hides it. */
  turnView(v: { dir: TurnDir; dist: number | null } | null): void {
    this.turn.hidden = v === null;
    if (!v) return;
    this.turn.dataset['dir'] = v.dir;
    this.turnPath.setAttribute('d', turnArrow(v.dir));
    this.turnDist.textContent = v.dist === null ? '' : this.t('raceTurnDist', { m: v.dist });
  }

  /** The order tower (rows already chosen), names by id. */
  towerView(rows: readonly RaceRow[] | null, me: string, name: (r: RaceRow) => string, gap: (r: RaceRow) => string): void {
    this.tower.hidden = rows === null || rows.length === 0;
    if (!rows) return;
    this.tower.replaceChildren(...rows.map((r) => {
      const ai = r.ai >= 0;
      return h(`div.race-row${r.id === me ? '.me' : ''}${r.out !== '' && r.ms < 0 ? '.out' : ''}`, {},
        h('span', {}, String(r.place)), h('span.dot', {}),
        h('span.name', {}, name(r)), ai ? h('span.tag', {}, this.t('raceAiTag')) : h('span', {}),
        h('span.gap', {}, gap(r)));
    }));
  }

  hideAll(): void {
    this.root.hidden = true;
    this.tower.hidden = true;
    this.turn.hidden = true;
    this.setStatus(null);
  }
}

/** The arrow in a 40 × 40 box: a stem from below, a bend in the middle and a head the way to go. */
function turnArrow(dir: TurnDir): string {
  if (dir === 'uturn') return 'M9 16V-3A7 7 0 0 0 -5 -3V8M-12 1L-5 9L2 1';
  const a = (TURN_DEG[dir] * Math.PI) / 180, p = (r: number, b: number): string => `${(r * Math.sin(b)).toFixed(1)} ${(-r * Math.cos(b)).toFixed(1)}`;
  const tx = 14 * Math.sin(a), ty = -14 * Math.cos(a);
  const head = (b: number): string => `${(tx + 10 * Math.sin(b)).toFixed(1)} ${(ty - 10 * Math.cos(b)).toFixed(1)}`;
  return `M0 16V0L${p(14, a)}M${head(a + 2.4)}L${p(14, a)}L${head(a - 2.4)}`;
}

export interface ResultsView {
  title: string;
  rows: RaceRow[];
  me: string;
  name: (r: RaceRow) => string;
  collisions: boolean;
  lines: Array<{ text: string; up?: boolean }>;
  /** Podium colours of the first three rows (car colours). */
  podium: string[];
  podiumS: number;
  onRematch: () => void;
  onDone: () => void;
}

/** The results screen: the podium scene for podium_s (a tap skips), then the table and buttons. */
export function showResults(t: T, v: ResultsView): { el: HTMLElement; close(): void } {
  const canvas = h('canvas.race-podium', {});
  const head = h('h2', {}, t('raceResultsTitle'));
  const table = h('table.race-table', { hidden: true },
    h('tr', {}, h('th', {}, t('raceColPlace')), h('th', {}, t('raceColName')), h('th', {}, t('raceColTime')), h('th', {}, t('raceColBest')),
      v.collisions ? h('th', {}, t('raceColTakedowns')) : null),
    ...v.rows.map((r) => h(`tr${r.id === v.me ? '.me' : ''}`, {},
      h('td', {}, String(r.place)),
      h('td.name', {}, v.name(r), r.ai >= 0 ? ` · ${t('raceAiTag')}` : ''),
      h('td', {}, r.ms >= 0 ? raceTime(r.ms) : outText(t, r)),
      h('td', {}, r.best >= 0 ? raceTime(r.best) : '–'),
      v.collisions ? h('td', {}, String(r.td)) : null)));
  const reward = h('div.race-reward', { hidden: true }, ...v.lines.map((l) => h(`div${l.up ? '.up' : ''}`, {}, l.text)));
  const rematch = h('button.round', { type: 'button', onclick: () => v.onRematch() }, t('raceRematch'));
  const done = h('button.round', { type: 'button', onclick: () => v.onDone() }, t('raceDone'));
  const buttons = h('div.race-buttons', { hidden: true }, rematch, done);
  const el = h('div.race-results', {}, head, h('div', {}, v.title), canvas, table, reward, buttons);
  document.body.append(el);
  let raf = 0;
  const t0 = performance.now();
  const confetti = Array.from({ length: 70 }, (_, i) => ({ x: Math.random(), y: -Math.random(), v: 0.15 + Math.random() * 0.25, c: tokens.colorRaceConfetti[i % tokens.colorRaceConfetti.length]!, r: Math.random() * 6 }));
  const showTable = (): void => {
    table.hidden = reward.hidden = buttons.hidden = false;
    rematch.focus?.();
  };
  const frame = (now: number): void => {
    const s = (now - t0) / 1000;
    drawPodium(canvas, v.podium, s, confetti);
    if (s >= v.podiumS && table.hidden) showTable();
    raf = requestAnimationFrame(frame);
  };
  raf = requestAnimationFrame(frame);
  canvas.addEventListener('click', showTable);
  return {
    el,
    close() {
      cancelAnimationFrame(raf);
      el.remove();
    },
  };
}

function outText(t: T, r: RaceRow): string {
  switch (r.out) {
    case 'gaveup':
      return t('raceOutGaveUp');
    case 'away':
      return t('raceOutAway');
    case 'wrecked':
      return t('raceOutWrecked');
    default:
      return t('raceOutDnf');
  }
}

/** The podium: steps 2-1-3, a car on each (seen from the side), confetti; the view sways a little. */
function drawPodium(c: HTMLCanvasElement, colors: string[], s: number, confetti: Array<{ x: number; y: number; v: number; c: string; r: number }>): void {
  const r = c.getBoundingClientRect();
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  if (c.width !== Math.round(r.width * dpr) || c.height !== Math.round(r.height * dpr)) {
    c.width = Math.max(1, Math.round(r.width * dpr));
    c.height = Math.max(1, Math.round(r.height * dpr));
  }
  const g = c.getContext('2d');
  if (!g) return;
  const w = r.width, hh = r.height;
  g.setTransform(dpr, 0, 0, dpr, 0, 0);
  g.clearRect(0, 0, w, hh);
  // The camera goes round: a gentle sway of the scene.
  const sway = Math.sin(s * 0.9) * w * 0.04;
  const base = hh * 0.92, stepW = w * 0.24;
  const steps = [
    { place: 2, x: w / 2 - stepW * 1.05, hgt: hh * 0.28, col: tokens.colorRaceSilver },
    { place: 1, x: w / 2, hgt: hh * 0.4, col: tokens.colorRaceGold },
    { place: 3, x: w / 2 + stepW * 1.05, hgt: hh * 0.2, col: tokens.colorRaceBronze },
  ];
  for (const st of steps) {
    const x = st.x + sway * (st.place === 1 ? 0.6 : 1);
    g.fillStyle = st.col;
    g.fillRect(x - stepW / 2, base - st.hgt, stepW, st.hgt);
    g.fillStyle = tokens.colorRaceStartDark;
    g.font = `900 ${Math.round(st.hgt * 0.45)}px system-ui, sans-serif`;
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    g.fillText(String(st.place), x, base - st.hgt / 2);
    // The car: body, cabin, two wheels; it bounces in on arrival.
    const col = colors[st.place - 1];
    if (!col) continue;
    const drop = Math.max(0, 1 - s * 1.5) * hh * 0.3;
    const cw = stepW * 0.8, ch = cw * 0.26, cy = base - st.hgt - ch / 2 - 6 - drop;
    g.fillStyle = col;
    g.beginPath();
    g.roundRect(x - cw / 2, cy - ch / 2, cw, ch, ch * 0.3);
    g.fill();
    g.beginPath();
    g.roundRect(x - cw * 0.25, cy - ch * 1.05, cw * 0.48, ch * 0.7, ch * 0.25);
    g.fill();
    g.fillStyle = tokens.colorRaceStartDark;
    for (const k of [-0.3, 0.3]) {
      g.beginPath();
      g.arc(x + k * cw, cy + ch / 2, ch * 0.32, 0, 2 * Math.PI);
      g.fill();
    }
  }
  for (const p of confetti) {
    const y = ((p.y + s * p.v) % 1.1) * hh;
    const x = (p.x * w + Math.sin(s * 2 + p.r) * 8 + sway) % w;
    g.fillStyle = p.c;
    g.save();
    g.translate(x, y);
    g.rotate(s * 3 + p.r);
    g.fillRect(-3, -1.5, 6, 3);
    g.restore();
  }
}
