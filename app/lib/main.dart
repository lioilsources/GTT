import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mg_api/mg_api.dart' show artAssetRoot, artAvailable, artBundle, loadArtIndex;
import 'package:npc_dialogue/npc_dialogue.dart' show DialogueView;
import 'package:ol1n_telemetry/ol1n_telemetry.dart';
import 'package:path_provider/path_provider.dart';

import 'appicon/app_icon.dart';
import 'appicon/settings_screen.dart';
import 'cities/cities.dart';
import 'cities/city_library.dart';
import 'cities/city_shop.dart';
import 'coop/coop_links.dart';
import 'diag/error_log.dart';
import 'package:world_engine/world_engine.dart' show World3D;
import 'game/camera_view.dart';
import 'game/metropole_game.dart' show GameAssets;
import 'game/paint/car_sprites.dart';
import 'game/perf_probe.dart' show autoBench;
import 'gamepad/gamepad_service.dart';
import 'gamepad/pad_overlay.dart';
import 'l10n/app_localizations.dart';
import 'phone/phone_controller.dart' show PhoneAppId;
import 'phone/phone_sheet.dart' show registerPhoneApp;
import 'audio/engine_audio.dart';
import 'radio/radio_controller.dart';
import 'radio/radio_screen.dart';
import 'telemetry/telemetry.dart';
import 'ui/game_screen.dart';
import 'package:shared_gen/shared_gen.dart';

/// Time since `main` started; the benchmark reports the first playable frame against it (specs/bench.md).
final Stopwatch appClock = Stopwatch();

Future<void> main() async {
  final launchedAt = DateTime.now();
  appClock.start();
  WidgetsFlutterBinding.ensureInitialized();
  // Release diagnostics (specs/diag.md): the last error with its stack, for the debug panel.
  errorLog.install();
  unawaited(errorLog.load());
  final lastCity = await FileCityStore().read();
  // Anonymous statistics (specs/telemetry.md): not awaited, the game never waits on it, and a build
  // without TELEMETRY_KEY records nothing. A last city on the phone = played before measuring began.
  unawaited(_initTelemetry(launchedAt, hadData: lastCity != null));
  // Orientation (specs/gamepad.md "Orientace (F)"): portrait as before; a phone with a controller
  // connected at start is landscape before the first frame. The benchmark ignores the controller.
  gamepad.enabled = !autoBench;
  await gamepad.start();
  // NPC dialogues take the controller like every overlay (specs/gamepad.md v2 "Překryvy ovladačem").
  DialogueView.padWrap = padWrapClose;
  // Downloaded cities (specs/cities.md v5), before anything reads art or a city.
  try {
    final list = await rootBundle.loadString('${GameAssets.shared}content/city_bundles.json');
    await cityLibrary.load(list);
    await cityShop.load(list); // specs/cities.md v6: the store itself is not waited for
  } catch (e) {
    debugPrint('cities: no bundle list ($e)');
  }
  artBundle = cityAssets;
  artAvailable = cityLibrary.hasArt;
  // Generated art (specs/art.md): what exists comes from index.json only; missing = placeholders.
  final art = await loadArtIndex(rootBundle);
  // Car sprites (specs/art.md v2 "Auta"): decoded lazily on first use, procedural until then.
  carSprites = CarSprites(
    has: art.has,
    load: (path) async {
      final data = await rootBundle.load('$artAssetRoot$path');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      return (await codec.getNextFrame()).image;
    },
  );
  // App icon colour mode (specs/appicon.md): a device preference; the stored mode goes to the
  // system once at start and the Settings app of the phone picks another.
  final appIcon = AppIconController();
  unawaited(appIcon.load());
  // Camera view (specs/camera.md): a device setting, read before the first game starts.
  // 3D views (specs/camera.md v2): Flutter GPU and its shaders, or top-down only.
  world3d = await World3D.load();
  cameraViews.has3d = world3d != null;
  await cameraViews.load();
  // Car radio (specs/radio.md): a device setting; the first game hands it the tuning.
  await radio.load();
  await engineAudio.load();
  registerPhoneApp(PhoneAppId.radio, (context, phone) => RadioScreen(radio: radio));
  registerPhoneApp(PhoneAppId.settings, (context, phone) => SettingsScreen(icons: appIcon, camera: cameraViews));
  // Start city (specs/cities.md): no URL parameter on F, then the last city, then the first
  // one; only cities that are on the phone.
  // Crew invitation links (specs/coop.md S6): /m/<code> or ?party=<code>, at start and while running.
  CoopLinkObserver.instance.install();
  final city = pickStartCity(_cityDefine.isEmpty ? null : _cityDefine, lastCity, cityLibrary.playableCities);
  runApp(MetropoleApp(city: city));
}

Future<void> _initTelemetry(DateTime launchedAt, {required bool hadData}) async {
  try {
    final dir = await getApplicationSupportDirectory();
    await Telemetry.init(
      app: kTelemetryApp,
      appVersion: kAppVersion,
      dictionary: metropoleDictionary,
      store: FileTelemetryStore('${dir.path}/telemetry'),
      lang: telemetryLang,
      tester: kTesterBuild,
      hadDataBefore: () => hadData,
      pauseProps: () => {'minigames': telemetry.minigames.clamp(0, 100000)},
      launchedAt: launchedAt,
    );
  } catch (e) {
    debugPrint('telemetry: $e');
  }
}

class MetropoleApp extends StatelessWidget {
  const MetropoleApp({super.key, this.city = CityId.nyc});

  final CityId city;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(Tokens.colorBrandAccent),
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: GameScreen(city: city),
      // A deep link's path is not a route of the app (CoopLinkObserver reads it): always start at home.
      initialRoute: '/',
    );
  }
}

/// Measuring builds only: `--dart-define=CITY=<id>` starts in that city (like W's URL parameter).
const _cityDefine = String.fromEnvironment('CITY');
