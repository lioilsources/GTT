import 'package:flutter/material.dart';

import '../gamepad/pad_drive.dart' show coopPadHorn;
import '../loop/loop_controller.dart';
import '../phone/phone_controller.dart' show PhoneAppId;
import '../phone/phone_sheet.dart' show phoneApps, registerPhoneApp;
import '../ui/passport.dart' show passportSections;
import 'package:shared_gen/shared_gen.dart';

import 'coop_controller.dart';
import 'coop_city.dart';
import 'coop_duo.dart';
import 'coop_meet.dart';
import 'coop_layer.dart';
import 'coop_links.dart';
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
  final city = CoopCity(coop, social, loop);
  coop.modules.add(city);
  wheelExtra.add((context, s) => notesGroup(context, city));
  feedExtra.add((context, s) => challengeCards(context, city));
  coopSettingsParts.add((context, coop) => CitySettings(city: city));
  final duo = CoopDuo(coop, social, loop);
  coop.modules.add(duo);
  coopHudParts.add((context, coop) => DuoStrip(duo: duo));
  final meet = CoopMeet(coop, social);
  coop.modules.add(meet);
  coopHudParts.add((context, coop) => MeetHud(m: meet));
  travelExtra.add(meet.travelLine);
  crewExtra.add((context, s) => meet.weekRow(context));
  Widget? postcards(BuildContext context) => coop.on ? cardsSection(context, meet) : null;
  passportSections.add(postcards);
  // A crew link that opened the app (or came while it runs) joins the crew.
  void link() {
    final code = pendingPartyCode.value;
    if (code == null) return;
    pendingPartyCode.value = null;
    if (!social.joinParty(code)) coop.showToast(coop.t(MessageKey.coopPartyBad));
  }

  // The controller's L3 honks like a short press of the horn (specs/gamepad.md "Akce jízdy").
  coopPadHorn = () {
    if (coop.on) social.honk();
  };
  pendingPartyCode.addListener(link);
  link();
  Widget? people(BuildContext context) => coop.on ? peopleSection(context, social) : null;
  passportSections.add(people);
  return () {
    pendingPartyCode.removeListener(link);
    coopPadHorn = null;
    coopHudParts.clear();
    coopSettingsParts.clear();
    wheelExtra.clear();
    crewExtra.clear();
    feedExtra.clear();
    travelExtra.clear();
    passportSections.remove(people);
    passportSections.remove(postcards);
    phoneApps.remove(PhoneAppId.contacts);
  };
}

/// The strip of a game together (waiting, start, the other's progress, the verdict) with Odejít.
class DuoStrip extends StatelessWidget {
  const DuoStrip({super.key, required this.duo});
  final CoopDuo duo;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: duo.bar,
    builder: (context, b, _) => b == null
        ? const SizedBox.shrink()
        : SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 56),
                child: Row(
                  key: const ValueKey('coop_duo_bar'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: coopPill(b.text, bg: Tokens.colorCoopInvite, ink: Tokens.colorCoopNoteInk),
                    ),
                    if (b.canLeave)
                      TextButton(
                        onPressed: duo.leave,
                        child: Text(
                          duo.t(MessageKey.coopMatchLeave),
                          style: const TextStyle(color: Color(Tokens.colorUiText)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
  );
}
