import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/paint/trams_painter.dart';
import 'package:world_engine/core.dart';

/// Tram livery per city (specs/trams.md v6).
void main() {
  test('Berlin and Rome have their own colours', () {
    for (final id in ['berlin', 'rome']) {
      expect(tramBodyColor(id), Color(Tokens.colorTramsCityBody[id]!));
      expect(tramStripeColor(id), Color(Tokens.colorTramsCityStripe[id]!));
      expect(tramBodyColor(id), isNot(const Color(Tokens.colorTramsBody)));
    }
  });

  test('every other city keeps the common colours', () {
    for (final id in ['prague', 'hongkong', '']) {
      expect(tramBodyColor(id), const Color(Tokens.colorTramsBody));
      expect(tramStripeColor(id), const Color(Tokens.colorTramsStripe));
    }
  });
}
