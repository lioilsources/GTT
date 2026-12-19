import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drive_core/drive_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show Rot, Vector2;
import 'package:game_loop/game_loop.dart';
import 'package:metropole/game/game_settings.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/l10n/app_localizations.dart';
import 'package:metropole/loop/loop_controller.dart';
import 'package:metropole/loop/save_store.dart';
import 'package:metropole/phone/phone_controller.dart';
import 'package:metropole/race/race_controller.dart';
import 'package:metropole/race/race_cups.dart';
import 'package:metropole/ui/garage_sheet.dart';
import 'package:metropole/ui/passport.dart' show passportSections;
import 'package:world_engine/world_engine.dart';

/// Race trophies in client F (specs/racecups.md v1, F-232): cups and the podium photo drawn by
/// code, a won race adds the cup, the photo and the trophy lines, the Passport page "Závody" and
/// the shelf section. The race part needs `build/packs/nyc/races.pb`. `RACE_CUPS_PNG=<dir>` writes
/// PNGs of the page, the shelf and the photo.

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

class _MemStore implements SaveStore {
  final Map<String, Map<String, Object?>> saved = {};
  @override
  Future<Object?> read(String cityId) async => saved[cityId];
  @override
  Future<void> write(String cityId, Map<String, Object?> save) async => saved[cityId] = save;
}

final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
final _png = Platform.environment['RACE_CUPS_PNG'];

Future<void> _loadFonts() async {
  const dir = '/bin/cache/artifacts/material_fonts/';
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final l = FontLoader('Roboto');
  for (final f in ['Roboto-Regular.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']) {
    final file = File('$root$dir$f');
    if (file.existsSync()) l.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await l.load();
}

Widget _app(Widget body) => MaterialApp(
  locale: const Locale('cs'),
  theme: ThemeData(fontFamily: 'Roboto'),
  localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(backgroundColor: const Color(Tokens.colorUiSheet), body: body),
);

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  if (_png == null) return;
  await tester.pump();
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$_png/$name')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<int> _countColor(CustomPainter p, Size size, int argb) async {
  final rec = ui.PictureRecorder();
  p.paint(Canvas(rec), size);
  final img = await rec.endRecording().toImage(size.width.toInt(), size.height.toInt());
  final data = (await img.toByteData())!;
  var n = 0;
  final r = (argb >> 16) & 0xFF, g = (argb >> 8) & 0xFF, b = argb & 0xFF;
  for (var i = 0; i < data.lengthInBytes; i += 4) {
    if (data.getUint8(i) == r && data.getUint8(i + 1) == g && data.getUint8(i + 2) == b) n++;
  }
  return n;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a gold cup is filled, an empty cup only an outline', () async {
    expect(await _countColor(const RaceCupPainter(1), const Size(40, 50), Tokens.colorRaceGold), greaterThan(200));
    expect(await _countColor(const RaceCupPainter(0), const Size(40, 50), Tokens.colorRaceGold), 0);
    expect(await _countColor(const RaceCupPainter(3), const Size(40, 50), Tokens.colorRaceBronze), greaterThan(200));
  });

  test('the podium photo draws the steps and the same confetti for the same time', () async {
    const card = PodiumCard(t: 1800000000, city: 'nyc', track: 'nyc_midtown', place: 2, cars: [0xFF9AA5B1, 0xFFF4C430, 0xFF9AA5B1]);
    final silver = await _countColor(PodiumPhotoPainter(card, 40), const Size(360, 240), Tokens.colorRaceSilver);
    expect(silver, greaterThan(2000));
    expect(await _countColor(PodiumPhotoPainter(card, 40), const Size(360, 240), Tokens.colorRaceSilver), silver);
  });

  final has = File('../build/packs/nyc/races.pb').existsSync();
  group('nyc', skip: has ? null : 'no nyc races.pb (citypack pull nyc)', () {
    late GameAssets assets;
    setUpAll(() async {
      await initializeForge2D();
      await _loadFonts();
      final src = _FilePack('../build/packs/nyc/');
      final cars = {
        for (final f in Directory('../content/cars').listSync().whereType<File>())
          for (final s in [parseCarSpec(f.readAsStringSync())]) s.id: s,
      };
      assets = GameAssets(
        city: await City.load(src),
        source: src,
        tuning: tuning,
        car: cars[tuning.cars.startCar]!,
        cars: cars,
        textures: await FacadeTextures.create(),
      );
    });

    testWidgets('a won race: cup, photo, trophy lines, Passport page and shelf', (tester) async {
      tester.view
        ..physicalSize = const Size(393 * 2, 1400 * 2)
        ..devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      late RaceController race;
      late GameSettings settings;
      final store = _MemStore();
      await tester.runAsync(() async {
        final g = MetropoleGame(assets);
        await g.preload();
        final phone = PhoneController(g, feedSeed: 1)..onToRoad = () {};
        final loop = LoopController(
          g,
          phone,
          store: store,
          npc: null,
          saved: null,
          settingsGet: () => (scheme: 'a', night: false),
          settingsSet: (_) {},
        );
        final dir = await Directory.systemTemp.createTemp('race_cups');
        settings = GameSettings(dir: () async => dir);
        race = RaceController(g, phone, loop, settings: settings)..locale = 'cs';
        race.tracks = await RaceController.loadTracks(g);
      });
      addTearDown(race.dispose);
      expect(passportSections, isNotEmpty);
      expect(race.announce(0, false, debug: true), isTrue);
      // A point car far faster than the computer: a sure win.
      final d = race.def!, geom = d.geom, car = race.game.drive.car;
      var s = 0.0;
      for (var t = 0.0; t < 1200 && race.results.value == null; t += 1 / 30) {
        final ses = race.session;
        if (ses == null) break;
        if (ses.hold || ses.race.phase != 'run' || (ses.me?.ms ?? -1) >= 0) {
          s = geom.project(car.x, car.y, car.layer, null, 0).s;
          car.body.linearVelocity = Vector2.zero();
        } else {
          s += 60 / 30;
          final p = geom.at(s);
          car.body
            ..setTransform(Vector2(p.x, p.y), Rot.fromAngle(math.atan2(p.dirY, p.dirX)))
            ..linearVelocity = Vector2(p.dirX * 60, p.dirY * 60);
          car.setLayer(p.layer);
        }
        race.update(1 / 30, 1 / 30);
      }
      final res = race.results.value!;
      expect(res.rows.first.id, res.me);
      final lines = res.lines.map((l) => l.text).toList();
      expect(lines, contains(race.t(MessageKey.raceTrophyCup, {'cup': race.t(MessageKey.raceCupGold), 'track': race.title(d)})));
      expect(lines, contains(race.t(MessageKey.racePodiumPhoto)));
      expect(race.podiumCards.single.place, 1);
      expect(race.podiumCards.single.cars.first, Tokens.colorRaceMe);
      expect(settings.raceCards, hasLength(1));
      expect((race.racePart['cups'] as Map)[d.id], 1);
      final sum = race.trophySummary();
      expect(sum.gold, 1);
      expect(sum.got, contains('cup:${d.id}:1'));
      race.closeResults();

      // The Passport page: stats, trophies, cups of NYC, the photo.
      final key = GlobalKey();
      await tester.pumpWidget(
        _app(
          RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: const Color(Tokens.colorUiSheet),
              child: SingleChildScrollView(
              padding: const EdgeInsets.all(Tokens.spaceMd),
                child: Builder(builder: (c) => racePassportSection(c, race)),
              ),
            ),
          ),
        ),
      );
      expect(find.text(race.t(MessageKey.racePassportStats, {'starts': 1, 'wins': 1, 'podiums': 1})), findsOneWidget);
      expect(find.byKey(const ValueKey('race_city_nyc')), findsOneWidget);
      expect(find.byKey(const ValueKey('race_photo')), findsOneWidget);
      expect(find.text(race.t(MessageKey.raceCupDemolition)), findsOneWidget);
      await _shot(tester, key, 'f_passport.png');

      // The shelf: souvenirs, then the cups of this city.
      final shelfKey = GlobalKey();
      await tester.pumpWidget(
        _app(
          RepaintBoundary(
            key: shelfKey,
            child: const ColoredBox(
              color: Color(Tokens.colorUiSheet),
              child: Padding(
                padding: EdgeInsets.all(Tokens.spaceMd),
                child: SouvenirShelf(items: []),
              ),
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('race_shelf')), findsOneWidget);
      expect(find.text(race.t(MessageKey.raceShelfCups)), findsOneWidget);
      await _shot(tester, shelfKey, 'f_shelf.png');
      await tester.pumpWidget(const SizedBox());
    });
  });
}
