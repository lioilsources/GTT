import 'dart:io';
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flame/game.dart' show Vector2;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feed_hub/feed_hub.dart' show MapCamera;
import 'package:game_loop/game_loop.dart';
import 'package:metropole/appicon/app_icon.dart';
import 'package:metropole/appicon/settings_screen.dart';
import 'package:metropole/booths/booths_controller.dart';
import 'package:metropole/booths/booths_layer.dart';
import 'package:metropole/game/camera_view.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/gamepad/gamepad_service.dart';
import 'package:metropole/gamepad/pad_ui.dart';
import 'package:metropole/garage/garage_controller.dart';
import 'package:metropole/l10n/app_localizations.dart';
import 'package:metropole/loop/loop_controller.dart';
import 'package:metropole/loop/loop_layer.dart';
import 'package:metropole/loop/save_store.dart';
import 'package:metropole/phone/map_screen.dart';
import 'package:metropole/phone/phone_controller.dart';
import 'package:metropole/phone/phone_sheet.dart';
import 'package:metropole/photo/photo_controller.dart';
import 'package:metropole/photo/photo_layer.dart';
import 'package:metropole/shops/shops_controller.dart';
import 'package:metropole/shops/shops_layer.dart';
import 'package:metropole/travel/fast_travel.dart';
import 'package:metropole/travel/fast_travel_layer.dart';
import 'package:metropole/ui/garage_sheet.dart';
import 'package:world_engine/world_engine.dart';

import 'pad_harness.dart';

// The overlays of the running game with the controller alone (specs/gamepad.md v2 "Překryvy
// ovladačem", plan 09 G3): the phone and its apps, the booth, shop, metro and result cards, the
// Camera and the garage, in landscape 852 × 393 without overflow (NYC pack).

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

class _MemStore implements SaveStore {
  @override
  Future<Object?> read(String cityId) async => null;
  @override
  Future<void> write(String cityId, Map<String, Object?> save) async {}
}

typedef _W = ({
  MetropoleGame g,
  PhoneController phone,
  LoopController loop,
  BoothsController booths,
  FastTravelController ft,
  PhotoController photo,
  ShopsController shops,
  GarageController garage,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
  const root = '../build/packs/nyc/';
  final has = File('${root}manifest.pb').existsSync();
  late GameAssets assets;
  setUpAll(() async {
    if (!has) return;
    await initializeForge2D();
    final src = _FilePack(root);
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

  late PadHarness pad;
  setUp(() async => pad = await PadHarness.start(tuning));
  tearDown(() => pad.dispose());

  Future<_W> start() async {
    final g = MetropoleGame(assets)..onGameResize(Vector2(852, 393));
    await g.preload();
    final phone = PhoneController(g, feedSeed: 1);
    final loop = LoopController(
      g,
      phone,
      store: _MemStore(),
      npc: null,
      saved: null,
      settingsGet: () => (scheme: 'a', night: false),
      settingsSet: (_) {},
    );
    final booths = BoothsController(g, phone, loop);
    final ft = FastTravelController(g, phone, loop);
    final photo = PhotoController(g, phone, loop);
    final shops = ShopsController(g, phone, loop);
    final garage = GarageController(g, loop, phone: phone)..shelf = shops.shelf;
    return (g: g, phone: phone, loop: loop, booths: booths, ft: ft, photo: photo, shops: shops, garage: garage);
  }

  void stop(_W w) {
    w.garage.dispose();
    w.shops.dispose();
    w.photo.dispose();
    w.ft.dispose();
    w.booths.dispose();
    w.loop.dispose();
    w.phone.dispose();
    w.g.onRemove();
  }

  final screenKey = GlobalKey();
  Widget screen(_W w) => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Stack(
        key: screenKey,
        fit: StackFit.expand,
        children: [
          PhoneLayer(phone: w.phone),
          LoopLayer(loop: w.loop),
          BoothsLayer(booths: w.booths),
          FastTravelLayer(travel: w.ft),
          PhotoLayer(photo: w.photo),
          ShopsLayer(shops: w.shops),
        ],
      ),
    ),
  );

  Future<_W> open(WidgetTester tester) async {
    landscape(tester);
    final w = (await tester.runAsync(start))!;
    await tester.pumpWidget(screen(w));
    await tester.pump();
    return w;
  }

  Future<void> close(WidgetTester tester, _W w) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    stop(w);
  }

  String appLabel(PhoneAppId id) => tr('en', messageKey('app_${id.name}'));

  /// Moves the focus with the d-pad until it is on [target] (at most [steps] presses).
  Future<void> navTo(WidgetTester tester, Finder target, {int steps = 16}) async {
    for (var i = 0; i < steps && !focusOn(target); i++) {
      final c = FocusManager.instance.primaryFocus!.rect.center;
      final t = focusRectOf(target).center;
      final dy = t.dy - c.dy, dx = t.dx - c.dx;
      final dir = dy.abs() > 8 ? (dy > 0 ? 'down' : 'up') : (dx > 0 ? 'right' : 'left');
      await pad.nav(tester, dir);
    }
    expect(focusOn(target), isTrue, reason: 'focus did not reach $target');
  }

  group('phone', () {
    testWidgets('home: the first app has the focus; A opens an app, B goes home, B and ≡ close', (tester) async {
      final w = await open(tester);
      w.phone.open();
      await tester.pump();
      await tester.pump();
      expect(focusOn(find.text(appLabel(PhoneAppId.feed))), isTrue);
      await navTo(tester, find.text(appLabel(PhoneAppId.map)));
      await pad.press(tester, 'a');
      expect(w.phone.app, PhoneAppId.map);
      await pad.press(tester, 'b');
      expect(w.phone.app, isNull);
      expect(w.phone.isOpen, isTrue);
      expect(focusOn(find.text(appLabel(PhoneAppId.feed))), isTrue);
      await pad.press(tester, 'b');
      expect(w.phone.isOpen, isFalse);
      w.phone.open(PhoneAppId.map);
      await tester.pump();
      await pad.press(tester, 'menu');
      expect(w.phone.isOpen, isFalse);
      await close(tester, w);
    }, skip: !has);

    testWidgets('Map: R2 zooms to the car, the sticks pan, L2 zooms back out (phone.md v11)', (tester) async {
      final w = await open(tester);
      w.phone.open(PhoneAppId.map);
      await tester.pump();
      await tester.pump();
      MapCamera cam() => (tester.state(find.byType(MapScreen)) as dynamic).camera as MapCamera;
      final car = w.g.drive.car;
      expect([cam().zoom, cam().cx, cam().cy], [1, car.x, car.y]);
      await pad.hold(tester, 'rt.rectangle', 1, frames: 120);
      expect(cam().zoom, closeTo(9, 0.5));
      for (final (key, v, right) in [('l.joystick - xAxis', 1.0, true), ('r.joystick - xAxis', -1.0, false)]) {
        final x = cam().cx;
        await pad.hold(tester, key, v);
        expect(cam().cx, right ? greaterThan(x) : lessThan(x), reason: key);
      }
      expect(w.phone.app, PhoneAppId.map);
      // The left stick pans instead of moving the focus; the d-pad still moves it.
      expect(pad.actions.where((a) => a.startsWith('nav_')), isEmpty);
      await pad.nav(tester, 'up');
      expect(pad.actions, contains('nav_up'));
      await pad.hold(tester, 'lt.rectangle', 1, frames: 240);
      expect(cam().zoom, 1);
      await pad.press(tester, 'b');
      expect(w.phone.app, isNull);
      await close(tester, w);
    }, skip: !has);

    // Each app reached from the home screen by the d-pad, something activated, B home.
    final travelled = <CityId>[];
    var garageOpened = 0;
    final apps = <(PhoneAppId, Finder Function(), Future<void> Function(WidgetTester, _W))>[
      (
        PhoneAppId.feed,
        () => find.byType(FilledButton),
        (tester, w) async {
          final at = w.phone.deck.at;
          await pad.nav(tester, 'down');
          expect(w.phone.deck.at, isNot(at));
          expect(focusOn(find.byType(FilledButton)), isTrue);
          await pad.press(tester, 'a');
          // "Jedu" accepts the card and closes the phone with the route on.
          expect(w.phone.isOpen, isFalse);
          w.phone.open(PhoneAppId.feed);
          await tester.pump();
          await tester.pump();
        },
      ),
      (
        PhoneAppId.travel,
        () => find.text(CityId.values.firstWhere((c) => c.id != 'nyc').name),
        (tester, w) async {
          await pad.nav(tester, 'down');
          final before = travelled.length;
          await pad.press(tester, 'a');
          expect(travelled.length, before + 1);
        },
      ),
      (
        PhoneAppId.garage,
        () => find.byKey(const ValueKey('garageOpen')),
        (tester, w) async {
          final before = garageOpened;
          await pad.press(tester, 'a');
          expect(garageOpened, before + 1);
        },
      ),
      (
        PhoneAppId.settings,
        () => find.byKey(ValueKey('camera_${CameraView.values.first.name}')),
        (tester, w) async {
          final invert = gamepad.prefs.invertY;
          await navTo(tester, find.byKey(const ValueKey('gamepad_invertY')), steps: 24);
          await pad.press(tester, 'a');
          expect(gamepad.prefs.invertY, !invert);
          // The right stick scrolls the settings back up.
          final list = tester.state<ScrollableState>(find.byType(Scrollable).last).position;
          final before = list.pixels;
          await pad.scroll(tester, 1, frames: 60);
          expect(list.pixels, lessThan(before));
        },
      ),
    ];
    for (final (id, main, act) in apps) {
      testWidgets('app ${id.name}: open with the d-pad and A, use it, B home', (tester) async {
        final w = await open(tester);
        if (id == PhoneAppId.settings) {
          final icons = AppIconController(store: MemoryAppIconStore(), native: (_) async {});
          final cam = CameraViewController(store: MemoryCameraViewStore());
          registerPhoneApp(id, (context, phone) => SettingsScreen(icons: icons, camera: cam));
          final ps = gamepadSettings(tuning);
          settingsSections.add(ps);
          addTearDown(() {
            phoneApps.remove(id);
            settingsSections.remove(ps);
          });
        }
        // What the apps call back to (set before they build, like the game screen does).
        w.phone.onTravel = travelled.add;
        w.garage.openSheet = () => garageOpened++;
        w.phone.open();
        await tester.pump();
        await tester.pump();
        await navTo(tester, find.text(appLabel(id)));
        await pad.press(tester, 'a');
        expect(w.phone.app, id);
        expect(tester.takeException(), isNull);
        expect(focusOn(main()), isTrue, reason: 'main element of ${id.name}');
        await act(tester, w);
        if (w.phone.isOpen) {
          await pad.press(tester, 'b');
          expect(w.phone.app, isNull);
          await pad.press(tester, 'menu');
          expect(w.phone.isOpen, isFalse);
        }
        await close(tester, w);
      }, skip: !has);
    }
  });

  testWidgets('booth offer card: "Jedu" has the focus, A goes, B leaves it', (tester) async {
    final w = await open(tester);
    final spot = w.g.city.spots.items.firstWhere((s) => s.minigame.isNotEmpty);
    void offer() => w.booths.card.value = (booth: w.booths.booths.first, offer: (spot: spot.id, bonus: 10));
    offer();
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(focusOn(find.text(tr('en', MessageKey.boothGo))), isTrue);
    await pad.nav(tester, 'down');
    expect(focusOn(find.text(tr('en', MessageKey.boothSkip))), isTrue);
    await pad.nav(tester, 'up');
    await pad.press(tester, 'a');
    expect(w.booths.card.value, isNull);
    expect(w.phone.accepted?.spot, spot.id);
    offer();
    await tester.pump();
    await tester.pump();
    await pad.press(tester, 'b');
    expect(w.booths.card.value, isNull);
    await close(tester, w);
  }, skip: !has);

  testWidgets('shop card: Buy has the focus, A buys, B closes', (tester) async {
    final w = await open(tester);
    final food = w.shops.shops.firstWhere((s) => s.kind == 'food');
    w.g.fleet.setCash(500);
    w.shops.open(food);
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(focusOn(find.byKey(ValueKey('shopBuy:${food.id}'))), isTrue);
    await pad.press(tester, 'a');
    expect(w.g.fleet.state.cash, 500 - tuning.shops.priceFood);
    await navTo(tester, find.byKey(const ValueKey('shopBack')));
    await pad.press(tester, 'b');
    expect(w.shops.card.value, isNull);
    await close(tester, w);
  }, skip: !has);

  testWidgets('metro card: the first station has the focus, B closes, A rides; the line card ignores B', (
    tester,
  ) async {
    final w = await open(tester);
    final ft = w.ft, world = ft.world!;
    final a = world.stations[0], b = world.stations[2];
    world.load([a.id, b.id]);
    w.g.drive.spawn(a.x, a.y, a.heading);
    w.g.fleet.setCash(10000);
    ft.tick();
    expect(ft.openMetro(), isTrue);
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      focusOn(find.text(tr('en', MessageKey.travelFare, {'fare': ft.metroList().single.fare, 'name': b.name}))),
      isTrue,
    );
    await pad.press(tester, 'b');
    expect(ft.metroCard.value, isNull);
    ft.tick();
    w.g.fleet.setCash(10000);
    expect(ft.openMetro(), isTrue);
    await tester.pump();
    await tester.pump();
    await pad.press(tester, 'a');
    expect(ft.metroCard.value, isNull);
    expect(ft.cut.value, isNotNull);
    await pad.press(tester, 'b');
    expect(ft.cut.value, isNotNull);
    await close(tester, w);
  }, skip: !has);

  testWidgets('Camera: "Zpět" has the focus, A and B close the framing', (tester) async {
    final w = await open(tester);
    final p = w.photo.points.first;
    for (final b in ['a', 'b']) {
      w.g.drive.spawn(p.x, p.y, p.heading);
      w.photo.tick();
      expect(w.photo.tryOpen(), isTrue);
      await tester.pump();
      await tester.pump();
      expect(focusOn(find.byKey(const Key('photo-back'))), isTrue);
      await pad.press(tester, b);
      expect(w.photo.mode, isNull);
    }
    await close(tester, w);
  }, skip: !has);

  testWidgets('result card: "Drive on" has the focus, B confirms it, A on "Feed" opens the feed', (tester) async {
    final w = await open(tester);
    const o = LoopOutcome(
      spot: 'x',
      minigame: 'sirky',
      stars: 2,
      score: 100,
      aborted: false,
      cash: EconomyLast('reward', amount: 50, base: 50),
      booth: 0,
      total: 50,
      firstTime: false,
      newBest: false,
      stamp: false,
      hasStamp: true,
    );
    w.loop.outcome.value = o;
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(focusOn(find.text(tr('en', MessageKey.loopDrive))), isTrue);
    await pad.press(tester, 'b');
    expect(w.loop.outcome.value, isNull);
    w.loop.outcome.value = o;
    await tester.pump();
    await tester.pump();
    await pad.nav(tester, 'down');
    await pad.press(tester, 'a');
    expect(w.loop.outcome.value, isNull);
    expect(w.phone.app, PhoneAppId.feed);
    await close(tester, w);
  }, skip: !has);

  testWidgets('garage sheet: the first car has the focus, L1 / R1 switch the tabs, B closes', (tester) async {
    final w = await open(tester);
    var done = false;
    showGarage(screenKey.currentContext!, w.g.fleet, shelf: w.shops.shelf, garage: w.garage).then((_) => done = true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final tabs = DefaultTabController.of(tester.element(find.byKey(const ValueKey('garageTabs'))));
    expect(tabs.index, 0);
    expect(focusOn(find.byKey(const ValueKey('garageCars'))), isTrue);
    // Down leaves the list for "Close" when nothing more is below; up from there is nearest to a
    // tab (score = along + 2 × cross); A on a tab selects it.
    await pad.nav(tester, 'down');
    expect(focusOn(find.text(tr('en', MessageKey.close))), isTrue);
    await pad.nav(tester, 'up');
    expect(focusOn(find.byKey(const ValueKey('garageTabs'))), isTrue);
    await pad.press(tester, 'a');
    await tester.pumpAndSettle();
    final picked = tabs.index;
    expect(picked, greaterThan(0));
    // R1 / L1 switch the tabs (R1 stops at the last one).
    await pad.press(tester, 'l1');
    await tester.pumpAndSettle();
    expect(tabs.index, picked - 1);
    for (var i = 0; i < tabs.length; i++) {
      await pad.press(tester, 'r1');
      await tester.pumpAndSettle();
    }
    expect(tabs.index, tabs.length - 1);
    expect(tester.takeException(), isNull);
    await pad.press(tester, 'b');
    await tester.pumpAndSettle();
    expect(done, isTrue);
    await close(tester, w);
  }, skip: !has);
}
