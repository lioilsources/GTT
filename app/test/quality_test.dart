import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/quality.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/quality.md v1 (F-114): FPS windows, settle, drop, raise, relapse, forced level, memory.
void main() {
  final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
  final t = tuning.quality;

  /// Runs [seconds] of frames at [fps] through [q].
  void run(Quality q, double fps, double seconds, {bool measuring = true}) {
    final dt = 1 / fps;
    for (var i = 0; i < (seconds * fps).round(); i++) {
      q.frame(dt, measuring: measuring);
    }
  }

  test('levels map the tuning; full allows everything', () {
    final l = QualityLevel.of(t);
    expect(l, hasLength(3));
    expect(l[2].risograph && l[2].castShadow && l[2].surface && l[2].msaa, isTrue);
    expect(l[2].peds, 1.0);
    expect(l[0].castShadow, isFalse);
    expect(l[0].dpr3d, lessThan(l[2].dpr3d));
  });

  test('a slow window drops one level, settle first, then the next window', () {
    final q = Quality(t, start: 2);
    var changes = 0;
    q.addListener(() => changes++);
    // The settle period is not measured, even when slow.
    run(q, 20, t.settleS * 0.9);
    expect(q.level, 2);
    run(q, 20, t.settleS * 0.1 + t.windowS + 0.1);
    expect(q.level, 1);
    run(q, 20, t.settleS + t.windowS + 0.1);
    expect(q.level, 0);
    run(q, 20, 30);
    expect(q.level, 0, reason: 'never below 0');
    expect(changes, 2);
  });

  test('frames in a pause are not measured', () {
    final q = Quality(t, start: 2);
    run(q, 10, 60, measuring: false);
    expect(q.level, 2);
  });

  test('good windows for up_after_s raise one level; a quick relapse stops raising', () {
    final q = Quality(t, start: 0);
    run(q, 60, t.settleS + t.upAfterS + t.windowS * 2);
    expect(q.level, 1);
    // A drop right after the raise (within relapse_s) ...
    run(q, 20, t.settleS + t.windowS + 0.1);
    expect(q.level, 0);
    // ... and no more raising for the run.
    run(q, 60, t.upAfterS * 4);
    expect(q.level, 0);
  });

  test('a mediocre window breaks the streak of good ones', () {
    final q = Quality(t, start: 1);
    final mid = (t.downFps + t.upFps) / 2;
    run(q, 60, t.settleS + t.upAfterS * 0.8);
    run(q, mid, t.windowS * 1.5);
    run(q, 60, t.upAfterS * 0.5);
    expect(q.level, 1);
  });

  test('a forced level decides nothing and is not stored; Auto returns', () {
    final stored = <int>[];
    final q = Quality(t, start: 2)..onAutoLevel = stored.add;
    q.forced = 0;
    expect(q.effective, 0);
    expect(q.label, 'Q0*');
    expect(q.current.castShadow, isFalse);
    run(q, 20, 20);
    expect(q.level, 2);
    expect(stored, isEmpty);
    q.forced = null;
    run(q, 20, t.settleS + t.windowS + 0.1);
    expect(q.level, 1);
    expect(stored, [1]);
    expect(q.label, 'Q1');
  });

  test('the stored level is the start until auto decides', () {
    final q = Quality(t, start: 2)..restore(1);
    expect(q.level, 1);
    run(q, 20, t.settleS + t.windowS + 0.1);
    expect(q.level, 0);
    q.restore(2);
    expect(q.level, 0, reason: 'auto already decided');
  });

  test('quality.json parsing', () {
    expect(parseQualityLevel('{"level": 1}'), 1);
    expect(parseQualityLevel('{"level": 5}'), isNull);
    expect(parseQualityLevel('nonsense'), isNull);
  });

  test('QualityStore round trip', () async {
    final dir = await Directory.systemTemp.createTemp('quality');
    final s = QualityStore(() async => dir);
    expect(await s.read(), isNull);
    await s.write(0);
    expect(await s.read(), 0);
    await dir.delete(recursive: true);
  });
}
