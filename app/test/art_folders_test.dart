import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Cars whose sprites land in the shared layer next (batch cities8-cars, F-195 to F-202). The branch
/// that adds their pubspec lines empties this set again.
const _awaitedCars = {
  'bus_marchmont',
  'bus_mueggel',
  'coupe_salitre',
  'hatch_briciola',
  'kombi_chenar',
  'micro_moineau',
  'micro_ronzio',
  'mini_canette',
  'mini_fips',
  'sedan_alborz',
  'sedan_ombu',
  'spec_coco',
  'spec_tokek',
  'taxi_alborz',
  'taxi_almendra',
  'taxi_ceibo',
  'taxi_nusa',
  'taxi_panke',
  'taxi_tevere',
  'taxi_wexcombe',
  'van_jacaranda',
  'van_melati',
};

/// Flutter asset folders are not recursive: every art folder the client reads (specs/art.md:
/// cars, postcards, souvenirs, npc, ui, garage) has to be listed in pubspec.yaml, or the app shows
/// the placeholder although the art exists. A city's own folders (`npc/<city>`, `postcards/<city>`,
/// cars tagged only with that city) count once the app bundles the city's pack
/// (`- assets/shared/packs/<city>/`): a new city's art lands in the shared layer before the
/// Flutter branch bundles the city with all its folders (plans/M9_ISTANBUL.md).
void main() {
  test('pubspec.yaml bundles every art folder the client reads', () {
    final pubspec = File('pubspec.yaml').readAsLinesSync().map((l) => l.trim()).toSet();
    bool bundled(String city) => pubspec.contains('- assets/shared/packs/$city/');
    // A folder of a city the app does not bundle yet (npc/<city>, postcards/<city>, …), or of a car
    // that parks only in such cities (cars/<id>, `tags`).
    bool pending(String rel) {
      final parts = rel.split('/');
      if (parts.length < 2) return false;
      if (parts[0] == 'cars') {
        if (_awaitedCars.contains(parts[1])) return true;
        final f = File('../content/cars/${parts[1]}.json');
        if (!f.existsSync()) return false;
        final tags = RegExp(r'"tags":\s*\[([^\]]*)\]').firstMatch(f.readAsStringSync())?.group(1) ?? '';
        final own = [for (final m in RegExp(r'"([a-z_]+)"').allMatches(tags)) m.group(1)!];
        return own.isNotEmpty && own.every((c) => !bundled(c));
      }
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
