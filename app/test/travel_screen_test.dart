import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/cities/city_library.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/l10n/app_localizations.dart';
import 'package:metropole/phone/phone_controller.dart';
import 'package:metropole/phone/travel_screen.dart';
import 'package:shared_gen/shared_gen.dart';
import 'package:world_engine/world_engine.dart' show City;

/// specs/cities.md v5 "Cesty": what a row says and does for each state of a city.

class _City extends Fake implements City {
  @override
  String get id => 'nyc';
}

class _Game extends Fake implements MetropoleGame {
  @override
  final City city = _City();
}

class _Phone extends Fake implements PhoneController {
  final travelled = <CityId>[];
  @override
  final MetropoleGame game = _Game();
  @override
  void Function(CityId)? get onTravel => travelled.add;
  @override
  Future<int> Function(CityId)? get passportPercent =>
      (_) async => 7;
  @override
  String? Function(BuildContext, CityId)? get travelNote => null;
  @override
  Future<void> Function()? get travelRefresh => null;
}

class _Library extends CityLibrary {
  final states = <CityId, CityState>{CityId.nyc: CityState.free, CityId.prague: CityState.free};
  final calls = <String>[];
  @override
  int get percent => 42;
  @override
  CityState state(CityId c) => states[c] ?? CityState.available;
  @override
  CityBundleInfo? info(CityId c) => const CityBundleInfo(version: 'v', url: '', sha256: '', bytes: 21588275);
  @override
  void download(CityId c) => calls.add('get ${c.id}');
  @override
  void cancel(CityId c) => calls.add('cancel ${c.id}');
  @override
  Future<void> remove(CityId c) async => calls.add('remove ${c.id}');
  void put(CityId c, CityState s) {
    states[c] = s;
    notifyListeners();
  }
}

void main() {
  for (final size in const [Size(393, 852), Size(852, 393)]) {
    testWidgets('a city is downloaded, played and deleted from its row at $size', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final phone = _Phone(), lib = _Library();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('cs'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: TravelScreen(phone: phone, library: lib),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pas 7 %'), findsWidgets);
      expect(find.text('Stáhnout · 22 MB'), findsWidgets);

      final tokyo = find.text(CityId.tokyo.name);
      await tester.tap(tokyo);
      expect(lib.calls, ['get tokyo']);
      expect(phone.travelled, isEmpty);

      lib.put(CityId.tokyo, CityState.downloading);
      await tester.pump();
      expect(find.text('Stahuju… 42 %'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      expect(lib.calls.last, 'cancel tokyo');

      lib.put(CityId.tokyo, CityState.installed);
      await tester.pumpAndSettle();
      await tester.tap(tokyo);
      expect(phone.travelled, [CityId.tokyo]);

      await tester.longPress(tokyo);
      await tester.pumpAndSettle();
      expect(find.text('Postup ve městě zůstane.'), findsOneWidget);
      await tester.tap(find.text('Smazat z telefonu'));
      expect(lib.calls.last, 'remove tokyo');

      // A city inside the app has nothing to delete.
      await tester.longPress(find.text(CityId.prague.name));
      await tester.pumpAndSettle();
      expect(find.text('Smazat z telefonu'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
