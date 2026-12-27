import 'package:flutter/widgets.dart';
import 'package:ol1n_telemetry/ol1n_telemetry.dart';
import 'package:shared_gen/shared_gen.dart';

import '../l10n/app_localizations.dart';
import '../phone/phone_controller.dart' show PhoneAppId;

/// Anonymous statistics (specs/telemetry.md, dictionary in docs/telemetry.md). Silent without
/// `TELEMETRY_KEY` and an `https` `TELEMETRY_HOST`; measuring never steers the game.

/// The app version this build reports; `test/telemetry_test.dart` keeps it equal to `version:` in
/// `pubspec.yaml`.
const kAppVersion = '0.9.0';

/// Id of the app in StoreMetrics `apps.yaml`.
const kTelemetryApp = 'metropole';

/// Tester build: `--dart-define=TESTER=true`.
const kTesterBuild = bool.fromEnvironment('TESTER');

/// What the player looks at: driving, a full-screen minigame, its result card, the phone home
/// screen (the pause menu) or one of the phone apps.
const kBaseScreens = {'drive', 'minigame', 'result', 'phone'};

/// Results of a purchase besides `ok`, `cancel`, `error` and `background`: `unavailable` (the
/// store gave no price), `pending` (waits for an approval outside the app).
const kPurchaseResults = {'unavailable', 'pending'};

final _cities = EnumProp({for (final c in CityId.values) c.id});
final _minigames = EnumProp({for (final m in MinigameId.values) m.id});

/// The one event dictionary of Metropole, mirrored in `docs/telemetry.md`.
final metropoleDictionary = TelemetryDictionary(
  appVersion: kAppVersion,
  languages: {for (final l in AppLocalizations.supportedLocales) telemetryLocaleId(l)},
  screens: {...kBaseScreens, for (final a in PhoneAppId.values) a.name},
  features: {'restore', 'city_download', 'city_remove'},
  errorKinds: {'store_unavailable', 'purchase_failed'},
  sessionPause: {'minigames': const IntProp(100000)},
  events: {
    'city_open': {
      'city': _cities,
      'via': const EnumProp({'start', 'travel'}),
    },
    ...TelemetryDictionary.flow(
      'minigame',
      results: {'done'},
      start: {'minigame': _minigames, 'difficulty': const IntProp(10), 'world': const BoolProp()},
      end: {'minigame': _minigames, 'stars': const IntProp(3)},
    ),
    'paywall_view': {'for_sale': const IntProp(100)},
    ...TelemetryDictionary.flow(
      'purchase',
      results: kPurchaseResults,
      start: {'city': _cities},
      end: {'city': _cities},
    ),
  },
);

/// `lang` of every event: the language MaterialApp picks with its default resolution.
String telemetryLang() => telemetryLocaleId(
  basicLocaleListResolution(WidgetsBinding.instance.platformDispatcher.locales, AppLocalizations.supportedLocales),
);

/// The screen name for the game's state.
String screenOf({required bool minigame, required bool result, required bool phoneOpen, PhoneAppId? app}) {
  if (minigame) return 'minigame';
  if (result) return 'result';
  if (phoneOpen) return app?.name ?? 'phone';
  return 'drive';
}

/// Turns game moments into events; nothing here is read back by the game.
class MetropoleTelemetry {
  TelemetryFlow? _minigame;
  String? _minigameId;
  TelemetryFlow? _purchase;
  String? _purchaseCity;

  /// Minigames started this process (sent with `session_pause`).
  int minigames = 0;

  /// Reports the screen; the package ignores the same screen again.
  void screen(String name) => Telemetry.screen(name);

  /// A city screen started: at app start, or after the Travel app.
  void cityOpened(String city, {required bool travel}) {
    Telemetry.track('city_open', {'city': city, 'via': travel ? 'travel' : 'start'});
  }

  void minigameStarted(String minigame, {required int difficulty, required bool world}) {
    minigameDropped();
    minigames++;
    _minigameId = minigame;
    _minigame = Telemetry.flow('minigame', {
      'minigame': minigame,
      'difficulty': difficulty.clamp(0, 10),
      'world': world,
    }, () => {'minigame': minigame, 'stars': 0});
  }

  /// The loop result of a minigame; [aborted] = left before its end.
  void minigameEnded(String minigame, {required int stars, required bool aborted}) {
    final flow = _minigame;
    _minigame = null;
    _minigameId = null;
    if (flow == null || flow.ended) return;
    flow.end(aborted ? 'cancel' : 'done', {'minigame': minigame, 'stars': stars.clamp(0, 3)});
    // The first minigame played to the end is the first real use.
    if (!aborted) Telemetry.activation();
  }

  /// A minigame still open ends unscored (`cancel`): the city screen went away (Travel app).
  void minigameDropped() {
    final id = _minigameId;
    if (id != null) minigameEnded(id, stars: 0, aborted: true);
  }

  /// The Travel app opened while cities are sold; [forSale] = cities that can be bought now.
  void paywallShown(int forSale) {
    Telemetry.track('paywall_view', {'for_sale': forSale.clamp(0, 100)});
  }

  /// The payment sheet of a city is asked for.
  void purchaseStarted(String city) {
    _purchase?.end('cancel', {'city': _purchaseCity!});
    _purchaseCity = city;
    _purchase = Telemetry.flow('purchase', {'city': city}, () => {'city': city});
  }

  /// The purchase of [city] ended with [result] (`ok`, `cancel`, `error`, `unavailable`,
  /// `pending`); nothing when no purchase of that city is open.
  void purchaseEnded(String city, String result) {
    final flow = _purchase;
    if (flow == null || _purchaseCity != city) return;
    _purchase = null;
    _purchaseCity = null;
    if (flow.ended) return;
    flow.end(result, {'city': city});
    if (result == 'error') Telemetry.errorShown('purchase_failed');
    if (result == 'unavailable') Telemetry.errorShown('store_unavailable');
  }

  /// Features of the Travel app (`restore`, `city_download`, `city_remove`).
  void feature(String name) => Telemetry.feature(name);

  @visibleForTesting
  void reset() {
    _minigame = null;
    _minigameId = null;
    _purchase = null;
    _purchaseCity = null;
    minigames = 0;
  }
}

/// The app-wide hooks.
final telemetry = MetropoleTelemetry();
