import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/paint/night_lights.dart';

// specs/world.md v1 "Den a noc" (F-003): the player's headlight cone and the lamp glow, as in
// client W (web/test/world.test.ts).

void main() {
  test('headlight cone: trapezoid from (hl, ±0.6 hw) to (hl + 14 hw, ±4 hw)', () {
    expect(headlightCone(2, 1), [(2.0, 0.6), (16.0, 4.0), (16.0, -4.0), (2.0, -0.6)]);
  });

  test('cone only at night, with lights, on the ground', () {
    expect(coneShows(night: true, lights: true, lifted: false), isTrue);
    expect(coneShows(night: false, lights: true, lifted: false), isFalse);
    expect(coneShows(night: true, lights: false, lifted: false), isFalse); // scooter, bicycle
    expect(coneShows(night: true, lights: true, lifted: true), isFalse); // hop or terrain jump
    expect(coneJumpGapM, 0.05);
  });

  test('lamps glow at night unless knocked down, 10× their radius', () {
    expect(lampGlowScale, 10);
    expect(lampGlows(night: true, knocked: false), isTrue);
    expect(lampGlows(night: true, knocked: true), isFalse);
    expect(lampGlows(night: false, knocked: false), isFalse);
  });
}
