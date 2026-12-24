import 'dart:io';
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/drift/drift_controller.dart';
import 'package:metropole/drift/drift_hud.dart';
import 'package:metropole/game/camera_view.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/gamepad/input_mix.dart';
import 'package:metropole/l10n/app_localizations.dart';
import 'package:metropole/loop/loop_controller.dart';
import 'package:metropole/loop/loop_layer.dart';
import 'package:metropole/loop/save_store.dart';
import 'package:metropole/phone/nav_hud.dart';
import 'package:metropole/phone/phone_controller.dart';
import 'package:metropole/phone/phone_sheet.dart';
import 'package:metropole/sprint/sprint_controller.dart';
import 'package:metropole/sprint/sprint_hud.dart';
import 'package:metropole/taxi/taxi_controller.dart';
import 'package:metropole/taxi/taxi_hud.dart';
import 'package:metropole/ui/hud.dart';
import 'package:metropole/ui/police_hud.dart';
import 'package:world_engine/world_engine.dart';

/// D1 (plan 09): every HUD button and label stays inside the visible safe screen of a real iPhone
/// held landscape (notch inset 59 px on one side, home indicator 21 px at the bottom), and the
/// phone home screen shows all its icons.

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

Widget _app(Widget body) => MaterialApp(
  locale: const Locale('cs'),
  localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: body),
);

const _sizes = [Size(852, 393), Size(932, 430), Size(667, 375)];

/// Landscape insets with the notch on the left or on the right.
const _insets = {
  'notch left': FakeViewPadding(left: 59, bottom: 21),
  'notch right': FakeViewPadding(right: 59, bottom: 21),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());

  group('phoneHomeLayout', () {
    test('portrait keeps 4 columns of 80 px and the wide padding', () {
      final g = phoneHomeLayout(361, 600, PhoneAppId.values.length, extraH: 48);
      expect([g.cols, g.cell, g.padV], [4, 80.0, Tokens.spaceXl]);
    });

    test('a short landscape sheet gets more columns until every row fits', () {
      for (final h in [200.0, 238.0, 254.0, 290.0]) {
        final g = phoneHomeLayout(444, h, PhoneAppId.values.length, extraH: 48);
        final rows = (PhoneAppId.values.length / g.cols).ceil();
        final need =
            2 * g.padV +
            rows * (g.cell * 0.7 + Tokens.spaceXs + Tokens.fontFaint * 1.5) +
            (rows - 1) * Tokens.spaceLg +
            Tokens.spaceLg +
            48;
        expect(need, lessThanOrEqualTo(h), reason: 'h $h: $g');
        expect(g.cols, greaterThan(4), reason: 'h $h');
      }
    });
  });

  group('landscape safe area (NYC pack)', () {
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

    for (final size in _sizes) {
      for (final MapEntry(key: side, value: pad) in _insets.entries) {
        testWidgets('${size.width.toInt()} × ${size.height.toInt()}, $side: all HUD layers inside the safe screen', (
          tester,
        ) async {
          if (!has) return markTestSkipped('no NYC pack');
          tester.view
            ..physicalSize = size
            ..devicePixelRatio = 1
            ..padding = pad
            ..viewPadding = pad;
          addTearDown(tester.view.reset);
          late MetropoleGame g;
          late PhoneController phone;
          late LoopController loop;
          late TaxiController taxi;
          late DriftController drift;
          late SprintController sprint;
          await tester.runAsync(() async {
            g = MetropoleGame(assets);
            await g.preload();
            phone = PhoneController(g, feedSeed: 1)..onToRoad = () {};
            loop = LoopController(
              g,
              phone,
              store: _MemStore(),
              npc: null,
              saved: null,
              settingsGet: () => (scheme: 'a', night: false),
              settingsSet: (_) {},
            );
            taxi = TaxiController(g, phone);
            drift = DriftController(g);
            sprint = SprintController(g, phone);
          });
          for (var i = 0; i < 12; i++) {
            g.update(1 / 60);
          }
          final safe = Rect.fromLTRB(pad.left, pad.top, size.width - pad.right, size.height - pad.bottom);

          void inside(Finder f, String what) {
            for (final e in f.evaluate()) {
              final box = e.renderObject;
              if (box is! RenderBox || !box.hasSize || !box.attached) continue;
              final r = box.localToGlobal(Offset.zero) & box.size;
              expect(
                safe.inflate(0.5).contains(r.topLeft) && safe.inflate(0.5).contains(r.bottomRight),
                isTrue,
                reason: '$what ${e.widget.runtimeType} $r outside the safe screen $safe',
              );
            }
          }

          // Buttons and labels of the HUD layers; the phone's bottom grab zone deliberately reaches
          // into the home-indicator inset and is not a button.
          void hudInside(String state) {
            expect(tester.takeException(), isNull, reason: state);
            inside(
              find.byWidgetPredicate(
                (w) => w is Tooltip || w is ButtonStyleButton || w is IconButton || w is InkWell || w is Text,
              ),
              state,
            );
          }

          await tester.pumpWidget(
            _app(
              Stack(
                fit: StackFit.expand,
                children: [
                  Hud(
                    game: g,
                    scheme: ControlSchemeId.a,
                    camera: CameraViewController(store: MemoryCameraViewStore()),
                    radioButton: const SizedBox(width: 36, height: 36),
                    onNight: () {},
                    onTuning: () {},
                    onPhone: phone.toggle,
                    onPassport: () {},
                    onHop: () {},
                    onToRoad: () {},
                    onCarAction: (_) {},
                  ),
                  PoliceHud(police: g.police),
                  NavHud(phone: phone),
                  TaxiHud(taxi: taxi),
                  DriftHud(drift: drift),
                  SprintHud(sprint: sprint),
                  LoopLayer(loop: loop),
                  PhoneLayer(phone: phone),
                ],
              ),
            ),
          );
          // Every optional HUD element at once, controller active (letter badges).
          g.hud.value = const HudState(
            street: 'Avenida de los Presidentes (Calle G)',
            district: 'Plaza de la Revolución',
            carName: 'Car',
            altitudeM: 12,
            gradePct: 3,
            hopFull: 3,
            hopCharges: 2,
            hopReady: true,
            carAction: CarAction.board,
            flowButton: true,
            nearBorder: true,
          );
          g.pad.active.value = InputDevice.gamepad;
          await tester.pump();
          hudInside('drive');
          // Dogfooding Havana: a long street name ends before the buttons, the altitude stands over the cash.
          Rect at(String key) => tester.getRect(find.byKey(ValueKey(key)));
          expect(at('streetHud').overlaps(at('hudButtons')), isFalse, reason: 'street × buttons');
          expect(at('terrainHud').inflate(7).overlaps(at('cashHud')), isFalse, reason: 'altitude × cash');

          // Police: stars, the offence toast and the Busted card.
          if (g.police.enabled) {
            for (final f in [...g.police.onWantedChanged]) {
              f((level: 3, prev: 0, reason: 'test'));
            }
            for (final f in [...g.police.onOffence]) {
              f('crash');
            }
            for (final f in [...g.police.onFined]) {
              f(500);
            }
            await tester.pump(const Duration(milliseconds: 400));
            hudInside('police');
          }

          // Taxi shift (with the navigation pill), then Drift, then Sprint.
          final ctx = MinigameContext(cityId: 'nyc', difficulty: 3, seed: 7, locale: 'cs');
          String spot(MinigameId id) => g.city.spots.items.firstWhere((s) => s.minigame == id.id).id;
          taxi.start(spot(MinigameId.taxi), ctx, (_) {});
          await tester.pump();
          hudInside('taxi');
          taxi.quit();
          drift.start(spot(MinigameId.drift), ctx, (_) {});
          drift.flash.value = 120;
          await tester.pump();
          hudInside('drift');
          drift.quit();
          sprint.start(spot(MinigameId.sprint), ctx, (_) {});
          for (var t = 0.0; t < tuning.minigames.sprint.countdownS + 0.1; t += 0.1) {
            sprint.update(0.1);
          }
          await tester.pump();
          expect(phone.nav.active, isTrue);
          hudInside('sprint + navigation');
          sprint.quit();
          await tester.pump();

          // The phone home screen: every app icon and "Na silnici" fully visible (the D1 bug: the
          // last icon row ran below the sheet and was clipped).
          phone.open();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);
          final icons = [
            for (final id in PhoneAppId.values)
              find
                  .ancestor(
                    of: find.text(tr('cs', messageKey('app_${id.name}'))),
                    matching: find.byType(GestureDetector),
                  )
                  .first,
          ];
          for (final f in [...icons, find.byKey(const ValueKey('phoneToRoad'))]) {
            expect(f, findsOneWidget);
            inside(f, 'phone home');
          }
          // And inside the visible (clipped) phone screen, not only the device screen.
          final screen = tester.getRect(find.byType(ClipRRect).last);
          for (final f in [...icons, find.byKey(const ValueKey('phoneToRoad'))]) {
            final r = tester.getRect(f);
            expect(screen.inflate(0.5).contains(r.bottomRight), isTrue, reason: 'phone icon $r below $screen');
          }
          phone.close();
          await tester.pump(const Duration(milliseconds: 400));
          await tester.runAsync(() async {
            drift.dispose();
            loop.dispose();
            phone.dispose();
          });
          g.onRemove();
        });
      }
    }
  });
}
