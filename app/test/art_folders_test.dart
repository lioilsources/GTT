import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Flutter asset folders are not recursive: every art folder the client reads (specs/art.md:
/// cars, postcards, souvenirs, npc, ui, garage) has to be listed in pubspec.yaml, or the app shows
/// the placeholder although the art exists. A city's own folders (`npc/<city>`, `postcards/<city>`)
/// count only for the cities inside the app (`- assets/shared/packs/<city>/`); the others come with
/// the city's download (specs/cities.md v5).
void main() {
  test('pubspec.yaml bundles every art folder the client reads', () {
    final pubspec = File('pubspec.yaml').readAsLinesSync().map((l) => l.trim()).toSet();
    bool bundled(String city) => pubspec.contains('- assets/shared/packs/$city/');
    // A folder of a city that is not inside the app (npc/<city>, postcards/<city>, …).
    bool pending(String rel) {
      final parts = rel.split('/');
      if (parts.length < 2) return false;
      // Cars stay in the app, also the local ones of downloadable cities (specs/cities.md v5).
      if (parts[0] == 'cars') return false;
      return parts[0] != 'garage' && !bundled(parts[1]);
    }

    final missing = <String>[];
    void check(Directory d, String rel) {
      final entries = d.listSync();
      if (entries.any((f) => f is File && f.path.endsWith('.png')) &&
          !pending(rel) &&
          !pubspec.contains('- assets/shared/assets/$rel/')) {
        missing.add(rel);
      }
      for (final sub in entries.whereType<Directory>()) {
        check(sub, '$rel/${sub.uri.pathSegments.lastWhere((s) => s.isNotEmpty)}');
      }
    }

    // ui/app_icon is the launcher icon source, not read at run time.
    for (final root in ['cars', 'postcards', 'souvenirs', 'npc', 'garage']) {
      final d = Directory('../assets/$root');
      if (d.existsSync()) check(d, root);
    }
    // Surface detail maps (specs/style.md v3): cities/<city>/surface only (the colour textures
    // next to it are sources of the maps, not read at run time).
    final cities = Directory('../assets/cities');
    if (cities.existsSync()) {
      for (final c in cities.listSync().whereType<Directory>()) {
        final id = c.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
        final d = Directory('${c.path}/surface');
        if (d.existsSync()) check(d, 'cities/$id/surface');
      }
    }
    expect(missing, isEmpty, reason: 'art folders missing in app/pubspec.yaml');
  });
}
