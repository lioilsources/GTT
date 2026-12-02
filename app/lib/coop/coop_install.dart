import 'package:flutter/widgets.dart';

import '../loop/loop_controller.dart';
import '../phone/phone_controller.dart' show PhoneAppId;
import '../phone/phone_sheet.dart' show phoneApps, registerPhoneApp;
import '../ui/passport.dart' show passportSections;
import 'coop_controller.dart';
import 'coop_layer.dart';
import 'coop_social.dart';
import 'coop_social_ui.dart';

/// Wires the Spolu modules of client F into the game screen (S2–S5); returns the cleanup. The
/// global hook lists are emptied again, so a city switch starts from a clean slate.
VoidCallback installCoopModules(CoopController coop, LoopController loop) {
  if (!coop.allowed || coop.client == null) return () {};
  final social = CoopSocial(coop, loop);
  coop.modules.add(social);
  installSocialUi(social);
  registerPhoneApp(PhoneAppId.contacts, (context, phone) => CoopContactsScreen(s: social));
  Widget? people(BuildContext context) => coop.on ? peopleSection(context, social) : null;
  passportSections.add(people);
  return () {
    coopHudParts.clear();
    coopSettingsParts.clear();
    wheelExtra.clear();
    crewExtra.clear();
    feedExtra.clear();
    travelExtra.clear();
    passportSections.remove(people);
    phoneApps.remove(PhoneAppId.contacts);
  };
}
