/**
 * Context buttons for X / Y (specs/gamepad.md "Akce jízdy"): the visible ones in the order Zvednout >
 * Foťák > Bar / Koupit > Zpět na trať > Vypsat závod > Hrát > Přesednout / Garáž > Metro / Trajekt > Na silnici. `ctx1` presses the
 * first, `ctx2` the second (without one the phone opens in the Map app).
 */
export const CTX_ORDER = [
  'booth-answer', // booths: Zvednout
  'photo-open', // photo: Foťák
  'shop-open', // shops: Bar / Koupit
  'race-track', // race: Zpět na trať (specs/raceworld.md)
  'race-announce', // race: Vypsat závod at a start line
  'loop-play', // loop: Hrát
  'car-action', // cars: Přesednout / Garáž
  'travel-metro', // travel: Metro / Trajekt
  'flow-road', // flow: Na silnici
] as const;

/** The slice of a DOM element the pick reads (a fake in tests). */
export interface CtxEl {
  /** Visible only when exactly false (`until-found` counts as hidden). */
  readonly hidden: boolean | string;
  readonly isConnected: boolean;
}

/** The visible context buttons in CTX_ORDER ([byId] = document.getElementById). */
export function visibleCtx<E extends CtxEl>(byId: (id: string) => E | null): E[] {
  const out: E[] = [];
  for (const id of CTX_ORDER) {
    const el = byId(id);
    if (el && el.isConnected && el.hidden === false) out.push(el);
  }
  return out;
}
