import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/firstrun/intro_card.dart';
import 'package:metropole/firstrun/intro_gate.dart';
import 'package:metropole/firstrun/intro_store.dart';
import 'package:metropole/firstrun/load_progress.dart';
import 'package:metropole/game/pause.dart';
import 'package:metropole/l10n/app_localizations.dart';
import 'package:metropole/main.dart';
import 'package:shared_gen/shared_gen.dart';
import 'package:world_engine/core.dart' show PackSource, chunkPath;

class _Bytes implements PackSource {
  final Map<String, int> sizes;
  _Bytes(this.sizes);

  @override
  Future<Uint8List> read(String path) async {
    final n = sizes[path];
    if (n == null) throw StateError('missing $path');
    return Uint8List(n);
  }
}

/// Window order of a 3×3 ring around (0, 0) plus one chunk further out.
const _wanted = [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1), (2, 0)];

Widget _app(Widget child, {Locale locale = const Locale('en')}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: Stack(children: [child])),
);

void main() {
  group('loading progress (specs/firstrun.md "Postup stahování", F)', () {
    test('0 until the first chunks are announced, then floor(99 · read / total)', () {
      final shown = <int>[];
      final p = LoadProgress(onChange: shown.add);
      p.read('manifest.pb', 100);
      p.read('graph.pb', 300);
      expect(p.percent, 0, reason: 'the total is not known before the chunks');
      expect(p.totalKnown, isFalse);
      p.announceChunks(_wanted, {for (final (x, y) in _wanted) chunkPath(x, y): 100});
      // 400 of 400 + 9 · 100.
      expect(p.percent, 99 * 400 ~/ 1300);
      for (final (x, y) in _wanted.take(9)) {
        p.read(chunkPath(x, y), 100);
      }
      expect(p.percent, 99);
      expect(shown, [30, 38, 45, 53, 60, 68, 76, 83, 91, 99]);
    });

    test('only the pack files and the first 9 chunks count; reads count once', () {
      final p = LoadProgress();
      p.read('manifest.pb', 100);
      p.read('models.pb', 100000);
      p.announceChunks(_wanted, {for (final (x, y) in _wanted) chunkPath(x, y): 100});
      expect(p.percent, 99 * 100 ~/ 1000);
      p.read(chunkPath(2, 0), 5000); // 10th chunk of the window: streaming, not the first frame
      p.read('manifest.pb', 100);
      expect(p.percent, 9);
      p.read(chunkPath(0, 0), 100);
      expect(p.percent, 99 * 200 ~/ 1000);
    });

    test('never goes down and stops after the first frame', () {
      final p = LoadProgress();
      p.read('graph.pb', 900);
      p.announceChunks(_wanted.take(1), {chunkPath(0, 0): 100});
      expect(p.percent, 89);
      // A chunk larger than announced does not grow the total; the percent caps at 99.
      p.read(chunkPath(0, 0), 400);
      expect(p.percent, 99);
      final q = LoadProgress();
      q.announceChunks(_wanted.take(2), {chunkPath(0, 0): 100, chunkPath(1, 0): 100});
      q.read(chunkPath(0, 0), 100);
      expect(q.percent, 49);
      q.stop();
      q.read(chunkPath(1, 0), 100);
      expect(q.percent, 49);
    });

    test('a missing chunk size counts as 0, an empty total stays at 0', () {
      final p = LoadProgress();
      p.announceChunks(_wanted.take(1), const {});
      expect(p.percent, 0);
    });

    test('ProgressSource reports each completed read; failed reads do not count', () async {
      final p = LoadProgress();
      final s = ProgressSource(_Bytes({'manifest.pb': 50, 'graph.pb': 50, chunkPath(0, 0): 100}), p);
      await s.read('manifest.pb');
      await s.read('graph.pb');
      await expectLater(s.read('trams.pb'), throwsStateError);
      p.announceChunks(_wanted.take(1), {chunkPath(0, 0): 100});
      expect(p.percent, 49);
      expect((await s.read(chunkPath(0, 0))).length, 100);
      expect(p.percent, 99);
    });
  });

  group('intro card store (specs/firstrun.md "Úvodní karta")', () {
    setUp(() => FileIntroStore.closedThisRun = false);

    test('parseIntro and shouldShowIntro', () {
      expect(parseIntro('{"intro":1}'), isTrue);
      expect(parseIntro('{"intro":0}'), isFalse);
      expect(parseIntro('nope'), isFalse);
      expect(shouldShowIntro(skip: false, seen: false), isTrue);
      expect(shouldShowIntro(skip: false, seen: true), isFalse);
      expect(shouldShowIntro(skip: true, seen: false), isFalse);
    });

    test('intro.json: not seen, then remembered on the device', () async {
      final dir = await Directory.systemTemp.createTemp('intro');
      addTearDown(() => dir.delete(recursive: true));
      final s = FileIntroStore(() async => dir);
      expect(await s.seen(), isFalse);
      await s.remember();
      FileIntroStore.closedThisRun = false;
      expect(await FileIntroStore(() async => dir).seen(), isTrue);
      expect(File('${dir.path}/intro.json').readAsStringSync(), '{"intro":1}');
    });

    test('a store that cannot be read shows the card; one that cannot be written keeps the run going', () async {
      final s = FileIntroStore(() async => throw const FileSystemException('blocked'));
      expect(await s.seen(), isFalse);
      await s.remember();
      // Closed in this run: a city switch does not bring it back.
      expect(await s.seen(), isTrue);
    });

    test('the open card pauses the game; closing remembers it and resumes', () async {
      final store = MemoryIntroStore();
      final overlays = OverlayRegistry();
      final gate = IntroGate(store, overlays)..open();
      expect(overlays.isPaused, isTrue);
      expect(overlays.isOpen(GameOverlay.intro), isTrue);
      expect(gate.close(CityId.tokyo), CityId.tokyo);
      expect(overlays.isPaused, isFalse);
      expect(store.closed, isTrue);
      expect(gate.close(CityId.prague), isNull, reason: 'closes once');
    });
  });

  group('intro card widget', () {
    testWidgets('title, three control lines, a button per CityId with the current one highlighted, Go', (tester) async {
      await tester.pumpWidget(_app(IntroCard(current: CityId.prague, onClose: (_) {})));
      await tester.pumpAndSettle();
      final l = lookupAppLocalizations(const Locale('en'));
      for (final t in [l.introTitle, l.introLine1, l.introLine2, l.introLine3, l.introCity, l.introGo]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      for (final c in CityId.values) {
        expect(find.text(c.name), findsOneWidget);
        final m = tester.widget<Material>(find.byKey(ValueKey('introCity:${c.id}')));
        final side = (m.shape! as RoundedRectangleBorder).side;
        expect(side.color, c == CityId.prague ? const Color(Tokens.colorUiRoute) : side.color);
        expect(side.style, c == CityId.prague ? BorderStyle.solid : BorderStyle.none, reason: c.id);
      }
    });

    testWidgets('Czech texts come from i18n', (tester) async {
      await tester.pumpWidget(_app(IntroCard(current: CityId.nyc, onClose: (_) {}), locale: const Locale('cs')));
      await tester.pumpAndSettle();
      final l = lookupAppLocalizations(const Locale('cs'));
      expect(find.text(l.introTitle), findsOneWidget);
      expect(find.text(l.introGo), findsOneWidget);
    });

    for (final (label, key, expected) in [
      ('Go stays', 'introGo', null),
      ('the current city stays', 'introCity:nyc', null),
      ('another city switches', 'introCity:tokyo', CityId.tokyo),
    ]) {
      testWidgets('$label, closing once', (tester) async {
        final got = <CityId?>[];
        await tester.pumpWidget(_app(IntroCard(current: CityId.nyc, onClose: got.add)));
        await tester.pumpAndSettle();
        // The card scrolls: with seven cities (Rio, Hong Kong) Go sits below the test viewport.
        await tester.ensureVisible(find.byKey(ValueKey(key)));
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.ensureVisible(find.byKey(const ValueKey('introGo')));
        await tester.tap(find.byKey(const ValueKey('introGo')));
        expect(got, [expected]);
      });
    }

    testWidgets('slots for extra lines and city notes (Spolu, v2)', (tester) async {
      await tester.pumpWidget(_app(IntroCard(
        current: CityId.nyc,
        onClose: (_) {},
        extraLines: const [Text('extra line')],
        cityNote: (c) => c == CityId.tokyo ? const Text('note') : null,
      )));
      await tester.pumpAndSettle();
      expect(find.text('extra line'), findsOneWidget);
      expect(find.text('note'), findsOneWidget);
    });

    testWidgets('the loading screen shows the download percent text', (tester) async {
      await tester.pumpWidget(const MetropoleApp(city: CityId.prague));
      await tester.pump();
      final l = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l.loadingProgress(CityId.prague.name, 0)), findsOneWidget);
    });
  });
}
