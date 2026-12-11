import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rules_core/rules_core.dart' show IllegalAction;
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart' show Tuning;

/// Engine and tyre sound (specs/audio.md v1); the same cases as web/test/engineAudio.test.ts.
final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
final e = tuning.engineAudio;

AudioAction step(int speedCms, [int throttlePm = 0, int slipCms = 0, bool brake = false, String surface = 'asphalt']) =>
    AudioAction(speedCms: speedCms, throttlePm: throttlePm, slipCms: slipCms, brake: brake, surface: surface);

AudioConfig cfg(String id, String cls, double top) => audioConfig(tuning, engineProfile(tuning, id, cls), top);

const rate = 48000;

Float32List render(EngineProfile p, double s, ({int rpm, int load, int squeal, int rumble}) Function(double t) ctl) {
  final syn = EngineSynth(rate.toDouble(), p, master: e.master, smoothS: e.smoothS)..setVolumes(1, 1);
  final out = Float32List((s * rate).round());
  const block = rate ~/ 60;
  for (var i = 0; i < out.length; i += block) {
    final c = ctl(i / rate);
    syn
      ..set(rpm: c.rpm, load: c.load, shift: 0, squeal: c.squeal, rumble: c.rumble)
      ..render(out, math.min(block, out.length - i), i);
  }
  return out;
}

double rms(Float32List a, [int from = 0, int? to]) {
  final end = to ?? a.length;
  var s = 0.0;
  for (var i = from; i < end; i++) {
    s += a[i] * a[i];
  }
  return math.sqrt(s / (end - from));
}

void main() {
  group('rules (P0, vectors/audio.json)', () {
    test('vectors/audio.json', () {
      expect(AudioRules().specVersion, 1);
      expect(checkVectors(AudioRules()), isEmpty);
    });

    test('config from tuning: the same numbers as web/test/engineAudio.test.ts', () {
      expect(cfg('taxi_metro', 'taxi', 36).toJson(), {
        'gearCms': [1260, 2047, 2719, 3326, 3888],
        'idleRpm': 750,
        'maxRpm': 6000,
        'upLowRpm': 2700,
        'upHighRpm': 5520, //
        'downRpm': 1500,
        'revRpm': 3300,
        'stopCms': 50,
        'loadStepPm': 111,
        'rpmUpStep': 167,
        'rpmDownStep': 250,
        'shiftSteps': 11,
        'slipMinCms': 250, 'slipFullCms': 700, 'squealMinPm': 250, 'brakePm': 600, 'brakeMinCms': 1200, 'attackPm': 278,
        'releasePm': 67,
      });
      expect(cfg('mini_tatu', 'mini', 28).gearCms, [1146, 1861, 2472, 3024]);
      expect(cfg('mini_tatu', 'mini', 28).maxRpm, 5000);
      expect(engineProfile(tuning, 'kolo', 'micro').kind, 'none');
      expect(cfg('kolo', 'micro', 9).gearCms, [972]);
      expect(engineProfile(tuning, 'nope', 'nope').cyl, 6);
    });

    test('every listed car has a valid config', () {
      final r = AudioRules();
      for (final id in [
        'taxi_metro',
        'mini_tatu',
        'lidovka',
        'sedan_sokol',
        'van_dolmus',
        'bus_city',
        'super_lumen',
        'micro_suzume',
        'kolo',
      ]) {
        final car = jsonDecode(File('../../content/cars/$id.json').readAsStringSync()) as Map<String, Object?>;
        expect(
          () => r.initWith(
            audioConfig(
              tuning,
              engineProfile(tuning, id, car['class']! as String),
              (car['top_speed']! as num).toDouble(),
            ),
          ),
          returnsNormally,
          reason: id,
        );
      }
    });

    test('illegal actions and bad configs', () {
      final r = AudioRules();
      final s = r.initWith(cfg('taxi_metro', 'taxi', 36));
      expect(() => r.apply(s, step(0, 1001)), throwsA(isA<IllegalAction>()));
      expect(() => r.apply(s, step(0, -1)), throwsA(isA<IllegalAction>()));
      expect(() => r.apply(s, step(0, 0, -5)), throwsA(isA<IllegalAction>()));
      expect(() => r.apply(s, step(0, 0, 0, false, '')), throwsA(isA<IllegalAction>()));
      expect(() => r.actionFromJson({...step(0).toJson(), 'speedCms': 0.5}), throwsA(isA<IllegalAction>()));
      expect(() => r.actionFromJson({...step(0).toJson(), 'op': 'tick'}), throwsA(isA<IllegalAction>()));
      final good = cfg('taxi_metro', 'taxi', 36).toJson();
      expect(() => r.init({...good, 'gearCms': <int>[]}, 0), throwsArgumentError);
      expect(
        () => r.init({
          ...good,
          'gearCms': [100, 100],
        }, 0),
        throwsArgumentError,
      );
      expect(() => r.init({...good, 'downRpm': good['upLowRpm']}, 0), throwsArgumentError);
      expect(() => r.init({...good, 'idleRpm': good['maxRpm']}, 0), throwsArgumentError);
    });

    test('a 5-gear taxi cruises at city pace in a high gear and revs out under full throttle', () {
      final r = AudioRules();
      var s = r.initWith(cfg('taxi_metro', 'taxi', 36));
      for (var i = 0; i < 300; i++) {
        s = r.apply(s, step(1400, 120));
      }
      expect(s.gear, 4);
      expect(s.rpm, inInclusiveRange(2000, 3000));
      var ups = 0;
      s = r.initWith(r.config);
      for (var v = 0; v <= 3500; v += 10) {
        s = r.apply(s, step(v, 1000));
        if (s.last == 'up') ups++;
      }
      expect(ups, 4);
      expect(s.gear, 5);
    });
  });

  group('in the game (P1)', () {
    test('engineOutput: pause beats duck', () {
      expect(engineOutput(paused: false, hidden: false, talking: false), EngineOutput.play);
      expect(engineOutput(paused: false, hidden: false, talking: true), EngineOutput.duck);
      expect(engineOutput(paused: true, hidden: false, talking: true), EngineOutput.pause);
      expect(engineOutput(paused: false, hidden: true, talking: false), EngineOutput.pause);
    });

    test('device setting: default, broken, clamped', () {
      final d = parseSoundPrefs(null, e);
      expect(d, SoundPrefs(engine: true, engineVolume: e.engineVolume, tyres: true, tyresVolume: e.tyresVolume));
      expect(parseSoundPrefs('{nope', e), d);
      expect(parseSoundPrefs('[]', e), d);
      final p = parseSoundPrefs('{"engine": false, "engineVolume": 3, "tyres": "x", "tyresVolume": -1}', e);
      expect(p, const SoundPrefs(engine: false, engineVolume: 1, tyres: true, tyresVolume: 0));
      expect(parseSoundPrefs(serializeSoundPrefs(p), e), p);
    });

    test('the step action from the car', () {
      AudioAction a({double fwd = 14.237, double accel = 2, bool full = false}) => audioAction(
        forwardSpeed: fwd,
        accel: accel,
        power: 8,
        fullThrottle: full,
        rearSlip: 3.019,
        braking: false,
        surface: 'grass',
      );
      expect(a().toJson(), step(1423, 250, 301, false, 'grass').toJson());
      expect(a(full: true).throttlePm, 1000);
      expect(a(accel: -3).throttlePm, 0);
      expect(a(accel: 20).throttlePm, 1000);
      expect(a(fwd: -2.5).speedCms, -250);
    });
  });

  group('synthesiser (P2)', () {
    final taxi = engineProfile(tuning, 'taxi_metro', 'taxi');

    test('rpm sweep: finite, within ±1, louder with rpm and load', () {
      final out = render(
        taxi,
        2,
        (t) => (rpm: (750 + 5250 * t / 2).round(), load: t < 1 ? 200 : 1000, squeal: 0, rumble: 0),
      );
      var peak = 0.0;
      for (final x in out) {
        expect(x.isFinite, isTrue);
        peak = math.max(peak, x.abs());
      }
      expect(peak, lessThanOrEqualTo(1));
      expect(rms(out, rate * 3 ~/ 2, rate * 2), greaterThan(rms(out, rate ~/ 10, rate ~/ 2)));
    });

    test('golden: the same numbers as web/test/engineAudio.test.ts', () {
      final out = render(
        taxi,
        1,
        (t) => (rpm: (800 + 4000 * t).round(), load: 600, squeal: t > 0.5 ? 800 : 0, rumble: 0),
      );
      expect(rms(out, 0, rate ~/ 2), closeTo(0.0730056304, 5e-6));
      expect(rms(out, rate ~/ 2, rate), closeTo(0.1322962174, 5e-6));
    });

    test('no engine and no slip is silence; slip squeals; rumble off asphalt', () {
      final kolo = engineProfile(tuning, 'kolo', 'micro');
      expect(rms(render(kolo, 0.5, (_) => (rpm: 500, load: 1000, squeal: 0, rumble: 0))), 0);
      expect(rms(render(kolo, 0.5, (_) => (rpm: 0, load: 0, squeal: 1000, rumble: 0))), greaterThan(0.05));
      expect(rms(render(kolo, 0.5, (_) => (rpm: 0, load: 0, squeal: 0, rumble: 1000))), greaterThan(0.01));
    });

    test('electric: silent at rest, a whine when moving', () {
      final ev = engineProfile(tuning, 'super_lumen', 'supersport');
      expect(rms(render(ev, 0.3, (_) => (rpm: 0, load: 0, squeal: 0, rumble: 0))), lessThan(1e-3));
      expect(rms(render(ev, 0.3, (_) => (rpm: 8000, load: 800, squeal: 0, rumble: 0)), rate ~/ 10), greaterThan(0.02));
    });

    test('pause fades to silence', () {
      final syn = EngineSynth(rate.toDouble(), taxi, master: e.master, smoothS: e.smoothS)
        ..setVolumes(1, 1)
        ..set(rpm: 3000, load: 800, shift: 0, squeal: 500, rumble: 0);
      final a = Float32List(rate);
      syn
        ..render(a, a.length)
        ..setRunning(false, e.pauseFadeS)
        ..render(a, a.length);
      expect(syn.silent, isTrue);
      expect(rms(a, rate ~/ 2), lessThan(1e-4));
    });

    test('impact (tank, specs/audio.md "Rána"): a short thump on the tyre branch', () {
      double peak(double tyres) {
        final syn = EngineSynth(rate.toDouble(), taxi, master: e.master, smoothS: e.smoothS)
          ..setVolumes(0, tyres)
          ..set(rpm: 750, load: 0, shift: 0, squeal: 0, rumble: 0);
        final warm = Float32List(rate);
        syn.render(warm, warm.length);
        syn.impact(1);
        final a = Float32List(rate ~/ 2);
        syn.render(a, a.length);
        var p = 0.0;
        for (final x in a) {
          expect(x.isFinite, isTrue);
          p = math.max(p, x.abs());
        }
        // Over after 0.25 s.
        expect(a.sublist(rate * 3 ~/ 10).every((x) => x.abs() < 1e-3), isTrue);
        return p;
      }

      expect(peak(1), greaterThan(0.05));
      expect(peak(1), lessThanOrEqualTo(1));
      expect(peak(0), lessThan(1e-4));
    });

    test('renders far faster than real time (spec "Výkon")', () {
      final syn = EngineSynth(rate.toDouble(), taxi, master: e.master, smoothS: e.smoothS)
        ..setVolumes(1, 1)
        ..set(rpm: 4000, load: 1000, shift: 0, squeal: 700, rumble: 0);
      final a = Float32List(rate * 10);
      final sw = Stopwatch()..start();
      syn.render(a, a.length);
      // ≥ 20× real time even on a slow CI runner (spec: ≥ 100× on a Mac).
      expect(sw.elapsedMilliseconds, lessThan(10000 ~/ 20));
    });
  });
}
