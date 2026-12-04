/**
 * Night lights of the world view (specs/world.md "Den a noc"): the player's headlight cone and the
 * glow of street lamps. Pure, shared by the view and the tests.
 */

/** Lamp glow radius as a multiple of the lamp's radius. */
export const LAMP_GLOW_SCALE = 10;

/** Below this gap over the ground (m) a terrain jump does not hide the cone (as client F). */
export const CONE_JUMP_GAP_M = 0.05;

/**
 * Headlight cone in the car's frame (x forward, y left), hl and hw the half length and width:
 * a trapezoid from (hl, ±0.6 hw) to (hl + 14 hw, ±4 hw), in drawing order a, b, c, d.
 */
export function headlightCone(hl: number, hw: number): [number, number][] {
  return [[hl, hw * 0.6], [hl + 14 * hw, hw * 4], [hl + 14 * hw, -hw * 4], [hl, -hw * 0.6]];
}

/**
 * Whether the cone shows: at night, for a car with lights (not a scooter or bicycle), and not while
 * the car is in the air (hop, or a terrain jump with relief on and a gap of at least CONE_JUMP_GAP_M).
 */
export function coneShows(o: { night: boolean; lights: boolean; hop: boolean; relief: boolean; gap: number }): boolean {
  if (!o.night || !o.lights || o.hop) return false;
  return !(o.relief && o.gap >= CONE_JUMP_GAP_M);
}

/** A lamp glows at night unless it is knocked down. */
export function lampGlows(night: boolean, knocked: boolean): boolean {
  return night && !knocked;
}
