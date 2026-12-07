import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/paint/trams_painter.dart';
import 'package:world_engine/core.dart';

/// Double-decker tram look (specs/trams.md v4).
void main() {
  final t = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync()).trams;

  test('only cities listed with true draw double-deckers', () {
    expect(tramDecker(t, 'hongkong'), isTrue);
    expect(tramDecker(t, 'prague'), isFalse);
    expect(tramDecker(t, ''), isFalse);
  });

  test('the drawn car is narrower than its body, never wider', () {
    expect(t.deckerWidthFrac, greaterThan(0));
    expect(t.deckerWidthFrac, lessThanOrEqualTo(1));
  });
}
