import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Flutter asset folders are not recursive: every clip folder of assets/radio/talk.json
/// (specs/radiotalk.md v2, one folder per city) has to be listed in pubspec.yaml, or the host break
/// silently drops out in the app.
void main() {
  test('pubspec.yaml bundles every radio clip folder of talk.json', () {
    final pubspec = File('pubspec.yaml').readAsLinesSync().map((l) => l.trim()).toSet();
    final talk = jsonDecode(File('../assets/radio/talk.json').readAsStringSync()) as Map<String, Object?>;
    final folders = <String>{};
    // The other cities bring their clips in their own bundle (specs/cities.md v5).
    for (final e in (talk['cities'] as Map).entries) {
      if (!pubspec.contains('- assets/shared/packs/${e.key}/')) continue;
      final c = e.value as Map;
      for (final p in [...(c['intros'] as List), ...(c['jokes'] as List)].cast<String>()) {
        folders.add(p.substring(0, p.lastIndexOf('/')));
      }
    }
    expect(folders, isNotEmpty);
    final missing = [for (final f in folders) if (!pubspec.contains('- assets/shared/assets/$f/')) f];
    expect(missing, isEmpty, reason: 'radio folders missing in app/pubspec.yaml');
  });
}
