import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart' show artAssetRoot;
import 'package:ol1n_telemetry/ol1n_telemetry.dart' show Telemetry;
import 'package:shared_gen/shared_gen.dart';

import '../game/camera_view.dart';
import '../game/game_settings.dart';
import '../gamepad/pad_overlay.dart';
import '../phone/phone_sheet.dart' show messageKey, phoneText;
import '../telemetry/stats_setting.dart';
import 'app_icon.dart';

/// Extra blocks at the end of the Settings app (Spolu, specs/coop.md "Nastavení"), added and
/// removed by their features.
final List<Widget Function(BuildContext context)> settingsSections = [];

/// Asset of a mode's whole icon (1024², `metro sync` copies it from assets/ui/app_icon/).
String appIconAsset(AppIconMode mode) => '${artAssetRoot}ui/app_icon/${mode.name}.png';

/// The Settings app of the phone: the camera views as rows, the chosen one with ✓
/// (specs/camera.md "Přepínání"), then the app icon colour mode as a row of five tiles
/// (specs/appicon.md "Výběr ve hře"); a tap selects at once. At the end the "Hra" block with
/// the traffic switch (specs/traffic.md v8), then the anonymous statistics switch (specs/telemetry.md).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.icons, required this.camera, this.game});
  final AppIconController icons;
  final CameraViewController camera;

  /// The game settings shown; null = the app's [gameSettings].
  final GameSettings? game;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([icons, camera]),
    builder: (context, _) => ListView(
      padding: const EdgeInsets.all(Tokens.spaceMd),
      children: [
        for (final v in camera.views)
          InkWell(
            key: ValueKey('camera_${v.name}'),
            onTap: () => camera.pick(v),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Tokens.spaceSm),
              child: Text(
                '${v == camera.shown ? '✓ ' : ''}${phoneText(context, cameraViewKey(v))}',
                style: TextStyle(
                  color: const Color(Tokens.colorUiText),
                  fontSize: Tokens.fontHudSmall,
                  fontWeight: v == camera.shown ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          ),
        const SizedBox(height: Tokens.spaceMd),
        Text(
          phoneText(context, MessageKey.appIconTitle),
          style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontHudSmall),
        ),
        const SizedBox(height: Tokens.spaceSm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final m in AppIconMode.values)
              Expanded(
                child: _Tile(mode: m, selected: m == icons.mode, onTap: () => icons.pick(m)),
              ),
          ],
        ),
        // Android switches the launcher entry only when the app goes to background.
        if (defaultTargetPlatform == TargetPlatform.android) ...[
          const SizedBox(height: Tokens.spaceSm),
          Text(
            phoneText(context, MessageKey.appIconLater),
            style: const TextStyle(color: Color(Tokens.colorUiTextFaint), fontSize: Tokens.fontFaint),
          ),
        ],
        for (final s in [...settingsSections]) s(context),
        GameSettingsSection(settings: game ?? gameSettings),
        // Anonymous statistics (specs/telemetry.md): only a build that can send shows the switch.
        if (Telemetry.isConfigured) const StatsSettingsSection(),
      ],
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.mode, required this.selected, required this.onTap});
  final AppIconMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = phoneText(context, messageKey('appIcon_${mode.name}'));
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: PadFocusable(
        onActivate: onTap,
        child: GestureDetector(
          key: ValueKey('appIcon_${mode.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Tokens.spaceXs),
            child: Column(
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Color(selected ? Tokens.colorPhoneApp : Tokens.colorPhoneScreen),
                        width: 3,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        appIconAsset(mode),
                        cacheWidth: 192,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const ColoredBox(color: Color(Tokens.colorPhoneBar)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: Tokens.spaceXs),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(selected ? Tokens.colorUiText : Tokens.colorUiTextMuted),
                    fontSize: Tokens.fontFaint,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
