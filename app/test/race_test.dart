import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show Rot, Vector2;
import 'package:game_loop/game_loop.dart';
import 'package:metropole/game/game_settings.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/game/pause.dart';
import 'package:metropole/gamepad/pad_drive.dart';
import 'package:metropole/gamepad/pad_overlay.dart';
import 'package:metropole/l10n/app_localizations.dart';
import 'package:metropole/loop/loop_controller.dart';
import 'package:metropole/loop/save_store.dart';
import 'package:metropole/phone/phone_controller.dart';
import 'package:metropole/race/race_controller.dart';
import 'package:metropole/race/race_hud.dart';
import 'package:metropole/race/race_sound.dart';
import 'package:world_engine/world_engine.dart';

import 'pad_harness.dart';

/// Races in client F (specs/raceworld.md v1, F-226…F-229): a whole race on every track of the NYC
/// and Prague packs (a point car along the line in the running game: announce, grid, lights,
/// checkpoints, laps, finish, results, licence, money and the save), the derby bodies, the HUD in
/// portrait and landscape (plan 09 G1 sizes with real insets), the results and the Races app with
/// the controller, the context button order. Skipped without `build/packs/<city>/races.pb`
/// (`citypack races <city>`).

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

Widget _app(Widget body, {String locale = 'cs'}) => MaterialApp(
  locale: Locale(locale),
  localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: body),
);

Widget _hud(RaceController r) => Stack(
  fit: StackFit.expand,
  children: [
    RaceHud(race: r),
    RaceOverlayLayer(race: r),
  ],
);

final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());

/// A running game of a city with the phone, the loop and the race module.
class _World {
  _World(this.g, this.phone, this.loop, this.race, this.store);
  final MetropoleGame g;
  final PhoneController phone;
  final LoopController loop;
  final RaceController race;
  final _MemStore store;
}

Future<GameAssets> _assets(String city) async {
  final src = _FilePack('../build/packs/$city/');
  final cars = {
    for (final f in Directory('../content/cars').listSync().whereType<File>())
      for (final s in [parseCarSpec(f.readAsStringSync())]) s.id: s,
  };
  return GameAssets(
    city: await City.load(src),
    source: src,
    tuning: tuning,
    car: cars[tuning.cars.startCar]!,
    cars: cars,
    textures: await FacadeTextures.create(),
  );
}

Future<_World> _world(GameAssets a) async {
  final g = MetropoleGame(a);
  await g.preload();
  final phone = PhoneController(g, feedSeed: 1)..onToRoad = () {};
  final store = _MemStore();
  final loop = LoopController(
    g,
    phone,
    store: store,
    npc: null,
    saved: null,
    settingsGet: () => (scheme: 'a', night: false),
    settingsSet: (_) {},
  );
  final dir = await Directory.systemTemp.createTemp('race_settings');
  final race = RaceController(g, phone, loop, settings: GameSettings(dir: () async => dir));
  race.tracks = await RaceController.loadTracks(g);
  return _World(g, phone, loop, race, store);
}

/// Drives a point car along the track at [mps] (layer of the line, at rest while held) until the
/// results show or [maxS] of game time passed; returns the game seconds driven.
double _drive(_World w, {double mps = 32, double maxS = 1200, double dt = 1 / 30, bool Function()? stop}) {
  final race = w.race, d = race.def!;
  final g = d.geom;
  var s = g.project(w.g.drive.car.x, w.g.drive.car.y, 0, null, 0).s;
  var t = 0.0;
  while (t < maxS && race.results.value == null && !(stop?.call() ?? false)) {
    final ses = race.session;
    final car = w.g.drive.car;
    if (ses == null) break;
    if (ses.hold || ses.race.phase != 'run' || (ses.me?.ms ?? -1) >= 0) {
      s = g.project(car.x, car.y, car.layer, null, 0).s;
      car.body.linearVelocity = Vector2.zero();
    } else {
      s += mps * dt;
      final p = g.at(s);
      car.body
        ..setTransform(Vector2(p.x, p.y), Rot.fromAngle(math.atan2(p.dirY, p.dirX)))
        ..linearVelocity = Vector2(p.dirX * mps, p.dirY * mps);
      car.setLayer(p.layer);
    }
    race.update(dt, dt);
    t += dt;
  }
  return t;
}

const _sizes = [Size(852, 393), Size(932, 430), Size(667, 375)];
const _portrait = [Size(393, 852), Size(320, 568)];
const _insets = {
  'notch left': FakeViewPadding(left: 59, bottom: 21),
  'notch right': FakeViewPadding(right: 59, bottom: 21),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the start beep is a short WAV', () {
    final b = raceToneWav(660, 160);
    expect(String.fromCharCodes(b.sublist(0, 4)), 'RIFF');
    expect(b.length, 44 + 2 * (48000 * 0.16).round());
  });

  test('race context buttons go before "Hrát" (specs/raceworld.md "Ovladač")', () {
    final order = CtxKind.values;
    expect(order.indexOf(CtxKind.raceTrack), lessThan(order.indexOf(CtxKind.play)));
    expect(order.indexOf(CtxKind.raceAnnounce), lessThan(order.indexOf(CtxKind.play)));
    expect(order.indexOf(CtxKind.raceTrack), lessThan(order.indexOf(CtxKind.raceAnnounce)));
    expect(order.indexOf(CtxKind.shop), lessThan(order.indexOf(CtxKind.raceTrack)));
    var played = '';
    final c = ContextButtons()
      ..register(
        CtxKind.play,
        () =>
            () => played = 'play',
      )
      ..register(
        CtxKind.raceAnnounce,
        () =>
            () => played = 'race',
      );
    c.visible().first();
    expect(played, 'race');
  });

  for (final city in ['nyc', 'prague']) {
    final has = File('../build/packs/$city/races.pb').existsSync();
    group('$city tracks', skip: has ? null : 'no $city races.pb (citypack races $city)', () {
      late GameAssets assets;
      setUpAll(() async {
        await initializeForge2D();
        assets = await _assets(city);
      });

      testWidgets('three tracks; a whole race on each: grid, lights, laps, finish, results, save', (tester) async {
        late _World w;
        await tester.runAsync(() async => w = await _world(assets));
        expect(w.race.tracks.length, 3);
        for (final d in w.race.tracks) {
          // P0 and the client geometry agree; the grid stands behind the line, close to the track.
          final host = LocalRaceHost(raceConfigOf(tuning, d.p0));
          expect((host.race.lenDm / 10 - d.geom.length).abs(), lessThan(d.geom.n * 0.1 + 1), reason: d.id);
          expect(d.cps.first.s, 0);
          for (final gs in d.grid) {
            final p = d.geom.project(gs.x, gs.y, 0, null, 0);
            expect(p.dist, lessThan(tuning.race.offTrackM), reason: d.id);
            expect(d.geom.delta(0, p.s), lessThan(0), reason: d.id);
          }
        }
        var starts = 0;
        for (final d in w.race.tracks) {
          expect(w.race.announce(d.index, false, debug: true), isTrue, reason: d.id);
          expect(w.race.active, isTrue);
          expect(w.g.trafficSwitch.suppressed, isTrue, reason: 'Z5: the track is closed');
          expect(w.loop.inWorldGame, isTrue);
          final lights = <int>[];
          _drive(
            w,
            stop: () {
              final s = w.race.session;
              if (s != null && s.race.phase == 'lights') lights.add(s.lightsOn);
              return false;
            },
          );
          expect(lights, contains(5), reason: '${d.id}: all five lights');
          final res = w.race.results.value;
          expect(res, isNotNull, reason: '${d.id}: results');
          expect(res!.rows.length, tuning.race.field);
          final me = res.rows.firstWhere((r) => r.id == 'me');
          expect(me.ms, greaterThan(0), reason: '${d.id}: the player finished');
          expect(me.lap, d.laps);
          expect(res.lines, isNotEmpty);
          expect(w.g.pauseOverlays.isOpen(GameOverlay.result), isTrue);
          expect(w.race.active, isFalse);
          expect(w.g.trafficSwitch.suppressed, isFalse, reason: 'the track opens after the race');
          starts++;
          final part = w.race.racePart;
          expect(part['starts'], starts);
          expect(part['finishes'], starts);
          expect((part['records'] as Map)[d.id], isA<Map>());
          // The save carries the race part.
          await tester.runAsync(() => w.loop.save());
          expect((w.store.saved[city]!['race'] as Map)['starts'], starts);
          expect(w.race.settings.raceEco?['day'], isA<int>());
          w.race.closeResults();
          expect(w.g.pauseOverlays.isOpen(GameOverlay.result), isFalse);
        }
        expect(w.race.licence, greaterThan(0));
        w.race.dispose();
      });

      if (city == 'nyc') {
        testWidgets('giving up, the way back, off track and the staging cut', (tester) async {
          late _World w;
          await tester.runAsync(() async => w = await _world(assets));
          final r = w.race;
          // A start far away: the staging cut card, then quiet navigation to the start.
          final d = r.tracks.first;
          w.g.drive.spawn(d.staging.x + 3000, d.staging.y + 3000, 0);
          expect(r.announce(d.index, false), isTrue);
          if (r.cut.value != null) {
            expect(w.g.worldPaused, isTrue);
            r.update(0, tuning.travel.cutS + 0.1);
            expect(r.cut.value, isNull);
            expect(w.g.worldPaused, isFalse);
            expect(
              math.sqrt(math.pow(w.g.drive.car.x - d.staging.x, 2) + math.pow(w.g.drive.car.y - d.staging.y, 2)),
              lessThan(1),
            );
          }
          // A second announce is busy.
          expect(r.announce(d.index, false), isFalse);
          expect(r.flash.value, isNotNull);
          r.giveUp();
          expect(r.active, isFalse);
          // Before the run there are no results (the race went away).
          r.closeResults();
          // In the run: the way back puts the car on the last checkpoint, at rest.
          expect(r.announce(d.index, false, debug: true), isTrue);
          _drive(w, stop: () => (r.session?.me?.cp ?? 0) >= 2);
          final s = r.session!;
          expect(r.canToTrack, isTrue);
          final cp = d.cps[s.me!.cp];
          w.g.drive.spawn(cp.x + 80, cp.y + 80, 0);
          expect(r.toTrack(), isTrue);
          r.update(1 / 30, 1 / 30);
          expect(math.sqrt(math.pow(w.g.drive.car.x - cp.x, 2) + math.pow(w.g.drive.car.y - cp.y, 2)), lessThan(0.5));
          // Off the track for longer than off_track_s: back on the last checkpoint by itself.
          w.g.drive.spawn(cp.x + 80, cp.y + 80, 0);
          var placed = false;
          for (var i = 0; i < (tuning.race.offTrackS + 1) * 30; i++) {
            r.update(1 / 30, 1 / 30);
            if (math.sqrt(math.pow(w.g.drive.car.x - cp.x, 2) + math.pow(w.g.drive.car.y - cp.y, 2)) < 0.5) {
              placed = true;
            }
          }
          expect(placed, isTrue);
          // A rescue in the race goes to the track without the tow.
          final cash = w.g.fleet.state.cash;
          w.g.drive.spawn(cp.x + 80, cp.y + 80, 0);
          w.g.drive.onSunk?.call(-1);
          expect(w.g.fleet.state.cash, cash);
          expect(math.sqrt(math.pow(w.g.drive.car.x - cp.x, 2) + math.pow(w.g.drive.car.y - cp.y, 2)), lessThan(0.5));
          // Giving up in the run: results with the player out.
          r.giveUp();
          final res = r.results.value!;
          expect(res.rows.firstWhere((x) => x.id == 'me').out, 'gaveup');
          expect(r.racePart['starts'], 1);
          expect(r.racePart['finishes'], 0);
          r.closeResults();
          r.dispose();
        });

        testWidgets('derby: driver bodies after the grace, hits and damage slow the car', (tester) async {
          late _World w;
          await tester.runAsync(() async => w = await _world(assets));
          final r = w.race;
          final d = r.tracks.first;
          expect(r.announce(d.index, true, debug: true), isTrue);
          _drive(w, stop: () => (r.session?.ms ?? -1) > tuning.race.derby.graceS * 1000 + 500);
          final s = r.session!;
          expect(s.race.collisions, isTrue);
          expect(r.ais.length, tuning.race.field - 1);
          final hp0 = s.me!.hp;
          // A hard hit as the attacker, then walls until wrecked.
          s.contactAi(r.ais.first.k, 200, true);
          expect(s.me!.hp, greaterThan(hp0));
          r.update(1 / 30, 1 / 30);
          if (s.me!.hp > tuning.race.derby.slowFrom) expect(w.g.drive.car.topScale, lessThan(1));
          for (var i = 0; i < 200 && r.results.value == null; i++) {
            s.contactWall(300);
            r.update(1 / 30, 1 / 30);
          }
          // Wrecked: the end is known at once (alone), the results show.
          for (var i = 0; i < 5 && r.results.value == null; i++) {
            r.update(1 / 30, 1 / 30);
          }
          final res = r.results.value;
          expect(res, isNotNull);
          expect(res!.rows.firstWhere((x) => x.id == 'me').out, 'wrecked');
          expect(w.g.drive.car.topScale, 1);
          r.closeResults();
          r.dispose();
        });

        for (final size in [..._sizes, ..._portrait]) {
          for (final MapEntry(key: side, value: pad) in _insets.entries) {
            if (size.height > size.width && side == 'notch right') continue;
            final portrait = size.height > size.width;
            final inset = portrait ? const FakeViewPadding(top: 59, bottom: 34) : pad;
            testWidgets(
              'HUD ${size.width.toInt()} × ${size.height.toInt()}${portrait ? '' : ', $side'}: inside the safe screen',
              (tester) async {
                tester.view
                  ..physicalSize = size
                  ..devicePixelRatio = 1
                  ..padding = inset
                  ..viewPadding = inset;
                addTearDown(tester.view.reset);
                late _World w;
                await tester.runAsync(() async => w = await _world(assets));
                final r = w.race;
                final safe = Rect.fromLTRB(inset.left, inset.top, size.width - inset.right, size.height - inset.bottom);
                void inside(String state) {
                  final ex = tester.takeException();
                  expect(ex, isNull, reason: state);
                  for (final e
                      in find
                          .byWidgetPredicate((w) => w is ButtonStyleButton || w is Text || w is RaceLights)
                          .evaluate()) {
                    final box = e.renderObject;
                    if (box is! RenderBox || !box.hasSize || !box.attached) continue;
                    final rect = box.localToGlobal(Offset.zero) & box.size;
                    if (rect.isEmpty) continue;
                    expect(
                      safe.inflate(0.5).contains(rect.topLeft) && safe.inflate(0.5).contains(rect.bottomRight),
                      isTrue,
                      reason: '$state ${e.widget.runtimeType} $rect outside $safe',
                    );
                  }
                }

                await tester.pumpWidget(_app(_hud(r)));
                // The start marker at a start line.
                final d = r.tracks.first;
                w.g.drive.spawn(d.cps.first.x, d.cps.first.y, 0);
                r.update(1 / 30, 1 / 30);
                await tester.pump();
                expect(find.byKey(const Key('race-announce')), findsOneWidget);
                inside('marker');
                // Derby race on the grid, the lights, then the run with the tower and damage.
                r.announce(d.index, true, debug: true);
                _drive(w, stop: () => r.session?.race.phase == 'lights' && r.session!.lightsOn >= 3);
                r.update(1 / 30, 1 / 30);
                await tester.pump();
                expect(find.byType(RaceLights), findsOneWidget);
                inside('lights');
                _drive(w, stop: () => (r.session?.me?.cp ?? 0) >= 3);
                r.update(1 / 30, 1 / 30);
                // On the track: the turn arrow (specs/raceworld.md v5), clear of the tower.
                await tester.pump();
                expect(find.byKey(const Key('race-turn')), findsOneWidget);
                expect(
                  tester
                      .getRect(find.byKey(const Key('race-turn')))
                      .overlaps(tester.getRect(find.byKey(const Key('race-tower')))),
                  isFalse,
                  reason: 'the arrow covers the tower',
                );
                inside('turn');
                var away = 60.0;
                while (d.geom.project(d.cps.first.x + away, d.cps.first.y + away, 0, null, 0).dist <
                    2 * tuning.race.offTrackM) {
                  away += 20;
                }
                w.g.drive.spawn(d.cps.first.x + away, d.cps.first.y + away, 0);
                // The HUD refreshes ten times a second.
                for (var i = 0; i < 4; i++) {
                  r.update(1 / 30, 1 / 30);
                }
                await tester.pump();
                expect(find.byKey(const Key('race-tower')), findsOneWidget);
                expect(find.byKey(const Key('race-damage')), findsOneWidget);
                expect(find.byKey(const Key('race-track')), findsOneWidget);
                expect(find.byKey(const Key('race-status')), findsOneWidget);
                expect(find.byKey(const Key('race-turn')), findsNothing);
                final towerRows = portrait ? tuning.race.towerRowsPortrait : tuning.race.field;
                expect(
                  find
                      .descendant(of: find.byKey(const Key('race-tower')), matching: find.byType(Row))
                      .evaluate()
                      .length,
                  lessThanOrEqualTo(towerRows),
                );
                inside('run');
                // Results: podium, then the table and buttons.
                r.giveUp();
                await tester.pump();
                expect(find.byKey(const Key('race-podium')), findsOneWidget);
                await tester.pump(Duration(milliseconds: (tuning.race.podiumS * 1000).round() + 100));
                await tester.pump();
                expect(find.byKey(const Key('race-table')), findsOneWidget);
                expect(tester.takeException(), isNull);
                expect(find.byKey(const Key('race-rematch')), findsOneWidget);
                r.closeResults();
                await tester.pump();
                r.dispose();
              },
            );
          }
        }

        testWidgets('controller: the results buttons and the Races app (specs/gamepad.md v2)', (tester) async {
          tester.view
            ..physicalSize = const Size(852, 393)
            ..devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final pad = await PadHarness.start(tuning);
          addTearDown(pad.dispose);
          late _World w;
          await tester.runAsync(() async => w = await _world(assets));
          final r = w.race;
          await tester.pumpWidget(_app(_hud(r), locale: 'en'));
          final d = r.tracks.first;
          r.announce(d.index, false, debug: true);
          _drive(w, stop: () => (r.session?.me?.cp ?? 0) >= 1);
          r.giveUp();
          await tester.pump();
          await pad.press(tester, 'a'); // skip the podium? A goes to the focused element
          await tester.pump(Duration(milliseconds: (tuning.race.podiumS * 1000).round() + 100));
          await tester.pump();
          expect(find.byKey(const Key('race-rematch')), findsOneWidget);
          // A on the focused "Odveta": a new race on the same track.
          await pad.press(tester, 'a');
          expect(r.results.value, isNull);
          expect(r.active, isTrue);
          expect(r.def, same(d));
          r.giveUp();
          await tester.pump(Duration(milliseconds: (tuning.race.podiumS * 1000).round() + 100));
          await tester.pump();
          // ≡ closes the results.
          await pad.press(tester, 'menu');
          expect(r.results.value, isNull);
          // The Races app: walk to "Vypsat závod" of the first track and press A.
          await tester.pumpWidget(
            _app(
              PadOverlay(
                onClose: () {},
                child: RacesAppScreen(race: r),
              ),
              locale: 'en',
            ),
          );
          await tester.pump();
          expect(find.byKey(Key('race-announce-${d.id}')), findsOneWidget);
          for (var i = 0; i < 6 && !r.active; i++) {
            final focus = FocusManager.instance.primaryFocus;
            final ctx = focus?.context;
            final onAnnounce =
                ctx != null && ctx.findAncestorWidgetOfExactType<FilledButton>()?.key == Key('race-announce-${d.id}');
            if (onAnnounce || (ctx?.widget.key == Key('race-announce-${d.id}'))) {
              await pad.press(tester, 'a');
              break;
            }
            await pad.nav(tester, 'down');
          }
          expect(r.active, isTrue, reason: 'announced with the controller');
          r.giveUp();
          r.closeResults();
          r.dispose();
        });
      }
    });
  }
}
