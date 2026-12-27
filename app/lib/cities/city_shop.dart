import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_gen/shared_gen.dart';

import '../telemetry/telemetry.dart';
import 'city_library.dart';

/// Buying cities (specs/cities.md v6 "Nákup měst"): one non-consumable product per city outside
/// the app. Nothing here talks to the store while `sell` in `content/city_bundles.json` is false.

enum ShopState {
  /// Nothing to pay: free, owned, already on the phone, or cities are not sold.
  none,
  forSale,

  /// The store is asked for prices, or its payment sheet is open.
  busy,

  /// Waits for an approval outside the app (a parent, cash).
  pending,
  failed,

  /// The store did not give a price.
  noStore,
}

class CityShop extends ChangeNotifier {
  CityShop(this.library, {Future<Directory> Function()? dir, InAppPurchase Function()? store})
    : _dir = dir ?? getApplicationSupportDirectory,
      _open = store ?? (() => InAppPurchase.instance);

  final CityLibrary library;
  final Future<Directory> Function() _dir;
  final InAppPurchase Function() _open;

  InAppPurchase? _store;
  StreamSubscription<List<PurchaseDetails>>? _events;
  bool _sell = false;
  String _prefix = '';
  final _owned = <String>{};
  final _products = <String, ProductDetails>{};
  final _pending = <String>{};
  final _failed = <String>{};
  String? _buying;
  bool _asking = false;

  bool get sells => _sell;
  int get ownedCount => _owned.length;

  /// Reads the app's list [json] and the cities bought before; the store is asked in the background.
  Future<void> load(String json) async {
    final j = jsonDecode(json) as Map<String, Object?>;
    _sell = j['sell'] == true;
    _prefix = j['productPrefix'] as String? ?? '';
    if (!_sell) return;
    try {
      final f = await _file();
      if (await f.exists()) _owned.addAll((jsonDecode(await f.readAsString()) as List).cast<String>());
    } catch (e) {
      debugPrint('shop: owned cities ($e)'); // the store knows them too
    }
    try {
      final store = _store = _open();
      _events = store.purchaseStream.listen(_onPurchases, onError: (Object e) => debugPrint('shop: stream ($e)'));
      unawaited(refresh());
    } catch (e) {
      debugPrint('shop: no store ($e)');
    }
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_events?.cancel());
    super.dispose();
  }

  ShopState state(CityId c) {
    if (!_sell || _owned.contains(c.id)) return ShopState.none;
    final toGet = switch (library.state(c)) {
      CityState.available || CityState.outdated || CityState.failed || CityState.noSpace => true,
      _ => false,
    };
    if (!toGet) return ShopState.none;
    if (_buying == c.id) return ShopState.busy;
    if (_pending.contains(c.id)) return ShopState.pending;
    if (_products[c.id] == null) return _asking ? ShopState.busy : ShopState.noStore;
    return _failed.contains(c.id) ? ShopState.failed : ShopState.forSale;
  }

  /// The price in the player's currency, as the store writes it.
  String? price(CityId c) => _products[c.id]?.price;

  /// Asks the store for prices and for purchases this phone does not know yet.
  Future<void> refresh() async {
    if (!_sell || _asking) return;
    _asking = true;
    notifyListeners();
    await _loadProducts();
    await _restore();
    _asking = false;
    notifyListeners();
  }

  Future<bool> _loadProducts() async {
    final store = _store;
    if (store == null) return false;
    final ids = {
      for (final c in CityId.values)
        if (library.info(c) != null) '$_prefix${c.id}',
    };
    try {
      if (!await store.isAvailable().timeout(library.connectTimeout)) return false;
      final res = await store.queryProductDetails(ids).timeout(library.connectTimeout);
      for (final p in res.productDetails) {
        if (_cityOf(p.id) case final id?) _products[id] = p;
      }
      if (res.notFoundIDs.isNotEmpty) debugPrint('shop: not in the store: ${res.notFoundIDs}');
      return res.error == null;
    } catch (e) {
      debugPrint('shop: products ($e)');
      return false;
    }
  }

  /// The purchases arrive in the stream before this returns.
  Future<bool> _restore() async {
    final store = _store;
    if (store == null) return false;
    try {
      await store.restorePurchases().timeout(library.connectTimeout);
      await Future<void>.delayed(Duration.zero);
      return true;
    } catch (e) {
      debugPrint('shop: restore ($e)');
      return false;
    }
  }

  /// The "Restore purchases" button: the number of cities owned, or null without the store.
  Future<int?> restore() async {
    if (_store == null) return null;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // Purchases made on another device that the App Store has not sent here yet. May ask for the
      // password; refusing it still leaves what the phone knows.
      try {
        await InAppPurchase.instance.getPlatformAddition<InAppPurchaseStoreKitPlatformAddition>().sync();
      } catch (e) {
        debugPrint('shop: sync ($e)');
      }
    }
    return await _restore() ? ownedCount : null;
  }

  /// Opens the store's payment; a paid city starts downloading by itself.
  Future<void> buy(CityId c) async {
    final s = state(c);
    if (s == ShopState.noStore || s == ShopState.pending) {
      if (s == ShopState.noStore) {
        telemetry
          ..purchaseStarted(c.id)
          ..purchaseEnded(c.id, 'unavailable');
      }
      // A refused approval is not reported: what still waits comes back with the store's answer.
      _pending.remove(c.id);
      return refresh();
    }
    if (_buying != null || s != ShopState.forSale && s != ShopState.failed) return;
    _buying = c.id;
    _failed.remove(c.id);
    telemetry.purchaseStarted(c.id);
    notifyListeners();
    try {
      final opened = await _store!.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: _products[c.id]!));
      if (!opened) await _buyFailed(c.id);
    } catch (e) {
      debugPrint('shop: ${c.id} ($e)');
      await _buyFailed(c.id);
    }
  }

  /// The store also refuses a city that is already paid for, so it is asked before giving up.
  Future<void> _buyFailed(String id) async {
    if (_buying != id) return;
    await _restore();
    if (_buying != id) return; // owned after all
    _buying = null;
    _failed.add(id);
    telemetry.purchaseEnded(id, 'error');
    notifyListeners();
  }

  String? _cityOf(String product) {
    if (!product.startsWith(_prefix)) return null;
    final id = product.substring(_prefix.length);
    return CityId.values.any((c) => c.id == id) ? id : null;
  }

  void _onPurchases(List<PurchaseDetails> list) {
    final paid = <PurchaseDetails>[];
    for (final p in list) {
      // Google Play reports a cancelled or refused payment without a product.
      final id = p.productID.isEmpty ? _buying : _cityOf(p.productID);
      if (id == null) continue;
      switch (p.status) {
        case PurchaseStatus.purchased || PurchaseStatus.restored when p.productID.isNotEmpty && !_waits(p):
          _own(id);
          paid.add(p);
        case PurchaseStatus.pending || PurchaseStatus.purchased || PurchaseStatus.restored:
          if (_buying == id) {
            _buying = null;
            telemetry.purchaseEnded(id, 'pending');
          }
          if (p.productID.isNotEmpty) _pending.add(id);
        case PurchaseStatus.canceled:
          if (_buying == id) {
            _buying = null;
            telemetry.purchaseEnded(id, 'cancel');
          }
        case PurchaseStatus.error:
          debugPrint('shop: $id (${p.error})');
          unawaited(_buyFailed(id));
      }
    }
    if (paid.isNotEmpty) _finishing = _finishing.then((_) => _finish(paid));
    notifyListeners();
  }

  /// Google Play lists unpaid purchases among the restored ones.
  static bool _waits(PurchaseDetails p) =>
      p is GooglePlayPurchaseDetails && p.billingClientPurchase.purchaseState != PurchaseStateWrapper.purchased;

  void _own(String id) {
    final wanted = _buying == id || _pending.contains(id);
    // Bought now; an approval arriving later already ended the purchase as `pending`.
    if (wanted) telemetry.purchaseEnded(id, 'ok');
    if (_buying == id) _buying = null;
    _pending.remove(id);
    _failed.remove(id);
    _owned.add(id);
    if (wanted) library.download(CityId.byId(id)!);
  }

  /// Batches of the store are finished one after another.
  Future<void> _finishing = Future.value();
  @visibleForTesting
  Future<void> get finishing => _finishing;

  /// Written before the store hears about it: an unconfirmed purchase comes again at the next start.
  Future<void> _finish(List<PurchaseDetails> paid) async {
    try {
      await _write();
      for (final p in paid) {
        await _store?.completePurchase(p);
      }
    } catch (e) {
      debugPrint('shop: finishing ${paid.map((p) => p.productID)} ($e)');
    }
  }

  Future<File> _file() async => File('${(await _dir()).path}/owned_cities.json');

  Future<void> _write() async {
    final f = await _file();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(_owned.toList()..sort()), flush: true);
    await tmp.rename(f.path);
  }
}

/// The app-wide shop; `main` loads it after the library.
final CityShop cityShop = CityShop(cityLibrary);
