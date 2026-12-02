import 'dart:math' as math;

import 'package:world_engine/core.dart';

/// Driving on nature (specs/nature.md "Jízda", specs/flow.md "Strom jako měkká překážka", "Les"):
/// surface grip, the forest speed factor, soft trees and the water fall. Pure rules (port of
/// web/src/drive/nature.ts); [DriveWorld] applies them. Literal numbers are fixed by the spec text.

/// Physical trees: only within 80 m of the car, at most the 200 nearest (specs/flow.md).
const double treePhysM = 80;
const int treePhysMax = 200;

/// The candidate list is refreshed after the car moved this far (well inside [treePhysM]).
const double treeRefreshM = 10;

/// A fallen sapling comes back after 60 s, once out of view: farther than 150 m from the car.
const double saplingHideS = 60;
const double saplingBackM = 150;

/// Effect of the surface under the car.
class SurfaceEffect {
  const SurfaceEffect(this.grip, this.speed);

  /// × lateral grip of both axles and × brake deceleration.
  final double grip;

  /// × cruise and top speed and engine force (forest only).
  final double speed;
}

SurfaceEffect surfaceEffect(SurfaceName s, Tuning t) {
  final g = t.nature.grip;
  return switch (s) {
    SurfaceName.grass => SurfaceEffect(g.grass, 1),
    SurfaceName.sand => SurfaceEffect(g.sand, 1),
    SurfaceName.dirt => SurfaceEffect(g.dirt, 1),
    SurfaceName.forest => SurfaceEffect(t.flow.forest.grip, t.flow.forest.speedFactor),
    SurfaceName.asphalt => SurfaceEffect(g.asphalt, 1),
  };
}

class TreeHitResult {
  const TreeHitResult(this.vx, this.vy, this.side, this.yaw, this.ax, this.ay, this.fell);
  final double vx, vy;

  /// +1 trunk on the left (or dead ahead), −1 on the right; 0 for a sapling.
  final int side;

  /// One-off heading change (rad), −side · yaw_kick_deg.
  final double yaw;

  /// Unit direction the car is pushed in while overlapping (away from the trunk); 0, 0 for a sapling.
  final double ax, ay;

  /// A sapling falls.
  final bool fell;
}

/// The start of an overlap with a tree outside its cooldown (specs/flow.md): v = the car's velocity,
/// (cx, cy) its centre, (tx, ty) the trunk.
TreeHitResult treeHit(double vx, double vy, double cx, double cy, double tx, double ty, int size, TuningFlowTreeHit t) {
  final sp = math.sqrt(vx * vx + vy * vy);
  if (size == treeS) {
    final k = t.saplingSpeedKeep;
    return TreeHitResult(vx * k, vy * k, 0, 0, 0, 0, true);
  }
  var k = t.speedKeep;
  if (sp > t.minSpeedMps && sp * k < t.minSpeedMps) k = t.minSpeedMps / sp;
  // v̂: the velocity direction, or nowhere when standing (then no side push direction either).
  final ux = sp > 1e-9 ? vx / sp : 0.0, uy = sp > 1e-9 ? vy / sp : 0.0;
  final cross = ux * (ty - cy) - uy * (tx - cx);
  final side = cross >= 0 ? 1 : -1;
  // Left normal of v̂ is (−uy, ux); away from the trunk = −side · normal.
  return TreeHitResult(vx * k, vy * k, side, -side * t.yawKickDeg * math.pi / 180, side * uy, -side * ux, false);
}

/// While overlapping: the velocity's component along a (away from the trunk) is at least [push].
(double, double) treePush(double vx, double vy, double ax, double ay, double push) {
  final lat = vx * ax + vy * ay;
  if (lat >= push) return (vx, vy);
  return (vx + (push - lat) * ax, vy + (push - lat) * ay);
}

/// A tree hit for drawing (crown shake, leaves) and sound.
class TreeEvent {
  const TreeEvent(this.key, this.x, this.y, this.size, this.t, this.dirX, this.dirY);
  final String key;
  final double x, y;
  final int size;

  /// Driving time of the hit.
  final double t;

  /// Velocity direction at the hit (the sapling falls along it).
  final double dirX, dirY;
}

class _Overlap {
  double ax = 0, ay = 0;

  /// Pushed (a hit started this overlap) or only overlapping during the cooldown.
  bool push = false;
}

/// The result of one [TreeContacts.step]: the new velocity and the yaw kick to apply.
class TreeStep {
  const TreeStep(this.vx, this.vy, this.yaw);
  final double vx, vy, yaw;
}

/// Soft-tree state of the player's car (specs/flow.md "treeCd" and the overlaps).
class TreeContacts {
  final Map<String, double> cd = {};
  final Map<String, _Overlap> _overlap = {};

  /// Fallen saplings: tree key → driving time of the fall. Drawing hides these trees.
  final Map<String, double> fallen = {};

  /// Hits since the start (scenarios count them).
  int hits = 0;

  /// The last 32 hits, newest last (crown shake, falling sapling).
  final List<TreeEvent> events = [];

  /// Bumped when a sapling falls or comes back (the renderer hides fallen saplings).
  int fallenVersion = 0;

  List<Tree> _cand = const [];
  double _candX = double.infinity, _candY = double.infinity;
  int _candVersion = -1;

  /// Number of trees overlapping the car now.
  int get overlapping => _overlap.length;

  void reset() {
    cd.clear();
    _overlap.clear();
    _cand = const [];
    _candX = _candY = double.infinity;
  }

  /// Physical trees: the 200 nearest within 80 m (ties by key), refreshed every 10 m or when the
  /// loaded chunks change.
  List<Tree> candidates(NatureMap nature, double x, double y) {
    final dx = x - _candX, dy = y - _candY;
    if (nature.version != _candVersion || !(dx * dx + dy * dy < treeRefreshM * treeRefreshM)) {
      _candVersion = nature.version;
      _candX = x;
      _candY = y;
      final list = nature.treesNear(x, y, treePhysM, []);
      if (list.length > treePhysMax) {
        double d(Tree t) => (t.x - x) * (t.x - x) + (t.y - y) * (t.y - y);
        list.sort((a, b) {
          final c = d(a).compareTo(d(b));
          return c != 0 ? c : a.key.compareTo(b.key);
        });
        list.length = treePhysMax;
      }
      _cand = list;
    }
    return _cand;
  }

  void _cool(double dt) {
    cd.updateAll((_, v) => v - dt);
    cd.removeWhere((_, v) => v <= 0);
  }

  /// One step after the physics step: the car's centre (x, y), velocity and half width. Returns
  /// the new velocity and the yaw kick, or null when nothing changed. Off the ground layer, in the
  /// air or sinking: call [clear] instead. [atCar] (terrain packs) drops trunks that do not stand
  /// at the car's height, e.g. under a bridge or down a bank.
  TreeStep? step(
    double dt,
    double time,
    NatureMap nature,
    double x,
    double y,
    double vx0,
    double vy0,
    double halfWidth,
    Tuning t, {
    bool Function(Tree tree)? atCar,
  }) {
    _cool(dt);
    if (fallen.isNotEmpty) {
      final back = <String>[];
      fallen.forEach((k, ft) {
        if (time - ft < saplingHideS) return;
        final p = _treePos(nature, k);
        if (p == null || math.sqrt((p.$1 - x) * (p.$1 - x) + (p.$2 - y) * (p.$2 - y)) > saplingBackM) back.add(k);
      });
      for (final k in back) {
        fallen.remove(k);
        fallenVersion++;
      }
    }
    final th = t.flow.treeHit;
    final r = t.nature.trunkRadiusM + halfWidth;
    var vx = vx0, vy = vy0, yaw = 0.0, changed = false;
    final seen = <String>{};
    for (final tr in candidates(nature, x, y)) {
      if (fallen.containsKey(tr.key)) continue;
      final dx = tr.x - x, dy = tr.y - y;
      if (dx * dx + dy * dy >= r * r) continue;
      if (atCar != null && !atCar(tr)) continue;
      seen.add(tr.key);
      var o = _overlap[tr.key];
      if (o == null) {
        o = _overlap[tr.key] = _Overlap();
        if (!cd.containsKey(tr.key)) {
          final h = treeHit(vx, vy, x, y, tr.x, tr.y, tr.size, th);
          final sp = math.sqrt(vx * vx + vy * vy);
          events.add(TreeEvent(tr.key, tr.x, tr.y, tr.size, time, sp > 1e-9 ? vx / sp : 1, sp > 1e-9 ? vy / sp : 0));
          if (events.length > 32) events.removeAt(0);
          vx = h.vx;
          vy = h.vy;
          yaw += h.yaw;
          changed = true;
          hits++;
          cd[tr.key] = th.cooldownS;
          if (h.fell) {
            fallen[tr.key] = time;
            fallenVersion++;
          } else {
            o
              ..ax = h.ax
              ..ay = h.ay
              ..push = true;
          }
        }
      }
      if (o.push) {
        final (px, py) = treePush(vx, vy, o.ax, o.ay, th.pushMps);
        if (px != vx || py != vy) {
          vx = px;
          vy = py;
          changed = true;
        }
      }
    }
    _overlap.removeWhere((k, _) => !seen.contains(k));
    return changed ? TreeStep(vx, vy, yaw) : null;
  }

  /// No tree contact (other layer, air, water): overlaps end, cooldowns still run.
  void clear(double dt) {
    _overlap.clear();
    _cool(dt);
  }

  (double, double)? _treePos(NatureMap nature, String key) {
    final slash = key.indexOf('/');
    final c = key.substring(0, slash).split('_');
    final ch = nature.chunks[City.chunkKey(int.parse(c[0]), int.parse(c[1]))];
    final i = int.parse(key.substring(slash + 1));
    if (ch == null || i >= ch.trees.length) return null;
    final tr = ch.trees[i];
    return (tr.x, tr.y);
  }
}

/// Water fall (specs/nature.md "Voda"): the car sinks over water_fall.sink_s, then the tow.
class WaterFall {
  /// Seconds since the car entered the water, −1 = not sinking.
  double t = -1;
  double _vx = 0, _vy = 0;

  /// Falls since the start (scenarios count them).
  int falls = 0;

  bool get sinking => t >= 0;

  void start(double vx, double vy) {
    t = 0;
    _vx = vx;
    _vy = vy;
    falls++;
  }

  /// The velocity while sinking: the entry velocity falling linearly to 0 over sink_s, no control.
  (double, double) velocity(double sinkS) {
    final k = math.max(0.0, 1 - t / math.max(sinkS, 1e-6));
    return (_vx * k, _vy * k);
  }

  /// Advances; true when the car has sunk (then [reset] after the respawn).
  bool step(double dt, double sinkS) {
    if (t < 0) return false;
    t += dt;
    return t >= sinkS - 1e-9;
  }

  /// 0 → 1 over the sink (drawing: scale 1 → 0.6, alpha → 0).
  double progress(double sinkS) => t < 0 ? 0 : math.min(1.0, t / math.max(sinkS, 1e-6));

  void reset() => t = -1;
}
