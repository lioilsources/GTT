import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_gen/shared_gen.dart';

import '../phone/phone_sheet.dart' show phoneText;

/// The "Hra" settings of the device (specs/traffic.md v8 "Vypínač provozu"), not the save:
/// `game_settings.json` in the documents dir, `{"traffic": true}`.
class GameSettings extends ChangeNotifier {
  GameSettings({Future<Directory> Function()? dir}) : _dir = dir ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _dir;
  bool _traffic = true;

  /// City traffic: traffic cars, trams and police (K6). On by default.
  bool get traffic => _traffic;
  set traffic(bool v) {
    if (v == _traffic) return;
    _traffic = v;
    notifyListeners();
    _saving = _saving.then((_) => _save());
  }

  /// Saves run one after another: they share the temporary file.
  Future<void> _saving = Future.value();
  @visibleForTesting
  Future<void> get saved => _saving;

  Future<File> _file() async => File('${(await _dir()).path}/game_settings.json');

  /// Reads the stored settings; a missing or broken file leaves traffic on.
  Future<void> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return;
      final on = parseTrafficOn(await f.readAsString());
      if (on == _traffic) return;
      _traffic = on;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final f = await _file();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode({'traffic': _traffic}), flush: true);
      await tmp.rename(f.path);
    } catch (_) {}
  }
}

/// `traffic` of a `game_settings.json` text; unreadable text or field = on.
bool parseTrafficOn(String? text) {
  if (text == null) return true;
  try {
    final j = jsonDecode(text);
    final v = j is Map ? j['traffic'] : null;
    return v is bool ? v : true;
  } catch (_) {
    return true;
  }
}

/// The app's game settings (device setting across city switches), read once at start.
final gameSettings = GameSettings()..load();

/// The "Hra" block of the Settings app: the traffic switch with its hint; applies at once.
class GameSettingsSection extends StatelessWidget {
  const GameSettingsSection({super.key, required this.settings});
  final GameSettings settings;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) => Padding(
      padding: const EdgeInsets.only(top: Tokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            phoneText(context, MessageKey.settingGameTitle),
            style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontHudSmall),
          ),
          Row(
            children: [
              Switch(
                key: const ValueKey('setting_traffic'),
                value: settings.traffic,
                activeThumbColor: const Color(Tokens.colorRadioAccent),
                onChanged: (v) => settings.traffic = v,
              ),
              const SizedBox(width: Tokens.spaceSm),
              Expanded(
                child: Text(
                  phoneText(context, MessageKey.settingTraffic),
                  style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontHudSmall),
                ),
              ),
            ],
          ),
          Text(
            phoneText(context, MessageKey.settingTrafficHint),
            style: const TextStyle(color: Color(Tokens.colorUiTextFaint), fontSize: Tokens.fontFaint),
          ),
        ],
      ),
    ),
  );
}
