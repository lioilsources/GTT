import 'dart:io';

import 'package:drive_core/drive_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/diag/error_log.dart';
import 'package:metropole/diag/error_ui.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/l10n/app_localizations.dart';
import 'package:world_engine/world_engine.dart';

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

Widget _app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ErrorLog (specs/diag.md)', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('diag'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('keeps the last error in last_error.txt and reads it back after a restart', () async {
      final log = ErrorLog(dir: () async => dir, clock: () => DateTime.utc(2026, 12, 5, 7, 30));
      log.record('update', StateError('World has been destroyed'), StackTrace.fromString('#0 a (x.dart:1)\n#1 b'));
      await log.flush();
      final text = File('${dir.path}/last_error.txt').readAsStringSync();
      expect(text, startsWith('[update] 2026-12-05T07:30:00.000Z\nBad state: World has been destroyed\n\n#0 a'));

      final next = ErrorLog(dir: () async => dir);
      await next.load();
      final e = next.last.value!;
      expect(e.source, 'update');
      expect(e.headline, 'Bad state: World has been destroyed');
      expect(e.stack, startsWith('#0 a (x.dart:1)'));
      expect(e.report, text);

      await next.clear();
      expect(next.last.value, isNull);
      expect(File('${dir.path}/last_error.txt').existsSync(), isFalse);
    });

    test('the same error every frame is recorded once; loopFailing follows the frames', () async {
      final log = ErrorLog(dir: () async => dir);
      var notified = 0;
      log.last.addListener(() => notified++);
      final s = StackTrace.current;
      for (var i = 0; i < 5; i++) {
        log.loopError('update', StateError('x'), s);
      }
      expect(notified, 1);
      expect(log.loopFailing.value, isTrue);
      log.loopError('render', StateError('y'), s);
      log.loopOk('update');
      expect(log.loopFailing.value, isTrue, reason: 'render still fails');
      log.loopOk('render');
      expect(log.loopFailing.value, isFalse);
      expect(log.last.value!.source, 'render');
    });
  });

  testWidgets('debug panel section copies the whole report; the banner shows while the loop fails', (tester) async {
    final log = ErrorLog(dir: () async => throw const FileSystemException('none'));
    String? clip;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clip = (call.arguments as Map)['text'] as String;
      return null;
    });
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            LastErrorSection(log: log),
            LoopErrorBanner(log: log),
          ],
        ),
      ),
    );
    expect(find.byKey(const ValueKey('lastErrorNone')), findsOneWidget);
    expect(find.byKey(const ValueKey('loopErrorBanner')), findsNothing);

    log.loopError('update', StateError('boom'), StackTrace.fromString('#0 f (g.dart:3)'));
    await tester.pump();
    expect(find.byKey(const ValueKey('loopErrorBanner')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lastErrorCopy')));
    await tester.pump();
    expect(clip, log.last.value!.report);
    expect(clip, contains('#0 f (g.dart:3)'));

    log.loopOk('update');
    await tester.pump();
    expect(find.byKey(const ValueKey('loopErrorBanner')), findsNothing);
    expect(find.byKey(const ValueKey('lastError')), findsOneWidget, reason: 'the last error stays in the panel');
  });

  group('the game loop survives a throwing frame (NYC pack)', () {
    const root = '../build/packs/nyc/';
    final has = File('${root}manifest.pb').existsSync();

    test('update catches, records and the next frames drive on', () async {
      final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
      await initializeForge2D();
      final src = _FilePack(root);
      final cars = {
        for (final f in Directory('../content/cars').listSync().whereType<File>())
          for (final s in [parseCarSpec(f.readAsStringSync())]) s.id: s,
      };
      final g = MetropoleGame(
        GameAssets(
          city: await City.load(src),
          source: src,
          tuning: tuning,
          car: cars[tuning.cars.startCar]!,
          cars: cars,
          textures: await FacadeTextures.create(),
        ),
      );
      await g.preload();
      var fail = true;
      g.afterUpdate = (_) {
        if (fail) throw StateError('frame bug');
      };
      // An escaping exception would stop Flutter's ticker for good (the iOS "drive stands" bug).
      expect(() => g.update(1 / 60), returnsNormally);
      expect(errorLog.loopFailing.value, isTrue);
      expect(errorLog.last.value!.source, 'update');
      expect(errorLog.last.value!.message, contains('frame bug'));
      fail = false;
      final t0 = g.drive.time;
      g.update(1 / 60);
      expect(errorLog.loopFailing.value, isFalse);
      expect(g.drive.time, greaterThan(t0));
    }, skip: has ? false : 'no NYC pack in build/packs');
  });
}
