import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_gen/shared_gen.dart';

import '../phone/phone_sheet.dart' show phoneText;
import 'coop_controller.dart';

/// Spolu HUD over the game (specs/coop.md): the toast strip; S2–S5 add their buttons and cards
/// through [coopHudParts].
class CoopLayer extends StatelessWidget {
  const CoopLayer({super.key, required this.coop});
  final CoopController coop;

  @override
  Widget build(BuildContext context) {
    if (!coop.allowed) return const SizedBox.shrink();
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final p in [...coopHudParts]) p(context, coop),
        ValueListenableBuilder<String?>(
          valueListenable: coop.toast,
          builder: (context, text, _) => text == null
              ? const SizedBox.shrink()
              : SafeArea(
                  child: Align(
                    alignment: const Alignment(0, -0.62),
                    child: IgnorePointer(child: coopPill(text)),
                  ),
                ),
        ),
      ],
    );
  }
}

/// HUD parts of the Spolu modules (S2 horn and cards, S4 match strip, S5 meetup pill).
final List<Widget Function(BuildContext context, CoopController coop)> coopHudParts = [];

Widget coopPill(String text, {int bg = Tokens.colorCoopTagBg, int ink = Tokens.colorCoopTagInk}) => DecoratedBox(
  decoration: BoxDecoration(color: Color(bg), borderRadius: BorderRadius.circular(Tokens.radiusPill)),
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(color: Color(ink), fontSize: Tokens.fontNotice, fontWeight: FontWeight.w600),
    ),
  ),
);

/// The Spolu block of the Settings app (specs/coop.md "Nastavení"): switch, state, name, new name;
/// S2–S5 sections follow from [coopSettingsParts].
class CoopSettings extends StatefulWidget {
  const CoopSettings({super.key, required this.coop});
  final CoopController coop;

  @override
  State<CoopSettings> createState() => _CoopSettingsState();
}

/// Settings parts of the Spolu modules (crew, blocked, signs, traces).
final List<Widget Function(BuildContext context, CoopController coop)> coopSettingsParts = [];

class _CoopSettingsState extends State<CoopSettings> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final coop = widget.coop;
    final c = coop.client;
    if (c == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: coop,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Tokens.spaceMd),
          coopHeading(context, MessageKey.coopTitle),
          coopRow(
            '${coop.on ? '✓ ' : ''}${phoneText(context, MessageKey.coopSetting)}',
            key: const ValueKey('coop_switch'),
            onTap: () => coop.setOn(!coop.on),
            bold: coop.on,
          ),
          coopNote(coop.statusLine()),
          coopNote(phoneText(context, MessageKey.coopYourName, {'name': coop.nameOf(c.name)})),
          if (coop.on)
            coopRow(
              phoneText(context, MessageKey.coopNewName),
              key: const ValueKey('coop_rename'),
              onTap: () {
                if (!c.rename()) coop.showToast(phoneText(context, MessageKey.coopOffline));
              },
            ),
          if (coop.on)
            for (final p in [...coopSettingsParts]) p(context, coop),
        ],
      ),
    );
  }
}

Widget coopHeading(BuildContext context, MessageKey k) => Padding(
  padding: const EdgeInsets.only(top: Tokens.spaceSm, bottom: Tokens.spaceSm),
  child: Text(
    phoneText(context, k),
    style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontHudSmall),
  ),
);

Widget coopRow(String text, {Key? key, VoidCallback? onTap, bool bold = false}) => InkWell(
  key: key,
  onTap: onTap,
  child: Padding(
    padding: const EdgeInsets.symmetric(vertical: Tokens.spaceSm),
    child: Text(
      text,
      style: TextStyle(
        color: Color(onTap == null ? Tokens.colorUiTextMuted : Tokens.colorUiText),
        fontSize: Tokens.fontHudSmall,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      ),
    ),
  ),
);

Widget coopNote(String text) => Padding(
  padding: const EdgeInsets.only(bottom: Tokens.spaceXs),
  child: Text(text, style: const TextStyle(color: Color(Tokens.colorUiTextFaint), fontSize: Tokens.fontFaint)),
);
