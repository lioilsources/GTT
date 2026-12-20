/**
 * Overlays with a controller in client W (specs/gamepad.md v2 "Překryvy ovladačem", plan 08 J4 =
 * plan 09 G3): spatial focus in the topmost open overlay, A activates, B goes back one level or
 * closes, Menu closes, L1 / R1 switch tabs, the right stick scrolls.
 *
 * Overlays opt in by marking their root element with [padRoot] (kind = the pause registry kind,
 * specs/pause.md, or a kind outside it for overlays that do not pause, e.g. Spolu sheets) and may
 * attach hooks to the root or to inner elements ([padHooks]) for back levels, tabs, default focus.
 * Markup conventions: `data-pad-close` = the overlay's Close button, `data-pad-main` = the main
 * element, `data-pad-chrome` = chrome that never gets the default focus (phone bar), `data-pad-tab`
 * = a tab button (`.on` / aria-selected = current), `data-pad-section` = a section L1 / R1 jump
 * between, `data-pad-item` = a clickable non-button tile.
 */

import type { GamepadMode } from './rules';

export type NavDir = 'up' | 'down' | 'left' | 'right';
export interface Pt {
  x: number;
  y: number;
}
export interface Box {
  left: number;
  top: number;
  width: number;
  height: number;
}

/**
 * Pure: the candidate nearest to [from] in direction [dir] (screen coordinates, y down), or -1.
 * Score = distance along dir + 2 × cross offset; candidates not ahead in dir are ignored; on a tie
 * the earlier one wins.
 */
export function pickDirection(from: Pt, cands: readonly Pt[], dir: NavDir): number {
  let best = -1;
  let bestScore = Infinity;
  for (let i = 0; i < cands.length; i++) {
    const c = cands[i]!;
    const dx = c.x - from.x, dy = c.y - from.y;
    const along = dir === 'right' ? dx : dir === 'left' ? -dx : dir === 'down' ? dy : -dy;
    if (along <= 0) continue;
    const cross = dir === 'left' || dir === 'right' ? Math.abs(dy) : Math.abs(dx);
    const score = along + 2 * cross;
    if (score < bestScore) {
      best = i;
      bestScore = score;
    }
  }
  return best;
}

/**
 * The module mode from the pause registry (specs/pause.md "Ovladač"): a full-screen minigame =
 * `minigame`; a pausing overlay or an overlay root on screen (Spolu sheets do not pause; the result
 * card after a minigame) = `overlay`; else `drive`.
 */
export function padModeOf(minigame: boolean, paused: boolean, overlayUp: () => boolean): GamepadMode {
  return minigame ? 'minigame' : paused || overlayUp() ? 'overlay' : 'drive';
}

/** Analog controls of one frame: triggers 0..1 past their dead zone, the sum of both sticks (up positive). */
export interface PadAnalog {
  dt: number;
  zoomIn: number;
  zoomOut: number;
  x: number;
  y: number;
}

/** Per-overlay behaviour; every hook is optional (the generic mechanism covers the rest). */
export interface PadHooks {
  /** The element focused on open and on a scope change (null = none). */
  main?(): HTMLElement | null;
  /** A: handled instead of clicking the focused element (true = handled). */
  confirm?(): boolean;
  /** B: one level back (true = handled; false = close the overlay). */
  back?(): boolean;
  /** Close the overlay entirely (B at the top level, Menu). Default: its [data-pad-close]. */
  close?(): void;
  /** L1 / R1 (true = handled). */
  tab?(d: -1 | 1): boolean;
  /** nav_<d> before the spatial move (true = handled). */
  nav?(d: NavDir): boolean;
  /** Takes the triggers and both sticks (the Map, specs/phone.md v11); true = no scroll, no stick focus. */
  analog?(a: PadAnalog): boolean;
  /** A key of the current page (phone app, tab): a change focuses the main element. */
  scope?(): string;
}

const hookMap = new WeakMap<Element, PadHooks>();

/** Marks [el] as the root of an overlay of [kind] (specs/pause.md registry kind) with its hooks. */
export function padRoot<E extends HTMLElement>(el: E, kind: string, hooks: PadHooks = {}): E {
  el.dataset['padRoot'] = kind;
  hookMap.set(el, hooks);
  return el;
}

/** Attaches hooks to an element inside an overlay (a phone app, a sub-page). */
export function padHooks<E extends HTMLElement>(el: E, hooks: PadHooks): E {
  el.dataset['padHooks'] = '';
  hookMap.set(el, hooks);
  return el;
}

const FOCUSABLE = 'button, [tabindex]:not([tabindex="-1"]), input:not([type="hidden"]), select, textarea, a[href], [data-pad-item]';
const ACTIONS: Readonly<Record<string, NavDir>> = { nav_up: 'up', nav_down: 'down', nav_left: 'left', nav_right: 'right' };

export interface PadNavOptions {
  /** The pause registry (open kinds in opening order, specs/pause.md). */
  registry: { readonly kinds: readonly string[] };
  /** Right stick scroll speed at full deflection (px/s). */
  scrollPxS: number;
  doc?: Document;
  /** Element box on screen; default getBoundingClientRect (tests lay elements out themselves). */
  rect?: (el: Element) => Box;
}

/** Focus and actions of the topmost open overlay. One per client. */
export class PadNav {
  private current: HTMLElement | null = null;
  private root: HTMLElement | null = null;
  private scope = '';
  private index = -1;
  private readonly doc: Document;
  private readonly rect: (el: Element) => Box;

  constructor(private readonly o: PadNavOptions) {
    this.doc = o.doc ?? document;
    this.rect = o.rect ?? ((el) => el.getBoundingClientRect());
  }

  /** The element with the controller focus (null = none). */
  get focused(): HTMLElement | null {
    return this.current;
  }

  /** True while an overlay with a pad root is on screen. */
  get active(): boolean {
    return this.top() !== null;
  }

  /** The topmost visible overlay root: the latest opened registry kind first, then the others. */
  top(): HTMLElement | null {
    const roots = [...this.doc.querySelectorAll<HTMLElement>('[data-pad-root]')].filter((r) => this.visible(r));
    if (roots.length === 0) return null;
    const kinds = this.o.registry.kinds;
    for (let i = kinds.length - 1; i >= 0; i--) {
      const mine = roots.filter((r) => r.dataset['padRoot'] === kinds[i]);
      if (mine.length > 0) return mine[mine.length - 1]!;
    }
    const free = roots.filter((r) => !kinds.includes(r.dataset['padRoot'] ?? ''));
    return free[free.length - 1] ?? null;
  }

  /**
   * Once per frame in overlay mode. [manage] = the controller is the active device (otherwise the
   * focus ring is dropped); [ry] the right stick (per mille, up positive), [dt] seconds.
   */
  frame(dt: number, ry: number, manage: boolean): void {
    if (!manage) {
      this.drop();
      return;
    }
    const root = this.top();
    if (!root) {
      this.drop();
      return;
    }
    this.sync(root);
    if (ry !== 0) this.scroll(root, (-ry / 1000) * this.o.scrollPxS * dt);
  }

  /** The analog controls of this frame for the topmost overlay; true when it took them. */
  analog(a: PadAnalog): boolean {
    const root = this.top();
    return !!root && this.chain(root).some((x) => x.analog?.(a) ?? false);
  }

  /** One overlay action of the controller module; true when handled here. */
  action(a: string): boolean {
    const root = this.top();
    if (!root) return false;
    this.sync(root);
    const chain = this.chain(root);
    const dir = ACTIONS[a];
    if (dir) {
      if (!chain.some((x) => x.nav?.(dir))) this.move(root, dir);
      return true;
    }
    switch (a) {
      case 'confirm':
        if (!chain.some((x) => x.confirm?.())) this.current?.click();
        this.after();
        return true;
      case 'back':
        if (chain.some((x) => x.back?.())) this.refocus();
        else this.close(root, chain);
        return true;
      case 'close':
        this.close(root, chain);
        return true;
      case 'tab_prev':
      case 'tab_next': {
        const d = a === 'tab_prev' ? -1 : 1;
        if (chain.some((x) => x.tab?.(d)) || this.defaultTab(root, d)) this.refocus();
        return true;
      }
      default:
        return false;
    }
  }

  // ---------- focus

  private drop(): void {
    this.current?.classList.remove('pad-focus');
    this.current = null;
    this.root = null;
    this.scope = '';
    this.index = -1;
  }

  /** Focus on open, on a scope change and when the focused element went away. */
  private sync(root: HTMLElement): void {
    const chain = this.chain(root);
    const scope = chain.find((x) => x.scope)?.scope?.() ?? '';
    if (root !== this.root || scope !== this.scope) {
      this.root = root;
      this.scope = scope;
      this.focus(root, this.mainOf(root, chain));
      return;
    }
    const cur = this.current;
    if (cur && root.contains(cur) && this.focusable(cur)) {
      this.adoptNative(root);
      return;
    }
    // Rebuilt in place (a purchase, a reply): the main element when the overlay names one, else
    // the element at the same position.
    const named = chain.find((x) => x.main);
    if (named) return this.focus(root, named.main!());
    const list = this.focusables(root);
    this.focus(root, list.length ? list[Math.min(Math.max(this.index, 0), list.length - 1)]! : null);
  }

  /** Keyboard Tab or a mouse click moved the native focus inside the overlay: follow it. */
  private adoptNative(root: HTMLElement): void {
    const a = this.doc.activeElement as HTMLElement | null;
    if (a && a !== this.current && a !== this.doc.body && root.contains(a) && this.focusable(a)) this.focus(root, a);
  }

  private refocus(): void {
    this.root = null;
    const root = this.top();
    if (root) this.sync(root);
    else this.drop();
  }

  /** After A: an action may have closed the overlay or replaced its content. */
  private after(): void {
    const root = this.top();
    if (!root) this.drop();
    else this.sync(root);
  }

  private focus(root: HTMLElement, el: HTMLElement | null): void {
    if (this.current !== el) this.current?.classList.remove('pad-focus');
    this.current = el;
    if (!el) {
      this.index = -1;
      return;
    }
    el.classList.add('pad-focus');
    this.index = this.focusables(root).indexOf(el);
    try {
      el.focus({ preventScroll: true });
      el.scrollIntoView?.({ block: 'nearest', inline: 'nearest' });
    } catch {
      // Detached or not focusable in this environment: the class still marks it.
    }
  }

  private mainOf(root: HTMLElement, chain: PadHooks[]): HTMLElement | null {
    const named = chain.find((x) => x.main);
    if (named) return named.main!();
    const list = this.focusables(root);
    return list.find((e) => e.hasAttribute('data-pad-main'))
      ?? list.find((e) => !e.closest('[data-pad-chrome], [data-pad-close]'))
      ?? list[0]
      ?? null;
  }

  private move(root: HTMLElement, dir: NavDir): void {
    const cur = this.current;
    if (!cur) return this.focus(root, this.mainOf(root, this.chain(root)));
    // A slider takes left / right as its value.
    if (cur instanceof HTMLInputElement && cur.type === 'range' && (dir === 'left' || dir === 'right')) {
      const num = (v: string, d: number): number => (v === '' || !Number.isFinite(Number(v)) ? d : Number(v));
      const step = num(cur.step, 1) || 1;
      const v = num(cur.value, 0) + (dir === 'right' ? step : -step);
      cur.value = String(Math.min(num(cur.max, 100), Math.max(num(cur.min, 0), v)));
      cur.dispatchEvent(new Event('input', { bubbles: true }));
      cur.dispatchEvent(new Event('change', { bubbles: true }));
      return;
    }
    const list = this.focusables(root).filter((e) => e !== cur);
    const i = pickDirection(this.centre(cur), list.map((e) => this.centre(e)), dir);
    if (i >= 0) this.focus(root, list[i]!);
  }

  private centre(el: Element): Pt {
    const r = this.rect(el);
    return { x: r.left + r.width / 2, y: r.top + r.height / 2 };
  }

  // ---------- close, tabs, scroll

  private close(root: HTMLElement, chain: PadHooks[]): void {
    const hook = chain.find((x) => x.close);
    if (hook) hook.close!();
    else {
      const btn = [...root.querySelectorAll<HTMLElement>('[data-pad-close]')].find((e) => this.focusable(e));
      // A card without a Close button is confirmed with its main button (specs/gamepad.md v2).
      (btn ?? this.mainOf(root, chain))?.click();
    }
    this.refocus();
  }

  private defaultTab(root: HTMLElement, d: -1 | 1): boolean {
    const tabs = [...root.querySelectorAll<HTMLElement>('[data-pad-tab]')].filter((e) => this.focusable(e));
    if (tabs.length > 1) {
      const on = tabs.findIndex((e) => e.classList.contains('on') || e.getAttribute('aria-selected') === 'true');
      tabs[(Math.max(on, 0) + d + tabs.length) % tabs.length]!.click();
      return true;
    }
    const sections = [...root.querySelectorAll<HTMLElement>('[data-pad-section]')].filter((e) => this.visible(e));
    if (sections.length < 2) return false;
    const at = this.current ? sections.findIndex((s) => s.contains(this.current)) : -1;
    // Jump to the next section that has something to focus; one without just scrolls into view.
    for (let i = at + d; i >= 0 && i < sections.length; i += d) {
      const first = this.focusables(sections[i]!)[0];
      if (first) {
        this.focus(root, first);
        return false;
      }
    }
    const s = sections[Math.min(Math.max(at + d, 0), sections.length - 1)];
    s?.scrollIntoView?.({ block: 'start' });
    return false;
  }

  private scroll(root: HTMLElement, dy: number): void {
    const can = (e: HTMLElement): boolean => e.scrollHeight > e.clientHeight + 1;
    let el: HTMLElement | null = this.current;
    while (el && el !== root && !can(el)) el = el.parentElement;
    if (!el || !can(el)) el = can(root) ? root : [...root.querySelectorAll<HTMLElement>('*')].find((e) => can(e) && this.visible(e)) ?? null;
    if (el) el.scrollTop += dy;
  }

  // ---------- helpers

  /** Hooks from the deepest hooked element up to the root. */
  private chain(root: HTMLElement): PadHooks[] {
    const inner = [...root.querySelectorAll<HTMLElement>('[data-pad-hooks]')].filter((e) => this.visible(e)).reverse();
    return [...inner, root].map((e) => hookMap.get(e)).filter((x): x is PadHooks => !!x);
  }

  private focusables(root: HTMLElement): HTMLElement[] {
    const list = [...root.querySelectorAll<HTMLElement>(FOCUSABLE)];
    if (root.matches('[data-pad-item]')) list.unshift(root);
    return list.filter((e) => this.focusable(e));
  }

  private focusable(e: HTMLElement): boolean {
    if ((e as HTMLButtonElement).disabled) return false;
    return this.visible(e);
  }

  visible(e: HTMLElement): boolean {
    if (!e.isConnected) return false;
    for (let x: HTMLElement | null = e; x; x = x.parentElement) {
      if (x.hidden || x.style.display === 'none' || x.style.visibility === 'hidden') return false;
    }
    const r = this.rect(e);
    return r.width > 0 || r.height > 0;
  }
}
