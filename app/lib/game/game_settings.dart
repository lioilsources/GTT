import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_gen/shared_gen.dart';

import '../phone/phone_sheet.dart' show phoneText;

/// The "Hra" settings of the device (specs/traffic.md v8 "Vypínač provozu"), not the save:
/// `game_settings.json` in the documents dir, `{"traffic": true, "raceOffers": true, "raceEco": {…}}`
/// (race offers and the race money day state of specs/raceworld.md, specs/economy.md v6; podium
/// photos and the record-holder day of specs/racecups.md).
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

  bool _raceOffers = true;

  /// Offers of other people's races (specs/raceworld.md "Nastavení", R4). On by default.
  bool get raceOffers => _raceOffers;
  set raceOffers(bool v) {
    if (v == _raceOffers) return;
    _raceOffers = v;
    notifyListeners();
    _saving = _saving.then((_) => _save());
  }

  Map<String, Object?>? _raceEco;

  /// The race money of the day (economy v6 `EconomyRace` JSON), kept outside the city save.
  Map<String, Object?>? get raceEco => _raceEco;
  set raceEco(Map<String, Object?>? v) {
    _raceEco = v;
    _saving = _saving.then((_) => _save());
  }

  List<Object?>? _raceCards;

  /// Podium photos (specs/racecups.md "Fotka z pódia"), newest first, as stored JSON.
  List<Object?>? get raceCards => _raceCards;
  set raceCards(List<Object?>? v) {
    _raceCards = v;
    _saving = _saving.then((_) => _save());
  }

  int? _raceHeld;

  /// The last UTC day counted for the record holder (specs/racecups.md), null = none.
  int? get raceHeld => _raceHeld;
  set raceHeld(int? v) {
    _raceHeld = v;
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
      final text = await f.readAsString();
      final on = parseTrafficOn(text);
      final j = _json(text);
      _raceOffers = j?['raceOffers'] is bool ? j!['raceOffers'] as bool : true;
      _raceEco = j?['raceEco'] is Map ? (j!['raceEco'] as Map).cast<String, Object?>() : null;
      _raceCards = j?['raceCards'] is List ? (j!['raceCards'] as List).cast<Object?>() : null;
      _raceHeld = j?['raceHeld'] is int ? j!['raceHeld'] as int : null;
      _traffic = on;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final f = await _file();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(
        jsonEncode({
          'traffic': _traffic,
          'raceOffers': _raceOffers,
          'raceEco': ?_raceEco,
          'raceCards': ?_raceCards,
          'raceHeld': ?_raceHeld,
        }),
        flush: true,
      );
      await tmp.rename(f.path);
    } catch (_) {}
  }
}

Map<String, Object?>? _json(String text) {
  try {
    final j = jsonDecode(text);
    return j is Map ? j.cast<String, Object?>() : null;
  } catch (_) {
    return null;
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
          // Offers of other people's races (specs/raceworld.md "Nastavení"); the own button works.
          Row(
            children: [
              Switch(
                key: const ValueKey('setting_raceOffers'),
                value: settings.raceOffers,
                activeThumbColor: const Color(Tokens.colorRadioAccent),
                onChanged: (v) => settings.raceOffers = v,
              ),
              const SizedBox(width: Tokens.spaceSm),
              Expanded(
                child: Text(
                  phoneText(context, MessageKey.raceSettingOffers),
                  style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontHudSmall),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
