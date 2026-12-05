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
    // v2: the CPU guard first, then levels 0–2.
    final l = QualityLevel.of(t);
    expect(l, hasLength(4));
    expect(l[3].risograph && l[3].castShadow && l[3].surface && l[3].msaa, isTrue);
    expect(l[3].peds, 1.0);
    expect(l[1].castShadow, isFalse);
    expect(l[1].dpr3d, lessThan(l[3].dpr3d));
    // v2 CPU items: full is the drive spec (6 steps, drive.substeps), lower levels spend less.
    expect(l[3].maxSteps, 6);
    expect(l[3].substeps, tuning.drive.substeps);
    expect(l[1].maxSteps, lessThan(l[3].maxSteps));
    expect(l[0].maxSteps, lessThanOrEqualTo(l[1].maxSteps));
    expect(l[0].peds, 0);
    expect(l[1].pedsEvery, greaterThan(1));
  });

  test('v2: below guard_fps at level 0 the CPU guard comes on (Q0!), stored as 0; it lifts again', () {
    final stored = <int>[];
    final q = Quality(t, start: 0)..onAutoLevel = stored.add;
    run(q, 30, t.settleS + t.windowS * 3);
    expect(q.guard, isFalse, reason: '30 fps is slow but above guard_fps');
    run(q, 10, t.settleS + t.windowS + 0.2);
    expect(q.guard, isTrue);
    expect(q.label, 'Q0!');
    expect(q.current.maxSteps, t.guard.maxSteps);
    expect(stored, [0]);
    run(q, 10, 30);
    expect(q.effective, Quality.guardLevel, reason: 'never below the guard');
    run(q, 60, t.settleS + t.upAfterS + t.windowS * 2);
    expect(q.effective, 0);
  });

  test('v2: a forced level never shows the guard', () {
    final q = Quality(t, start: 0)..forced = 0;
    run(q, 5, 30);
    expect(q.guard, isFalse);
    expect(q.label, 'Q0*');
  });

  test('a slow window drops one level, settle first, then the next window', () {
    final q = Quality(t, start: 2);
    var changes = 0;
    q.addListener(() => changes++);
    // The settle period is not measured, even when slow.
    run(q, 25, t.settleS * 0.9);
    expect(q.level, 2);
    run(q, 25, t.settleS * 0.1 + t.windowS + 0.1);
    expect(q.level, 1);
    run(q, 25, t.settleS + t.windowS + 0.1);
    expect(q.level, 0);
    run(q, 25, 30);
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
    run(q, 25, t.settleS + t.windowS + 0.1);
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
    run(q, 25, 20);
    expect(q.level, 2);
    expect(stored, isEmpty);
    q.forced = null;
    run(q, 25, t.settleS + t.windowS + 0.1);
    expect(q.level, 1);
    expect(stored, [1]);
    expect(q.label, 'Q1');
  });

  test('the stored level is the start until auto decides', () {
    final q = Quality(t, start: 2)..restore(1);
    expect(q.level, 1);
    run(q, 25, t.settleS + t.windowS + 0.1);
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
