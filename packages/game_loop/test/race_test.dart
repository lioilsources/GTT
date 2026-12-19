import 'dart:convert';
import 'dart:io';

import 'package:game_loop/game_loop.dart';
import 'package:rules_core/rules_core.dart' show canonical;
import 'package:rules_core/vector_test_support.dart';
import 'package:test/test.dart';

/// vectors/race.json (specs/race.md v1, P0) in client F; RACE_VECTORS=1 forces the replay.
void main() {
  final v = jsonDecode(File('$repoRoot/vectors/race.json').readAsStringSync()) as Map<String, Object?>;
  final force = Platform.environment['RACE_VECTORS'] == '1';
  group('vectors/race.json', skip: !force && !flutterDone('vectors/race.json') ? 'pending in parity.yaml' : null, () {
    test('spec version', () => expect(v['specVersion'], raceSpecVersion));
    for (final c in (v['cases'] as List).cast<Map<String, Object?>>()) {
      test(c['name'] as String, () {
        final got = raceReplay(c);
        final steps = (c['steps'] as List).cast<Map<String, Object?>>();
        for (var i = 0; i < steps.length; i++) {
          expect(canonical(got[i]), canonical(steps[i]['state']), reason: 'step $i ${jsonEncode(steps[i]['action'])}');
        }
      });
    }
  });

  test('a faster level finishes sooner and positions never go back', () {
    final c = (v['cases'] as List).cast<Map<String, Object?>>().firstWhere(
      (c) => (c['name'] as String).startsWith('levels'),
    );
    final cfg = RaceConfig.fromJson((c['config'] as Map).cast());
    final line = RaceLine(cfg.track!, 1);
    RaceDriver drv(int level) => RaceDriver(line, cfg.ai, cfg.derby, cfg.gridRowDm, level, 3, 0, 2, const []);
    final slow = drv(1), fast = drv(5);
    expect(fast.finish(), lessThan(slow.finish()));
    var prev = -1;
    for (var ms = 0; ms < slow.finish() + 1000; ms += 250) {
      final d = slow.at(ms).d;
      expect(d, greaterThanOrEqualTo(prev));
      prev = d;
    }
  });
}
