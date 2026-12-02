import 'package:coop_core/coop_core.dart';

/// Notifications of Spolu in the apps (plan 07 kap. 7.4, K10: invitations and challenge results only,
/// after consent). Off unless the build has `--dart-define=COOP_PUSH=true`; even then nothing is sent
/// until a provider is plugged in ([coopNotifier]), because push needs keys and services outside the
/// repo (APNs key, Firebase project, a server sender; docs/coop-links.md "Oznámení").
const coopPushDefine = bool.fromEnvironment('COOP_PUSH');

/// What a provider does: ask the system for consent, show one notification.
abstract interface class CoopNotifier {
  Future<bool> requestConsent();
  Future<void> show(String kind, String title, String body);
}

/// The default provider: nothing.
class NoCoopNotifier implements CoopNotifier {
  const NoCoopNotifier();
  @override
  Future<bool> requestConsent() async => false;
  @override
  Future<void> show(String kind, String title, String body) async {}
}

/// The provider of this build (set by a future plugin wiring in main.dart).
CoopNotifier coopNotifier = const NoCoopNotifier();

/// Consent kept on the device (`metropole:coopPush` = '1'); default off.
bool coopPushOn(KeyStore? store) => coopPushDefine && readSwitch(store, pushKey, fallback: false);

/// An invitation or a challenge result while the app is in the background: one notification if allowed.
Future<void> coopNotify(KeyStore? store, {required bool background, required String kind, required String title, String body = ''}) async {
  if (!background || !coopPushOn(store)) return;
  await coopNotifier.show(kind, title, body);
}
