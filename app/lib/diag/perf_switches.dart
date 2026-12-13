import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Systems the debug panel can switch off (specs/diag.md v2 "Přepínače výkonu").
enum PerfSwitch { radio, coop, traffic, peds, trams, trees, audio }

/// Build parameter `--dart-define=PERF_OFF=radio,traffic`: off from the start, not stored.
const perfOffDefine = String.fromEnvironment('PERF_OFF');

/// The switches of the app run: stored in `perf_switches.json` (app support) as `{"off": [...]}`.
class PerfSwitches extends ChangeNotifier {
  PerfSwitches({Future<Directory> Function()? dir, String define = perfOffDefine})
    : _dir = dir ?? getApplicationSupportDirectory,
      _forced = parsePerfOff(define);

  final Future<Directory> Function() _dir;
  final Set<PerfSwitch> _forced;
  final Set<PerfSwitch> _off = {};

  bool on(PerfSwitch s) => !_off.contains(s) && !_forced.contains(s);

  /// Switched off by the build parameter: the panel shows it off and cannot turn it on.
  bool forced(PerfSwitch s) => _forced.contains(s);

  Set<PerfSwitch> get off => {..._off, ..._forced};

  void set(PerfSwitch s, bool value) {
    if (value ? !_off.remove(s) : !_off.add(s)) return;
    notifyListeners();
    _saving = _saving.then((_) => _save());
  }

  /// Saves run one after another: they share the temporary file.
  Future<void> _saving = Future.value();
  @visibleForTesting
  Future<void> get saved => _saving;

  Future<File> _file() async => File('${(await _dir()).path}/perf_switches.json');

  /// Reads the stored switches; a missing or broken file leaves everything on.
  Future<void> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return;
      final read = parsePerfSwitches(await f.readAsString());
      if (setEquals(read, _off)) return;
      _off
        ..clear()
        ..addAll(read);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final f = await _file();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode({'off': [for (final s in _off) s.name]}), flush: true);
      await tmp.rename(f.path);
    } catch (_) {}
  }
}

/// The off set of a `perf_switches.json` text; unknown names are ignored.
Set<PerfSwitch> parsePerfSwitches(String text) {
  try {
    final j = jsonDecode(text);
    final list = j is Map ? j['off'] : null;
    if (list is! List) return {};
    return {
      for (final n in list)
        for (final s in PerfSwitch.values)
          if (s.name == n) s,
    };
  } catch (_) {
    return {};
  }
}

/// `radio,traffic` → {radio, traffic}; unknown names are ignored.
Set<PerfSwitch> parsePerfOff(String define) => {
  for (final n in define.split(','))
    for (final s in PerfSwitch.values)
      if (s.name == n.trim()) s,
};

/// The app's switches (device setting across city switches), read once at start.
final perfSwitches = PerfSwitches()..load();
