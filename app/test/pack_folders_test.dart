// Flutter asset folders are not recursive: every folder of a bundled city pack has to be listed in
// pubspec.yaml, or the app silently misses it. The phone Map (specs/nature.md "mapa v telefonu")
// fills water and parks from the pack's lod/ tiles and the 3D far ring reads them too; without
// `packs/<city>/lod/` the Map showed no water in any city while client W (which serves the whole
// pack) still did.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/phone/map_nature.dart';
import 'package:world_engine/world_engine.dart';

/// Pack subfolders the client reads (specs/citypack.md: chunks/{x}_{y}.pb, lod/{x}_{y}.pb).
const packFolders = ['chunks', 'lod'];

/// Published packs whose manifest lists no lod tiles although the pack carries lod/ (Moscow pack
/// 2447e29ddc84 until b843c3f733af; `citypack validate` now catches it): both clients' Map has no
/// water there until the pack is rebuilt. Remove the city once its new pack is in packs.lock.
const staleLodManifest = <String>{};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final pubspec = File('pubspec.yaml').readAsLinesSync().map((l) => l.trim()).toSet();
  final cities = [
    for (final l in pubspec)
      if (RegExp(r'^- assets/shared/packs/([a-z_]+)/$').firstMatch(l) case final m?) m.group(1)!,
  ];

  test('pubspec.yaml bundles every folder of each bundled city pack', () {
    expect(cities, isNotEmpty);
    final missing = <String>[];
    for (final c in cities) {
      final folders = {...packFolders};
      // A synced pack (metro sync) may carry more folders than the list above.
      final synced = Directory('assets/shared/packs/$c');
      if (synced.existsSync()) {
        for (final d in synced.listSync().whereType<Directory>()) {
          folders.add(d.uri.pathSegments.lastWhere((s) => s.isNotEmpty));
        }
      }
      for (final f in folders) {
        if (!pubspec.contains('- assets/shared/packs/$c/$f/')) missing.add('packs/$c/$f/');
      }
    }
    expect(missing, isEmpty, reason: 'pack folders missing in app/pubspec.yaml');
  });

  // End to end through the asset bundle the app ships: the phone Map gets water for every bundled
  // city. Skipped when the packs are not synced.
  final synced = [
    for (final c in cities)
      if (File('assets/shared/packs/$c/manifest.pb').existsSync()) c,
  ];
  for (final c in synced) {
    test('phone Map of $c has water from the bundled lod tiles', () async {
      final source = AssetPackSource('assets/shared/packs/$c/');
      final city = await City.load(source);
      expect(city.manifest.natureVersion, greaterThan(0));
      if (staleLodManifest.contains(c)) {
        expect(city.manifest.lods, isEmpty, reason: '$c: lods are back, drop it from staleLodManifest');
        return;
      }
      expect(city.manifest.lods, isNotEmpty, reason: '$c: manifest lists no lod tiles');
      final nature = MapNatureSource(city, source)..start();
      final deadline = DateTime.now().add(const Duration(seconds: 20));
      while (nature.water.isEmpty && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      nature.dispose();
      expect(nature.water, isNotEmpty, reason: '$c: no water triangles on the phone Map');
    });
  }
}
