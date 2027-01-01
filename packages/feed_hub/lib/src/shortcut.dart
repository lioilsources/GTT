import 'dart:math' as math;

import 'package:world_engine/core.dart';

import 'nav.dart';

/// The daily Shortcut (specs/artery.md v3): from a landmark to an island against the clock. Port of
/// web/src/phone/shortcut.ts.
class ShortcutPair {
  const ShortcutPair(this.from, this.to);
  final NavTarget from, to;

  /// Key of its record.
  String get key => '${from.id}>${to.id}';
}

/// Days since 1970-01-01 of the local date.
int localDay(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

/// The pair of a day; null in a city without islands.
ShortcutPair? pickShortcut(City city, TuningRouteShortcut t, int day) {
  final islands = [
    for (final s in city.spots.items)
      if (s.kind == 'island') s,
  ];
  if (islands.isEmpty) return null;
  final starts = <NavTarget>[];
  for (final l in city.landmarks.items) {
    if (!l.hero) continue;
    final h = city.graph.nearest(
      l.x / 10,
      l.y / 10,
      maxDist: t.startSearchM,
      where: (e) => e.kept && e.isGround && !e.artery && !e.stairs,
    );
    if (h == null) continue;
    starts.add(NavTarget(
      id: 'shortcut_${l.id}',
      name: l.name,
      edge: h.edge.index,
      parkX: (h.x * 10).round(),
      parkY: (h.y * 10).round(),
    ));
  }
  if (starts.isEmpty) return null;
  final h = (day * 2654435761) & 0xFFFFFFFF;
  return ShortcutPair(starts[h % starts.length], NavTarget.fromSpot(islands[(h >> 8) % islands.length]));
}

enum ShortcutPhase { idle, toStart, atStart, run }

enum ShortcutEvent { start, done, lost }

class Shortcut {
  Shortcut(this.pair, this.t, this.teleportM);
  final ShortcutPair pair;
  final TuningRouteShortcut t;
  final double teleportM;

  ShortcutPhase phase = ShortcutPhase.idle;

  /// Game seconds since the car left the start.
  double time = 0;
  double? _x, _y;

  /// What the navigation leads to now.
  NavTarget get target => phase == ShortcutPhase.toStart ? pair.from : pair.to;

  void begin() {
    phase = ShortcutPhase.toStart;
    time = 0;
    _x = _y = null;
  }

  void stop() => phase = ShortcutPhase.idle;

  static double _dist(double x, double y, double a, double b) => math.sqrt((x - a) * (x - a) + (y - b) * (y - b));

  /// One frame of game time: at the start, at the goal, or the car was carried away.
  ShortcutEvent? step(double dt, double x, double y) {
    if (phase == ShortcutPhase.idle) return null;
    final jump = _x == null ? 0.0 : _dist(x, y, _x!, _y!);
    _x = x;
    _y = y;
    if (phase != ShortcutPhase.toStart && jump > teleportM) {
      stop();
      return ShortcutEvent.lost;
    }
    bool at(NavTarget p, double m) => _dist(x, y, p.parkX / 10, p.parkY / 10) <= m;
    switch (phase) {
      case ShortcutPhase.toStart:
        if (!at(pair.from, t.startM)) return null;
        phase = ShortcutPhase.atStart;
        return ShortcutEvent.start;
      case ShortcutPhase.atStart:
        if (!at(pair.from, t.startM)) phase = ShortcutPhase.run;
        return null;
      default:
        time += dt;
        if (!at(pair.to, t.finishM)) return null;
        stop();
        return ShortcutEvent.done;
    }
  }
}

/// m:ss.t
String shortcutTime(double s) {
  final d = (s * 10).floor();
  return '${d ~/ 600}:${((d % 600) ~/ 10).toString().padLeft(2, '0')}.${d % 10}';
}
