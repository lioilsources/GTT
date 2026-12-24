import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:shared_gen/shared_gen.dart';

/// The painted facades of the cities that ship inside the app are listed in pubspec.yaml: without the
/// line the city silently keeps the old windows (specs/citylook.md v3).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final c in [CityId.nyc, CityId.prague]) {
    test('${c.id}: the facade atlas is in the app', () async {
      for (final f in ['layout.json', 'day.webp', 'night.webp']) {
        final d = await rootBundle.load('${GameAssets.shared}assets/cities/${c.id}/facade/$f');
        expect(d.lengthInBytes, greaterThan(500), reason: f);
      }
    });
  }
}
