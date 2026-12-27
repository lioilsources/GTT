import 'package:flutter/material.dart';
import 'package:ol1n_telemetry/ol1n_telemetry.dart';
import 'package:shared_gen/shared_gen.dart';

import '../phone/phone_sheet.dart' show phoneText;

/// The "Anonymní statistiky" switch at the end of the Settings app (specs/telemetry.md
/// "Vypínač"); shown only in a build that can send ([Telemetry.isConfigured]). Off wipes the queue
/// at once.
class StatsSettingsSection extends StatefulWidget {
  const StatsSettingsSection({super.key});

  @override
  State<StatsSettingsSection> createState() => _StatsSettingsSectionState();
}

class _StatsSettingsSectionState extends State<StatsSettingsSection> {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Tokens.spaceMd),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Switch(
              key: const ValueKey('setting_stats'),
              value: Telemetry.isEnabled,
              activeThumbColor: const Color(Tokens.colorRadioAccent),
              onChanged: (v) async {
                await Telemetry.setEnabled(v);
                if (mounted) setState(() {});
              },
            ),
            const SizedBox(width: Tokens.spaceSm),
            Expanded(
              child: Text(
                phoneText(context, MessageKey.settingStats),
                style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontHudSmall),
              ),
            ),
          ],
        ),
        Text(
          phoneText(context, MessageKey.settingStatsHint),
          style: const TextStyle(color: Color(Tokens.colorUiTextFaint), fontSize: Tokens.fontFaint),
        ),
      ],
    ),
  );
}
