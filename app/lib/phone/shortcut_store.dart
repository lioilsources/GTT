import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Records of the daily Shortcut (specs/artery.md v3), a device setting outside the save:
/// `shortcut.json` in the documents dir, `{"<city>": {"<start>><goal>": ms}}`.
class ShortcutStore {
  ShortcutStore([Future<Directory> Function()? dir]) : _dir = dir ?? getApplicationDocumentsDirectory;
  final Future<Directory> Function() _dir;
  Map<String, Map<String, int>> _all = {};

  Future<File> _file() async => File('${(await _dir()).path}/shortcut.json');

  Future<void> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return;
      final j = jsonDecode(await f.readAsString()) as Map<String, Object?>;
      _all = {
        for (final c in j.entries)
          c.key: {
            for (final p in (c.value! as Map<String, Object?>).entries)
              if (p.value is int) p.key: p.value! as int,
          },
      };
    } catch (_) {
      _all = {};
    }
  }

  int? best(String city, String pair) => _all[city]?[pair];

  /// Keeps the time when it is the best of the pair; true = a new record.
  bool keep(String city, String pair, int ms) {
    final b = best(city, pair);
    if (b != null && b <= ms) return false;
    (_all[city] ??= {})[pair] = ms;
    _write();
    return true;
  }

  Future<void> _write() async {
    try {
      final f = await _file();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(_all), flush: true);
      await tmp.rename(f.path);
    } catch (_) {
      // No storage: the record holds no longer than this run.
    }
  }
}
