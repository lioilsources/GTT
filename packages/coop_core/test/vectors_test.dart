import 'dart:convert';
import 'dart:io';

import 'package:coop_core/coop_core.dart';
import 'package:rules_core/rules_core.dart' show canonical;
import 'package:rules_core/vector_test_support.dart';
import 'package:test/test.dart';

/// vectors/coop.json (specs/coop.md v7, P0): every op of the spec in client F.
void main() {
  final v = jsonDecode(File('../../vectors/coop.json').readAsStringSync()) as Map<String, Object?>;
  final force = Platform.environment['COOP_VECTORS'] == '1';
  group(
    'vectors/coop.json',
    skip: !force && !flutterDone('vectors/coop.json') ? 'pending in parity.yaml' : null,
    () {
      test('spec version', () => expect(v['specVersion'], coopSpecVersion));
      for (final c in (v['cases'] as List).cast<Map<String, Object?>>()) {
        test(c['name'] as String, () {
          final got = coopReplay(c);
          final steps = (c['steps'] as List).cast<Map<String, Object?>>();
          for (var i = 0; i < steps.length; i++) {
            expect(canonical(got[i]), canonical(steps[i]['state']), reason: 'step $i ${jsonEncode(steps[i]['action'])}');
          }
        });
      }
    },
  );
}
