import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_gen/shared_gen.dart';

import '../cities/city_library.dart';
import '../cities/city_shop.dart';
import '../telemetry/telemetry.dart';
import 'phone_controller.dart';
import 'phone_sheet.dart' show phoneText;

/// The Travel app (specs/cities.md "Aplikace Cesty"): cities in `CityId` order with their passport
/// completion; tapping another city switches to it. A city that is not on the phone is downloaded
/// first (v5 "Města ke stažení"); a long press offers to delete a downloaded one.
/// Cities may have to be bought before the download (v6 "Nákup měst").
class TravelScreen extends StatefulWidget {
  TravelScreen({super.key, required this.phone, CityLibrary? library, CityShop? shop})
    : library = library ?? cityLibrary,
      shop = shop ?? cityShop;
  final PhoneController phone;
  final CityLibrary library;
  final CityShop shop;

  @override
  State<TravelScreen> createState() => _TravelScreenState();
}

class _TravelScreenState extends State<TravelScreen> {
  // Loaded lazily, only when the app opens and only for cities on the phone.
  final _percent = <CityId, Future<int>>{};
  Future<int> _percentOf(CityId c) => _percent[c] ??= widget.phone.passportPercent?.call(c) ?? Future.value(0);

  /// The city whose row offers deleting.
  CityId? _removing;

  void _tap(CityId c) {
    if (_removing != null) return setState(() => _removing = null);
    if (widget.library.playable(c)) {
      widget.phone.onTravel?.call(c);
    } else if (widget.shop.state(c) != ShopState.none) {
      unawaited(widget.shop.buy(c));
    } else {
      telemetry.feature('city_download');
      widget.library.download(c);
    }
  }

  /// What the last "Restore purchases" found, shown under the button.
  String? _restored;
  bool _restoring = false;

  Future<void> _restore() async {
    telemetry.feature('restore');
    setState(() => _restoring = true);
    final n = await widget.shop.restore();
    if (!mounted) return;
    setState(() {
      _restoring = false;
      _restored = n == null
          ? phoneText(context, MessageKey.travelNoStore)
          : phoneText(context, MessageKey.travelRestored, {'n': n});
    });
  }

  void _remove(CityId c) {
    setState(() => _removing = null);
    telemetry.feature('city_remove');
    unawaited(widget.library.remove(c));
  }

  @override
  void initState() {
    super.initState();
    // The Travel app is the store of the cities (specs/telemetry.md `paywall_view`).
    if (widget.shop.sells) {
      final forSale = CityId.values.where((c) => widget.shop.state(c) != ShopState.none).length;
      if (forSale > 0) telemetry.paywallShown(forSale);
    }
    widget.phone.travelRefresh?.call().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final phone = widget.phone;
    final here = CityId.byId(phone.game.city.id);
    return ListenableBuilder(
      listenable: Listenable.merge([widget.library, widget.shop]),
      builder: (context, _) => _list(context, phone, here),
    );
  }

  Widget _list(BuildContext context, PhoneController phone, CityId? here) {
    final lib = widget.library;
    return ListView(
      padding: const EdgeInsets.all(Tokens.spaceMd),
      children: [
        Text(
          phoneText(context, MessageKey.travelTitle),
          style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontHudSmall),
        ),
        const SizedBox(height: Tokens.spaceSm),
        for (final c in CityId.values)
          Padding(
            padding: const EdgeInsets.only(bottom: Tokens.spaceSm),
            child: _CityRow(
              city: c,
              here: c == here,
              percent: lib.playable(c) ? _percentOf(c) : null,
              status: _status(context, lib, widget.shop, c),
              note: phone.travelNote?.call(context, c),
              onTap: c == here || phone.onTravel == null ? null : () => _tap(c),
              onLongPress: c != here && lib.state(c) == CityState.installed
                  ? () => setState(() => _removing = c)
                  : null,
              onCancel: switch (lib.state(c)) {
                CityState.queued || CityState.downloading => () => lib.cancel(c),
                _ => null,
              },
              onRemove: _removing == c ? () => _remove(c) : null,
            ),
          ),
        if (widget.shop.sells) ...[
          TextButton(
            onPressed: _restoring ? null : _restore,
            child: Text(phoneText(context, MessageKey.travelRestore)),
          ),
          if (_restored != null)
            Text(
              _restored!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontHudSmall),
            ),
        ],
      ],
    );
  }
}

/// The line of a city that is not on the phone, or null.
String? _status(BuildContext context, CityLibrary lib, CityShop shop, CityId c) {
  final mb = {'mb': lib.info(c)?.mb ?? 0};
  switch (shop.state(c)) {
    case ShopState.none:
      break;
    case ShopState.forSale:
      return phoneText(context, MessageKey.travelBuy, {'price': shop.price(c) ?? '', ...mb});
    case ShopState.busy:
      return phoneText(context, MessageKey.travelBuying);
    case ShopState.pending:
      return phoneText(context, MessageKey.travelPending);
    case ShopState.failed:
      return phoneText(context, MessageKey.travelBuyFailed);
    case ShopState.noStore:
      return phoneText(context, MessageKey.travelNoStore);
  }
  return switch (lib.state(c)) {
    CityState.available || CityState.queued => phoneText(context, MessageKey.travelGet, mb),
    CityState.outdated => phoneText(context, MessageKey.travelUpdate, mb),
    CityState.downloading => phoneText(context, MessageKey.travelDownloading, {'pct': lib.percent}),
    CityState.installing => phoneText(context, MessageKey.travelInstalling),
    CityState.failed => phoneText(context, MessageKey.travelFailed),
    CityState.noSpace => phoneText(context, MessageKey.travelNoSpace),
    CityState.free || CityState.installed || CityState.missing => null,
  };
}

class _CityRow extends StatelessWidget {
  const _CityRow({
    required this.city,
    required this.here,
    required this.percent,
    required this.onTap,
    this.status,
    this.note,
    this.onLongPress,
    this.onCancel,
    this.onRemove,
  });
  final CityId city;
  final String? note;
  final bool here;

  /// Passport completion, null for a city that is not on the phone ([status] is shown instead).
  final Future<int>? percent;
  final String? status;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onCancel;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(Tokens.colorPhoneBar),
    borderRadius: BorderRadius.circular(Tokens.radiusButton),
    child: InkWell(
      borderRadius: BorderRadius.circular(Tokens.radiusButton),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.all(Tokens.spaceMd),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    city.name,
                    style: const TextStyle(
                      color: Color(Tokens.colorUiText),
                      fontSize: Tokens.fontHud,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: Tokens.spaceXs),
                  if (status != null)
                    Text(
                      status!,
                      style: const TextStyle(color: Color(Tokens.colorUiRoute), fontSize: Tokens.fontHudSmall),
                    )
                  else if (onRemove != null)
                    Text(
                      phoneText(context, MessageKey.travelRemoveHint),
                      style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontHudSmall),
                    )
                  else if (percent != null)
                    FutureBuilder<int>(
                      future: percent,
                      builder: (context, snap) => Text(
                        phoneText(context, MessageKey.travelPassport, {'pct': snap.data ?? 0}),
                        style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontHudSmall),
                      ),
                    ),
                  if (note != null)
                    Text(
                      note!,
                      style: const TextStyle(color: Color(Tokens.colorCoopInvite), fontSize: Tokens.fontHudSmall),
                    ),
                ],
              ),
            ),
            if (onCancel != null)
              IconButton(
                onPressed: onCancel,
                tooltip: phoneText(context, MessageKey.travelCancel),
                icon: const Icon(Icons.close, color: Color(Tokens.colorUiTextMuted)),
              ),
            if (onRemove != null)
              TextButton(onPressed: onRemove, child: Text(phoneText(context, MessageKey.travelRemove))),
            if (here)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(Tokens.colorPhoneTagLocal),
                  borderRadius: BorderRadius.circular(Tokens.radiusPill),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Tokens.spaceSm, vertical: Tokens.spaceXs),
                  child: Text(
                    phoneText(context, MessageKey.travelHere),
                    style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontFaint),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
