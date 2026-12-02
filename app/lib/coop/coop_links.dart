import 'package:flutter/widgets.dart';

/// Invitation links into the app (specs/coop.md S6, plan 07 kap. 7 "Jeden odkaz pro pozvánku"):
/// `https://<links host>/m/<code>` opens the app through Universal Links / App Links (the host and
/// the files on it are set up outside the repo, docs/coop-links.md); `?party=<code>` (the web link)
/// works too. Flutter's own deep linking hands the path as a route name; no plugin.

/// The crew code of a link, or null: `/m/<code>`, `…/m/<code>/`, `?party=<code>` or `?join=<code>`.
String? partyCodeFromLink(String link) {
  final u = Uri.tryParse(link.trim());
  if (u == null) return null;
  final q = u.queryParameters['party'] ?? u.queryParameters['join'];
  if (q != null && q.isNotEmpty) return q;
  final seg = u.pathSegments.where((s) => s.isNotEmpty).toList();
  final i = seg.lastIndexOf('m');
  if (i >= 0 && i + 1 < seg.length) return seg[i + 1];
  return null;
}

/// The last crew code that came through a link, until Spolu takes it.
final pendingPartyCode = ValueNotifier<String?>(null);

/// Catches links while the app runs (didPushRouteInformation) and the one it started with.
class CoopLinkObserver with WidgetsBindingObserver {
  CoopLinkObserver._();
  static final CoopLinkObserver instance = CoopLinkObserver._();
  bool _on = false;

  void install() {
    if (_on) return;
    _on = true;
    WidgetsBinding.instance.addObserver(this);
    take(WidgetsBinding.instance.platformDispatcher.defaultRouteName);
  }

  /// True when [link] carried a crew code.
  bool take(String link) {
    final c = partyCodeFromLink(link);
    if (c == null) return false;
    pendingPartyCode.value = c;
    return true;
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async => take(routeInformation.uri.toString());
}
