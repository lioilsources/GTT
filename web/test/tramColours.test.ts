import { describe, expect, it } from 'vitest';

import { tokens } from '../src/gen/tokens';
import { bodyColours } from '../src/render/cockpitBodies';
import { rgba } from '../src/render/palette';
import { tramColours } from '../src/render/tramView';

describe('tram livery per city (specs/trams.md v6)', () => {
  it('Berlin and Rome have their own colours', () => {
    for (const id of ['berlin', 'rome']) {
      expect(tramColours(id)).toEqual({ body: tokens.colorTramsCityBody[id], stripe: tokens.colorTramsCityStripe[id] });
      expect(tramColours(id).body).not.toBe(tokens.colorTramsBody);
    }
  });

  it('every other city keeps the common colours', () => {
    for (const id of ['prague', 'hongkong', '', 'toString']) {
      expect(tramColours(id)).toEqual({ body: tokens.colorTramsBody, stripe: tokens.colorTramsStripe });
    }
  });

  it('the cockpit box has the same body colour, a double-decker keeps its own', () => {
    expect(bodyColours(false, 'berlin').tram).toEqual(rgba(tokens.colorTramsCityBody['berlin']!));
    expect(bodyColours(false).tram).toEqual(rgba(tokens.colorTramsBody));
    expect(bodyColours(true, 'hongkong').tram).toEqual(rgba(tokens.colorTramsDeckerBody));
  });
});
