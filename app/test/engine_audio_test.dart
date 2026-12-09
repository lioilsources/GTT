import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/audio/engine_audio.dart';
import 'package:metropole/audio/sound_settings.dart';
import 'package:shared_gen/shared_gen.dart';

/// Records what the controller feeds the output (specs/audio.md "Ve hře", client F).
class FakeEngineDevice implements EngineAudioDevice {
  int starts = 0;
  final runs = <bool>[];
  final chunks = <Float32List>[];
  double queued = 0;
  final _int = StreamController<bool>.broadcast();
  void interrupt(bool on) => _int.add(on);

  @override
  Future<bool> start() async {
    starts++;
    return true;
  }

  @override
  void add(Float32List pcm) {
    chunks.add(Float32List.fromList(pcm));
    queued += pcm.length / 48000;
  }

  @override
  double get queuedS => queued;
  @override
  void run(bool on) => runs.add(on);
  @override
  Stream<bool> get interrupted => _int.stream;
  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());

  EngineAudioFrame frame({
    bool paused = false,
    int steps = 1,
    int speedCms = 1400,
    int throttle = 1000,
    int slip = 0,
  }) => EngineAudioFrame(
    carId: 'taxi_metro',
    carClass: 'taxi',
    topSpeed: 36,
    steps: paused ? 0 : steps,
    paused: paused,
    action: AudioAction(speedCms: speedCms, throttlePm: throttle, slipCms: slip),
  );

  test('drives the P0 module per step and fills the output; pause stops filling', () async {
    final dev = FakeEngineDevice();
    var talking = false;
    final c = EngineAudioController(device: () => dev, dir: () async => Directory.systemTemp, talking: () => talking)
      ..attach(tuning);
    c.frame(frame());
    await Future<void>.delayed(Duration.zero);
    expect(dev.starts, 1);
    for (var i = 0; i < 30; i++) {
      c.frame(frame(steps: 2, slip: 900));
    }
    expect(c.state!.squeal, greaterThan(500));
    expect(c.state!.gear, greaterThan(1));
    expect(c.output, EngineOutput.play);
    expect(dev.chunks, isNotEmpty);
    expect(dev.chunks.any((ch) => ch.any((x) => x.abs() > 0.01)), isTrue);
    talking = true;
    c.frame(frame());
    expect(c.output, EngineOutput.duck);
    talking = false;
    final st = c.state!.toJson();
    c.frame(frame(paused: true));
    expect(c.output, EngineOutput.pause);
    expect(c.state!.toJson(), st, reason: 'paused frames do not step');
    dev.interrupt(true);
    await Future<void>.delayed(Duration.zero);
    c.frame(frame());
    expect(c.output, EngineOutput.pause);
    c.dispose();
  });

  test('a new car is a new P0 state; the audio switch disposes the voice', () async {
    final dev = FakeEngineDevice();
    final c = EngineAudioController(device: () => dev, dir: () async => Directory.systemTemp, talking: () => false)
      ..attach(tuning);
    c.frame(frame());
    await Future<void>.delayed(Duration.zero);
    for (var i = 0; i < 20; i++) {
      c.frame(frame());
    }
    c.frame(
      EngineAudioFrame(
        carId: 'kolo',
        carClass: 'micro',
        topSpeed: 9,
        steps: 1,
        paused: false,
        action: const AudioAction(),
      ),
    );
    expect(c.state!.gear, 1);
    c.suspended = true;
    expect(c.output, isNull);
    c.dispose();
  });

  test('setting changes are stored in sound.json', () async {
    final dir = Directory.systemTemp.createTempSync('sound');
    final c = EngineAudioController(device: FakeEngineDevice.new, dir: () async => dir, talking: () => false)
      ..attach(tuning)
      ..setTyres(false)
      ..setEngineVolume(3);
    await c.saved;
    final stored = parseSoundPrefs(File('${dir.path}/sound.json').readAsStringSync(), tuning.engineAudio);
    expect(stored.tyres, isFalse);
    expect(stored.engine, isTrue);
    expect(stored.engineVolume, 1);
    c.dispose();
  });

  testWidgets('Settings: two rows, a tap on the tyres switch turns the tyres off', (tester) async {
    final c = EngineAudioController(
      device: FakeEngineDevice.new,
      dir: () async => Directory.systemTemp,
      talking: () => false,
    )..attach(tuning);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('cs'),
        supportedLocales: const [Locale('cs'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: SoundSettings(controller: c)),
      ),
    );
    expect(find.text(tr('cs', MessageKey.soundEngine)), findsOneWidget);
    expect(find.text(tr('cs', MessageKey.soundTyres)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sound_tyres_on')));
    await tester.pump();
    expect(c.prefs.tyres, isFalse);
    c.dispose();
  });
}
