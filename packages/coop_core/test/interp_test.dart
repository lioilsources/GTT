import 'dart:convert';
import 'dart:io';

import 'package:coop_core/coop_core.dart';
import 'package:shared_gen/shared_gen.dart';
import 'package:test/test.dart';

final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
final ct = tuning.coop;

/// specs/coop.md "Prokládání" (P1): scenarios/coop/interp_jitter.json in client F.
void main() {
  final sc = jsonDecode(File('../../scenarios/coop/interp_jitter.json').readAsStringSync()) as Map<String, Object?>;
  final inputs = (sc['inputs'] as List).cast<Map<String, Object?>>();
  final r = runScenario(inputs, InterpTuning.of(ct), ct.jumpM);

  test('budget: at most one jump over jump_m a minute at 150 ms jitter and 5 % loss', () {
    expect(inputs.first['jitter_ms'], 150);
    expect(inputs.first['loss'], 0.05);
    expect(r.lost / r.sent, greaterThan(0.03));
    expect(r.jumpsPerMin, lessThanOrEqualTo(1));
  });

  test('scenario metrics within tolerance', () {
    final got = r.toJson();
    for (final e in (sc['expect'] as Map).cast<String, Map>().entries) {
      final value = e.value['value'];
      if (value == null) continue;
      expect((got[e.key]! - (value as num)).abs(), lessThanOrEqualTo(e.value['tol'] as num), reason: e.key);
    }
  });

  test('extrapolates a short gap, fades a longer one, hides after fade_after_ms', () {
    final tr = PeerTrack(InterpTuning.of(ct));
    for (var i = 0; i <= 8; i++) {
      tr.push(PoseIn(x: i * 1.25, y: 0, heading: 0, speed: 10, layer: 0, t: i * 125), 100.0 + i * 125);
    }
    tr.sample(100.0 + 8 * 125, 1 / 60);
    expect(tr.alpha, 1);
    expect(tr.x, closeTo((8 * 125 - ct.interpMs) / 100, 0.05));
    const lastAt = 100.0 + 8 * 125;
    tr.sample(lastAt + ct.interpMs + ct.extrapolateMs / 2, 1 / 60);
    expect(tr.alpha, 1);
    tr.sample(lastAt + ct.interpMs + ct.extrapolateMs + 100, 1 / 60);
    expect(tr.alpha, ct.fadedAlpha);
    tr.sample(lastAt + ct.interpMs + ct.fadeAfterMs + 1, 1 / 60);
    expect(tr.visible, isFalse);
  });

  test('a peer back after more than half the 16-bit clock starts over (v4)', () {
    final tr = PeerTrack(InterpTuning.of(ct));
    tr.push(const PoseIn(x: 0, y: 0, heading: 0, speed: 0, layer: 0, t: 60000), 0);
    tr.push(const PoseIn(x: 5, y: 0, heading: 0, speed: 0, layer: 0, t: 10000), 40000);
    tr.sample(40000.0 + ct.interpMs, 1 / 60);
    expect(tr.visible, isTrue);
    expect(tr.x, closeTo(5, 1e-9));
  });
}
