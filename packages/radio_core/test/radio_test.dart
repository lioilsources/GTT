import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:radio_core/radio_core.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart';
import 'package:test/test.dart';

// specs/radio.md v1.
void main() {
  final tuning = Tuning.fromYaml(File('$repoRoot/content/tuning.yaml').readAsStringSync());
  final rt = tuning.radio;
  final stations = radioStations(rt);
  final ids = [for (final s in stations) s.id];
  final rules = [for (final s in stations) s.rules];

  group('radio vectors', () {
    test(
      'vectors/radio.json (parity gate)',
      () => expect(checkVectors(RadioRules()), isEmpty),
      skip: !flutterDone('vectors/radio.json') ? 'pending in parity.yaml' : false,
    );
    // Direct replay so the Dart port is checked before parity.yaml flips to done.
    test('vectors/radio.json replay', () {
      final v = jsonDecode(File('$repoRoot/vectors/radio.json').readAsStringSync()) as Map<String, Object?>;
      for (final c in (v['cases'] as List).cast<Map<String, Object?>>()) {
        final got = replayCase(RadioRules(), c);
        final steps = (c['steps'] as List).cast<Map<String, Object?>>();
        for (var i = 0; i < steps.length; i++) {
          expect(canonical(got.states[i]), canonical(steps[i]['state']), reason: '${c['name']} step $i');
        }
      }
    });
  });

  group('radio rules (specs/radio.md P0)', () {
    test('semi() walks the scale and its octaves', () {
      const minor = [0, 2, 3, 5, 7, 8, 10];
      expect([0, 1, 2, 6, 7, 9, 14].map((d) => radioSemi(minor, d)), [0, 2, 3, 10, 12, 15, 24]);
    });

    test('every tuning station is valid and plays a whole song', () {
      final r = RadioRules();
      var s = r.start(rules, 5);
      for (var i = 0; i < stations.length; i++) {
        final st = stations[i].rules;
        s = r.apply(s, RadioAction.tune(i));
        expect(s.bar % st.phrase, 0);
        for (var b = 0; b < st.phrase * st.form.length; b++) {
          s = r.apply(s, const RadioAction.bar());
          expect(st.form, contains(s.mask));
          expect(s.pad, hasLength(st.padTones.length));
        }
      }
    });

    test('rejects an unknown station, op or player', () {
      final r = RadioRules();
      final s = r.start(rules, 1);
      expect(() => r.apply(s, RadioAction.tune(stations.length)), throwsA(isA<IllegalAction>()));
      expect(() => r.apply(s, const RadioAction.tune(-1)), throwsA(isA<IllegalAction>()));
      expect(() => r.actionFromJson({'by': 'player', 'op': 'tune', 'station': 1.5}), throwsA(isA<IllegalAction>()));
      expect(() => r.actionFromJson({'by': 'ai', 'op': 'bar'}), throwsA(isA<IllegalAction>()));
      expect(() => r.actionFromJson({'by': 'player', 'op': 'skip'}), throwsA(isA<IllegalAction>()));
      expect(r.legalActions(s), hasLength(1 + stations.length));
      expect(() => RadioRules().start(const [], 1), throwsArgumentError);
    });
  });

  group('radio in the game (specs/radio.md P2)', () {
    test('seven stations in dial order, every one with texts', () {
      expect(ids, ['minimal', 'ambient', 'techno', 'trance', 'deephouse', 'dnb', 'synthwave']);
      final names = {for (final k in MessageKey.values) k.key};
      for (final id in ids) {
        expect(names, contains(stationNameKey(id)));
        expect(names, contains(stationGenreKey(id)));
      }
    });

    test('plays, ducks and pauses under the overlays of specs/pause.md', () {
      const pausing = ['garage', 'passport', 'about', 'minigame', 'result', 'gallery', 'debug', 'bench', 'intro'];
      for (final k in pausing) {
        expect(radioOutput([k], null), RadioOutput.pause, reason: k);
      }
      for (final k in radioDuckingOverlays) {
        expect(radioOutput([k], null), RadioOutput.duck, reason: k);
      }
      expect(radioOutput(const [], null), RadioOutput.play);
      expect(radioOutput(const ['toast'], null), RadioOutput.play);
      expect(radioOutput(const ['phone'], 'radio'), RadioOutput.play);
      expect(radioOutput(const ['phone'], 'map'), RadioOutput.pause);
      expect(radioOutput(const ['photo', 'minigame'], null), RadioOutput.pause);
      expect(radioOutput(const [], null, hidden: true), RadioOutput.pause);
      expect(radioOutput(const [], null, systemDuck: true), RadioOutput.duck);
    });

    test('device setting round trip and garbage', () {
      final d = parseRadioPrefs(null, rt, ids);
      expect(d, RadioPrefs(on: false, station: 'minimal', volume: rt.volume));
      const p = RadioPrefs(on: true, station: 'dnb', volume: 0.42);
      expect(parseRadioPrefs(serializeRadioPrefs(p), rt, ids), p);
      expect(parseRadioPrefs('{nope', rt, ids), d);
      expect(
        parseRadioPrefs('{"on":true,"station":"polka","volume":7}', rt, ids),
        const RadioPrefs(on: true, station: 'minimal', volume: 1),
      );
    });

    test('the HUD tap: on, next stations, off after the last', () {
      var p = radioHudCycle(parseRadioPrefs(null, rt, ids), ids);
      expect([p.on, p.station], [true, 'minimal']);
      final seen = [p.station];
      for (var i = 1; i < ids.length; i++) {
        seen.add((p = radioHudCycle(p, ids)).station);
      }
      expect(seen, ids);
      p = radioHudCycle(p, ids);
      expect([p.on, p.station], [false, 'minimal']);
    });
  });

  group('radio synthesis (P2)', () {
    const sr = 24000.0;
    final mix = radioMix(rt);
    final ceiling = math.pow(10, mix.ceilingDb / 20);
    ({Float32List l, Float32List r}) render(RadioSynth s, double secs) {
      final n = (secs * sr).round();
      final l = Float32List(n), r = Float32List(n);
      for (var o = 0; o < n; o += 128) {
        s.render(l, r, math.min(128, n - o), o);
      }
      return (l: l, r: r);
    }

    double rms(Float32List a) => math.sqrt(a.fold(0.0, (x, v) => x + v * v) / a.length);

    for (var i = 0; i < 7; i++) {
      test('station $i: 6 s without NaN, under the ceiling, not silent', () {
        final s = RadioSynth(sr, stations, mix, 7)
          ..setVolume(1)
          ..setRunning(true)
          ..tune(i);
        final out = render(s, 6);
        var peak = 0.0;
        for (var k = 0; k < out.l.length; k++) {
          peak = math.max(peak, math.max(out.l[k].abs(), out.r[k].abs()));
        }
        expect(peak.isFinite, isTrue);
        expect(peak, lessThanOrEqualTo(ceiling + 1e-6));
        expect(rms(out.l), greaterThan(0.005));
      });
    }

    test('pause fades to silence and stops the sequencer', () {
      final s = RadioSynth(sr, stations, mix, 3)
        ..setVolume(1)
        ..setRunning(true)
        ..tune(2);
      render(s, 2);
      s.setRunning(false);
      render(s, 0.5);
      final bar = s.state!.bar;
      expect(rms(render(s, 2).l), 0);
      expect(s.state!.bar, bar);
      expect(s.silent, isTrue);
      s.setRunning(true);
      expect(rms(render(s, 1).l), greaterThan(0.005));
    });

    test('a station change cross-fades and leaves one station on air', () {
      final s = RadioSynth(sr, stations, mix, 9)
        ..setVolume(1)
        ..setRunning(true)
        ..tune(0);
      render(s, 1);
      s
        ..tune(3)
        ..tune(5);
      final out = render(s, rt.fadeS + 0.5);
      expect(s.station, 5);
      var jump = 0.0;
      for (var k = 1; k < 240; k++) {
        jump = math.max(jump, (out.l[k] - out.l[k - 1]).abs());
      }
      expect(jump, lessThan(0.5));
    });

    // RADIO_WAV=<dir> writes 20 s of each station (48 kHz) for listening and comparing with W.
    test('offline render', () {
      final dir = Platform.environment['RADIO_WAV'];
      const n = 48000 * 20;
      for (var i = 0; i < stations.length; i++) {
        final s = RadioSynth(48000, stations, mix, 12345 + i)
          ..setVolume(1)
          ..setRunning(true)
          ..tune(i);
        final l = Float32List(n), r = Float32List(n);
        final sw = Stopwatch()..start();
        for (var o = 0; o < n; o += 256) {
          s.render(l, r, math.min(256, n - o), o);
        }
        sw.stop();
        // Spec: synthesis far faster than real time (JIT here; AOT in the app is faster still).
        expect(sw.elapsedMilliseconds, lessThan(20000 ~/ 5));
        if (dir != null) {
          final b = BytesBuilder();
          final h = ByteData(44);
          void str(int o, String s) => s.codeUnits.asMap().forEach((k, c) => h.setUint8(o + k, c));
          str(0, 'RIFF');
          h.setUint32(4, 36 + n * 4, Endian.little);
          str(8, 'WAVEfmt ');
          h.setUint32(16, 16, Endian.little);
          h.setUint16(20, 1, Endian.little);
          h.setUint16(22, 2, Endian.little);
          h.setUint32(24, 48000, Endian.little);
          h.setUint32(28, 48000 * 4, Endian.little);
          h.setUint16(32, 4, Endian.little);
          h.setUint16(34, 16, Endian.little);
          str(36, 'data');
          h.setUint32(40, n * 4, Endian.little);
          b.add(h.buffer.asUint8List());
          final pcm = ByteData(n * 4);
          for (var k = 0; k < n; k++) {
            pcm.setInt16(k * 4, (l[k].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
            pcm.setInt16(k * 4 + 2, (r[k].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
          }
          b.add(pcm.buffer.asUint8List());
          File('$dir/f_${(i + 1).toString().padLeft(2, '0')}_${stations[i].id}.wav').writeAsBytesSync(b.takeBytes());
        }
      }
    });
  });
}
