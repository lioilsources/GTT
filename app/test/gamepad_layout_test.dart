import 'dart:io';
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/camera_view.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/gamepad/gamepad_service.dart';
import 'package:metropole/gamepad/input_mix.dart';
import 'package:metropole/gamepad/pad_settings.dart';
import 'package:metropole/gamepad/pad_source.dart';
import 'package:metropole/gamepad/pad_ui.dart';
import 'package:metropole/l10n/app_localizations.dart';
import 'package:metropole/phone/phone_controller.dart';
import 'package:metropole/phone/phone_sheet.dart';
import 'package:metropole/ui/hud.dart';
import 'package:world_engine/world_engine.dart';

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

Widget _app(Widget body) => MaterialApp(
  locale: const Locale('cs'),
  localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: body),
);

/// Landscape reference sizes of plan 08 5.2 (logical px), the notch on the left side.
const _sizes = [Size(852, 393), Size(932, 430), Size(667, 375)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());

  late FakePadSource src;
  setUp(() async {
    src = FakePadSource();
    gamepad = GamepadService(
      source: src,
      store: MemoryGamepadPrefsStore(),
      phone: true,
      applyOrientation: (_) async {},
    );
    await gamepad.start();
  });

  testWidgets('Settings block: status, switches and the controls table', (tester) async {
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          child: GamepadSettings(service: gamepad, tuning: tuning),
        ),
      ),
    );
    expect(find.text(tr('cs', MessageKey.gamepadNone)), findsOneWidget);
    expect(find.text(tr('cs', MessageKey.gamepadActSteer)), findsOneWidget);
    expect(find.text(tr('cs', messageKey('gamepadAct_${tuning.gamepad.map.drive.r1}'))), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('gamepad_invertY')));
    await tester.pump();
    expect(gamepad.prefs.invertY, isTrue);
    src.connect('0', 'Backbone One');
    await tester.pump();
    expect(find.text('Backbone One'), findsOneWidget);
    expect(find.byKey(const ValueKey('gamepad_rotate')), findsOneWidget);
  });

  group('landscape (NYC pack)', () {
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

    Future<(MetropoleGame, PhoneController)> start(WidgetTester tester) async {
      late MetropoleGame g;
      late PhoneController phone;
      await tester.runAsync(() async {
        g = MetropoleGame(assets);
        await g.preload();
        phone = PhoneController(g, feedSeed: 1);
      });
      for (var i = 0; i < 12; i++) {
        g.update(1 / 60);
      }
      return (g, phone);
    }

    Widget screen(MetropoleGame g, PhoneController phone) => _app(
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
          ),
          PhoneLayer(phone: phone),
        ],
      ),
    );

    for (final size in _sizes) {
      testWidgets('HUD and the phone at ${size.width.toInt()} × ${size.height.toInt()} without overflow', (
        tester,
      ) async {
        if (!has) return markTestSkipped('no NYC pack');
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1
          ..padding = const FakeViewPadding(left: 59, bottom: 21);
        addTearDown(tester.view.reset);
        final (g, phone) = await start(tester);
        await tester.pumpWidget(screen(g, phone));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text(tr('cs', MessageKey.gamepadBtnR1)), findsNothing);
        // The controller as the active device: badges with the button letters.
        g.pad.active.value = InputDevice.gamepad;
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byKey(ValueKey('padBadge_${tr('cs', MessageKey.gamepadBtnMenu)}')), findsOneWidget);
        // Hidden HUD: no round buttons, no speed.
        g.pad.hudHidden.value = true;
        await tester.pump();
        expect(find.byTooltip(tr('cs', MessageKey.phone)), findsNothing);
        g.pad.hudHidden.value = false;
        phone.open();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        phone.close();
        await tester.pump(const Duration(milliseconds: 400));
        g.onRemove();
      });
    }

    testWidgets('a controller drives through the game loop; the safety latch and the look snap under an overlay', (
      tester,
    ) async {
      if (!has) return markTestSkipped('no NYC pack');
      final (g, phone) = await start(tester);
      src.connect('0', 'Pad');
      // v2: the left stick up boosts.
      src.send('0', 'l.joystick - yAxis', 1);
      g.update(1 / 60);
      g.update(1 / 60);
      expect(g.drive.input.boost, isTrue);
      expect(g.pad.active.value, InputDevice.gamepad);
      src
        ..send('0', 'l.joystick - yAxis', 0)
        ..send('0', 'l.joystick - xAxis', -1);
      g.update(1 / 60);
      expect(g.drive.input.steer, -1);
      expect(g.drive.input.boost, isFalse);
      // The phone opens with the stick up: closing it, the stick does not boost until it returns.
      phone.open();
      src
        ..send('0', 'l.joystick - xAxis', 0)
        ..send('0', 'l.joystick - yAxis', 1);
      g.update(1 / 60);
      phone.close();
      g.update(1 / 60);
      g.update(1 / 60);
      expect(g.drive.input.boost, isFalse);
      src.send('0', 'l.joystick - yAxis', 0);
      // The look straightens while an overlay is open.
      src.send('0', 'r.joystick - xAxis', 1);
      for (var i = 0; i < 30; i++) {
        g.update(1 / 60);
      }
      expect(g.camera.lookPanX, greaterThan(0));
      phone.open();
      g.update(1 / 60);
      expect(g.camera.lookPanX, 0);
      phone.close();
      g.onRemove();
    });
  });
}
