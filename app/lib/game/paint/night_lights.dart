// Night lights of the world view (specs/world.md "Den a noc"): the player's headlight cone and the
// glow of street lamps. Pure, shared by the painters and the tests (client W: nightLights.ts).

/// Lamp glow radius as a multiple of the lamp's radius.
const double lampGlowScale = 10;

/// Below this gap over the ground (m) a terrain jump does not lift the car (no cone hiding).
const double coneJumpGapM = 0.05;

/// Headlight cone in the car's frame (x forward, y left), [hl] and [hw] the half length and width:
/// a trapezoid from (hl, ±0.6 hw) to (hl + 14 hw, ±4 hw), in drawing order.
List<(double, double)> headlightCone(double hl, double hw) =>
    [(hl, hw * 0.6), (hl + 14 * hw, hw * 4), (hl + 14 * hw, -hw * 4), (hl, -hw * 0.6)];

/// Whether the player's cone shows: at night, for a car with lights (not a scooter or bicycle),
/// and not while the car is in the air (a hop, or a terrain jump: the game passes a lift then).
bool coneShows({required bool night, required bool lights, required bool lifted}) => night && lights && !lifted;

/// A lamp glows at night unless it is knocked down.
bool lampGlows({required bool night, required bool knocked}) => night && !knocked;
