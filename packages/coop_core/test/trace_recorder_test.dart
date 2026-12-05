import 'dart:io';

import 'package:coop_core/coop_core.dart';
import 'package:shared_gen/shared_gen.dart';
import 'package:test/test.dart';

final ct = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync()).coop;

/// specs/coop.md traces: the recorder of the own drive.
void main() {
  ({double x, double y, double heading, int layer, double speed}) car(double x) =>
      (x: x, y: 0, heading: 0, layer: 0, speed: 10);

  test('the first moving sample after start or a pause does not throw (iOS: drive stood still)', () {
    final r = TraceRecorder(ct);
    expect(() => r.update(1000, car(0)), returnsNormally);
    // A pause ends the part; moving again starts a new one from -infinity again.
    r.update(1000 + ct.traceGapS * 1000 + 100, null);
    expect(() => r.update(1000 + ct.traceGapS * 2000 + 200, car(5)), returnsNormally);
  });

  test('a drive records a part with deltas', () {
    final r = TraceRecorder(ct);
    final step = 1000 / ct.traceHz;
    TracePartOut? out;
    for (var i = 0; i < 400 && out == null; i++) {
      out = r.update(1000 + i * step, car(i * 10 / ct.traceHz));
    }
    expect(out, isNotNull);
    expect(out!.d, isNotEmpty);
    expect(out.d.length % 5, 0);
  });
}
