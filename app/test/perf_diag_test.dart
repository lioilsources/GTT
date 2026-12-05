import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/diag/frame_profile.dart';
import 'package:metropole/diag/perf_switches.dart';

/// specs/diag.md v2: the frame breakdown and the performance switches.
void main() {
  group('FrameProfile', () {
    test('EMA per part, window max, real frame time and physics steps', () {
      final p = FrameProfile(ema: 0.5, windowS: 1);
      p
        ..add(FrameSection.box2d, 4000)
        ..add(FrameSection.peds, 1000)
        ..endFrame(0.1, 6, 4);
      // The first frame seeds the averages.
      expect(p.avgMs[FrameSection.box2d.index], closeTo(4, 1e-9));
      expect(p.frameAvgMs, closeTo(100, 1e-9));
      expect(p.stepsAvg, 6);
      p
        ..add(FrameSection.box2d, 2000)
        ..endFrame(0.05, 2, 2);
      expect(p.avgMs[FrameSection.box2d.index], closeTo(3, 1e-9));
      expect(p.avgMs[FrameSection.peds.index], closeTo(0.5, 1e-9));
      expect(p.substeps, 2);
      // 0.15 s < window: the max column is not rolled yet; one more frame rolls it.
      for (var i = 0; i < 20; i++) {
        p.endFrame(0.05, 1, 2);
      }
      expect(p.maxMs[FrameSection.box2d.index], closeTo(4, 1e-9));
      expect(p.frameMaxMs, closeTo(100, 1e-9));
      expect(p.stepsMax, 6);
      expect(p.ranked().first, FrameSection.box2d);
    });

    test('a discarded (paused) frame leaves the averages alone', () {
      final p = FrameProfile(ema: 0.5)
        ..add(FrameSection.hud, 2000)
        ..endFrame(1 / 60, 1, 4)
        ..add(FrameSection.hud, 50000)
        ..discard()
        ..endFrame(1 / 60, 1, 4);
      expect(p.avgMs[FrameSection.hud.index], closeTo(1, 1e-9));
    });
  });

  group('PerfSwitches', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('perf'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('a switch survives a restart through perf_switches.json', () async {
      final a = PerfSwitches(dir: () async => dir, define: '');
      expect(a.on(PerfSwitch.traffic), isTrue);
      a.set(PerfSwitch.traffic, false);
      a.set(PerfSwitch.radio, false);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final b = PerfSwitches(dir: () async => dir, define: '');
      await b.load();
      expect(b.off, {PerfSwitch.traffic, PerfSwitch.radio});
      b.set(PerfSwitch.traffic, true);
      expect(b.on(PerfSwitch.traffic), isTrue);
    });

    test('PERF_OFF switches off for the run, cannot be turned on, is not stored', () async {
      final a = PerfSwitches(dir: () async => dir, define: 'peds, coop,nonsense');
      expect(a.on(PerfSwitch.peds), isFalse);
      expect(a.forced(PerfSwitch.coop), isTrue);
      a.set(PerfSwitch.peds, true);
      expect(a.on(PerfSwitch.peds), isFalse);
      expect(File('${dir.path}/perf_switches.json').existsSync(), isFalse);
    });

    test('a broken file leaves everything on', () {
      expect(parsePerfSwitches('{'), isEmpty);
      expect(parsePerfSwitches('{"off": ["trees", 3, "x"]}'), {PerfSwitch.trees});
    });
  });
}
