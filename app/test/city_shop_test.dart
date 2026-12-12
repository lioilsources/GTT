import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:metropole/cities/city_library.dart';
import 'package:metropole/cities/city_shop.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/l10n/app_localizations.dart';
import 'package:metropole/phone/phone_controller.dart';
import 'package:metropole/phone/travel_screen.dart';
import 'package:shared_gen/shared_gen.dart';
import 'package:world_engine/world_engine.dart' show City;

/// specs/cities.md v6 "Nákup měst", against a fake store.

const _prefix = 'x.city.';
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
  Object? buyError;
  final bought = <String>[];
  final completed = <String>[];

  /// What `restorePurchases` sends.
  List<PurchaseDetails> past = [];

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
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    bought.add(purchaseParam.productDetails.id);
    if (buyError case final e?) throw e;
    return true;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    if (!online) throw const SocketException('offline');
    events.add(past);
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async => completed.add(purchase.productID);
}

class _Library extends CityLibrary {
  final states = <CityId, CityState>{CityId.nyc: CityState.free, CityId.prague: CityState.free};
  final got = <CityId>[];
  @override
  CityState state(CityId c) => states[c] ?? CityState.available;
  @override
  CityBundleInfo? info(CityId c) =>
      state(c) == CityState.free ? null : const CityBundleInfo(version: 'v', url: '', sha256: '', bytes: 21588275);
  @override
  void download(CityId c) => got.add(c);
}

class _City extends Fake implements City {
  @override
  String get id => 'nyc';
}

class _Game extends Fake implements MetropoleGame {
  @override
  final City city = _City();
}

class _Phone extends Fake implements PhoneController {
  @override
  final MetropoleGame game = _Game();
  @override
  void Function(CityId)? get onTravel => (_) {};
  @override
  Future<int> Function(CityId)? get passportPercent => null;
  @override
  String? Function(BuildContext, CityId)? get travelNote => null;
  @override
  Future<void> Function()? get travelRefresh => null;
}

void main() {
  late Directory tmp;
  late _Store store;
  late _Library lib;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('shop');
    store = _Store();
    lib = _Library();
  });
  tearDown(() => tmp.delete(recursive: true));

  CityShop? last;
  // The store's events are delivered, and what they bought is written to the disk.
  Future<void> settle() async {
    await Future<void>.delayed(Duration.zero);
    await last?.finishing;
  }

  String list({bool sell = true}) => jsonEncode({'sell': sell, 'productPrefix': _prefix});
  Future<CityShop> open({bool sell = true}) async {
    final shop = last = CityShop(lib, dir: () async => tmp, store: () => store);
    await shop.load(list(sell: sell));
    // The first answer of the store.
    for (var i = 0; i < 10; i++) {
      await settle();
    }
    return shop;
  }

  test('a paid city downloads by itself and stays owned without the store', () async {
    final shop = await open();
    expect(shop.state(CityId.tokyo), ShopState.forSale);
    expect(shop.price(CityId.tokyo), r'$0.99');
    expect(shop.state(CityId.nyc), ShopState.none);

    await shop.buy(CityId.tokyo);
    expect(store.bought, ['x.city.tokyo']);
    expect(shop.state(CityId.tokyo), ShopState.busy);
    expect(lib.got, isEmpty);
    store.events.add([_purchase('x.city.tokyo', PurchaseStatus.purchased)]);
    await settle();
    expect(shop.state(CityId.tokyo), ShopState.none);
    expect(lib.got, [CityId.tokyo]);
    expect(store.completed, ['x.city.tokyo']);

    store.online = false;
    final again = await open();
    expect(again.state(CityId.tokyo), ShopState.none);
    expect(again.state(CityId.rio), ShopState.noStore);
    expect(lib.got, [CityId.tokyo]);
  });

  test('a cancelled payment offers the city again', () async {
    final shop = await open();
    await shop.buy(CityId.tokyo);
    // Google Play does not say which product was cancelled.
    store.events.add([_purchase('', PurchaseStatus.canceled)]);
    await settle();
    expect(shop.state(CityId.tokyo), ShopState.forSale);
    expect(lib.got, isEmpty);
  });

  test('a purchase waiting for approval unlocks only when the store confirms it', () async {
    final shop = await open();
    await shop.buy(CityId.tokyo);
    store.events.add([_purchase('x.city.tokyo', PurchaseStatus.pending)]);
    await settle();
    expect(shop.state(CityId.tokyo), ShopState.pending);
    expect(store.completed, isEmpty);
    store.events.add([_purchase('x.city.tokyo', PurchaseStatus.purchased)]);
    await settle();
    expect(shop.state(CityId.tokyo), ShopState.none);
    expect(lib.got, [CityId.tokyo]);
  });

  test('an unpaid purchase that Google Play lists as restored is not owned', () async {
    GooglePlayPurchaseDetails play(PurchaseStateWrapper s) => GooglePlayPurchaseDetails.fromPurchase(
      PurchaseWrapper(
        orderId: '1',
        packageName: '',
        purchaseTime: 0,
        purchaseToken: '',
        signature: '',
        products: const ['x.city.tokyo'],
        isAutoRenewing: false,
        originalJson: '',
        isAcknowledged: false,
        purchaseState: s,
      ),
    ).single..status = PurchaseStatus.restored;

    store.past = [play(PurchaseStateWrapper.pending)];
    final shop = await open();
    expect(shop.state(CityId.tokyo), ShopState.pending);
    expect(store.completed, isEmpty);
    store.past = [play(PurchaseStateWrapper.purchased)];
    await shop.refresh();
    await settle();
    expect(shop.state(CityId.tokyo), ShopState.none);
  });

  test('a failed payment can be tried again; a city already paid for is recognised', () async {
    final shop = await open();
    store.buyError = Exception('declined');
    await shop.buy(CityId.tokyo);
    expect(shop.state(CityId.tokyo), ShopState.failed);

    store.past = [_purchase('x.city.tokyo', PurchaseStatus.restored)];
    await shop.buy(CityId.tokyo);
    await settle();
    expect(shop.state(CityId.tokyo), ShopState.none);
    expect(lib.got, [CityId.tokyo]);
  });

  test('restoring adds the purchases of the account without downloading', () async {
    final shop = await open();
    store.past = [
      _purchase('x.city.tokyo', PurchaseStatus.restored),
      _purchase('x.city.rio', PurchaseStatus.restored),
      _purchase('something.else', PurchaseStatus.restored),
    ];
    expect(await shop.restore(), 2);
    expect(lib.got, isEmpty);
    await settle();
    expect(store.completed, ['x.city.tokyo', 'x.city.rio']);
    store.online = false;
    expect(await shop.restore(), isNull);
    expect((await open()).ownedCount, 2);
  });

  test('without the store nothing is free; asking again finds the prices', () async {
    store.online = false;
    final shop = await open();
    expect(shop.state(CityId.tokyo), ShopState.noStore);
    store.online = true;
    await shop.buy(CityId.tokyo);
    expect(store.bought, isEmpty);
    expect(lib.got, isEmpty);
    expect(shop.state(CityId.tokyo), ShopState.forSale);
  });

  test('cities that are not sold never touch the store; a downloaded city plays unpaid', () async {
    final shop = CityShop(lib, dir: () async => tmp, store: () => fail('store opened'));
    await shop.load(list(sell: false));
    expect(shop.state(CityId.tokyo), ShopState.none);

    lib.states[CityId.tokyo] = CityState.installed;
    expect((await open()).state(CityId.tokyo), ShopState.none);
  });

  for (final size in const [Size(393, 852), Size(852, 393)]) {
    testWidgets('a city is bought from its row at $size', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final shop = (await tester.runAsync(open))!;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('cs'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: TravelScreen(phone: _Phone(), library: lib, shop: shop),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(r'Koupit za $0.99 · 22 MB'), findsWidgets);
      await tester.tap(find.text(CityId.tokyo.name));
      await tester.pump();
      expect(store.bought, ['x.city.tokyo']);
      expect(find.text('Čekám na obchod…'), findsOneWidget);

      final button = find.text('Obnovit nákupy');
      await tester.scrollUntilVisible(button, 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.text('Koupená města: 0', skipOffstage: false), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
