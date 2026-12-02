import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/phone/phone_controller.dart';
import 'package:metropole/radio/radio_audio.dart';
import 'package:metropole/radio/radio_controller.dart';
import 'package:metropole/radio/radio_screen.dart';
import 'package:radio_core/radio_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// Records what the controller asks of the audio output.
class FakeDevice implements RadioDevice {
  final tunes = <int>[];
  final runs = <bool>[];
  double vol = -1;
  int starts = 0;
  final _sys = StreamController<({bool interrupted, bool ducked})>.broadcast();
  void system_(bool interrupted, bool ducked) => _sys.add((interrupted: interrupted, ducked: ducked));

  @override
  Future<bool> start(List<RadioStation> stations, RadioMix mix, int seed, double bufferS) async {
    starts++;
    return true;
  }

  @override
  void tune(int station) => tunes.add(station);
  @override
  void volume(double v) => vol = v;
  @override
  void run(bool on, Duration fade) => runs.add(on);
  @override
  Stream<({bool interrupted, bool ducked})> get system => _sys.stream;
  @override
  Future<void> dispose() async {}
}

/// specs/radio.md (parity F-097) in client F: device setting, play / duck / pause, the HUD cycle,
/// the Radio app.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
  final rt = tuning.radio;

  Future<(RadioController, FakeDevice, Directory)> make([String? stored]) async {
    final dir = await Directory.systemTemp.createTemp('radio');
    if (stored != null) File('${dir.path}/radio.json').writeAsStringSync(stored);
    final dev = FakeDevice();
    final c = RadioController(device: () => dev, dir: () async => dir);
    await c.load();
    c.attach(rt);
    return (c, dev, dir);
  }

  test('the Radio app sits before Settings', () {
    expect(PhoneAppId.values.indexOf(PhoneAppId.radio), PhoneAppId.values.indexOf(PhoneAppId.settings) - 1);
  });

  test('off by default: no audio until the player turns it on', () async {
    final (c, dev, dir) = await make();
    addTearDown(() => dir.delete(recursive: true));
    expect(c.prefs.on, isFalse);
    expect(c.output, isNull);
    await pumpEventQueue();
    expect(dev.starts, 0);
  });

  test('HUD cycle tunes, the setting is stored, pause and duck follow the overlays', () async {
    final (c, dev, dir) = await make();
    addTearDown(() => dir.delete(recursive: true));
    c.cycle();
    await pumpEventQueue();
    expect(dev.starts, 1);
    expect(dev.tunes, [0]);
    expect(dev.runs.last, isTrue);
    expect(dev.vol, rt.volume);
    c.cycle();
    await pumpEventQueue();
    expect(dev.tunes, [0, 1]);
    await c.saved;
    expect(File('${dir.path}/radio.json').readAsStringSync(), contains('"station":"ambient"'));

    c.setContext(['photo'], null);
    expect(c.output, RadioOutput.duck);
    expect(dev.vol, closeTo(rt.volume * rt.duck, 1e-9));
    c.setContext(['phone'], 'map');
    expect(c.output, RadioOutput.pause);
    expect(dev.runs.last, isFalse);
    c.setContext(['phone'], 'radio');
    expect(c.output, RadioOutput.play);
    expect(dev.runs.last, isTrue);
    c.setContext(['tuning'], null);
    expect(c.output, RadioOutput.pause);
    c.setContext(const [], null);
    expect(c.output, RadioOutput.play);
  });

  test('a call pauses, system ducking ducks', () async {
    final (c, dev, dir) = await make('{"on":true,"station":"techno","volume":0.5}');
    addTearDown(() => dir.delete(recursive: true));
    await pumpEventQueue();
    expect(dev.tunes, [2]);
    dev.system_(true, false);
    await pumpEventQueue();
    expect(c.output, RadioOutput.pause);
    dev.system_(false, true);
    await pumpEventQueue();
    expect(c.output, RadioOutput.duck);
    expect(dev.vol, closeTo(0.5 * rt.duck, 1e-9));
    dev.system_(false, false);
    await pumpEventQueue();
    expect(c.output, RadioOutput.play);
  });

  test('a broken setting file is the default', () async {
    final (c, _, dir) = await make('{oops');
    addTearDown(() => dir.delete(recursive: true));
    expect(c.prefs, defaultRadioPrefs(rt, c.ids));
  });

  testWidgets('Radio app: seven stations, a tap tunes and plays, the HUD button cycles with a toast', (tester) async {
    final dev = FakeDevice();
    final c = RadioController(device: () => dev, dir: () async => Directory.systemTemp);
    c.attach(rt);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('cs'),
        supportedLocales: const [Locale('cs'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: Column(
            children: [
              RadioButton(radio: c),
              RadioToast(radio: c),
              Expanded(child: RadioScreen(radio: c)),
            ],
          ),
        ),
      ),
    );
    for (final id in c.ids) {
      expect(find.byKey(ValueKey('radio_$id')), findsOneWidget);
    }
    expect(find.text(tr('cs', MessageKey.radioStationTechno)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('radio_dnb')));
    await tester.pump();
    expect(c.prefs.on, isTrue);
    expect(c.prefs.station, 'dnb');
    expect(find.text(tr('cs', MessageKey.radioStop)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('btn-radio')));
    await tester.pump();
    expect(c.prefs.station, 'synthwave');
    expect(find.byKey(const ValueKey('radio-toast')), findsOneWidget);
    await tester.pump(Duration(milliseconds: (rt.toastS * 1000).round() + 100));
    expect(find.byKey(const ValueKey('radio-toast')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('btn-radio')));
    await tester.pump();
    expect(c.prefs.on, isFalse);
    await tester.pump(const Duration(seconds: 3));
  });
}
