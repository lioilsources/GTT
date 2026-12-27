// specs/telemetry.md: the checks every app copies from ol1n_telemetry plus the game's own hooks
// (screens, minigames, the city store).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:metropole/cities/city_library.dart';
import 'package:metropole/cities/city_shop.dart';
import 'package:metropole/phone/phone_controller.dart' show PhoneAppId;
import 'package:metropole/telemetry/telemetry.dart';
import 'package:ol1n_telemetry/ol1n_telemetry.dart';
import 'package:ol1n_telemetry/testing.dart';
import 'package:shared_gen/shared_gen.dart';

final _proof = PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: 'test');

PurchaseDetails _purchase(String product, PurchaseStatus status) => PurchaseDetails(
  purchaseID: '1',
  productID: product,
  verificationData: _proof,
  transactionDate: null,
  status: status,
);

class _Store extends Fake implements InAppPurchase {
  final events = StreamController<List<PurchaseDetails>>.broadcast();
  bool online = true;
  bool opens = true;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => events.stream;
  @override
  Future<bool> isAvailable() async => online;
  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async => ProductDetailsResponse(
    productDetails: [
      for (final id in ids)
        ProductDetails(id: id, title: '', description: '', price: r'$0.99', rawPrice: 0.99, currencyCode: 'USD'),
    ],
    notFoundIDs: const [],
  );
  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async => opens;
  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    if (!online) throw const SocketException('offline');
    events.add(const []);
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {}
}

class _Library extends CityLibrary {
  @override
  CityState state(CityId c) => c == CityId.nyc || c == CityId.prague ? CityState.free : CityState.available;
  @override
  CityBundleInfo? info(CityId c) =>
      state(c) == CityState.free ? null : const CityBundleInfo(version: 'v', url: '', sha256: '', bytes: 1);
  @override
  void download(CityId c) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('docs/telemetry.md lists exactly the dictionary', () {
    expect(telemetryDocProblems(metropoleDictionary, File('../docs/telemetry.md').readAsStringSync()), isEmpty);
  });

  test('no property is free text', () {
    expect(telemetryDictionaryProblems(metropoleDictionary), isEmpty);
  });

  test('app version matches pubspec.yaml', () {
    expect(telemetryVersionProblems(kAppVersion, File('pubspec.yaml').readAsStringSync()), isEmpty);
  });

  test('the code sends only dictionary events, and every one of them', () {
    expect(telemetryTrackCallProblems(metropoleDictionary), isEmpty);
  });

  test('no key, no network', () async {
    expect(await telemetryNoKeyProblems(metropoleDictionary), isEmpty);
  }, skip: const bool.fromEnvironment('TELEMETRY_DEBUG'));

  test('off means nothing', () async {
    expect(await telemetryOffProblems(metropoleDictionary), isEmpty);
  });

  test('every screen the game reports is in the dictionary', () {
    final screens = {
      screenOf(minigame: true, result: false, phoneOpen: true),
      screenOf(minigame: false, result: true, phoneOpen: false),
      screenOf(minigame: false, result: false, phoneOpen: true),
      screenOf(minigame: false, result: false, phoneOpen: false),
      for (final a in PhoneAppId.values) screenOf(minigame: false, result: false, phoneOpen: true, app: a),
    };
    expect(screens, containsAll(['minigame', 'result', 'phone', 'drive', 'travel']));
    expect(metropoleDictionary.screens, containsAll(screens));
  });

  group('game hooks', () {
    setUp(() async {
      Telemetry.resetForTest();
      telemetry.reset();
      await Telemetry.init(
        app: kTelemetryApp,
        appVersion: kAppVersion,
        dictionary: metropoleDictionary,
        store: MemoryTelemetryStore(),
        lang: () => 'en',
        pauseProps: () => {'minigames': 0},
        sink: FakeSink(),
        startTimer: false,
        observeLifecycle: false,
      );
    });

    tearDown(Telemetry.resetForTest);

    List<String> names() => [for (final e in Telemetry.debugQueue) e.name];
    TelemetryEvent last(String name) => Telemetry.debugQueue.lastWhere((e) => e.name == name);

    test('a minigame played to the end activates once; an abandoned one does not', () {
      telemetry
        ..minigameStarted('oko', difficulty: 2, world: false)
        ..minigameEnded('oko', stars: 3, aborted: false)
        ..minigameStarted('taxi', difficulty: 9, world: true)
        ..minigameEnded('taxi', stars: 0, aborted: true)
        ..minigameStarted('sipky', difficulty: 1, world: false)
        ..minigameEnded('sipky', stars: 1, aborted: false);

      expect(names().where((n) => n == 'activation'), hasLength(1));
      expect(names().where((n) => n == 'minigame_start'), hasLength(3));
      final start = Telemetry.debugQueue.firstWhere((e) => e.name == 'minigame_start');
      expect(start.props, containsPair('minigame', 'oko'));
      expect(start.props, containsPair('difficulty', 2));
      expect(start.props, containsPair('world', false));
      final ends = [for (final e in Telemetry.debugQueue.where((e) => e.name == 'minigame_end')) e.props];
      expect([for (final p in ends) p['result']], ['done', 'cancel', 'done']);
      expect(ends.first, containsPair('stars', 3));
      expect(telemetry.minigames, 3);
    });

    test('a minigame dropped by a city switch ends unscored, once', () {
      telemetry
        ..minigameStarted('dama', difficulty: 3, world: false)
        ..minigameDropped()
        ..minigameDropped();
      expect(names().where((n) => n == 'minigame_end'), hasLength(1));
      expect(last('minigame_end').props, containsPair('result', 'cancel'));
      expect(names(), isNot(contains('activation')));
    });

    test('city and screens', () {
      telemetry
        ..cityOpened('prague', travel: true)
        ..screen('drive')
        ..screen('drive')
        ..screen('travel');
      expect(last('city_open').props, containsPair('via', 'travel'));
      expect(names().where((n) => n == 'screen_view'), hasLength(2));
      expect(Telemetry.debugScreen, 'travel');
    });

    group('city store', () {
      late Directory tmp;
      late _Store store;
      late CityShop shop;

      setUp(() async {
        tmp = await Directory.systemTemp.createTemp('tel_shop');
        store = _Store();
        shop = CityShop(_Library(), dir: () async => tmp, store: () => store);
        await shop.load(jsonEncode({'sell': true, 'productPrefix': 'x.city.'}));
        for (var i = 0; i < 10; i++) {
          await Future<void>.delayed(Duration.zero);
        }
      });
      tearDown(() => tmp.delete(recursive: true));

      Future<void> settle() async {
        for (var i = 0; i < 5; i++) {
          await Future<void>.delayed(Duration.zero);
        }
        await shop.finishing;
      }

      test('a bought city is a purchase flow ending ok', () async {
        await shop.buy(CityId.tokyo);
        store.events.add([_purchase('x.city.tokyo', PurchaseStatus.purchased)]);
        await settle();
        expect(last('purchase_start').props, containsPair('city', 'tokyo'));
        expect(last('purchase_end').props, containsPair('result', 'ok'));
        expect(last('purchase_end').props, containsPair('city', 'tokyo'));
      });

      test('a cancelled payment ends cancel, a waiting one pending', () async {
        await shop.buy(CityId.tokyo);
        store.events.add([_purchase('', PurchaseStatus.canceled)]);
        await settle();
        expect(last('purchase_end').props, containsPair('result', 'cancel'));
        await shop.buy(CityId.rome);
        store.events.add([_purchase('x.city.rome', PurchaseStatus.pending)]);
        await settle();
        expect(last('purchase_end').props, containsPair('result', 'pending'));
        expect(names().where((n) => n == 'purchase_end'), hasLength(2));
      });

      test('a sheet that does not open is an error shown to the player', () async {
        store.opens = false;
        await shop.buy(CityId.tokyo);
        await settle();
        expect(last('purchase_end').props, containsPair('result', 'error'));
        expect(last('error_shown').props, containsPair('kind', 'purchase_failed'));
      });
    });
  });
}
