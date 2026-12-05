import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_gen/shared_gen.dart';

/// What one picture quality level allows (specs/quality.md "Úrovně").
@immutable
class QualityLevel {
  const QualityLevel({
    required this.risograph,
    required this.castShadow,
    required this.surface,
    required this.msaa,
    required this.dpr3d,
    required this.peds,
    required this.traffic,
    required this.trees,
  });

  final bool risograph, castShadow, surface, msaa;
  final double dpr3d, peds, traffic, trees;

  static List<QualityLevel> of(TuningQuality q) => [
    QualityLevel(
      risograph: q.low.risograph,
      castShadow: q.low.castShadow,
      surface: q.low.surface,
      msaa: q.low.msaa,
      dpr3d: q.low.dpr3d,
      peds: q.low.peds,
      traffic: q.low.traffic,
      trees: q.low.trees,
    ),
    QualityLevel(
      risograph: q.medium.risograph,
      castShadow: q.medium.castShadow,
      surface: q.medium.surface,
      msaa: q.medium.msaa,
      dpr3d: q.medium.dpr3d,
      peds: q.medium.peds,
      traffic: q.medium.traffic,
      trees: q.medium.trees,
    ),
    QualityLevel(
      risograph: q.full.risograph,
      castShadow: q.full.castShadow,
      surface: q.full.surface,
      msaa: q.full.msaa,
      dpr3d: q.full.dpr3d,
      peds: q.full.peds,
      traffic: q.full.traffic,
      trees: q.full.trees,
    ),
  ];
}

/// Adaptive picture quality (specs/quality.md): FPS windows of the game loop pick level 0–2.
/// Listeners hear every change of [effective] (auto or forced).
class Quality extends ChangeNotifier {
  Quality(this.t, {int? start})
      : _levels = QualityLevel.of(t),
        _level = (start ?? t.startLevel).clamp(0, maxLevel),
        _settle = t.settleS;

  static const int maxLevel = 2;

  final TuningQuality t;
  final List<QualityLevel> _levels;
  int _level;
  int? _forced;

  /// Called with the auto level after each automatic change (the device memory, `quality.json`).
  void Function(int level)? onAutoLevel;

  double _settle;
  double _clock = 0;
  int _frames = 0;
  double _sum = 0;
  double _good = 0;
  double? _upAt;
  bool _noMoreUp = false;

  /// The automatic level (without a forced one).
  int get level => _level;

  /// The debug panel's forced level, null = Auto.
  int? get forced => _forced;
  set forced(int? v) {
    if (v == _forced) return;
    _forced = v?.clamp(0, maxLevel);
    settle();
    notifyListeners();
  }

  int get effective => _forced ?? _level;
  QualityLevel get current => _levels[effective];

  /// FPS overlay label: `Q2`, `Q1*` (forced).
  String get label => 'Q$effective${_forced != null ? '*' : ''}';

  /// Starts a calm period (start, view or city change, resume, day/night, level change).
  void settle() {
    _settle = t.settleS;
    _frames = 0;
    _sum = 0;
  }

  /// One frame of the game loop; [dt] before the world's cut, [measuring] = not paused.
  void frame(double dt, {required bool measuring}) {
    if (!measuring || dt <= 0) return;
    if (_settle > 0) {
      _settle -= dt;
      return;
    }
    _clock += dt;
    _frames++;
    _sum += dt;
    if (_sum < t.windowS) return;
    final fps = _frames / _sum;
    final span = _sum;
    _frames = 0;
    _sum = 0;
    if (!t.auto || _forced != null) return;
    if (fps < t.downFps) {
      _good = 0;
      if (_level == 0) return;
      final up = _upAt;
      if (up != null && _clock - up < t.relapseS) _noMoreUp = true;
      _change(_level - 1);
    } else if (fps >= t.upFps) {
      _good += span;
      if (_good >= t.upAfterS && _level < maxLevel && !_noMoreUp) {
        _good = 0;
        _upAt = _clock;
        _change(_level + 1);
      }
    } else {
      _good = 0;
    }
  }

  /// The level stored on this device (specs/quality.md "Paměť"); ignored once auto has decided.
  void restore(int saved) {
    if (_decided || saved == _level) return;
    _level = saved.clamp(0, maxLevel);
    settle();
    notifyListeners();
  }

  bool _decided = false;

  void _change(int next) {
    _decided = true;
    _level = next;
    settle();
    onAutoLevel?.call(next);
    notifyListeners();
  }
}

/// The level reached on this device (specs/quality.md "Paměť"): F `quality.json` `{"level": n}`
/// in the documents dir; null when there is none or it cannot be read.
class QualityStore {
  QualityStore([Future<Directory> Function()? dir]) : _dir = dir ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _dir;

  Future<File> _file() async => File('${(await _dir()).path}/quality.json');

  Future<int?> read() async {
    try {
      final f = await _file();
      if (!await f.exists()) return null;
      return parseQualityLevel(await f.readAsString());
    } catch (_) {
      return null;
    }
  }

  Future<void> write(int level) async {
    try {
      final f = await _file();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode({'level': level}), flush: true);
      await tmp.rename(f.path);
    } catch (_) {}
  }
}

/// The level of a `quality.json` text; null for anything else.
int? parseQualityLevel(String text) {
  try {
    final j = jsonDecode(text);
    final n = j is Map ? j['level'] : null;
    return n is int && n >= 0 && n <= Quality.maxLevel ? n : null;
  } catch (_) {
    return null;
  }
}

Quality? _shared;

/// The app run's [Quality] (specs/quality.md: a forced level and "no more raising" last for the
/// run): made with the first game, its level read from [QualityStore] once.
Quality sharedQuality(TuningQuality t, {QualityStore? store}) {
  final q = _shared;
  if (q != null) return q;
  final s = store ?? QualityStore();
  final made = Quality(t)..onAutoLevel = s.write;
  s.read().then((level) {
    if (level != null) made.restore(level);
  });
  return _shared = made;
}
