import 'dart:math' as math;

import 'package:game_loop/game_loop.dart';
import 'package:shared_gen/shared_gen.dart' show TuningRace;
import 'package:world_engine/world_engine.dart' show RoadEdge, RoadGraph;

/// Junctions of a race track (specs/raceworld.md "Odbočky"): where the track meets other roads, which
/// way it goes on and which exits are wrong. Pure. Port of web/src/race/turns.ts.

enum TurnDir {
  straight(0),
  slightRight(45),
  right(90),
  uturn(180),
  left(-90),
  slightLeft(-45);

  const TurnDir(this.deg);

  /// Degrees clockwise from straight on, the way the arrow points.
  final int deg;
}

/// A wrong exit of a junction: the middle of its barrier, the unit direction away, half the road width.
typedef WrongExit = ({double x, double y, double dirX, double dirY, double halfWidth, int layer});

class RaceTurn {
  RaceTurn(this.s, this.end, this.angle, this.dir, this.exits);

  /// Lap distance of the first and the last node of the junction, m.
  final double s, end;

  /// Signed change of direction, rad (left positive).
  final double angle;
  final TurnDir dir;
  final List<WrongExit> exits;
}

double _wrapPi(double a) => math.atan2(math.sin(a), math.cos(a));
double _hypot(double a, double b) => math.sqrt(a * a + b * b);

/// Point of an edge [d] metres from its node ([fromNode] = the node is `from`).
(double, double) _edgePoint(RoadEdge e, bool fromNode, double d) {
  final want = math.min(d, e.length), at = fromNode ? want : e.length - want;
  var i = 0;
  while (i < e.pointCount - 2 && e.cum[i + 1] < at) {
    i++;
  }
  final l = e.cum[i + 1] - e.cum[i], f = l > 0 ? (at - e.cum[i]) / l : 0.0;
  return (
    e.pts[2 * i] + (e.pts[2 * i + 2] - e.pts[2 * i]) * f,
    e.pts[2 * i + 1] + (e.pts[2 * i + 3] - e.pts[2 * i + 1]) * f,
  );
}

TurnDir turnDir(double angle, TuningRace t) {
  final a = angle.abs();
  if (a >= t.turnUturnRad) return TurnDir.uturn;
  if (a < t.turnSlightRad) return TurnDir.straight;
  if (a < t.turnSharpRad) return angle > 0 ? TurnDir.slightLeft : TurnDir.slightRight;
  return angle > 0 ? TurnDir.left : TurnDir.right;
}

/// Where an exit leaves the track: walks from node [n0] along edge [e0] (and on over the straightest
/// next edge) until the point is `barrier_gap_m` clear of the track's road; null when it comes back
/// to the track or stays beside it (links inside a junction, parallel carriageways).
WrongExit? _leave(
  RaceGeom g,
  RoadGraph graph,
  Set<int> onTrack,
  int n0,
  int e0,
  double s,
  double trackHalf,
  int layer,
  TuningRace t,
) {
  var n = n0, ei = e0;
  var walked = 0.0;
  for (var guard = 0; guard < 12; guard++) {
    final e = graph.edges[ei], from = e.from == n;
    for (var d = 2.0; d < e.length + 2; d += 2) {
      final at = math.min(d, e.length);
      final (qx, qy) = _edgePoint(e, from, at);
      if (g.project(qx, qy, layer, s, 4 * t.turnSpanM).dist >= trackHalf + t.barrierGapM) {
        final (bx, by) = _edgePoint(e, from, math.max(0, at - 3));
        final h = _hypot(qx - bx, qy - by), l = h == 0 ? 1.0 : h;
        final dx = (qx - bx) / l, dy = (qy - by) / l, hw = e.width / 2;
        // Both ends stop at the edge of the track's road, so an oblique barrier never reaches into it.
        double reach(int sign) {
          var r = 0.0;
          while (r < hw) {
            final o = sign * math.min(r + 1, hw);
            if (g.project(qx - dy * o, qy + dx * o, layer, s, 4 * t.turnSpanM).dist < trackHalf) break;
            r = math.min(r + 1, hw);
          }
          return r;
        }

        final lo = reach(-1), hi = reach(1), mid = (hi - lo) / 2;
        return (x: qx - dy * mid, y: qy + dx * mid, dirX: dx, dirY: dy, halfWidth: (hi + lo) / 2, layer: layer);
      }
      if (walked + at > t.barrierWalkM) return null;
    }
    walked += e.length;
    final m = from ? e.to : e.from;
    if (onTrack.contains(m)) return null;
    final (ax, ay) = _edgePoint(e, from, math.max(0, e.length - 6));
    final (bx, by) = _edgePoint(e, from, e.length);
    final h = math.atan2(by - ay, bx - ax);
    var best = -1;
    var bd = 1.2;
    for (final k in graph.nodeEdges[m]) {
      if (k == ei) continue;
      final (qx, qy) = _edgePoint(graph.edges[k], graph.edges[k].from == m, 6);
      final dd = _wrapPi(math.atan2(qy - by, qx - bx) - h).abs();
      if (dd < bd) (best, bd) = (k, dd);
    }
    if (best < 0) return null;
    n = m;
    ei = best;
  }
  return null;
}

/// Junctions of one lap with at least one wrong exit, by s.
List<RaceTurn> raceTurns(RaceGeom g, RoadGraph graph, TuningRace t) {
  // Nodes on the track: a vertex of the line is a node of the graph (both in dm).
  (int, int) key(double x, double y) => ((x * 10).round(), (y * 10).round());
  final at = <(int, int), List<int>>{};
  for (var i = 0; i < g.n; i++) {
    (at[key(g.x[i], g.y[i])] ??= []).add(i);
  }
  final nodes = <({int n, List<int> on})>[
    for (var n = 0; n < graph.nodeEdges.length; n++)
      if (at[key(graph.nodeXY[2 * n], graph.nodeXY[2 * n + 1])] case final on?) (n: n, on: on),
  ];
  final onTrack = {for (final v in nodes) v.n};
  final hits = <({double s, List<WrongExit> exits})>[];
  for (final (:n, :on) in nodes) {
    if (graph.nodeEdges[n].length < 3) continue;
    for (final i in on) {
      final s = g.cum[i].toDouble(), p = g.at(s);
      final back = g.at(s - t.turnProbeM), fwd = g.at(s + t.turnProbeM);
      final hIn = math.atan2(back.y - p.y, back.x - p.x), hOut = math.atan2(fwd.y - p.y, fwd.x - p.x);
      final half = (graph.nearest(fwd.x, fwd.y, maxDist: 5, where: (e) => e.kept)?.edge.width ?? 8) / 2;
      final exits = <WrongExit>[];
      for (final ei in graph.nodeEdges[n]) {
        final e = graph.edges[ei], from = e.from == n;
        final layer = from ? e.layerFrom : e.layerTo;
        if (e.stairs || raceLayerGroup(layer) != raceLayerGroup(p.layer)) continue;
        final (qx, qy) = _edgePoint(e, from, t.turnProbeM);
        final h = math.atan2(qy - p.y, qx - p.x);
        if (_wrapPi(h - hIn).abs() < t.turnSameRad || _wrapPi(h - hOut).abs() < t.turnSameRad) continue;
        final x = _leave(g, graph, onTrack, n, ei, s, half, layer, t);
        if (x != null) exits.add(x);
      }
      if (exits.isNotEmpty) hits.add((s: s, exits: exits));
    }
  }
  hits.sort((a, b) => a.s.compareTo(b.s));
  // Nodes close together are one junction (a dual carriageway): one direction from before to after.
  final out = <({double s, double end, List<WrongExit> exits})>[];
  for (final h in hits) {
    if (out.isNotEmpty && h.s - out.last.end <= t.turnMergeM) {
      final last = out.removeLast();
      for (final x in h.exits) {
        if (!last.exits.any((o) => _hypot(o.x - x.x, o.y - x.y) < 4)) last.exits.add(x);
      }
      out.add((s: last.s, end: h.s, exits: last.exits));
    } else {
      out.add((s: h.s, end: h.s, exits: [...h.exits]));
    }
  }
  double dirAt(double a, double b) {
    final p = g.at(a), q = g.at(b);
    return math.atan2(q.y - p.y, q.x - p.x);
  }

  final sp = t.turnSpanM;
  return [
    for (final j in out)
      if (_wrapPi(dirAt(j.end + sp, j.end + sp + 8) - dirAt(j.s - sp - 8, j.s - sp)) case final a)
        RaceTurn(j.s, j.end, a, turnDir(a, t), j.exits),
  ];
}

/// Metres along the lap from [s] to a junction; a junction the car is still on counts as 0.
double turnAhead(RaceTurn u, double length, double s) {
  final d = (u.s - s) % length;
  return d > length - (u.end - u.s) - 5 ? 0 : d;
}

/// The arrow of the HUD: the nearest junction that is not straight on within [show] metres and before
/// the finish ([left] = metres to it); straight without a distance when there is none.
({TurnDir dir, int? dist}) nextTurn(List<RaceTurn> turns, double length, double s, double show, double left) {
  RaceTurn? best;
  var bd = math.min(show, left);
  for (final u in turns) {
    if (u.dir == TurnDir.straight) continue;
    final d = turnAhead(u, length, s);
    if (d < bd) (best, bd) = (u, d);
  }
  return best == null ? (dir: TurnDir.straight, dist: null) : (dir: best.dir, dist: (bd / 10).round() * 10);
}

/// Metres to the finish: [lap] finished laps, the expected checkpoint [next]. Around the start line
/// the checkpoint counts a little before or after the line, so the projection may still be on the
/// other side.
double trackLeft(int laps, int lap, int next, double s, double length) {
  if (next == 0 && s < length / 2) return math.max(0, (laps - 1 - lap) * length - s);
  if (next == 1 && s > length / 2) return (laps - lap) * length + length - s;
  return (laps - lap) * length - s;
}
