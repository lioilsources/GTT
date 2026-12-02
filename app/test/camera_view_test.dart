import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/appicon/app_icon.dart';
import 'package:metropole/appicon/settings_screen.dart';
import 'package:metropole/game/camera_view.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/camera.md v2 (parity F-096, F-074): F has all four views, the 3D ones (chase, cockpit)
/// only with Flutter GPU; the choice is a device setting in camera.json; the HUD button and the
/// Settings app switch it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('four views in cycle order, each with a name in both locales; without Flutter GPU two', () {
    expect(CameraView.values.map((v) => v.name), ['topdown', 'high', 'chase', 'cockpit']);
    expect(nextCameraView(CameraView.topdown), CameraView.high);
    expect(nextCameraView(CameraView.high), CameraView.chase);
    expect(nextCameraView(CameraView.chase), CameraView.cockpit);
    expect(nextCameraView(CameraView.cockpit), CameraView.topdown);
    expect(nextCameraView(CameraView.high, has3d: false), CameraView.topdown);
    expect(isPerspective(CameraView.chase) && isPerspective(CameraView.cockpit), isTrue);
    expect(isPerspective(CameraView.high), isFalse);
    for (final v in CameraView.values) {
      for (final locale in ['cs', 'en']) {
        expect(tr(locale, cameraViewKey(v)), isNotEmpty);
      }
    }
  });

  test('camera.json: the view id; unknown ids are top-down', () async {
    expect(parseCameraView('{"mode":"high"}'), CameraView.high);
    expect(parseCameraView('{"mode":"chase"}'), CameraView.chase);
    expect(parseCameraView('{"mode":"cockpit"}'), CameraView.cockpit);
    expect(parseCameraView('{"mode":"orbit"}'), CameraView.topdown);
    expect(parseCameraView('nope'), CameraView.topdown);

    final dir = await Directory.systemTemp.createTemp('camera');
    addTearDown(() => dir.delete(recursive: true));
    final store = FileCameraViewStore(() async => dir);
    expect(await store.read(), CameraView.topdown);
    await store.write(CameraView.high);
    expect(File('${dir.path}/camera.json').readAsStringSync(), '{"mode":"high"}');
    expect(await FileCameraViewStore(() async => dir).read(), CameraView.high);

    final none = FileCameraViewStore(() async => throw const FileSystemException('none'));
    expect(await none.read(), CameraView.topdown);
    await none.write(CameraView.high);
  });

  test('controller: load, next goes round the cycle and stores', () async {
    final store = MemoryCameraViewStore(CameraView.high);
    final c = CameraViewController(store: store)..has3d = true;
    var changes = 0;
    c.addListener(() => changes++);
    await c.load();
    expect(c.view, CameraView.high);
    await c.next();
    expect(c.view, CameraView.chase);
    await c.next();
    expect(c.view, CameraView.cockpit);
    await c.next();
    expect(c.view, CameraView.topdown);
    expect(store.view, CameraView.topdown);
    await c.pick(CameraView.topdown); // no change
    expect(changes, 4);
  });

  test('controller without Flutter GPU: a stored 3D view is shown from above, the cycle has two', () async {
    final c = CameraViewController(store: MemoryCameraViewStore(CameraView.cockpit));
    await c.load();
    expect(c.view, CameraView.cockpit);
    expect(c.shown, CameraView.topdown);
    expect(c.views, [CameraView.topdown, CameraView.high]);
    await c.next();
    expect(c.view, CameraView.high);
  });

  testWidgets('Settings app: a row per view, the chosen one with ✓, a tap picks', (tester) async {
    final camera = CameraViewController(store: MemoryCameraViewStore());
    final icons = AppIconController(store: MemoryAppIconStore(), native: (_) async {});
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('cs'),
        supportedLocales: const [Locale('cs'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: SettingsScreen(icons: icons, camera: camera)),
      ),
    );
    expect(find.text('✓ ${tr('cs', MessageKey.cameraTopdown)}'), findsOneWidget);
    expect(find.text(tr('cs', MessageKey.cameraHigh)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('camera_high')));
    await tester.pump();
    expect(camera.view, CameraView.high);
    expect(find.text('✓ ${tr('cs', MessageKey.cameraHigh)}'), findsOneWidget);
    // Without Flutter GPU the 3D views are not offered.
    expect(find.byKey(const ValueKey('camera_chase')), findsNothing);
    camera.has3d = true;
    await camera.pick(CameraView.cockpit);
    await tester.pump();
    expect(find.text('✓ ${tr('cs', MessageKey.cameraCockpit)}'), findsOneWidget);
    expect(find.byKey(const ValueKey('camera_chase')), findsOneWidget);
  });
}
