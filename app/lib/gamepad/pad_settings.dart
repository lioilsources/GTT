import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Device settings of the controller (specs/gamepad.md "Nastavení zařízení"), not the save:
/// F `gamepad.json` in the documents dir.
class GamepadPrefs {
  const GamepadPrefs({this.rotate = true, this.invertY = false});

  /// Rotate to landscape with a controller (phone only, K8).
  final bool rotate;

  /// Invert the Y axis of the look stick (K7).
  final bool invertY;

  GamepadPrefs copyWith({bool? rotate, bool? invertY}) =>
      GamepadPrefs(rotate: rotate ?? this.rotate, invertY: invertY ?? this.invertY);

  Map<String, Object?> toJson() => {'rotate': rotate, 'invertY': invertY};

  /// Unreadable text or field = the default.
  static GamepadPrefs parse(String? text) {
    const d = GamepadPrefs();
    if (text == null) return d;
    try {
      final j = jsonDecode(text);
      if (j is! Map) return d;
      final r = j['rotate'], i = j['invertY'];
      return GamepadPrefs(rotate: r is bool ? r : d.rotate, invertY: i is bool ? i : d.invertY);
    } catch (_) {
      return d;
    }
  }
}

abstract class GamepadPrefsStore {
  Future<GamepadPrefs> read();
  Future<void> write(GamepadPrefs p);
}

class FileGamepadPrefsStore implements GamepadPrefsStore {
  FileGamepadPrefsStore([Future<Directory> Function()? dir]) : _dir = dir ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _dir;

  Future<File> _file() async => File('${(await _dir()).path}/gamepad.json');

  @override
  Future<GamepadPrefs> read() async {
    try {
      final f = await _file();
      return GamepadPrefs.parse(await f.exists() ? await f.readAsString() : null);
    } catch (_) {
      return const GamepadPrefs();
    }
  }

  @override
  Future<void> write(GamepadPrefs p) async {
    try {
      final f = await _file();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(p.toJson()), flush: true);
      await tmp.rename(f.path);
    } catch (_) {}
  }
}

class MemoryGamepadPrefsStore implements GamepadPrefsStore {
  MemoryGamepadPrefsStore([this.prefs = const GamepadPrefs()]);
  GamepadPrefs prefs;
  @override
  Future<GamepadPrefs> read() async => prefs;
  @override
  Future<void> write(GamepadPrefs p) async => prefs = p;
}
