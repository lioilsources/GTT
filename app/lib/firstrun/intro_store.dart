import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Whether the first run intro card was closed on this device (specs/firstrun.md "Úvodní karta"):
/// a device setting outside the save, F: `intro.json` (`{"intro": 1}`) in the documents dir, the
/// counterpart of W `localStorage` `metropole:intro`. A store that cannot be read counts as not seen
/// (the card shows on every start), one that cannot be written leaves the game going.
abstract class IntroStore {
  Future<bool> seen();
  Future<void> remember();
}

/// Whether an `intro.json` text says the card was closed.
bool parseIntro(String text) {
  try {
    final j = jsonDecode(text);
    return j is Map && j['intro'] == 1;
  } catch (_) {
    return false;
  }
}

/// Whether the card shows: not in automated or deep-link runs ([skip], the F counterpart of W
/// `?bench`, `?demo`, `?gallery`, `?mg`, `?skits`, `?cars`, `?nointro`), else until closed once.
bool shouldShowIntro({required bool skip, required bool seen}) => !skip && !seen;

class FileIntroStore implements IntroStore {
  FileIntroStore([Future<Directory> Function()? dir]) : _dir = dir ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _dir;

  /// Closed in this run: a city switch does not bring the card back even when writing failed.
  static bool closedThisRun = false;

  Future<File> _file() async => File('${(await _dir()).path}/intro.json');

  @override
  Future<bool> seen() async {
    if (closedThisRun) return true;
    try {
      final f = await _file();
      if (!await f.exists()) return false;
      return parseIntro(await f.readAsString());
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> remember() async {
    closedThisRun = true;
    try {
      final f = await _file();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode({'intro': 1}), flush: true);
      await tmp.rename(f.path);
    } catch (_) {}
  }
}

/// In-memory store for tests.
class MemoryIntroStore implements IntroStore {
  MemoryIntroStore({this.closed = false});
  bool closed;

  @override
  Future<bool> seen() async => closed;

  @override
  Future<void> remember() async => closed = true;
}
